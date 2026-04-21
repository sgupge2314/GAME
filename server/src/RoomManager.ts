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
