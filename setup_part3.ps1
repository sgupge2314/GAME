# ノイ セットアップ (Part 3/3)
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
Write-Host "Part 3/3 を実行中..." -ForegroundColor Cyan
New-ProjectFile 'client/src/components/HomePage.tsx' @'
import { useState } from 'react'
import { AvatarId, AVATAR_LIST } from '../types'

interface Props {
  onCreateRoom: (name: string, avatar: AvatarId, maxPlayers: number) => void
  onJoinRoom: (roomId: string, name: string, avatar: AvatarId) => void
}

export function HomePage({ onCreateRoom, onJoinRoom }: Props) {
  const [tab, setTab] = useState<'create' | 'join'>('create')
  const [name, setName] = useState('')
  const [avatar, setAvatar] = useState<AvatarId>('hero')
  const [roomId, setRoomId] = useState('')
  const [maxPlayers, setMaxPlayers] = useState(4)

  function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    if (!name.trim()) return
    if (tab === 'create') {
      onCreateRoom(name.trim(), avatar, maxPlayers)
    } else {
      if (!roomId.trim()) return
      onJoinRoom(roomId.trim().toUpperCase(), name.trim(), avatar)
    }
  }

  return (
    <div className="home-page">
      <div className="home-card">
        <div className="home-title">🃏 ノイ</div>
        <div className="home-subtitle">ドイツのカードゲーム「Neu」 — 合計を99以下に保て！</div>

        <div className="tabs">
          <button className={`tab ${tab === 'create' ? 'active' : ''}`} onClick={() => setTab('create')}>
            ルームを作る
          </button>
          <button className={`tab ${tab === 'join' ? 'active' : ''}`} onClick={() => setTab('join')}>
            ルームに入る
          </button>
        </div>

        <form onSubmit={handleSubmit}>
          <div className="form-group">
            <label className="form-label">プレイヤー名</label>
            <input
              className="input"
              value={name}
              onChange={e => setName(e.target.value)}
              placeholder="あなたの名前"
              maxLength={12}
              required
            />
          </div>

          <div className="form-group">
            <label className="form-label">アバター</label>
            <div className="avatar-grid">
              {AVATAR_LIST.map(av => (
                <button
                  key={av.id}
                  type="button"
                  className={`avatar-btn ${avatar === av.id ? 'selected' : ''}`}
                  onClick={() => setAvatar(av.id)}
                >
                  <span className="avatar-emoji">{av.emoji}</span>
                  <span className="avatar-label">{av.label}</span>
                </button>
              ))}
            </div>
          </div>

          {tab === 'create' && (
            <div className="form-group">
              <label className="form-label">最大人数</label>
              <div style={{ display: 'flex', gap: 8 }}>
                {[3, 4, 5].map(n => (
                  <button
                    key={n}
                    type="button"
                    className={`btn ${maxPlayers === n ? 'btn-primary' : 'btn-ghost'}`}
                    style={{ flex: 1 }}
                    onClick={() => setMaxPlayers(n)}
                  >
                    {n}人
                  </button>
                ))}
              </div>
            </div>
          )}

          {tab === 'join' && (
            <div className="form-group">
              <label className="form-label">ルームID</label>
              <input
                className="input"
                value={roomId}
                onChange={e => setRoomId(e.target.value.toUpperCase())}
                placeholder="例: ABC123"
                maxLength={6}
                required
              />
            </div>
          )}

          <button type="submit" className="btn btn-primary" style={{ width: '100%', justifyContent: 'center', marginTop: 8 }}>
            {tab === 'create' ? '🏠 ルームを作成' : '🚪 ルームに参加'}
          </button>
        </form>

        <div className="panel" style={{ marginTop: 20, fontSize: 12, color: 'var(--text-muted)', lineHeight: 1.7 }}>
          <strong style={{ color: 'var(--text)' }}>ルール早見表</strong><br />
          合計が 99 を超えるとチップを 1 枚失う。3枚なくなったら脱落。最後に残ったプレイヤーの勝ち！<br />
          <span style={{ display: 'flex', gap: 12, flexWrap: 'wrap', marginTop: 6 }}>
            {[
              ['A', '+1 or +11'],
              ['4', '+4 & スキップ'],
              ['9', '±0'],
              ['10', '+10 or −10'],
              ['J/Q', '±0 (Q=逆転)'],
              ['K', '合計→99'],
            ].map(([card, desc]) => (
              <span key={card}><strong style={{ color: 'var(--text)' }}>{card}</strong>: {desc}</span>
            ))}
          </span>
        </div>
      </div>
    </div>
  )
}

