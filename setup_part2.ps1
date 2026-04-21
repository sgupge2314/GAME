# ノイ セットアップ (Part 2/3)
function New-ProjectFile {
    param([string]$Path, [string]$Content)
    $dir = Split-Path $Path -Parent
    if ($dir -ne '' -and !(Test-Path $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    [System.IO.File]::WriteAllText(
        (Join-Path (Get-Location).Path $Path),
        $Content,
        [System.Text.UTF8Encoding]::new($false)
    )
    Write-Host "  OK  $Path" -ForegroundColor Green
}
Write-Host "Part 2/3 を実行中..." -ForegroundColor Cyan
New-ProjectFile 'server/src/RoomManager.ts' @'
import { Server, Socket } from 'socket.io';
import { v4 as uuidv4 } from 'uuid';
import { getCPUMove, isCPUTurn } from './CPU';
import { applyPlayCard, sanitizeForPlayer, startGame } from './GameEngine';
import {
  AvatarId,
  ClientToServerEvents,
  InternalPlayer,
  PlayerStats,
  Room,
  ServerToClientEvents,
} from './types';

type IOServer = Server<ClientToServerEvents, ServerToClientEvents>;
type IOSocket = Socket<ClientToServerEvents, ServerToClientEvents>;

const rooms = new Map<string, Room>();
const playerRoom = new Map<string, string>();
const stats = new Map<string, PlayerStats>();

function getStats(name: string): PlayerStats {
  return stats.get(name) ?? { gamesPlayed: 0, gamesWon: 0 };
}

function recordGameEnd(room: Room): void {
  for (const p of room.players) {
    if (p.isCPU) continue;
    const s = getStats(p.name);
    const isWinner = room.winner === p.name;
    stats.set(p.name, {
      gamesPlayed: s.gamesPlayed + 1,
      gamesWon: s.gamesWon + (isWinner ? 1 : 0),
    });
  }
}

function broadcastState(io: IOServer, room: Room): void {
  for (const player of room.players) {
    if (player.isCPU) continue;
    const state = sanitizeForPlayer(room, player.id);
    io.to(player.id).emit('gameState', state);
  }
}

function generateRoomId(): string {
  return Math.random().toString(36).substring(2, 8).toUpperCase();
}

function scheduleCPU(io: IOServer, roomId: string, delay = 1500): void {
  setTimeout(() => {
    const room = rooms.get(roomId);
    if (!room || !isCPUTurn(room)) return;

    const cpu = room.players[room.currentPlayerIndex];
    try {
      const move = getCPUMove(room, cpu.id);
      const { room: updatedRoom, error } = applyPlayCard(room, cpu.id, move.cardId, move.choice);
      if (error) return;

      rooms.set(roomId, updatedRoom);
      if (updatedRoom.phase === 'gameOver') recordGameEnd(updatedRoom);
      broadcastState(io, updatedRoom);

      if (isCPUTurn(updatedRoom)) {
        scheduleCPU(io, roomId);
      }
    } catch {
      // ignore CPU errors
    }
  }, delay);
}

export function registerHandlers(io: IOServer, socket: IOSocket): void {
  socket.on('createRoom', (data, callback) => {
    const { name, avatar, maxPlayers } = data;
    if (!name || name.trim().length === 0) {
      return callback({ success: false, error: '名前を入力してください' });
    }
    if (maxPlayers < 3 || maxPlayers > 5) {
      return callback({ success: false, error: '人数は3〜5人にしてください' });
    }

    const roomId = generateRoomId();
    const player: InternalPlayer = {
      id: socket.id,
      name: name.trim(),
      avatar: avatar as AvatarId,
      chips: 3,
      hand: [],
      handCount: 0,
      isConnected: true,
      isCPU: false,
    };

    const room: Room = {
      id: roomId,
      hostId: socket.id,
      maxPlayers,
      phase: 'waiting',
      players: [player],
      deck: [],
      currentTotal: 0,
      direction: 1,
      currentPlayerIndex: 0,
      lastPlayedCard: null,
      lastAction: `${name} がルームを作成しました`,
      winner: null,
      log: [`${name} がルームを作成しました`],
    };

    rooms.set(roomId, room);
    playerRoom.set(socket.id, roomId);
    socket.join(roomId);

    broadcastState(io, room);
    callback({ success: true, roomId });
  });

  socket.on('joinRoom', (data, callback) => {
    const { roomId, name, avatar } = data;
    const room = rooms.get(roomId.toUpperCase());

    if (!room) return callback({ success: false, error: 'ルームが見つかりません' });
    if (room.phase !== 'waiting') return callback({ success: false, error: 'ゲームはすでに開始されています' });
    if (room.players.length >= room.maxPlayers) return callback({ success: false, error: 'ルームが満員です' });
    if (!name || name.trim().length === 0) return callback({ success: false, error: '名前を入力してください' });
    if (room.players.some(p => p.name === name.trim())) {
      return callback({ success: false, error: 'その名前はすでに使われています' });
    }

    const player: InternalPlayer = {
      id: socket.id,
      name: name.trim(),
      avatar: avatar as AvatarId,
      chips: 3,
      hand: [],
      handCount: 0,
      isConnected: true,
      isCPU: false,
    };

    const updatedRoom: Room = {
      ...room,
      players: [...room.players, player],
      lastAction: `${name} が参加しました`,
      log: [`${name} が参加しました`, ...room.log].slice(0, 20),
    };

    rooms.set(roomId.toUpperCase(), updatedRoom);
    playerRoom.set(socket.id, roomId.toUpperCase());
    socket.join(roomId.toUpperCase());

    broadcastState(io, updatedRoom);
    callback({ success: true });
  });

  socket.on('addCPU', () => {
    const roomId = playerRoom.get(socket.id);
    if (!roomId) return;
    const room = rooms.get(roomId);
    if (!room || room.phase !== 'waiting' || room.hostId !== socket.id) return;
    if (room.players.length >= room.maxPlayers) {
      socket.emit('error', 'ルームが満員です');
      return;
    }

    const cpuNames = ['CPU Alpha', 'CPU Beta', 'CPU Gamma', 'CPU Delta'];
    const existingCPUs = room.players.filter(p => p.isCPU).length;
    const cpuName = cpuNames[existingCPUs] ?? `CPU ${existingCPUs + 1}`;
    const cpuAvatars: AvatarId[] = ['dragon', 'lion', 'panda', 'ninja'];

    const cpu: InternalPlayer = {
      id: `cpu-${uuidv4()}`,
      name: cpuName,
      avatar: cpuAvatars[existingCPUs % cpuAvatars.length],
      chips: 3,
      hand: [],
      handCount: 0,
      isConnected: true,
      isCPU: true,
    };

    const updatedRoom: Room = {
      ...room,
      players: [...room.players, cpu],
      lastAction: `${cpuName} が参加しました (CPU)`,
      log: [`${cpuName} が参加しました (CPU)`, ...room.log].slice(0, 20),
    };

    rooms.set(roomId, updatedRoom);
    broadcastState(io, updatedRoom);
  });

  socket.on('startGame', () => {
    const roomId = playerRoom.get(socket.id);
    if (!roomId) return;
    const room = rooms.get(roomId);
    if (!room || room.phase !== 'waiting' || room.hostId !== socket.id) return;
    if (room.players.length < 3) {
      socket.emit('error', 'ゲームを開始するには3人以上必要です');
      return;
    }

    const updatedRoom = startGame(room);
    rooms.set(roomId, updatedRoom);
    broadcastState(io, updatedRoom);

    if (isCPUTurn(updatedRoom)) {
      scheduleCPU(io, roomId);
    }
  });

  socket.on('playCard', (data) => {
    const roomId = playerRoom.get(socket.id);
    if (!roomId) return;
    const room = rooms.get(roomId);
    if (!room || room.phase !== 'playing') return;

    const { room: updatedRoom, error } = applyPlayCard(room, socket.id, data.cardId, data.choice);
    if (error) {
      socket.emit('error', error);
      return;
    }

    rooms.set(roomId, updatedRoom);
    if (updatedRoom.phase === 'gameOver') recordGameEnd(updatedRoom);
    broadcastState(io, updatedRoom);

    if (isCPUTurn(updatedRoom)) {
      scheduleCPU(io, roomId);
    }
  });

  socket.on('getStats', (callback) => {
    const roomId = playerRoom.get(socket.id);
    const room = roomId ? rooms.get(roomId) : undefined;
    const player = room?.players.find(p => p.id === socket.id);
    const name = player?.name;
    callback(name ? getStats(name) : { gamesPlayed: 0, gamesWon: 0 });
  });

  socket.on('disconnect', () => {
    const roomId = playerRoom.get(socket.id);
    if (!roomId) return;

    const room = rooms.get(roomId);
    if (!room) return;

    playerRoom.delete(socket.id);

    const updatedPlayers = room.players.map(p =>
      p.id === socket.id ? { ...p, isConnected: false } : p
    );
    const disconnectedPlayer = room.players.find(p => p.id === socket.id);
    const msg = `${disconnectedPlayer?.name ?? '?'} が切断しました`;

    const updatedRoom: Room = {
      ...room,
      players: updatedPlayers,
      lastAction: msg,
      log: [msg, ...room.log].slice(0, 20),
    };

    rooms.set(roomId, updatedRoom);
    broadcastState(io, updatedRoom);
  });
}

'@
New-ProjectFile 'server/src/index.ts' @'
import cors from 'cors';
import express from 'express';
import { createServer } from 'http';
import { Server } from 'socket.io';
import { registerHandlers } from './RoomManager';
import { ClientToServerEvents, ServerToClientEvents } from './types';

const app = express();
app.use(cors());
app.use(express.json());

app.get('/health', (_req, res) => res.json({ status: 'ok', time: new Date().toISOString() }));

const httpServer = createServer(app);
const io = new Server<ClientToServerEvents, ServerToClientEvents>(httpServer, {
  cors: { origin: '*', methods: ['GET', 'POST'] },
});

io.on('connection', socket => {
  console.log(`[connect] ${socket.id}`);
  registerHandlers(io, socket);
});

const PORT = process.env.PORT ?? 3001;
httpServer.listen(PORT, () => {
  console.log(`ノイ サーバー起動: http://localhost:${PORT}`);
});

'@
New-ProjectFile 'client/package.json' @'
{
  "name": "neu-card-game-client",
  "version": "1.0.0",
  "scripts": {
    "dev": "vite",
    "build": "tsc && vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "react": "^18.2.0",
    "react-dom": "^18.2.0",
    "socket.io-client": "^4.6.1"
  },
  "devDependencies": {
    "@types/react": "^18.2.14",
    "@types/react-dom": "^18.2.6",
    "@vitejs/plugin-react": "^4.0.1",
    "typescript": "^5.1.6",
    "vite": "^4.4.0"
  }
}

'@
New-ProjectFile 'client/tsconfig.json' @'
{
  "compilerOptions": {
    "target": "ES2020",
    "useDefineForClassFields": true,
    "lib": ["ES2020", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true,
    "noUnusedLocals": false,
    "noUnusedParameters": false,
    "noFallthroughCasesInSwitch": true
  },
  "include": ["src"],
  "references": [{ "path": "./tsconfig.node.json" }]
}

'@
New-ProjectFile 'client/tsconfig.node.json' @'
{
  "compilerOptions": {
    "composite": true,
    "skipLibCheck": true,
    "module": "ESNext",
    "moduleResolution": "bundler",
    "allowSyntheticDefaultImports": true
  },
  "include": ["vite.config.ts"]
}

'@
New-ProjectFile 'client/vite.config.ts' @'
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    proxy: {
      '/socket.io': {
        target: 'http://localhost:3001',
        ws: true,
      },
    },
  },
})

