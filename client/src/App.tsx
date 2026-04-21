import { useEffect, useRef, useState } from 'react'
import { GamePage } from './components/GamePage'
import { HomePage } from './components/HomePage'
import { LobbyPage } from './components/LobbyPage'
import { connectSocket, disconnectSocket, socket } from './socket'
import { AvatarId, GameState } from './types'

type AppPhase = 'home' | 'lobby' | 'game'

export default function App() {
  const [phase, setPhase] = useState<AppPhase>('home')
  const [gameState, setGameState] = useState<GameState | null>(null)
  const [myId, setMyId] = useState<string>('')
  const [playerName, setPlayerName] = useState('')
  const [avatar, setAvatar] = useState<AvatarId>('hero')
  const [toast, setToast] = useState<string | null>(null)
  const toastTimer = useRef<ReturnType<typeof setTimeout>>()

  useEffect(() => {
    connectSocket()
    socket.on('connect', () => setMyId(socket.id ?? ''))
    socket.on('gameState', state => {
      setGameState(state)
      if (state.phase === 'playing' || state.phase === 'gameOver') {
        setPhase('game')
      } else if (state.phase === 'waiting') {
        setPhase(p => p === 'home' ? p : 'lobby')
      }
    })
    socket.on('error', msg => showToast(msg))
    return () => {
      disconnectSocket()
      socket.off('connect')
      socket.off('gameState')
      socket.off('error')
    }
  }, [])

  function showToast(msg: string) {
    setToast(msg)
    clearTimeout(toastTimer.current)
    toastTimer.current = setTimeout(() => setToast(null), 3000)
  }

  function handleCreateRoom(name: string, av: AvatarId, maxPlayers: number) {
    setPlayerName(name)
    setAvatar(av)
    socket.emit('createRoom', { name, avatar: av, maxPlayers }, res => {
      if (res.success) setPhase('lobby')
      else showToast(res.error ?? 'エラーが発生しました')
    })
  }

  function handleJoinRoom(roomId: string, name: string, av: AvatarId) {
    setPlayerName(name)
    setAvatar(av)
    socket.emit('joinRoom', { roomId, name, avatar: av }, res => {
      if (res.success) setPhase('lobby')
      else showToast(res.error ?? 'エラーが発生しました')
    })
  }

  function handleLeaveRoom() {
    disconnectSocket()
    setTimeout(() => {
      connectSocket()
      socket.on('connect', () => setMyId(socket.id ?? ''))
      socket.on('gameState', state => {
        setGameState(state)
        if (state.phase === 'playing' || state.phase === 'gameOver') setPhase('game')
        else if (state.phase === 'waiting') setPhase('lobby')
      })
      socket.on('error', msg => showToast(msg))
    }, 100)
    setPhase('home')
    setGameState(null)
  }

  void playerName; void avatar

  return (
    <>
      {phase === 'home' && <HomePage onCreateRoom={handleCreateRoom} onJoinRoom={handleJoinRoom} />}
      {phase === 'lobby' && gameState && <LobbyPage state={gameState} myId={myId} onLeave={handleLeaveRoom} />}
      {phase === 'game' && gameState && <GamePage state={gameState} myId={myId} onLeave={handleLeaveRoom} />}
      {toast && <div className="toast">{toast}</div>}
    </>
  )
}
