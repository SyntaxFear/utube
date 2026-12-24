// GlassClickWheel — our own part, built on the kit's GlassCard: the wheel of a classic music player, in light glass.
// What lies under it turns with the finger, on the kit's own springs and clock; let go with speed and it runs on,
// then settles on a song. A song is 30 degrees. Its four sides and its middle are buttons, so nothing needs the turning.
import { useCallback, useEffect, useRef, useState, type PointerEvent, type ReactNode } from 'react'
import { SPRINGS, getGlassEngine, stepSpring, type Spring } from './liquid-glass/engine'
import { GlassCard } from './liquid-glass/glass-card'

const STEP = 30
/** Let go or pressed: it runs to its place and goes a hair past it. */
const SETTLE = { omega: 9, zeta: 0.74 }
/** How long (ms) a turn goes on at the speed it was let go with, and how far at most. */
const THROW = { ms: 170, most: STEP * 4 }
/** Light glass, over dark colours too, whose rim bends more than a card's: a wheel is thick. */
const GLASS = { bendDepth: 0.95, bendCurve: 6, borderColor: '#ffffff', borderAlpha: 0.75, dark: { tintColor: '#ffffff', tint: 0.42, borderColor: '#ffffff', borderAlpha: 0.75, outlineAlpha: 0 } }

type Motion = { spring: Spring; target: number; held: boolean; stop: (() => void) | null; wake: () => void }
export type Turning = { motion: Motion; hold: () => void; turn: (degrees: number) => void; letGo: (speed: number) => void; step: (by: number) => void; to: (song: number) => void }

/** Which of `count` songs the wheel is at, and its motion, which the ink under it reads. */
export function useTurning(count: number, start = 0): [number, Turning] {
  const [at, setAt] = useState(start)
  const motion = useRef<Motion>({ spring: { x: start * STEP, v: 0 }, target: start * STEP, held: false, stop: null, wake: () => {} })

  const run = useCallback(() => {
    const m = motion.current
    const show = () => {
      const n = Math.round(m.spring.x / STEP)
      setAt(((n % count) + count) % count)
    }
    const engine = matchMedia('(prefers-reduced-motion: reduce)').matches ? null : getGlassEngine()
    if (!engine) {
      m.spring.x = m.target
      show()
      return m.wake()
    }
    m.stop ??= engine.drive((dt) => {
      stepSpring(m.spring, m.target, m.held ? SPRINGS.drag : SETTLE, dt)
      const rests = !m.held && Math.abs(m.spring.x - m.target) < 0.05 && Math.abs(m.spring.v) < 0.5
      if (rests) {
        m.spring = { x: m.target, v: 0 }
        m.stop = null
      }
      show()
      return !rests
    })
    m.wake()
  }, [count])
  useEffect(() => () => { motion.current.stop?.(); motion.current.stop = null }, [])

  const [turning] = useState<Turning>(() => {
    const m = motion.current
    const settle = (to: number) => { m.held = false; m.target = Math.round(to / STEP) * STEP; run() }
    return {
      motion: m,
      hold: () => { m.held = true; m.target = m.spring.x },
      turn: (degrees) => { m.target += degrees; run() },
      letGo: (speed) => settle(m.target + Math.max(-THROW.most, Math.min(THROW.most, speed * THROW.ms))),
      step: (by) => settle(Math.round(m.target / STEP) * STEP + by * STEP),
      // (The short way round.)
      to: (song) => {
        const now = Math.round(m.target / STEP)
        const by = (((song - now) % count) + count) % count
        if (by && !m.held) settle((now + (by > count / 2 ? by - count : by)) * STEP)
      },
    }
  })
  return [at, turning]
}

const Skip = ({ back = false }) => (
  // (Turned round inside the drawing: the wave's picture of the page does not know mirrored elements.)
  <svg viewBox="0 0 24 16" aria-hidden className="h-[calc(var(--wheel)*.055)]" fill="currentColor"><path transform={back ? 'matrix(-1 0 0 1 24 0)' : undefined} d="M1 1.8v12.4c0 .8.8 1.2 1.4.8L11 9v5.2c0 .8.8 1.2 1.4.8L20 9.4V15h3V1h-3v5.6L12.4 1c-.6-.4-1.4 0-1.4.8V7L2.4 1C1.8.6 1 1 1 1.8Z" /></svg>
)
const PlayPause = () => (
  <svg viewBox="0 0 30 16" aria-hidden className="h-[calc(var(--wheel)*.055)]" fill="currentColor"><path d="M1 1.800v12.400c0 .8.8 1.200 1.500.8l10.700-6.200c.7-.4.7-1.300 0-1.700L2.500 1C1.800.6 1 1 1 1.800ZM18 1h3.500v14H18zM25 1h3.500v14H25z" /></svg>
)