'@
New-ProjectFile 'client/src/components/LobbyPage.tsx' @'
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

'@
New-ProjectFile 'client/src/components/GamePage.tsx' @'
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

'@
New-ProjectFile 'client/src/index.css' @'
:root {
  --bg: #0f172a;
  --table: #14532d;
  --table-border: #166534;
  --card-bg: #fff;
  --card-red: #dc2626;
  --card-black: #1e293b;
  --card-back: #1d4ed8;
  --chip-gold: #fbbf24;
  --chip-empty: #374151;
  --text: #f1f5f9;
  --text-muted: #94a3b8;
  --accent: #3b82f6;
  --danger: #ef4444;
  --success: #22c55e;
  --panel-bg: rgba(255,255,255,0.05);
  --panel-border: rgba(255,255,255,0.1);
  --radius: 8px;
  --card-w: 70px;
  --card-h: 100px;
}

*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

html, body, #root {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: 'Segoe UI', system-ui, sans-serif;
  font-size: 14px;
}

/* ── Utilities ─────────────────────────────────────────────────── */
.btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 10px 20px;
  border: none;
  border-radius: var(--radius);
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: opacity .15s, transform .1s;
}
.btn:hover { opacity: .85; }
.btn:active { transform: scale(.97); }
.btn:disabled { opacity: .4; cursor: not-allowed; }
.btn-primary { background: var(--accent); color: #fff; }
.btn-success { background: var(--success); color: #fff; }
.btn-danger  { background: var(--danger);  color: #fff; }
.btn-ghost   { background: var(--panel-bg); color: var(--text); border: 1px solid var(--panel-border); }

.input {
  width: 100%;
  padding: 10px 14px;
  background: rgba(255,255,255,0.07);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
  color: var(--text);
  font-size: 14px;
  outline: none;
  transition: border-color .15s;
}
.input:focus { border-color: var(--accent); }

.panel {
  background: var(--panel-bg);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
  padding: 16px;
}

/* ── Card ───────────────────────────────────────────────────────── */
.card {
  width: var(--card-w);
  height: var(--card-h);
  border-radius: 8px;
  border: 2px solid #e2e8f0;
  background: var(--card-bg);
  position: relative;
  cursor: pointer;
  user-select: none;
  transition: transform .15s, box-shadow .15s;
  flex-shrink: 0;
}
.card:hover { transform: translateY(-8px); box-shadow: 0 8px 24px rgba(0,0,0,.5); }
.card.selected { transform: translateY(-12px); box-shadow: 0 0 0 3px var(--accent), 0 12px 28px rgba(0,0,0,.5); }
.card.disabled { cursor: default; opacity: .6; }
.card.disabled:hover { transform: none; box-shadow: none; }

.card-corner {
  position: absolute;
  display: flex;
  flex-direction: column;
  align-items: center;
  line-height: 1;
}
.card-corner.tl { top: 5px; left: 6px; }
.card-corner.br { bottom: 5px; right: 6px; transform: rotate(180deg); }

.card-rank { font-size: 15px; font-weight: 800; }
.card-suit-sm { font-size: 11px; }
.card-suit-lg {
  position: absolute;
  top: 50%; left: 50%;
  transform: translate(-50%, -50%);
  font-size: 28px;
  pointer-events: none;
}

.card-red  { color: var(--card-red); }
.card-black { color: var(--card-black); }

.card-back {
  background: repeating-linear-gradient(
    45deg,
    var(--card-back),
    var(--card-back) 8px,
    #1e40af 8px,
    #1e40af 16px
  );
  border-color: #1e40af;
  cursor: default;
}
.card-back:hover { transform: none; box-shadow: none; }

.card-mini {
  --card-w: 46px;
  --card-h: 66px;
}

/* ── Chips ──────────────────────────────────────────────────────── */
.chips {
  display: flex;
  gap: 4px;
  align-items: center;
}
.chip {
  width: 18px;
  height: 18px;
  border-radius: 50%;
  border: 2px solid rgba(0,0,0,.3);
}
.chip.full  { background: var(--chip-gold); }
.chip.empty { background: var(--chip-empty); }

/* ── Home Page ──────────────────────────────────────────────────── */
.home-page {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
}
.home-card {
  width: 100%;
  max-width: 480px;
  background: rgba(255,255,255,0.04);
  border: 1px solid var(--panel-border);
  border-radius: 16px;
  padding: 32px;
}
.home-title {
  text-align: center;
  font-size: 42px;
  font-weight: 900;
  letter-spacing: -1px;
  margin-bottom: 4px;
}
.home-subtitle {
  text-align: center;
  color: var(--text-muted);
  margin-bottom: 28px;
  font-size: 13px;
}

.tabs { display: flex; border-bottom: 1px solid var(--panel-border); margin-bottom: 24px; }
.tab {
  flex: 1;
  padding: 10px;
  background: none;
  border: none;
  color: var(--text-muted);
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  border-bottom: 2px solid transparent;
  transition: color .15s, border-color .15s;
}
.tab.active { color: var(--accent); border-bottom-color: var(--accent); }

.form-group { margin-bottom: 16px; }
.form-label { display: block; font-size: 12px; color: var(--text-muted); margin-bottom: 6px; font-weight: 600; text-transform: uppercase; letter-spacing: .5px; }

/* ── Avatar Grid ────────────────────────────────────────────────── */
.avatar-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 8px;
}
.avatar-btn {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  padding: 10px 6px;
  background: var(--panel-bg);
  border: 2px solid var(--panel-border);
  border-radius: var(--radius);
  cursor: pointer;
  transition: border-color .15s, background .15s;
  color: var(--text);
}
.avatar-btn:hover { background: rgba(255,255,255,.08); }
.avatar-btn.selected { border-color: var(--accent); background: rgba(59,130,246,.1); }
.avatar-emoji { font-size: 28px; }
.avatar-label { font-size: 11px; color: var(--text-muted); }

/* ── Lobby Page ─────────────────────────────────────────────────── */
.lobby-page {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
}
.lobby-card {
  width: 100%;
  max-width: 480px;
  background: rgba(255,255,255,0.04);
  border: 1px solid var(--panel-border);
  border-radius: 16px;
  padding: 28px;
}
.lobby-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 4px;
}
.lobby-title { font-size: 20px; font-weight: 700; }
.room-id-badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  background: var(--panel-bg);
  border: 1px solid var(--panel-border);
  border-radius: 6px;
  padding: 5px 10px;
  font-size: 13px;
  color: var(--text-muted);
  cursor: pointer;
  margin-bottom: 20px;
}
.room-id-badge span { font-weight: 700; color: var(--text); letter-spacing: 1px; }
.player-list { display: flex; flex-direction: column; gap: 8px; margin-bottom: 16px; }
.player-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  background: var(--panel-bg);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
}
.player-avatar { font-size: 24px; }
.player-info { flex: 1; }
.player-name { font-weight: 600; font-size: 14px; }
.player-tag { font-size: 11px; color: var(--text-muted); }
.player-slot {
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 10px 12px;
  border: 2px dashed var(--panel-border);
  border-radius: var(--radius);
  color: var(--text-muted);
  font-size: 13px;
}
.lobby-actions { display: flex; gap: 8px; }

