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
