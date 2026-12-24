import { useEffect, useRef } from 'react'
import { useTurning, type Turning } from './components/glass-click-wheel'
import { SONGS, click, music, useMusic } from './music'

/** The wheel over the list of songs: which one it is at, its motion, and a tick for each it passes. It goes along when the song changes, and comes back to it when left alone. */
export function useBrowse(rest = 7000): [number, Turning] {
  const { at, playing, picked: left } = useMusic()
  // (It begins where the last wheel was left, on whatever page that was.)
  const [picked, turning] = useTurning(SONGS.length, left)
  const before = useRef(picked)
  const on = useRef(at)
  useEffect(() => {
    if (on.current !== at) turning.to(at)
    on.current = at
  }, [at, turning])
  useEffect(() => {
    if (before.current !== picked && turning.motion.held) click()
    before.current = picked
    music.pick(picked)
    if (!playing || picked === at) return
    const id = setTimeout(() => turning.to(at), rest)
    return () => clearTimeout(id)
  }, [picked, playing, at, turning, rest])
  return [picked, turning]
}
