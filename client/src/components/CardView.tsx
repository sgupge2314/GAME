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
