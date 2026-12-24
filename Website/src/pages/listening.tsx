import { useEffect, useRef, useState, useSyncExternalStore } from 'react'
import { useBrowse } from '../browse'
import { Cover, PlayIcon, Progress } from '../components/cover'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { GlassButton } from '../components/liquid-glass/glass-button'
import { GlassCard } from '../components/liquid-glass/glass-card'
import { LiquidInk } from '../components/liquid-ink'
import { SONGS, clock, music, useMusic, useSeconds } from '../music'
import { goTo, waveOf } from '../turn'

/** On a small phone the display is a row shorter. */
const SMALL = '(orientation: portrait) and (max-height: 620px)'
const useSmall = () => useSyncExternalStore((tell) => { const media = matchMedia(SMALL); media.addEventListener('change', tell); return () => media.removeEventListener('change', tell) }, () => matchMedia(SMALL).matches, () => false)
const PANE = { dark: { tintColor: '#ffffff', tint: 0.74, borderColor: '#ffffff', borderAlpha: 0.7, outlineAlpha: 0 } }

/** The old player, over the whole screen: its display, and its wheel. Turn for the list, press the middle to play, MENU for back and forth. */
export function Listening({ list: opens = false }: { list?: boolean }) {
  const { at, playing, failed } = useMusic()
  const seconds = useSeconds()
  const [picked, turning] = useBrowse()
  const [list, setList] = useState(opens)
  const done = useRef<HTMLButtonElement>(null)
  const rows = useRef<HTMLUListElement>(null)
  const small = useSmall()
  /** Rows of the list that are in view at once. */
  const ROWS = small ? 4 : 5
  const first = Math.max(0, Math.min(SONGS.length - ROWS, picked - 2))
  const song = SONGS[at]

  // Turning the wheel brings the list; left alone, it gives way to the song again.
  useEffect(() => { if (turning.motion.held) setList(true) }, [picked, turning])
  useEffect(() => {
    if (!list || !playing) return
    // (Not from under someone who goes through it by the keyboard.)
    const id = setInterval(() => { if (!rows.current?.querySelector(':focus-visible')) setList(false) }, 7000)
    return () => clearInterval(id)
  }, [list, playing, picked])
  useEffect(() => () => music.pause(), [])

  const play = (which: number) => {
    // (The list goes, and the focus with it: on to the wheel's middle.)
    if (rows.current?.contains(document.activeElement)) document.querySelector<HTMLElement>('[aria-label="Click wheel"] > button:last-of-type')?.focus()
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
    <main id="main" aria-label="Listening" className="relative isolate flex min-h-svh flex-col items-center justify-between gap-6 overflow-hidden p-5 pt-[max(1.25rem,env(safe-area-inset-top))] pb-[max(1.75rem,env(safe-area-inset-bottom))] [--wheel:clamp(200px,min(78vw,39svh),calc(var(--k)*25rem))] sm:justify-center sm:gap-[min(2.25rem,4svh)] short:gap-3 short:p-4 low:flex-row low:justify-center low:gap-8 low:p-4 low:[--wheel:min(80svh,42vw)]">
      <LiquidInk colors={SONGS[list ? picked : at].colors} flowing={playing} turning={turning} middle={[0.5, 0.33]} />
      <h1 className="sr-only">Listening</h1>
      <div className="flex w-full justify-end sm:absolute sm:top-6 sm:right-6 sm:w-auto low:absolute low:top-3 low:right-3 low:w-auto">
        <GlassButton ref={done} size="lg" material="tinted" className="bg-white font-semibold text-ink" onClick={leave}>Done</GlassButton>
      </div>

      <GlassCard live surface="liquid" tint={0.74} blur={6} optics={PANE} className={`w-full max-w-[calc(var(--k)*26.875rem)] shrink-0 rounded-[calc(var(--k)*30px)] p-4 text-ink! low:w-[46vw] low:shrink ${small ? 'h-[calc(var(--k)*231px)]' : 'h-[calc(var(--k)*272px)]'}`}>
        <div className="flex h-[calc(var(--k)*28px)] items-center justify-between border-b border-ink/12 px-1 pb-2 text-[calc(var(--k)*13px)] font-semibold">
          <span className="w-[calc(var(--k)*64px)]"><PlayIcon playing={!playing} className="size-3.5" /></span>
          <span>{list ? 'Songs' : failed ? 'No connection' : 'Now Playing'}</span>
          <span className="w-[calc(var(--k)*64px)] text-end tabular-nums">{(list ? picked : at) + 1} of {SONGS.length}</span>
        </div>
        {/* (The list is in a `clip`, not a `hidden`: a browser scrolls what is only hidden to whatever gets the focus, and the rows would be gone.) */}
        {list ? (
          <div className="mt-2 overflow-clip" style={{ height: `calc(var(--k) * ${ROWS * 41}px)` }}>
            <ul ref={rows} className="transition-transform duration-200 ease-out" style={{ transform: `translateY(calc(var(--k) * ${-first * 41}px))` }}>
              {SONGS.map(({ title, artist, style }, i) => (
                <li key={title}>
                  <button type="button" tabIndex={i < first || i >= first + ROWS ? -1 : 0} aria-current={i === at || undefined} onFocus={() => turning.to(i)} onClick={() => play(i)} className={`flex h-[calc(var(--k)*41px)] w-full cursor-pointer items-center gap-3 rounded-xl px-2.5 text-left ${i === picked ? 'bg-ink text-white' : ''}`}>
                    <Cover song={i} className="size-[calc(var(--k)*28px)] rounded-lg" />
                    <span className="min-w-0 flex-1 truncate text-[calc(var(--k)*16px)] font-semibold">{title}</span>
                    <span className={`shrink-0 max-[374px]:sr-only text-[calc(var(--k)*13px)] ${i === picked ? 'text-white/75' : 'text-ink/65'}`}>{i === at && playing ? 'Playing' : style}<span className="sr-only">, {artist}</span></span>
                  </button>
                </li>
              ))}
            </ul>
          </div>
        ) : (
          <div className={`flex flex-col justify-between ${small ? 'h-[calc(var(--k)*171px)] pt-3' : 'h-[calc(var(--k)*212px)] pt-4'}`}>
            <div className="flex items-start gap-4">
              <Cover song={at} size={400} className={`${small ? 'size-[calc(var(--k)*92px)]' : 'size-[calc(var(--k)*116px)]'} rounded-[calc(var(--k)*20px)] shadow-[0_8px_22px_rgb(0_0_0/0.16)]`} />
              <div className="min-w-0" aria-live="polite">
                <p className={`${small ? 'text-[calc(var(--k)*20px)]' : 'text-[calc(var(--k)*24px)]'} leading-[1.05] font-extrabold tracking-[-0.03em] text-balance`}>{song.title}</p>
                <p className="mt-2 text-[calc(var(--k)*16px)] font-medium">{song.artist}</p>
                {!small && <p className="mt-0.5 text-[calc(var(--k)*14px)] text-ink/65">{song.style}, {song.year}</p>}
                <a href={song.link} target="_blank" rel="noreferrer" className="mt-1 inline-block text-[calc(var(--k)*13px)] font-semibold underline underline-offset-2">Apple Music</a>
              </div>
            </div>
            <div>
              <Progress seconds={seconds} length={song.length} onSeek={music.seek} />
              <div className="flex justify-between text-[calc(var(--k)*13px)] font-medium tabular-nums"><span>{clock(seconds)}</span><span>-{clock(song.length - Math.min(song.length, Math.floor(seconds)))}</span></div>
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
