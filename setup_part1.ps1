# ノイ セットアップ (Part 1/3)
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
Write-Host "Part 1/3 を実行中..." -ForegroundColor Cyan
New-ProjectFile '.gitignore' @'
node_modules/
dist/
.env
.env.local

'@
New-ProjectFile 'package.json' @'
{
  "name": "neu-card-game",
  "version": "1.0.0",
  "private": true,
  "scripts": {
    "dev": "concurrently \"npm run dev --prefix server\" \"npm run dev --prefix client\"",
    "install:all": "npm install --prefix server && npm install --prefix client",
    "build": "npm run build --prefix client"
  },
  "devDependencies": {
    "concurrently": "^8.2.0"
  }
}

'@
New-ProjectFile 'server/package.json' @'
{
  "name": "neu-card-game-server",
  "version": "1.0.0",
  "scripts": {
    "dev": "ts-node-dev --respawn --transpile-only src/index.ts",
    "build": "tsc",
    "start": "node dist/index.js"
  },
  "dependencies": {
    "cors": "^2.8.5",
    "express": "^4.18.2",
    "socket.io": "^4.6.1",
    "uuid": "^9.0.0"
  },
  "devDependencies": {
    "@types/cors": "^2.8.13",
    "@types/express": "^4.17.17",
    "@types/node": "^20.4.0",
    "@types/uuid": "^9.0.2",
    "ts-node-dev": "^2.0.0",
    "typescript": "^5.1.6"
  }
}

