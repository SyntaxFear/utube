import { useEffect, useRef, useState } from 'react'
import { useBrowse } from '../browse'
import { Cover, PlayIcon, Progress } from '../components/cover'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { GlassButton } from '../components/liquid-glass/glass-button'
import { GlassCard } from '../components/liquid-glass/glass-card'
import { LiquidInk } from '../components/liquid-ink'
import { SONGS, clock, music, useMusic, useSeconds } from '../music'
import { goTo, waveOf } from '../turn'

/** Rows of the list that are in view at once. */
const ROWS = 5
const PANE = { dark: { tintColor: '#ffffff', tint: 0.74, borderColor: '#ffffff', borderAlpha: 0.7, outlineAlpha: 0 } }

/** The old player, over the whole screen: its display, and its wheel. Turn for the list, press the middle to play, MENU for back and forth. */
export function Listening() {
  const { at, playing } = useMusic()
  const seconds = useSeconds()
  const [picked, turning] = useBrowse()
  const [list, setList] = useState(false)
  const done = useRef<HTMLButtonElement>(null)
  const first = Math.max(0, Math.min(SONGS.length - ROWS, picked - 2))
  const song = SONGS[at]

  // Turning the wheel brings the list; left alone, it gives way to the song again.
  useEffect(() => { if (turning.motion.held) setList(true) }, [picked, turning])
  useEffect(() => {
    if (!list || !playing) return
    const id = setTimeout(() => setList(false), 7000)
    return () => clearTimeout(id)
  }, [list, playing, picked])
  useEffect(() => () => music.pause(), [])

  const play = (which: number) => {
    void music.play(which)
    setList(false)
  }
  const leave = () => goTo(done.current!, { listening: false }, waveOf(at))
  const go = useRef(leave)
  go.current = leave
  useEffect(() => {
    done.current?.focus({ preventScroll: true })
    const key = (event: KeyboardEvent) => { if (event.key === 'Escape') go.current() }
    addEventListener('keydown', key)
    return () => removeEventListener('keydown', key)
  }, [])

  return (
    <main id="main" aria-label="Listening" className="relative isolate flex min-h-svh flex-col items-center justify-between gap-6 overflow-hidden p-5 pb-[max(1.75rem,env(safe-area-inset-bottom))] sm:justify-center sm:gap-9 [--wheel:clamp(248px,min(78vw,44svh),400px)]">
      <LiquidInk colors={SONGS[list ? picked : at].colors} flowing={playing} turning={turning} middle={[0.5, 0.33]} />
      <h1 className="sr-only">Listening</h1>
      <div className="flex w-full justify-end sm:absolute sm:top-6 sm:right-6">
        <GlassButton ref={done} size="lg" material="tinted" className="bg-white font-semibold text-ink" onClick={leave}>Done</GlassButton>
      </div>

      <GlassCard live surface="liquid" tint={0.74} blur={6} optics={PANE} className="h-[272px] w-full max-w-[430px] rounded-[30px] p-4 text-ink!">
        <div className="flex h-7 items-center justify-between border-b border-ink/12 px-1 pb-2 text-[13px] font-semibold">
          <span className="w-16"><PlayIcon playing={!playing} className="size-3.5" /></span>
          <span>{list ? 'Songs' : 'Now Playing'}</span>
          <span className="w-16 text-end tabular-nums">{(list ? picked : at) + 1} of {SONGS.length}</span>
        </div>
        {list ? (
          <div className="mt-2 h-[205px] overflow-hidden">
            <ul className="transition-transform duration-200 ease-out" style={{ transform: `translateY(${-first * 41}px)` }}>
              {SONGS.map(({ id, title, artist, style }, i) => (
                <li key={id}>
                  <button type="button" tabIndex={i < first || i >= first + ROWS ? -1 : 0} aria-current={i === at || undefined} onClick={() => play(i)} className={`flex h-[41px] w-full cursor-pointer items-center gap-3 rounded-xl px-2.5 text-left ${i === picked ? 'bg-ink text-white' : ''}`}>
                    <Cover song={i} className="size-7 rounded-lg" />
                    <span className="min-w-0 flex-1 truncate font-semibold">{title}</span>
                    <span className={`shrink-0 text-[13px] ${i === picked ? 'text-white/75' : 'text-ink/65'}`}>{i === at && playing ? 'Playing' : style}<span className="sr-only">, {artist}</span></span>
                  </button>
                </li>
              ))}
            </ul>
          </div>
        ) : (
          <div className="flex h-[212px] flex-col justify-between pt-4">
            <div className="flex items-center gap-4">
              <Cover song={at} className="size-[116px] rounded-[20px] shadow-[0_8px_22px_rgb(0_0_0/0.16)]" />
              <div className="min-w-0" aria-live="polite">
                <p className="text-[26px] leading-[1.05] font-extrabold tracking-[-0.03em] text-balance">{song.title}</p>
                <p className="mt-2 text-[16px] font-medium">{song.artist}</p>
                <p className="mt-0.5 text-[14px] text-ink/65">{song.style}, {song.year}</p>
              </div>
            </div>
            <div>
              <Progress seconds={seconds} length={song.length} onSeek={music.seek} />
              <div className="flex justify-between text-[13px] font-medium tabular-nums"><span>{clock(seconds)}</span><span>-{clock(Math.max(0, song.length - seconds))}</span></div>
            </div>
          </div>
        )}
      </GlassCard>

      <GlassClickWheel
        turning={turning}
        playing={playing}
        onPlayPause={music.toggle}
        onCentre={() => (list ? play(picked) : music.toggle())}
        centre={list ? `Play ${SONGS[picked].title}` : playing ? 'Pause' : 'Play'}
        onMenu={() => setList(!list)}
        menu={list ? 'Back to the song' : 'List of songs'}
        onSkip={music.skip}
        className="size-(--wheel)"
      />
    </main>
  )
}
