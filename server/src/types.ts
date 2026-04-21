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
