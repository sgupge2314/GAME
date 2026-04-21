import { useEffect, useState } from 'react'
import { socket } from '../socket'
import { Card, GameState, PlayerStats, getAvatar } from '../types'
import { CardBack, CardView } from './CardView'

interface Props {
  state: GameState
  myId: string
  onLeave: () => void
}

type ChoiceType = 'ace' | 'ten'

export function GamePage({ state, myId, onLeave }: Props) {
  const [selectedCard, setSelectedCard] = useState<Card | null>(null)
  const [pendingChoice, setPendingChoice] = useState<{ card: Card; type: ChoiceType } | null>(null)
  const [myStats, setMyStats] = useState<PlayerStats | null>(null)

  const me = state.players.find(p => p.id === myId)
  const others = state.players.filter(p => p.id !== myId)
  const isMyTurn = state.currentPlayerIndex === state.players.findIndex(p => p.id === myId)
  const isPlaying = state.phase === 'playing'

  useEffect(() => {
    setSelectedCard(null)
    setPendingChoice(null)
  }, [state.currentPlayerIndex, state.currentTotal])

  useEffect(() => {
    if (state.phase === 'gameOver') {
      socket.emit('getStats', stats => setMyStats(stats))
    }
  }, [state.phase])

  function handleCardClick(card: Card) {
    if (!isMyTurn || !isPlaying) return
    if (selectedCard?.id === card.id) {
      // Second click → confirm play
      handleConfirmPlay(card)
    } else {
      setSelectedCard(card)
    }
  }

  function handleConfirmPlay(card: Card) {
    if (card.rank === 'A') {
      setPendingChoice({ card, type: 'ace' })
      return
    }
    if (card.rank === '10') {
      setPendingChoice({ card, type: 'ten' })
      return
    }
    socket.emit('playCard', { cardId: card.id })
    setSelectedCard(null)
  }

  function handleChoice(choice: number) {
    if (!pendingChoice) return
    socket.emit('playCard', { cardId: pendingChoice.card.id, choice })
    setPendingChoice(null)
    setSelectedCard(null)
  }

  const totalColor = state.currentTotal >= 90
    ? 'danger'
    : state.currentTotal >= 75
    ? 'warning'
    : 'safe'

  return (
    <div className="game-page">
      {/* Opponents */}
      <div className="opponents-area">
        {others.map((p, idx) => {
          const globalIdx = state.players.findIndex(pl => pl.id === p.id)
          const isActive = state.currentPlayerIndex === globalIdx
          const isEliminated = p.chips <= 0
          const av = getAvatar(p.avatar)
          return (
            <div
              key={p.id}
              className={`opponent-panel ${isActive ? 'active-turn' : ''} ${isEliminated ? 'eliminated' : ''}`}
            >
              <div className="opp-header">
                <span className="opp-emoji">{av.emoji}</span>
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div className="opp-name">
                    {p.name}
                    {p.isCPU && <span style={{ fontSize: 10, color: 'var(--text-muted)', marginLeft: 4 }}>CPU</span>}
                  </div>
                  <div className="chips" style={{ marginTop: 2 }}>
                    {Array.from({ length: 3 }).map((_, i) => (
                      <div key={i} className={`chip ${i < p.chips ? 'full' : 'empty'}`} />
                    ))}
                  </div>
                </div>
                {isActive && <span style={{ fontSize: 18 }}>⏳</span>}
              </div>
              <div className="opp-cards">
                {Array.from({ length: p.handCount }).map((_, i) => (
                  <CardBack key={i} mini />
                ))}
              </div>
            </div>
          )
        })}
      </div>

      {/* Table */}
      <div className="table-area">
        <div className="total-display">
          <div className="total-label">現在の合計</div>
          <div className={`total-value ${totalColor}`}>{state.currentTotal}</div>
          <div style={{ fontSize: 11, color: 'rgba(255,255,255,.5)', marginTop: 4 }}>/ 99</div>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8 }}>
          <div style={{ fontSize: 11, color: 'rgba(255,255,255,.5)', textTransform: 'uppercase', letterSpacing: 1 }}>
            最後に出たカード
          </div>
          {state.lastPlayedCard ? (
            <CardView card={state.lastPlayedCard} disabled />
          ) : (
            <div style={{ width: 70, height: 100, border: '2px dashed rgba(255,255,255,.2)', borderRadius: 8, display: 'flex', alignItems: 'center', justifyContent: 'center', color: 'rgba(255,255,255,.3)', fontSize: 11 }}>
              なし
            </div>
          )}
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 12, alignItems: 'center' }}>
          <div className="direction-indicator" title={state.direction === 1 ? '時計回り' : '反時計回り'}>
            {state.direction === 1 ? '🔄' : '🔃'}
          </div>
          <div className="deck-info">
            🃏 山札: {state.deckCount} 枚
          </div>
          <div style={{ fontSize: 11, color: 'rgba(255,255,255,.4)', textAlign: 'center', maxWidth: 120 }}>
            {state.lastAction}
          </div>
        </div>
      </div>

      {/* My Hand */}
      <div className="hand-area">
        <div className="hand-header">
          <div className="hand-title">
            {me ? `${getAvatar(me.avatar).emoji} ${me.name} の手札` : '手札'}
            {me && (
              <span style={{ marginLeft: 8 }}>
                {Array.from({ length: 3 }).map((_, i) => (
                  <span
                    key={i}
                    style={{
                      display: 'inline-block',
                      width: 12,
                      height: 12,
                      borderRadius: '50%',
                      background: i < (me?.chips ?? 0) ? 'var(--chip-gold)' : 'var(--chip-empty)',
                      border: '1.5px solid rgba(0,0,0,.3)',
                      marginLeft: 3,
                      verticalAlign: 'middle',
                    }}
                  />
                ))}
              </span>
            )}
          </div>
          {isMyTurn && isPlaying && <span className="your-turn-badge">あなたのターン！</span>}
        </div>
        <div className="hand-cards">
          {me?.hand.map(card => (
            <CardView
              key={card.id}
              card={card}
              selected={selectedCard?.id === card.id}
              disabled={!isMyTurn || !isPlaying || (me?.chips ?? 0) <= 0}
              onClick={() => handleCardClick(card)}
            />
          ))}
          {isMyTurn && isPlaying && selectedCard && (
            <button
              className="btn btn-primary"
              style={{ alignSelf: 'center', marginLeft: 8 }}
              onClick={() => handleConfirmPlay(selectedCard)}
            >
              ▶ 出す
            </button>
          )}
        </div>
        {isMyTurn && isPlaying && !selectedCard && (
          <div style={{ fontSize: 12, color: 'var(--text-muted)', marginTop: 8 }}>
            カードを選んで、もう一度クリックするか「出す」ボタンで確定
          </div>
        )}
      </div>

      {/* Log */}
      <div className="log-area">
        <div className="log-header">ゲームログ</div>
        <div className="log-list">
          {state.log.map((entry, i) => (
            <div key={i} className="log-entry">{entry}</div>
          ))}
        </div>
      </div>

      {/* Choice Modal */}
      {pendingChoice && (
        <div className="modal-overlay">
          <div className="modal">
            <h3>
              {pendingChoice.type === 'ace' ? '🂡 エースの選択' : '🔟 10 の選択'}
            </h3>
            <p>
              {pendingChoice.type === 'ace'
                ? `現在の合計: ${state.currentTotal}`
                : `現在の合計: ${state.currentTotal}`}
            </p>
            <div className="modal-choices">
              {pendingChoice.type === 'ace' ? (
                <>
                  <button className="btn btn-primary" onClick={() => handleChoice(1)}>
                    +1 → {state.currentTotal + 1}
                  </button>
                  <button
                    className="btn btn-danger"
                    onClick={() => handleChoice(11)}
                    disabled={state.currentTotal + 11 > 99}
                  >
                    +11 → {state.currentTotal + 11}
                  </button>
                </>
              ) : (
                <>
                  <button className="btn btn-danger" onClick={() => handleChoice(10)}>
                    +10 → {state.currentTotal + 10}
                  </button>
                  <button className="btn btn-success" onClick={() => handleChoice(-10)}>
                    −10 → {state.currentTotal - 10}
                  </button>
                </>
              )}
            </div>
            <button className="btn btn-ghost" style={{ marginTop: 12, width: '100%' }} onClick={() => setPendingChoice(null)}>
              キャンセル
            </button>
          </div>
        </div>
      )}

      {/* Game Over */}
      {state.phase === 'gameOver' && (
        <div className="gameover-overlay">
          <div className="gameover-card">
            <h2>🏆 ゲーム終了！</h2>
            <div className="gameover-winner">{state.winner} の勝利！</div>

            <table className="stats-table">
              <thead>
                <tr>
                  <th>プレイヤー</th>
                  <th>チップ</th>
                  <th>順位</th>
                </tr>
              </thead>
              <tbody>
                {[...state.players]
                  .sort((a, b) => b.chips - a.chips)
                  .map((p, i) => {
                    const av = getAvatar(p.avatar)
                    return (
                      <tr key={p.id}>
                        <td>{av.emoji} {p.name}</td>
                        <td>
                          <div className="chips" style={{ justifyContent: 'center' }}>
                            {Array.from({ length: 3 }).map((_, j) => (
                              <div key={j} className={`chip ${j < p.chips ? 'full' : 'empty'}`} />
                            ))}
                          </div>
                        </td>
                        <td>{i + 1}位 {i === 0 ? '🥇' : i === 1 ? '🥈' : i === 2 ? '🥉' : ''}</td>
                      </tr>
                    )
                  })}
              </tbody>
            </table>

            {myStats && (
              <div style={{ fontSize: 12, color: 'var(--text-muted)', marginBottom: 16 }}>
                あなたの成績: {myStats.gamesPlayed}戦 {myStats.gamesWon}勝
                ({myStats.gamesPlayed > 0 ? Math.round((myStats.gamesWon / myStats.gamesPlayed) * 100) : 0}% 勝率)
              </div>
            )}

            <button className="btn btn-primary" style={{ width: '100%', justifyContent: 'center' }} onClick={onLeave}>
              ホームに戻る
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
