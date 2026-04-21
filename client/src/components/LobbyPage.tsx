import { useState } from 'react'
import { socket } from '../socket'
import { GameState, getAvatar } from '../types'

interface Props {
  state: GameState
  myId: string
  onLeave: () => void
}

export function LobbyPage({ state, myId, onLeave }: Props) {
  const [copied, setCopied] = useState(false)
  const isHost = state.hostId === myId

  function copyRoomId() {
    navigator.clipboard.writeText(state.roomId).then(() => {
      setCopied(true)
      setTimeout(() => setCopied(false), 1500)
    })
  }

  function addCPU() {
    socket.emit('addCPU')
  }

  function startGame() {
    socket.emit('startGame')
  }

  const slots = Array.from({ length: state.maxPlayers - state.players.length })

  return (
    <div className="lobby-page">
      <div className="lobby-card">
        <div className="lobby-header">
          <div className="lobby-title">🎮 ゲームロビー</div>
          <button className="btn btn-ghost" style={{ fontSize: 12, padding: '6px 12px' }} onClick={onLeave}>
            ← 戻る
          </button>
        </div>

        <div
          className="room-id-badge"
          onClick={copyRoomId}
          title="クリックでコピー"
        >
          ルームID: <span>{state.roomId}</span>
          {copied ? ' ✓コピー済' : ' 📋コピー'}
        </div>

        <div style={{ marginBottom: 8, fontSize: 12, color: 'var(--text-muted)' }}>
          このIDを友達に送ってオンライン対戦！ ({state.players.length}/{state.maxPlayers}人)
        </div>

        <div className="player-list">
          {state.players.map(p => {
            const av = getAvatar(p.avatar)
            return (
              <div className="player-row" key={p.id}>
                <span className="player-avatar">{av.emoji}</span>
                <div className="player-info">
                  <div className="player-name">
                    {p.name}
                    {p.id === myId && <span style={{ fontSize: 11, color: 'var(--accent)', marginLeft: 6 }}>(あなた)</span>}
                  </div>
                  <div className="player-tag">
                    {p.isCPU ? '🤖 CPU' : '👤 プレイヤー'}
                    {p.id === state.hostId && !p.isCPU && <span style={{ marginLeft: 6 }}>👑 ホスト</span>}
                  </div>
                </div>
                <div className="chips">
                  {Array.from({ length: 3 }).map((_, i) => (
                    <div key={i} className={`chip ${i < p.chips ? 'full' : 'empty'}`} />
                  ))}
                </div>
              </div>
            )
          })}
          {slots.map((_, i) => (
            <div className="player-slot" key={i}>
              空きスロット ({state.players.length + i + 1}/{state.maxPlayers})
            </div>
          ))}
        </div>

        {isHost && (
          <div className="lobby-actions">
            {state.players.length < state.maxPlayers && (
              <button className="btn btn-ghost" style={{ flex: 1 }} onClick={addCPU}>
                🤖 CPUを追加
              </button>
            )}
            <button
              className="btn btn-success"
              style={{ flex: 1 }}
              onClick={startGame}
              disabled={state.players.length < 3}
            >
              ▶ ゲーム開始 {state.players.length < 3 && `(あと${3 - state.players.length}人)`}
            </button>
          </div>
        )}

        {!isHost && (
          <div style={{ textAlign: 'center', color: 'var(--text-muted)', fontSize: 13, padding: '12px 0' }}>
            ホストがゲームを開始するのを待っています...
          </div>
        )}
      </div>
    </div>
  )
}
