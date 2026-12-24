// A working iPhone: its two Home Screen widgets, the app's list, player and equalizer, all on the site's own music.
// Nothing in it scrolls. The line at its foot goes home, as on the real one; its two home pages can be swiped.
import { useEffect, useRef, useState, type PointerEvent, type ReactNode } from 'react'
import { BANDS, SONGS, SOUNDS, clock, music, useMusic, useSeconds } from '../music'
import { Cover, PlayIcon, Progress, SkipIcon } from './cover'
import { LiquidInk } from './liquid-ink'

export type PhoneView = 'widget' | 'classic' | 'offline' | 'player' | 'sound'
const press = 'cursor-pointer transition-transform duration-300 ease-[cubic-bezier(.2,1.6,.4,1)] active:scale-88 active:duration-100 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#2788f5]'
const at_ = (by: number) => (now: number) => (now + by) % SONGS.length

const Jump = ({ back = false }) => (
  <button type="button" aria-label={back ? '15 seconds back' : '15 seconds ahead'} onClick={() => music.jump(back ? -15 : 15)} className={`relative grid size-8 place-items-center ${press}`}>
    <svg viewBox="0 0 24 24" aria-hidden className={`absolute inset-0 m-auto size-6 ${back ? '-scale-x-100' : ''}`} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round"><path d="M12 4a8.500 8.500 0 1 1-7.700 5M12 1.300 15 4l-3 2.700" /></svg>
    <span className="mt-px text-[8px] font-bold">15</span>
  </button>
)
const Skip = ({ back = false, className = 'size-9', icon = 'h-4 w-6' }) => (
  <button type="button" aria-label={back ? 'Previous song' : 'Next song'} onClick={() => music.skip(back ? -1 : 1)} className={`grid place-items-center ${press} ${className}`}><SkipIcon back={back} className={icon} /></button>
)

function useClock() {
  const [now, setNow] = useState('9:41')
  useEffect(() => {
    const read = () => setNow(new Date().toLocaleTimeString('en-GB', { hour: 'numeric', minute: '2-digit' }))
    read()
    const id = setInterval(read, 5000)
    return () => clearInterval(id)
  }, [])
  return now
}

function Widget() {
  const { at, playing, sleep, speed } = useMusic()
  const seconds = useSeconds()
  const song = SONGS[at]
  return (
    <div className="flex h-[404px] w-[250px] flex-col rounded-[26px] bg-white p-3.5 text-ink shadow-[0_12px_34px_rgb(0_0_0/0.16)]">
      <Cover song={at} className="h-[104px] w-full rounded-2xl" />
      <p className="mt-2.5 truncate text-[17px] leading-5 font-bold">{song.title}</p>
      <p className="text-[12.500px] leading-4 text-soft">{song.artist}, {song.year}</p>
      <Progress seconds={seconds} length={song.length} onSeek={music.seek} className="text-red" />
      <div className="flex items-center justify-between">
        <Jump back />
        <Skip back />
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} className={`grid size-12 place-items-center rounded-full bg-red text-white ${press}`}><PlayIcon playing={playing} /></button>
        <Skip />
        <Jump />
      </div>
      <div className="mt-2.5 grid grid-cols-2 gap-2 text-[12px] font-semibold">
        <button type="button" onClick={music.sleep} className={`h-8 rounded-full ${sleep ? 'bg-red text-white' : 'bg-[#ececef]'} ${press}`}>{sleep ? `Sleep ${sleep} min` : 'Sleep off'}</button>
        <button type="button" onClick={music.speed} className={`h-8 rounded-full ${speed === 1 ? 'bg-[#ececef]' : 'bg-red text-white'} ${press}`}>Speed {speed}×</button>
      </div>
      <p className="mt-2.5 border-t border-ink/10 pt-2 text-[12px] font-bold text-red">Up next</p>
      {[1, 2, 3].map((by) => {
        const next = at_(by)(at)
        return <button key={next} type="button" onClick={() => void music.play(next)} className="flex h-[27px] cursor-pointer items-center truncate rounded-lg text-left text-[13.500px] font-medium hover:text-red focus-visible:outline-2 focus-visible:outline-[#2788f5]">{SONGS[next].title}</button>
      })}
    </div>
  )
}