'@
New-ProjectFile 'client/index.html' @'
<!doctype html>
<html lang="ja">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>ノイ - カードゲーム</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>

'@
New-ProjectFile 'client/src/main.tsx' @'
import React from 'react'
import ReactDOM from 'react-dom/client'
import App from './App'
import './index.css'

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
)

'@
New-ProjectFile 'client/src/types.ts' @'
export type Suit = '♠' | '♥' | '♦' | '♣';
export type Rank = 'A' | '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' | '10' | 'J' | 'Q' | 'K';
export type AvatarId = 'hero' | 'mage' | 'fox' | 'dragon' | 'lion' | 'panda' | 'ninja' | 'witch';

export interface Card {
  id: string;
  suit: Suit;
  rank: Rank;
}

export interface PublicPlayer {
  id: string;
  name: string;
  avatar: AvatarId;
  chips: number;
  hand: Card[];
  handCount: number;
  isConnected: boolean;
  isCPU: boolean;
}

export interface GameState {
  roomId: string;
  phase: 'waiting' | 'playing' | 'gameOver';
  players: PublicPlayer[];
  currentPlayerIndex: number;
  currentTotal: number;
  direction: 1 | -1;
  lastPlayedCard: Card | null;
  lastAction: string;
  winner: string | null;
  hostId: string;
  deckCount: number;
  maxPlayers: number;
  log: string[];
}

