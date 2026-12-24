// GlassClickWheel — our own part, built on the kit's GlassCard: the wheel of a classic music player, in clear glass.
// Turn it with a finger or the mouse and it steps through the songs, one every 30 degrees; press its four sides or its middle.
// The turning is an extra: everything it does can be done with its buttons, which have names and take the keyboard.
import { useRef, type PointerEvent, type ReactNode } from 'react'
import { GlassCard } from './liquid-glass/glass-card'

const STEP = 30
/** Light glass, over dark colours too, whose rim bends more than a card's: a wheel is thick. */
const GLASS = { bendDepth: 0.95, bendCurve: 6, borderColor: '#ffffff', borderAlpha: 0.75, dark: { tintColor: '#ffffff', tint: 0.42, borderColor: '#ffffff', borderAlpha: 0.75, outlineAlpha: 0 } }
const Skip = ({ back = false }) => (
  <svg viewBox="0 0 24 16" aria-hidden className={`h-4 ${back ? '-scale-x-100' : ''}`} fill="currentColor"><path d="M1 1.8v12.4c0 .8.8 1.2 1.4.8L11 9v5.2c0 .8.8 1.2 1.4.8L20 9.4V15h3V1h-3v5.6L12.4 1c-.6-.4-1.4 0-1.4.8V7L2.4 1C1.8.6 1 1 1 1.8Z" /></svg>
)
const PlayPause = () => (
  <svg viewBox="0 0 30 16" aria-hidden className="h-4" fill="currentColor"><path d="M1 1.8v12.4c0 .8.8 1.2 1.5.8l10.7-6.2c.7-.4.7-1.300 0-1.700L2.500 1C1.800.6 1 1 1 1.800ZM18 1h3.500v14H18zM25 1h3.500v14H25z" /></svg>
)

export type GlassClickWheelProps = {
  /** Turned or skipped: +1 for the next song, -1 for the one before. */
  onStep: (by: 1 | -1) => void
  onPlayPause: () => void
  onMenu: () => void
  playing: boolean
}

export function GlassClickWheel({ onStep, onPlayPause, onMenu, playing }: GlassClickWheelProps) {
  const turn = useRef<{ last: number; sum: number; moved: boolean } | null>(null)
  const angle = (event: PointerEvent<HTMLDivElement>) => {
    const box = event.currentTarget.getBoundingClientRect()
    return (Math.atan2(event.clientY - box.top - box.height / 2, event.clientX - box.left - box.width / 2) * 180) / Math.PI
  }
  const move = (event: PointerEvent<HTMLDivElement>) => {
    const now = turn.current
    if (!now) return
    const at = angle(event)
    // (The short way round: from 179 to -179 is two degrees.)
    now.sum += ((at - now.last + 540) % 360) - 180
    now.last = at
    if (Math.abs(now.sum) < STEP) return
    if (!now.moved) event.currentTarget.setPointerCapture(event.pointerId)
    now.moved = true
    onStep(now.sum > 0 ? 1 : -1)
    now.sum -= Math.sign(now.sum) * STEP
  }
  const side = (label: string, place: string, act: () => void, what: ReactNode) => (
    <button type="button" aria-label={label} onClick={act} className={`absolute flex h-14 w-16 cursor-pointer items-center justify-center rounded-full text-[15px] font-bold transition-transform duration-150 active:scale-90 focus-visible:outline-2 focus-visible:outline-current ${place}`}>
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
      className="size-[264px] text-ink! touch-none rounded-full select-none sm:size-[300px]"
      onPointerDown={(event) => { if (event.button === 0) turn.current = { last: angle(event), sum: 0, moved: false } }}
      onPointerMove={move}
      onPointerUp={() => { turn.current = null }}
      onPointerCancel={() => { turn.current = null }}
      onPointerLeave={() => { if (!turn.current?.moved) turn.current = null }}
    >
      {side('Back to the first song', 'inset-x-0 top-1.5 mx-auto', onMenu, 'MENU')}
      {side('Previous song', 'inset-y-0 left-1.5 my-auto', () => onStep(-1), <Skip back />)}
      {side('Next song', 'inset-y-0 right-1.5 my-auto', () => onStep(1), <Skip />)}
      {side(playing ? 'Pause' : 'Play', 'inset-x-0 bottom-1.5 mx-auto', onPlayPause, <PlayPause />)}
      <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={onPlayPause} className="absolute inset-0 m-auto size-[96px] cursor-pointer rounded-full bg-white shadow-[inset_0_-6px_14px_rgb(0_0_0/0.06),0_1px_3px_rgb(0_0_0/0.14)] transition-transform duration-150 active:scale-95 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-current sm:size-[110px]" />
    </GlassCard>
  )
}