'@
New-ProjectFile 'server/tsconfig.json' @'
{
  "compilerOptions": {
    "target": "ES2020",
    "module": "commonjs",
    "lib": ["ES2020"],
    "outDir": "./dist",
    "rootDir": "./src",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "forceConsistentCasingInFileNames": true,
    "resolveJsonModule": true
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}

'@
New-ProjectFile 'server/src/types.ts' @'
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

export interface InternalPlayer extends PublicPlayer {
  hand: Card[];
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

export interface Room {
  id: string;
  hostId: string;
  maxPlayers: number;
  phase: 'waiting' | 'playing' | 'gameOver';
  players: InternalPlayer[];
  deck: Card[];
  currentTotal: number;
  direction: 1 | -1;
  currentPlayerIndex: number;
  lastPlayedCard: Card | null;
  lastAction: string;
  winner: string | null;
  log: string[];
}

export interface PlayerStats {
  gamesPlayed: number;
  gamesWon: number;
}

export interface ServerToClientEvents {
  gameState: (state: GameState) => void;
  error: (message: string) => void;
}

export interface ClientToServerEvents {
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

'@
New-ProjectFile 'server/src/GameEngine.ts' @'
import { v4 as uuidv4 } from 'uuid';
import { Card, InternalPlayer, Rank, Room, Suit } from './types';

const SUITS: Suit[] = ['♠', '♥', '♦', '♣'];
const RANKS: Rank[] = ['A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'];
const INITIAL_CHIPS = 3;
const HAND_SIZE = 4;

function createDeck(): Card[] {
  const deck: Card[] = [];
  for (const suit of SUITS) {
    for (const rank of RANKS) {
      deck.push({ id: uuidv4(), suit, rank });
    }
  }
  return shuffle(deck);
}

function shuffle<T>(arr: T[]): T[] {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

function dealFromDeck(deck: Card[], players: InternalPlayer[]): { deck: Card[]; players: InternalPlayer[] } {
  let d = [...deck];
  if (d.length < players.filter(p => p.chips > 0).length * HAND_SIZE) {
    d = createDeck();
  }
  const newPlayers = players.map(p => {
    if (p.chips <= 0) return { ...p, hand: [], handCount: 0 };
    const hand = d.splice(0, HAND_SIZE);
    return { ...p, hand, handCount: HAND_SIZE };
  });
  return { deck: d, players: newPlayers };
}

export function startGame(room: Room): Room {
  const deck = createDeck();
  const { deck: remaining, players } = dealFromDeck(deck, room.players);
  return {
    ...room,
    phase: 'playing',
    deck: remaining,
    players,
    currentTotal: 0,
    direction: 1,
    currentPlayerIndex: 0,
    lastPlayedCard: null,
    lastAction: 'ゲーム開始！',
    winner: null,
    log: ['ゲーム開始！'],
  };
}

function startNewRound(room: Room, loserName: string): Room {
  const activePlayers = room.players.filter(p => p.chips > 0);
  if (activePlayers.length <= 1) {
    const winner = activePlayers[0] ?? room.players.reduce((a, b) => (a.chips > b.chips ? a : b));
    const msg = `ゲーム終了！ 🏆 ${winner.name} の勝利！`;
    return {
      ...room,
      phase: 'gameOver',
      winner: winner.name,
      lastAction: msg,
      log: [msg, ...room.log].slice(0, 20),
    };
  }

  const deck = createDeck();
  const { deck: remaining, players } = dealFromDeck(deck, room.players);

  const loserIdx = room.players.findIndex(p => p.name === loserName);
  const nextIdx = findNextActivePlayer(room.players, loserIdx, 1, 1);
  const msg = '新しいラウンド開始！カードを配り直しました。';

  return {
    ...room,
    phase: 'playing',
    deck: remaining,
    players,
    currentTotal: 0,
    direction: 1,
    currentPlayerIndex: nextIdx,
    lastPlayedCard: null,
    lastAction: msg,
    log: [msg, ...room.log].slice(0, 20),
  };
}

function findNextActivePlayer(
  players: InternalPlayer[],
  fromIndex: number,
  direction: 1 | -1,
  steps: number
): number {
  let idx = fromIndex;
  for (let i = 0; i < steps; i++) {
    let next = ((idx + direction + players.length) % players.length);
    let safety = 0;
    while (players[next].chips <= 0 && safety < players.length) {
      next = ((next + direction + players.length) % players.length);
      safety++;
    }
    idx = next;
  }
  return idx;
}

export function requiresChoice(rank: Rank): boolean {
  return rank === 'A' || rank === '10';
}

export function applyPlayCard(
  room: Room,
  playerId: string,
  cardId: string,
  choice?: number
): { room: Room; error?: string } {
  const playerIdx = room.players.findIndex(p => p.id === playerId);
  if (playerIdx === -1) return { room, error: 'プレイヤーが見つかりません' };
  if (playerIdx !== room.currentPlayerIndex) return { room, error: 'あなたのターンではありません' };

  const player = room.players[playerIdx];
  const cardIdx = player.hand.findIndex(c => c.id === cardId);
  if (cardIdx === -1) return { room, error: 'カードが手札にありません' };

  const card = player.hand[cardIdx];

  if (requiresChoice(card.rank) && choice === undefined) {
    return { room, error: '選択が必要です' };
  }

  let newTotal = room.currentTotal;
  let newDirection = room.direction;
  let skipExtra = 0;
  let actionMsg = '';

  switch (card.rank) {
    case 'A': {
      const val = choice === 11 ? 11 : 1;
      newTotal += val;
      actionMsg = `${player.name} が A (${val > 0 ? '+' : ''}${val}) を出した`;
      break;
    }
    case '2': case '3': case '5': case '6': case '7': case '8': {
      const val = parseInt(card.rank);
      newTotal += val;
      actionMsg = `${player.name} が ${card.rank}${card.suit} (+${val}) を出した`;
      break;
    }
    case '4': {
      newTotal += 4;
      skipExtra = 1;
      actionMsg = `${player.name} が 4${card.suit} (+4) を出した → 次のプレイヤーをスキップ！`;
      break;
    }
    case '9': {
      actionMsg = `${player.name} が 9${card.suit} (±0) を出した`;
      break;
    }
    case '10': {
      const val = choice === -10 ? -10 : 10;
      newTotal += val;
      actionMsg = `${player.name} が 10 (${val > 0 ? '+' : ''}${val}) を出した`;
      break;
    }
    case 'J': {
      actionMsg = `${player.name} が J${card.suit} (±0) を出した`;
      break;
    }
    case 'Q': {
      newDirection = (room.direction * -1) as 1 | -1;
      actionMsg = `${player.name} が Q${card.suit} を出した → 方向が逆転！`;
      break;
    }
    case 'K': {
      newTotal = 99;
      actionMsg = `${player.name} が K${card.suit} を出した → 合計が 99 に！`;
      break;
    }
  }

  let newDeck = [...room.deck];
  if (newDeck.length === 0) newDeck = createDeck();

  const drawnCard = newDeck.shift()!;
  const newHand = player.hand.filter(c => c.id !== cardId);
  newHand.push(drawnCard);

  const updatedPlayers: InternalPlayer[] = room.players.map((p, i) => {
    if (i !== playerIdx) return p;
    return { ...p, hand: newHand, handCount: newHand.length };
  });

  if (newTotal > 99) {
    const newChips = player.chips - 1;
    const chipsMsg = newChips > 0
      ? `${player.name} が 99 を超えた！チップを1枚失った (残り: ${newChips})`
      : `${player.name} が 99 を超えた！チップがなくなり脱落！`;

    const playersAfterLoss: InternalPlayer[] = updatedPlayers.map((p, i) => {
      if (i !== playerIdx) return p;
      return { ...p, chips: newChips };
    });

    const newLog = [chipsMsg, actionMsg, ...room.log].slice(0, 20);

    return {
      room: startNewRound(
        {
          ...room,
          players: playersAfterLoss,
          deck: newDeck,
          lastPlayedCard: card,
          lastAction: chipsMsg,
          log: newLog,
        },
        player.name
      ),
    };
  }

  const nextIdx = findNextActivePlayer(updatedPlayers, playerIdx, newDirection, 1 + skipExtra);
  const newLog = [actionMsg, ...room.log].slice(0, 20);

  return {
    room: {
      ...room,
      players: updatedPlayers,
      deck: newDeck,
      currentTotal: newTotal,
      direction: newDirection,
      currentPlayerIndex: nextIdx,
      lastPlayedCard: card,
      lastAction: actionMsg,
      log: newLog,
    },
  };
}

export function sanitizeForPlayer(room: Room, playerId: string): import('./types').GameState {
  return {
    roomId: room.id,
    phase: room.phase,
    players: room.players.map(p => ({
      ...p,
      hand: p.id === playerId ? p.hand : [],
      handCount: p.handCount,
    })),
    currentPlayerIndex: room.currentPlayerIndex,
    currentTotal: room.currentTotal,
    direction: room.direction,
    lastPlayedCard: room.lastPlayedCard,
    lastAction: room.lastAction,
    winner: room.winner,
    hostId: room.hostId,
    deckCount: room.deck.length,
    maxPlayers: room.maxPlayers,
    log: room.log,
  };
}

'@
New-ProjectFile 'server/src/CPU.ts' @'
import { Card, InternalPlayer, Room } from './types';

interface MoveOption {
  cardId: string;
  choice?: number;
  resultTotal: number;
  isSafe: boolean;
}

function evaluateCard(card: Card, total: number): MoveOption[] {
  const options: MoveOption[] = [];

  switch (card.rank) {
    case 'A':
      options.push({ cardId: card.id, choice: 1, resultTotal: total + 1, isSafe: total + 1 <= 99 });
      options.push({ cardId: card.id, choice: 11, resultTotal: total + 11, isSafe: total + 11 <= 99 });
      break;
    case '10':
      options.push({ cardId: card.id, choice: 10, resultTotal: total + 10, isSafe: total + 10 <= 99 });
      options.push({ cardId: card.id, choice: -10, resultTotal: total - 10, isSafe: total - 10 <= 99 });
      break;
    case 'K':
      options.push({ cardId: card.id, resultTotal: 99, isSafe: true });
      break;
    case '9':
    case 'J':
    case 'Q':
      options.push({ cardId: card.id, resultTotal: total, isSafe: true });
      break;
    case '4':
      options.push({ cardId: card.id, resultTotal: total + 4, isSafe: total + 4 <= 99 });
      break;
    default: {
      const val = parseInt(card.rank, 10);
      options.push({ cardId: card.id, resultTotal: total + val, isSafe: total + val <= 99 });
    }
  }

  return options;
}

export function getCPUMove(room: Room, cpuId: string): { cardId: string; choice?: number } {
  const player = room.players.find(p => p.id === cpuId);
  if (!player || player.hand.length === 0) {
    throw new Error('CPU player not found or empty hand');
  }

  const total = room.currentTotal;
  const allOptions: MoveOption[] = player.hand.flatMap(card => evaluateCard(card, total));

  const safeOptions = allOptions.filter(o => o.isSafe);

  if (safeOptions.length === 0) {
    allOptions.sort((a, b) => a.resultTotal - b.resultTotal);
    return { cardId: allOptions[0].cardId, choice: allOptions[0].choice };
  }

  const nonKing = safeOptions.filter(o => {
    const card = player.hand.find(c => c.id === o.cardId);
    return card?.rank !== 'K' || total >= 80;
  });
  const candidates = nonKing.length > 0 ? nonKing : safeOptions;

  candidates.sort((a, b) => {
    const aScore = Math.abs(a.resultTotal - 60);
    const bScore = Math.abs(b.resultTotal - 60);
    return aScore - bScore;
  });

  return { cardId: candidates[0].cardId, choice: candidates[0].choice };
}

export function isCPUTurn(room: Room): boolean {
  if (room.phase !== 'playing') return false;
  const current = room.players[room.currentPlayerIndex];
  return current?.isCPU === true;
}

export function getCPUPlayer(room: Room): InternalPlayer | undefined {
  return room.players[room.currentPlayerIndex];
}

'@

Write-Host "Part 1 完了。次に setup_part2.ps1 を実行してください。" -ForegroundColor Cyan