export interface PlayerStats {
  gamesPlayed: number;
  gamesWon: number;
}

export const AVATAR_LIST: { id: AvatarId; emoji: string; label: string; color: string }[] = [
  { id: 'hero',   emoji: '🦸', label: 'ヒーロー', color: '#3b82f6' },
  { id: 'mage',   emoji: '🧙', label: 'マジシャン', color: '#8b5cf6' },
  { id: 'fox',    emoji: '🦊', label: 'キツネ',   color: '#f97316' },
  { id: 'dragon', emoji: '🐉', label: 'ドラゴン', color: '#ef4444' },
  { id: 'lion',   emoji: '🦁', label: 'ライオン', color: '#eab308' },
  { id: 'panda',  emoji: '🐼', label: 'パンダ',   color: '#6b7280' },
  { id: 'ninja',  emoji: '🥷', label: 'ニンジャ', color: '#1f2937' },
  { id: 'witch',  emoji: '🧝', label: 'ウィッチ', color: '#10b981' },
];

export function getAvatar(id: AvatarId) {
  return AVATAR_LIST.find(a => a.id === id) ?? AVATAR_LIST[0];
}

'@
New-ProjectFile 'client/src/socket.ts' @'
import { io, Socket } from 'socket.io-client';
import { AvatarId, GameState, PlayerStats } from './types';

