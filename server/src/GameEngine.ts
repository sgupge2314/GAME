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