export type GlassClickWheelProps = {
  turning: Turning
  playing: boolean
  onPlayPause: () => void
  /** The middle. `centre` is its name, for who cannot see it. */
  onCentre: () => void
  centre: string
  onMenu: () => void
  menu: string
  onSkip: (by: 1 | -1) => void
  className?: string
}

export function GlassClickWheel({ turning, playing, onPlayPause, onCentre, centre, onMenu, menu, onSkip, className = '' }: GlassClickWheelProps) {
  const drag = useRef<{ finger: number; last: number; time: number; speed: number; sum: number; moved: boolean } | null>(null)
  /** A turn that ends over a button is not a press of it. */
  const turned = useRef(false)
  const angle = (event: PointerEvent<HTMLDivElement>) => {
    const box = event.currentTarget.getBoundingClientRect()
    return (Math.atan2(event.clientY - box.top - box.height / 2, event.clientX - box.left - box.width / 2) * 180) / Math.PI
  }
  const move = (event: PointerEvent<HTMLDivElement>) => {
    const now = drag.current
    if (!now || event.pointerId !== now.finger) return
    const at = angle(event)
    // (The short way round: from 179 to -179 is two degrees.)
    const by = ((at - now.last + 540) % 360) - 180
    const ms = Math.max(1, event.timeStamp - now.time)
    now.speed += (by / ms - now.speed) * Math.min(1, ms / 40)
    now.last = at
    now.time = event.timeStamp
    now.sum += by
    if (!now.moved) {
      if (Math.abs(now.sum) < 4) return
      now.moved = turned.current = true
      event.currentTarget.setPointerCapture(event.pointerId)
      turning.hold()
      turning.turn(now.sum)
    } else turning.turn(by)
  }
  const end = (event: PointerEvent<HTMLDivElement>) => {
    const now = drag.current
    // (A second finger comes and goes without a say.)
    if (!now || event.pointerId !== now.finger) return
    drag.current = null
    // (Held still before it was let go: no throw.)
    if (!now.moved) return
    turning.letGo(event.timeStamp - now.time > 60 ? 0 : now.speed)
    // (The click of this very press, if there is one, comes at once; the next is a press of its own.)
    setTimeout(() => { turned.current = false }, 60)
  }
  const side = (label: string, place: string, act: () => void, what: ReactNode) => (
    <button type="button" aria-label={label} onClick={act} className={`absolute flex h-14 w-16 cursor-pointer items-center justify-center rounded-full text-[calc(var(--wheel)*.051)] font-bold transition-transform duration-300 ease-[cubic-bezier(.2,1.6,.4,1)] active:scale-85 active:duration-100 focus-visible:outline-2 focus-visible:outline-current ${place}`}>
      {what}
    </button>
  )
  return (
    <GlassCard
      live
      surface="liquid"
      tint={0.42}
      blur={1.5}
      optics={GLASS}
      role="group"
      aria-label="Click wheel"
      className={`touch-none rounded-full text-ink! select-none ${className}`}
      onPointerDown={(event) => {
        if (drag.current?.moved) return
        turned.current = false
        const box = event.currentTarget.getBoundingClientRect()
        const out = Math.hypot(event.clientX - box.left - box.width / 2, event.clientY - box.top - box.height / 2)
        // (In the middle a small move is a large angle: that is the button's.)
        if (event.button === 0 && out > box.width * 0.18) drag.current = { finger: event.pointerId, last: angle(event), time: event.timeStamp, speed: 0, sum: 0, moved: false }
      }}
      onPointerMove={move}
      onPointerUp={end}
      onPointerCancel={end}
      onPointerLeave={(event) => { if (drag.current?.finger === event.pointerId && !drag.current.moved) drag.current = null }}
      onClickCapture={(event) => { if (turned.current) event.stopPropagation(); turned.current = false }}
    >
      {side(menu, 'inset-x-0 top-1.5 mx-auto', onMenu, 'MENU')}
      {side('Previous song', 'inset-y-0 left-1.5 my-auto', () => onSkip(-1), <Skip back />)}
      {side('Next song', 'inset-y-0 right-1.5 my-auto', () => onSkip(1), <Skip />)}
      {side(playing ? 'Pause' : 'Play', 'inset-x-0 bottom-1.5 mx-auto', onPlayPause, <PlayPause />)}
      <button type="button" aria-label={centre} onClick={onCentre} className="absolute inset-0 m-auto size-[36.5%] cursor-pointer rounded-full bg-white shadow-[inset_0_-6px_14px_rgb(0_0_0/0.06),0_1px_3px_rgb(0_0_0/0.14)] transition-transform duration-300 ease-[cubic-bezier(.2,1.6,.4,1)] active:scale-94 active:duration-100 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-current" />
    </GlassCard>
  )
}