function Classic({ onMenu }: { onMenu: () => void }) {
  const { at, playing } = useMusic()
  const seconds = useSeconds()
  const song = SONGS[at]
  const side = 'absolute grid h-9 w-12 place-items-center text-[#5b5b60]'
  return (
    <div className="flex h-[404px] w-[250px] flex-col items-center justify-between rounded-[26px] bg-linear-to-b from-[#fbfbfc] to-[#dedee2] p-3 text-ink shadow-[0_12px_34px_rgb(0_0_0/0.18)]">
      <div className="h-[170px] w-full overflow-hidden rounded-lg border-2 border-[#2b2b2e] bg-linear-to-b from-white to-[#e9f1fa]">
        <div className="flex h-5 items-center justify-between border-b border-[#b9bdc4] bg-linear-to-b from-[#f4f5f7] to-[#cfd2d8] px-1.5 text-[11px] font-bold">
          <PlayIcon playing={!playing} className="size-2.5 text-[#1d70d8]" />Now Playing<span aria-hidden className="h-2 w-4 rounded-[2px] bg-[#3fbf3f]" />
        </div>
        <div className="flex items-center gap-2.5 p-2">
          <Cover song={at} className="size-[88px]" />
          <div className="min-w-0 text-[11px] leading-4"><p className="text-[14px] leading-4 font-bold">{song.title}</p><p className="mt-1">{song.artist}</p><p className="text-soft">{song.style}</p><p className="mt-1 text-soft tabular-nums">{at + 1} of {SONGS.length}</p></div>
        </div>
        <div className="flex items-center gap-1.5 px-2 text-[10px] tabular-nums"><span>{clock(seconds)}</span><Progress seconds={seconds} length={song.length} onSeek={music.seek} className="flex-1 text-[#1d70d8]" /><span>-{clock(Math.max(0, song.length - seconds))}</span></div>
      </div>
      <div className="relative size-[196px] rounded-full bg-linear-to-b from-[#cdcdd2] to-[#bcbcc2] shadow-[inset_0_1px_2px_rgb(0_0_0/0.18)]">
        <button type="button" aria-label="List of songs" onClick={onMenu} className={`${side} inset-x-0 top-2 mx-auto text-[13px] font-bold ${press}`}>MENU</button>
        <Skip back className={`${side} inset-y-0 left-1.5 my-auto`} />
        <Skip className={`${side} inset-y-0 right-1.5 my-auto`} />
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} className={`${side} inset-x-0 bottom-2 mx-auto ${press}`}><span className="flex gap-0.5"><PlayIcon playing={false} className="size-3.5" /><PlayIcon playing className="size-3.5" /></span></button>
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} className={`absolute inset-0 m-auto size-[72px] rounded-full bg-linear-to-b from-white to-[#e6e6ea] ${press}`} />
      </div>
    </div>
  )
}

function Offline({ onOpen }: { onOpen: () => void }) {
  const { at, playing } = useMusic()
  return (
    <div className="flex h-full flex-col px-4">
      <p className="text-[24px] leading-9 font-extrabold tracking-[-0.02em]">Offline</p>
      <div className="mt-1 mb-1.5 grid grid-cols-2 gap-2 text-[13px] font-semibold">
        <button type="button" onClick={music.toggle} className={`flex h-9 items-center justify-center gap-1.5 rounded-full bg-red text-white ${press}`}><PlayIcon playing={playing} className="size-3.5" />{playing ? 'Pause' : 'Play'}</button>
        <button type="button" onClick={() => void music.play(at + 1 + Math.floor(Math.random() * (SONGS.length - 1)))} className={`h-9 rounded-full bg-red/12 text-red ${press}`}>Shuffle</button>
      </div>
      <ul>
        {SONGS.map(({ id, title, artist, length }, i) => (
          <li key={id}>
            <button type="button" aria-current={i === at || undefined} onClick={() => (i === at ? onOpen() : void music.play(i))} className="flex h-[41px] w-full cursor-pointer items-center gap-2.5 rounded-lg text-left active:bg-ink/6 focus-visible:outline-2 focus-visible:outline-[#2788f5]">
              <Cover song={i} className="size-[33px] rounded-lg" />
              <span className="min-w-0 flex-1 leading-4"><span className={`block truncate text-[13.500px] font-semibold ${i === at ? 'text-red' : ''}`}>{title}</span><span className="block truncate text-[11px] text-soft">{artist}</span></span>
              <span className="text-[11px] text-soft tabular-nums">{clock(length)}</span>
            </button>
          </li>
        ))}
      </ul>
    </div>
  )
}

