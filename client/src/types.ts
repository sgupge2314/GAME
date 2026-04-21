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
