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