function Playing({ onSound }: { onSound: () => void }) {
  const { at, playing, sleep, speed, eq } = useMusic()
  const seconds = useSeconds()
  const song = SONGS[at]
  const pill = (on: boolean) => `h-9 rounded-full text-[12px] font-semibold ${on ? 'bg-red text-white' : 'bg-[#f0f0f3]'} ${press}`
  return (
    <div className="flex h-full flex-col items-center justify-between px-6 pt-1 pb-3">
      <Cover song={at} className={`aspect-square w-[212px] rounded-[26px] shadow-[0_14px_34px_rgb(0_0_0/0.16)] transition-transform duration-500 ease-[cubic-bezier(.2,1.400,.4,1)] ${playing ? '' : 'scale-88'}`} />
      <div className="text-center"><p className="text-[20px] leading-6 font-extrabold tracking-[-0.02em]">{song.title}</p><p className="mt-0.5 text-[13px] text-soft">{song.artist}, {song.year}</p></div>
      <div className="w-full"><Progress seconds={seconds} length={song.length} onSeek={music.seek} className="text-red" /><div className="flex justify-between text-[11px] text-soft tabular-nums"><span>{clock(seconds)}</span><span>-{clock(Math.max(0, song.length - seconds))}</span></div></div>
      <div className="flex items-center gap-5"><Skip back className="size-12" icon="h-5 w-8" /><button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} className={`grid size-14 place-items-center ${press}`}><PlayIcon playing={playing} className="size-10" /></button><Skip className="size-12" icon="h-5 w-8" /></div>
      <div className="grid w-full grid-cols-3 gap-2"><button type="button" onClick={music.speed} className={pill(speed !== 1)}>{speed}×</button><button type="button" onClick={music.sleep} className={pill(!!sleep)}>{sleep ? `${sleep} min` : 'Sleep'}</button><button type="button" onClick={onSound} className={pill(eq)}>Sound</button></div>
    </div>
  )
}

function Sound() {
  const { eq, bands } = useMusic()
  const name = Object.keys(SOUNDS).find((key) => SOUNDS[key].every((v, i) => v === bands[i]))
  return (
    <div className="flex h-full flex-col px-4">
      <div className="flex items-center justify-between"><p className="text-[24px] leading-9 font-extrabold tracking-[-0.02em]">Equalizer</p>
        <button type="button" role="switch" aria-checked={eq} aria-label="Equalizer" onClick={() => music.equalize({ eq: !eq })} className={`flex h-8 w-14 cursor-pointer items-center rounded-full p-0.5 transition-colors duration-200 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#2788f5] ${eq ? 'bg-red' : 'bg-[#d6d6db]'}`}><span className={`h-7 w-8 rounded-full bg-white shadow-sm transition-transform duration-300 ease-[cubic-bezier(.2,1.400,.4,1)] ${eq ? 'translate-x-5' : ''}`} /></button>
      </div>
      <div className="mt-3 grid grid-cols-2 gap-2 text-[12.500px] font-semibold">
        {Object.keys(SOUNDS).map((key) => <button key={key} type="button" aria-pressed={key === name} onClick={() => music.equalize({ eq: true, bands: SOUNDS[key] })} className={`h-9 rounded-full ${key === name ? 'bg-ink text-white' : 'bg-[#f0f0f3]'} ${press}`}>{key}</button>)}
      </div>
      <div className={`mt-6 flex flex-1 justify-between transition-opacity duration-300 ${eq ? '' : 'opacity-55'}`}>
        {BANDS.map((hz, i) => (
          <label key={hz} className="flex w-6 flex-col items-center gap-2 text-[9px] font-medium text-soft tabular-nums">
            <span>{bands[i] > 0 ? `+${bands[i]}` : bands[i]}</span>
            <span className="relative flex h-[268px] w-6 justify-center">
              <span aria-hidden className="h-full w-1 rounded-full bg-[#e6e6ea]" />
              <span aria-hidden className="absolute w-1 bg-red" style={{ top: `${50 - Math.max(0, bands[i]) * 3.6}%`, height: `${Math.abs(bands[i]) * 3.6}%` }} />
              <span aria-hidden className="absolute size-[21px] -translate-y-1/2 rounded-full bg-white shadow-[0_1px_6px_rgb(0_0_0/0.28)]" style={{ top: `${50 - bands[i] * 3.6}%` }} />
              <input type="range" min={-12} max={12} step={1} value={bands[i]} aria-label={`${hz} hertz`} onChange={(event) => music.equalize({ eq: true, bands: bands.map((v, n) => (n === i ? Number(event.target.value) : v)) })} className="absolute inset-0 m-0 size-full cursor-pointer touch-none opacity-0 [direction:rtl] [writing-mode:vertical-lr]" />
            </span>
            <span>{hz < 1000 ? hz : `${hz / 1000}k`}</span>
          </label>
        ))}
      </div>
    </div>
  )
}

