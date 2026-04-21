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