interface ServerToClientEvents {
  gameState: (state: GameState) => void;
  error: (message: string) => void;
}

interface ClientToServerEvents {
  createRoom: (
    data: { name: string; avatar: AvatarId; maxPlayers: number },
    callback: (res: { success: boolean; roomId?: string; error?: string }) => void
  ) => void;
  joinRoom: (
    data: { roomId: string; name: string; avatar: AvatarId },
    callback: (res: { success: boolean; error?: string }) => void
  ) => void;
  addCPU: () => void;
  startGame: () => void;
  playCard: (data: { cardId: string; choice?: number }) => void;
  getStats: (callback: (stats: PlayerStats) => void) => void;
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const SERVER_URL = (import.meta as any).env?.VITE_SERVER_URL ?? '';

export const socket: Socket<ServerToClientEvents, ClientToServerEvents> = io(SERVER_URL, {
  autoConnect: false,
});

export function connectSocket(): void {
  if (!socket.connected) socket.connect();
}

export function disconnectSocket(): void {
  socket.disconnect();
}

'@
New-ProjectFile 'client/src/App.tsx' @'
import { useEffect, useRef, useState } from 'react'
import { GamePage } from './components/GamePage'
import { HomePage } from './components/HomePage'
import { LobbyPage } from './components/LobbyPage'
import { connectSocket, disconnectSocket, socket } from './socket'
import { AvatarId, GameState } from './types'

type AppPhase = 'home' | 'lobby' | 'game'

export default function App() {
  const [phase, setPhase] = useState<AppPhase>('home')
  const [gameState, setGameState] = useState<GameState | null>(null)
  const [myId, setMyId] = useState<string>('')
  const [playerName, setPlayerName] = useState('')
  const [avatar, setAvatar] = useState<AvatarId>('hero')
  const [toast, setToast] = useState<string | null>(null)
  const toastTimer = useRef<ReturnType<typeof setTimeout>>()

  useEffect(() => {
    connectSocket()
    socket.on('connect', () => setMyId(socket.id ?? ''))
    socket.on('gameState', state => {
      setGameState(state)
      if (state.phase === 'playing' || state.phase === 'gameOver') {
        setPhase('game')
      } else if (state.phase === 'waiting') {
        setPhase(p => p === 'home' ? p : 'lobby')
      }
    })
    socket.on('error', msg => showToast(msg))
    return () => {
      disconnectSocket()
      socket.off('connect')
      socket.off('gameState')
      socket.off('error')
    }
  }, [])

  function showToast(msg: string) {
    setToast(msg)
    clearTimeout(toastTimer.current)
    toastTimer.current = setTimeout(() => setToast(null), 3000)
  }

  function handleCreateRoom(name: string, av: AvatarId, maxPlayers: number) {
    setPlayerName(name)
    setAvatar(av)
    socket.emit('createRoom', { name, avatar: av, maxPlayers }, res => {
      if (res.success) setPhase('lobby')
      else showToast(res.error ?? 'エラーが発生しました')
    })
  }

  function handleJoinRoom(roomId: string, name: string, av: AvatarId) {
    setPlayerName(name)
    setAvatar(av)
    socket.emit('joinRoom', { roomId, name, avatar: av }, res => {
      if (res.success) setPhase('lobby')
      else showToast(res.error ?? 'エラーが発生しました')
    })
  }

  function handleLeaveRoom() {
    disconnectSocket()
    setTimeout(() => {
      connectSocket()
      socket.on('connect', () => setMyId(socket.id ?? ''))
      socket.on('gameState', state => {
        setGameState(state)
        if (state.phase === 'playing' || state.phase === 'gameOver') setPhase('game')
        else if (state.phase === 'waiting') setPhase('lobby')
      })
      socket.on('error', msg => showToast(msg))
    }, 100)
    setPhase('home')
    setGameState(null)
  }

  void playerName; void avatar

  return (
    <>
      {phase === 'home' && <HomePage onCreateRoom={handleCreateRoom} onJoinRoom={handleJoinRoom} />}
      {phase === 'lobby' && gameState && <LobbyPage state={gameState} myId={myId} onLeave={handleLeaveRoom} />}
      {phase === 'game' && gameState && <GamePage state={gameState} myId={myId} onLeave={handleLeaveRoom} />}
      {toast && <div className="toast">{toast}</div>}
    </>
  )
}

'@
New-ProjectFile 'client/src/components/CardView.tsx' @'
import { Card } from '../types'

interface Props {
  card: Card
  onClick?: () => void
  selected?: boolean
  disabled?: boolean
  mini?: boolean
}

export function CardView({ card, onClick, selected, disabled, mini }: Props) {
  const isRed = card.suit === '♥' || card.suit === '♦'
  return (
    <div
      className={`card ${isRed ? 'card-red' : 'card-black'} ${selected ? 'selected' : ''} ${disabled ? 'disabled' : ''} ${mini ? 'card-mini' : ''}`}
      onClick={disabled ? undefined : onClick}
      style={mini ? { '--card-w': '46px', '--card-h': '66px' } as React.CSSProperties : undefined}
    >
      <div className="card-corner tl">
        <span className="card-rank">{card.rank}</span>
        <span className="card-suit-sm">{card.suit}</span>
      </div>
      <span className="card-suit-lg">{card.suit}</span>
      <div className="card-corner br">
        <span className="card-rank">{card.rank}</span>
        <span className="card-suit-sm">{card.suit}</span>
      </div>
    </div>
  )
}

export function CardBack({ mini }: { mini?: boolean }) {
  return (
    <div
      className={`card card-back ${mini ? 'card-mini' : ''}`}
      style={mini ? { '--card-w': '46px', '--card-h': '66px' } as React.CSSProperties : undefined}
    />
  )
}

'@

Write-Host "Part 2 完了。次に setup_part3.ps1 を実行してください。" -ForegroundColor Cyan