/* ── Game Page ──────────────────────────────────────────────────── */
.game-page {
  height: 100vh;
  display: grid;
  grid-template-rows: auto 1fr auto;
  grid-template-columns: 1fr 280px;
  grid-template-areas:
    "opponents log"
    "table     log"
    "hand      log";
  gap: 8px;
  padding: 8px;
  overflow: hidden;
}

.opponents-area {
  grid-area: opponents;
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.opponent-panel {
  flex: 1;
  min-width: 120px;
  background: var(--panel-bg);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
  padding: 10px 12px;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.opponent-panel.active-turn {
  border-color: #fbbf24;
  box-shadow: 0 0 0 1px #fbbf24;
}
.opponent-panel.eliminated { opacity: .4; }

.opp-header { display: flex; align-items: center; gap: 8px; }
.opp-emoji { font-size: 22px; }
.opp-name { font-weight: 600; font-size: 13px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.opp-cards { display: flex; gap: 3px; flex-wrap: wrap; }

.table-area {
  grid-area: table;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 32px;
  background: var(--table);
  border: 2px solid var(--table-border);
  border-radius: 16px;
  padding: 16px;
}
.total-display {
  text-align: center;
}
.total-label { font-size: 11px; color: rgba(255,255,255,.6); text-transform: uppercase; letter-spacing: 1px; margin-bottom: 4px; }
.total-value {
  font-size: 56px;
  font-weight: 900;
  line-height: 1;
  transition: color .3s;
}
.total-value.danger { color: #fca5a5; }
.total-value.warning { color: #fde68a; }
.total-value.safe { color: #86efac; }
.deck-info { text-align: center; color: rgba(255,255,255,.6); font-size: 12px; }
.direction-indicator { font-size: 28px; }

.hand-area {
  grid-area: hand;
  background: rgba(0,0,0,.3);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
  padding: 12px 16px;
}
.hand-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 10px;
}
.hand-title { font-size: 12px; color: var(--text-muted); font-weight: 600; text-transform: uppercase; letter-spacing: .5px; }
.your-turn-badge {
  background: #fbbf24;
  color: #000;
  font-size: 11px;
  font-weight: 700;
  padding: 3px 8px;
  border-radius: 4px;
  animation: pulse 1s infinite;
}
@keyframes pulse { 0%,100% { opacity: 1; } 50% { opacity: .6; } }

.hand-cards { display: flex; gap: 8px; flex-wrap: wrap; }

.log-area {
  grid-area: log;
  background: var(--panel-bg);
  border: 1px solid var(--panel-border);
  border-radius: var(--radius);
  display: flex;
  flex-direction: column;
  overflow: hidden;
}
.log-header { padding: 10px 12px; border-bottom: 1px solid var(--panel-border); font-size: 12px; font-weight: 600; color: var(--text-muted); text-transform: uppercase; letter-spacing: .5px; }
.log-list { flex: 1; overflow-y: auto; padding: 8px; display: flex; flex-direction: column; gap: 4px; }
.log-entry { font-size: 12px; color: var(--text-muted); line-height: 1.4; padding: 4px 6px; border-radius: 4px; }
.log-entry:first-child { color: var(--text); background: rgba(255,255,255,.05); }

/* ── Choice Modal ────────────────────────────────────────────────── */
.modal-overlay {
  position: fixed;
  inset: 0;
  background: rgba(0,0,0,.7);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 100;
}
.modal {
  background: #1e293b;
  border: 1px solid var(--panel-border);
  border-radius: 12px;
  padding: 24px;
  width: 300px;
  text-align: center;
}
.modal h3 { font-size: 18px; margin-bottom: 8px; }
.modal p { color: var(--text-muted); font-size: 13px; margin-bottom: 20px; }
.modal-choices { display: flex; gap: 12px; justify-content: center; }

/* ── Game Over Overlay ───────────────────────────────────────────── */
.gameover-overlay {
  position: fixed;
  inset: 0;
  background: rgba(0,0,0,.8);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 100;
}
.gameover-card {
  background: #1e293b;
  border: 2px solid var(--chip-gold);
  border-radius: 16px;
  padding: 32px;
  width: 380px;
  text-align: center;
}
.gameover-card h2 { font-size: 32px; margin-bottom: 8px; }
.gameover-winner { font-size: 22px; font-weight: 700; color: var(--chip-gold); margin-bottom: 16px; }
.stats-table { width: 100%; border-collapse: collapse; margin-bottom: 20px; font-size: 13px; }
.stats-table th { color: var(--text-muted); padding: 4px; border-bottom: 1px solid var(--panel-border); }
.stats-table td { padding: 6px 4px; text-align: center; }

/* ── Error toast ─────────────────────────────────────────────────── */
.toast {
  position: fixed;
  bottom: 20px;
  left: 50%;
  transform: translateX(-50%);
  background: var(--danger);
  color: #fff;
  padding: 10px 20px;
  border-radius: 8px;
  font-weight: 600;
  font-size: 14px;
  z-index: 200;
  animation: slide-up .2s ease;
}
@keyframes slide-up { from { transform: translateX(-50%) translateY(20px); opacity: 0; } }

'@

Write-Host ""
Write-Host "全ファイル生成完了！次を実行:" -ForegroundColor Cyan
Write-Host "  npm run install:all" -ForegroundColor Yellow
Write-Host "  npm run dev" -ForegroundColor Yellow