export function Phone({ view, onView }: { view: PhoneView; onView: (view: PhoneView) => void }) {
  const { at, playing } = useMusic()
  const time = useClock()
  const home = view === 'widget' || view === 'classic'
  const last = useRef<PhoneView>('widget')
  if (home) last.current = view
  const from = useRef<{ x: number; y: number; foot: boolean } | null>(null)
  const swipe = (event: PointerEvent<HTMLDivElement>) => {
    const was = from.current
    from.current = null
    if (!was) return
    const x = event.clientX - was.x
    const y = event.clientY - was.y
    if (was.foot && y < -30) onView(last.current)
    else if (home && Math.abs(x) > 40 && Math.abs(x) > Math.abs(y) * 1.5) onView(x < 0 ? 'classic' : 'widget')
  }
  const tab = (to: PhoneView, label: string, icon: ReactNode) => (
    <button type="button" aria-current={view === to || undefined} onClick={() => onView(to)} className={`flex h-11 flex-1 cursor-pointer flex-col items-center justify-center gap-0.5 rounded-full text-[10px] font-semibold focus-visible:outline-2 focus-visible:outline-[#2788f5] ${view === to ? 'bg-ink/8 text-red' : ''}`}>{icon}{label}</button>
  )
  return (
    <div
      role="group"
      aria-label="UTube on an iPhone"
      className="relative h-[640px] w-[300px] shrink-0 overflow-hidden rounded-[52px] bg-white font-[-apple-system,BlinkMacSystemFont,'SF_Pro_Text',Onest,sans-serif] text-ink shadow-[0_30px_70px_rgb(90_20_0/0.22)] ring-[9px] ring-ink select-none max-[350px]:[zoom:.88]"
      onPointerDown={(event) => { from.current = (event.target as Element).closest('input') ? null : { x: event.clientX, y: event.clientY, foot: event.clientY > event.currentTarget.getBoundingClientRect().bottom - 60 } }}
      onPointerUp={swipe}
      onPointerCancel={() => { from.current = null }}
    >
      {/* Home: two pages side by side, and the app's icon in the dock. */}
      <div inert={!home} className={`absolute inset-0 isolate overflow-hidden transition-[scale,filter] duration-500 ease-[cubic-bezier(.32,.72,0,1)] ${home ? '' : 'scale-94 blur-[6px]'}`}>
        <LiquidInk colors={SONGS[at].colors} flowing={playing} seed={3} />
        <div className="absolute inset-x-0 top-[56px] flex w-[200%] touch-pan-y transition-transform duration-500 ease-[cubic-bezier(.32,.72,0,1)]" style={{ transform: `translateX(${last.current === 'classic' ? -50 : 0}%)` }}>
          <div inert={last.current !== 'widget'} className="flex w-1/2 justify-center"><Widget /></div>
          <div inert={last.current !== 'classic'} className="flex w-1/2 justify-center"><Classic onMenu={() => onView('offline')} /></div>
        </div>
        <div className="absolute inset-x-0 bottom-[116px] flex justify-center">
          {(['widget', 'classic'] as const).map((page) => <button key={page} type="button" aria-label={page === 'widget' ? 'First home page' : 'Second home page'} aria-current={last.current === page || undefined} onClick={() => onView(page)} className="grid size-6 cursor-pointer place-items-center"><span className={`size-2 rounded-full bg-white transition-opacity ${last.current === page ? '' : 'opacity-45'}`} /></button>)}
        </div>
        <div className="absolute inset-x-3 bottom-6 flex h-[84px] items-center justify-center rounded-[34px] bg-white/35 backdrop-blur-xl">
          <button type="button" aria-label="Open UTube" onClick={() => onView('offline')} className={press}><img src="/icon.png" alt="" width={58} height={58} draggable={false} className="rounded-[14px]" /></button>
        </div>
      </div>
      {/* The app opens out of its icon. */}
      <div inert={home} className={`absolute inset-0 flex origin-[50%_90%] flex-col bg-white pt-[52px] pb-7 transition-[scale,opacity,border-radius,visibility] duration-450 ease-[cubic-bezier(.32,.72,0,1)] motion-reduce:transition-none ${home ? 'invisible scale-20 rounded-[90px] opacity-0' : 'scale-100 rounded-[52px] opacity-100'}`}>
        <div className="min-h-0 flex-1">{view === 'sound' ? <Sound /> : view === 'player' ? <Playing onSound={() => onView('sound')} /> : <Offline onOpen={() => onView('player')} />}</div>
        <div className="mx-4 mt-2 flex rounded-full bg-white p-1 shadow-[0_2px_16px_rgb(0_0_0/0.13)]">
          {tab('offline', 'Offline', <svg viewBox="0 0 20 20" aria-hidden className="size-[18px]" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="M10 3v9m0 0 3.500-3.500M10 12 6.500 8.500M4 16.500h12" /></svg>)}
          {tab('player', 'Playing', <PlayIcon playing={playing} className="size-[18px]" />)}
          {tab('sound', 'Sound', <svg viewBox="0 0 20 20" aria-hidden className="size-[18px]" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round"><path d="M5 3v5m0 4v5M10 3v9m0 4v1M15 3v2m0 4v8M3 10h4M8 14h4M13 7h4" /></svg>)}
        </div>
      </div>
      {/* What is always there. */}
      <div aria-hidden className={`pointer-events-none absolute inset-x-0 top-0 flex h-[50px] items-center justify-between px-7 text-[14px] font-semibold tabular-nums`}>
        <span suppressHydrationWarning className="w-14 text-center">{time}</span>
        <span className="absolute left-1/2 h-[25px] w-[84px] -translate-x-1/2 rounded-full bg-ink" />
        <span className="flex w-14 items-center justify-end gap-1">
          <svg viewBox="0 0 18 12" className="h-[10px]" fill="currentColor"><rect y="8" width="3" height="4" rx="1" /><rect x="5" y="5.500" width="3" height="6.500" rx="1" /><rect x="10" y="3" width="3" height="9" rx="1" /><rect x="15" width="3" height="12" rx="1" /></svg>
          <span className="h-[11px] w-[22px] rounded-[4px] border border-current p-px"><span className="block h-full w-4/5 rounded-[2px] bg-current" /></span>
        </span>
      </div>
      <button type="button" aria-label="Home" tabIndex={home ? -1 : 0} onClick={() => onView(last.current)} className="absolute inset-x-0 bottom-0 mx-auto grid h-6 w-40 cursor-pointer place-items-center focus-visible:outline-2 focus-visible:outline-[#2788f5]"><span className="h-[5px] w-[104px] rounded-full bg-ink" /></button>
    </div>
  )
}
