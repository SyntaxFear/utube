// A working iPhone 17 Pro Max, in Apple's points (see `.iphone` in app.css), measured from screenshots of the real app.
// Its Home Screen has the app's two widgets and a dock; the app has its five tabs, the player and the equalizer.
// What is Liquid Glass on the phone is the kit's glass here: dock, search, round buttons, small player, tab bar,
// the slider's and the switch's knobs. All of it steers the site's own music. Nothing scrolls.
import { useEffect, useRef, useState, type CSSProperties, type PointerEvent, type ReactNode } from 'react'
import { BANDS, SONGS, SOUNDS, clock, music, upNext, useMusic, useSeconds } from '../music'
import { Cover } from './cover'
import { GlassCard } from './liquid-glass/glass-card'
import { followGlass } from './liquid-glass/glass-layer'
import { GlassTabBar } from './liquid-glass/glass-tab-bar'
import { Switch } from './liquid-glass/controls/Switch'
import { LiquidInk } from './liquid-ink'
import * as I from './phone-icons'

export type Tab = 'home' | 'following' | 'offline' | 'you' | 'search'
export type PhoneView = 'widget' | 'classic' | 'player' | 'sound' | Tab
const TABS: { value: Tab; label: string; icon: ReactNode }[] = [
  { value: 'home', label: 'Home', icon: <I.House /> },
  { value: 'following', label: 'Following', icon: <I.People /> },
  { value: 'offline', label: 'Offline', icon: <I.Saved /> },
  { value: 'you', label: 'You', icon: <I.Person /> },
  { value: 'search', label: 'Search', icon: <I.Find /> },
]
const isTab = (view: PhoneView): view is Tab => TABS.some(({ value }) => value === view)
const RED = '#ff383c'
const GREY = 'text-[#85858a]'
/** Around what is steered through an unseen control. */
const AROUND = 'has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-[#2788f5]'
const FOCUS = 'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#2788f5]'
/** What gives under a finger, and springs back. */
const PRESS = `cursor-pointer transition-transform duration-300 ease-[cubic-bezier(.2,1.6,.4,1)] active:scale-88 active:duration-100 ${FOCUS}`

/** What clear glass over the wallpaper is until it is drawn: hardly a tint. */
const FAINT = { ['--glass-card-tint' as string]: '16%' }

/** A box at its place on the screen, in points. */
const box = (x: number, y: number, w: number, h?: number): CSSProperties => ({ position: 'absolute', left: `calc(${x} * var(--pt))`, top: `calc(${y} * var(--pt))`, width: `calc(${w} * var(--pt))`, height: h === undefined ? undefined : `calc(${h} * var(--pt))` })

function useClock() {
  const [now, setNow] = useState('09:41')
  useEffect(() => {
    const read = () => setNow(new Date().toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' }))
    read()
    const id = setInterval(read, 5000)
    return () => clearInterval(id)
  }, [])
  return now
}

function Status({ light }: { light: boolean }) {
  const time = useClock()
  return (
    <div aria-hidden className={`pointer-events-none absolute inset-x-0 top-0 z-30 h-62 font-semibold transition-colors duration-300 ${light ? 'text-white' : 'text-black'}`}>
      <span className="t-17.5 absolute inset-y-0 left-[13%] flex h-65 w-60 -translate-x-[8%] items-center justify-center tabular-nums">{time}</span>
      <span className="r-19 absolute top-14 left-1/2 h-37 w-125 -translate-x-1/2 bg-black" />
      <I.Signal className="absolute top-25 left-309.5 h-15 w-23" />
      <I.Wifi className="absolute top-25 left-340 h-15 w-21" />
      <span className="absolute top-24.5 left-369 flex h-15.5 w-33 items-center">
        <span className="r-5 grid h-full w-30 place-items-center bg-[#34c759] text-white"><svg viewBox="0 0 12 16" className="h-13" fill="currentColor"><path d="M7.700.6 1 8.600c-.3.400-.1.900.4.900h3.300l-1.200 5.600c-.1.600.5.900.900.4l6.700-8c.3-.4.1-.9-.4-.9H7.400L8.600 1c.1-.6-.5-.9-.9-.4Z" /></svg></span>
        <span className="r-2 ml-1 h-5 w-2 bg-[#34c759]" />
      </span>
    </div>
  )
}

// ── The Home Screen ────────────────────────────────────────────────────────────

const Bar = ({ seconds, length, color, className = '', style }: { seconds: number; length: number; color: string; className?: string; style?: CSSProperties }) => (
  <span className={`relative block rounded-full ${AROUND} ${className}`} style={style}>
    <span aria-hidden className="absolute inset-0 overflow-hidden rounded-full bg-black/8"><span className="block h-full origin-left transition-transform duration-250 ease-linear" style={{ background: color, transform: `scaleX(${Math.min(1, seconds / length)})` }} /></span>
    <input type="range" aria-label="Place in the song" min={0} max={Math.floor(length)} value={Math.min(Math.floor(seconds), Math.floor(length))} onChange={(event) => music.seek(Number(event.target.value))} className="absolute inset-x-0 top-1/2 m-0 h-26 w-full -translate-y-1/2 cursor-pointer opacity-0" />
  </span>
)

function Widget() {
  const now = useMusic()
  const { at, playing, sleep, speed } = now
  const seconds = useSeconds()
  const song = SONGS[at]
  const pill = `r-17 t-15 flex items-center justify-center gap-9 font-semibold ${PRESS}`
  return (
    <div className="smooth r-34 absolute top-94 left-31 h-611 w-378 bg-white text-black">
      <div style={box(18, 18, 342, 209)} className="smooth r-20 overflow-hidden"><Cover song={at} size={600} className="size-full" /></div>
      <p style={box(18, 241, 342)} className="t-22 lh-27 truncate font-semibold tracking-[-0.01em]">{song.title}</p>
      <p style={box(18, 270, 342)} className={`t-17 lh-22 truncate ${GREY}`}>{song.artist}</p>
      <Bar seconds={seconds} length={song.length} color={RED} style={box(18, 304.5, 342, 4)} />
      <button type="button" aria-label="15 seconds back" onClick={() => music.jump(-15)} style={box(20, 330.5, 44, 44)} className={`grid place-items-center ${PRESS}`}><I.Fifteen back className="h-25 w-23" /></button>
      <button type="button" aria-label="Previous song" onClick={() => music.skip(-1)} style={box(84, 330.5, 56, 44)} className={`grid place-items-center ${PRESS}`}><I.Back className="h-17 w-30" /></button>
      <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} style={{ ...box(159, 322.500, 60, 60), background: RED }} className={`grid place-items-center rounded-full text-white ${PRESS}`}>{playing ? <I.Pause className="h-20 w-15.5" /> : <I.Play className="ml-3 h-22 w-20" />}</button>
      <button type="button" aria-label="Next song" onClick={() => music.skip(1)} style={box(239, 330.5, 56, 44)} className={`grid place-items-center ${PRESS}`}><I.Forward className="h-17 w-30" /></button>
      <button type="button" aria-label="15 seconds ahead" onClick={() => music.jump(15)} style={box(314, 330.5, 44, 44)} className={`grid place-items-center ${PRESS}`}><I.Fifteen className="h-25 w-23" /></button>
      <button type="button" onClick={music.sleep} style={{ ...box(18, 396.5, 166, 34), background: sleep ? RED : '#e9e9eb', color: sleep ? '#fff' : undefined }} className={pill}><I.Moon className="size-15" />{sleep ? `Sleep ${sleep} min` : 'Sleep off'}</button>
      <button type="button" onClick={music.speed} style={{ ...box(194, 396.5, 166, 34), background: speed === 1 ? '#e9e9eb' : RED, color: speed === 1 ? undefined : '#fff' }} className={pill}><I.Gauge className="size-16" />Speed {speed}×</button>
      <span style={box(18, 444.5, 342, 0.5)} className="min-h-[.5px] bg-black/20" />
      <p style={{ ...box(18, 458, 342), color: RED }} className="t-14 lh-18 font-semibold">Up next</p>
      {upNext(now).slice(0, 4).map((next, row) => {
        return <button key={next} type="button" onClick={() => void music.play(next)} style={box(18, 481 + row * 29.3, 342, 29)} className={`t-17 cursor-pointer truncate text-left active:opacity-50 ${FOCUS}`}>{SONGS[next].title}</button>
      })}
    </div>
  )
}

function Classic({ onMenu }: { onMenu: () => void }) {
  const now = useMusic()
  const { at, playing } = now
  const seconds = useSeconds()
  const song = SONGS[at]
  const sign = `grid place-items-center text-[#5e5e5f] ${PRESS}`
  return (
    <div className="smooth r-34 absolute top-94 left-31 h-611 w-378 bg-linear-to-b from-[#fdfdfd] to-[#e0e0e0] font-[Helvetica,Arial,sans-serif] text-black">
      <div style={box(16, 29.5, 346, 269)} className="r-3 overflow-hidden border-[length:calc(2.5*var(--pt))] border-[#38383a] bg-linear-to-b from-white to-[#e4edf5]">
        <div className="t-13 flex h-20 items-center justify-between border-b-[length:calc(1*var(--pt))] border-[#8e8e90] bg-linear-to-b from-[#f2f2f2] to-[#c0c0c2] px-7 font-bold"><span className="w-22 text-[#0a7cff]">{playing ? <I.Play className="h-8 w-8" /> : <I.Pause className="h-8 w-7" />}</span>Now Playing<span className="flex items-center gap-0.5"><span className="r-2 flex h-9 w-18 border-[length:calc(1.25*var(--pt))] border-[#34a853] p-1"><span className="w-10 bg-[#34a853]" /></span><span className="h-4 w-1.5 bg-[#34a853]" /></span></div>
        <Cover song={at} size={400} className="absolute top-36 left-6 size-197" />
        <div style={box(213, 101, 124)}><p className="t-19 lh-21 font-bold">{song.title}</p><p className="t-15 lh-18 mt-4 text-[#48484a]">{song.artist}</p><p className="t-13 lh-16 mt-7 text-[#7a7a7c]">Next: {SONGS[upNext(now)[0]].title}</p></div>
        <span style={box(6, 245, 40)} className="t-11 tabular-nums">{clock(seconds)}</span>
        <Bar seconds={seconds} length={song.length} color="#3f7fd9" style={box(52, 249.5, 238, 4.5)} />
        <span style={box(294, 245, 42)} className="t-11 text-right tabular-nums">-{clock(song.length - Math.min(song.length, Math.floor(seconds)))}</span>
      </div>
      <div style={box(60.5, 325, 257, 257)} className="rounded-full border-[length:calc(1*var(--pt))] border-[#b0b0b2] bg-linear-to-b from-[#dedede] to-[#c9c9c9]">
        <button type="button" aria-label="Open the list" onClick={onMenu} style={box(83, 14, 90, 46)} className={`t-21 font-bold ${sign}`}>MENU</button>
        <button type="button" aria-label="Previous song" onClick={() => music.skip(-1)} style={box(6, 100, 62, 56)} className={sign}><I.Start className="h-17 w-35" /></button>
        <button type="button" aria-label="Next song" onClick={() => music.skip(1)} style={box(188, 100, 62, 56)} className={sign}><I.End className="h-17 w-35" /></button>
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} style={box(94, 196, 68, 46)} className={sign}><span className="flex items-center gap-3"><I.Play className="h-17 w-15" /><I.Pause className="h-16 w-13" /></span></button>
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} style={box(82, 81.5, 91.5, 91.5)} className={`rounded-full border-[length:calc(1*var(--pt))] border-[#c4c4c6] bg-linear-to-b from-[#e0e0e0] to-[#fcfcfc] ${PRESS}`} />
      </div>
    </div>
  )
}

function HomeScreen({ page, away, onView }: { page: 'widget' | 'classic'; away: boolean; onView: (view: PhoneView) => void }) {
  const { at, playing } = useMusic()
  return (
    <div inert={away} className="absolute inset-0 isolate overflow-hidden bg-black">
      <LiquidInk colors={SONGS[at].night} flowing={playing && !away} seed={3} />
      {/* (The wallpaper stays where it is, only what lies on it steps back: a blurred edge would let the black under it through.) */}
      <div className={`absolute inset-0 transition-[scale,filter] duration-500 ease-[cubic-bezier(.32,.72,0,1)] motion-reduce:transition-none ${away ? 'scale-92 blur-[6px]' : ''}`}>
      <div className="absolute inset-0 flex w-880 touch-pan-y transition-transform duration-500 ease-[cubic-bezier(.32,.72,0,1)]" style={{ transform: `translateX(${page === 'classic' ? -50 : 0}%)` }}>
        {(['widget', 'classic'] as const).map((name) => (
          <div key={name} inert={page !== name} className="relative h-full w-440 shrink-0">
            {name === 'widget' ? <Widget /> : <Classic onMenu={() => onView('offline')} />}
            <span style={box(31, 710, 378)} className="t-12 lh-15 text-center font-medium text-white">UTube</span>
          </div>
        ))}
      </div>
      <GlassCard live={!away} surface="clear" adaptive={false} style={{ ...box(181, 764, 78, 29.5), ...FAINT }} className="rounded-full text-white!">
        <button type="button" onClick={() => onView('search')} className={`t-13 flex size-full cursor-pointer items-center justify-center gap-5 rounded-full font-medium ${FOCUS}`}><I.Find className="size-9.5" />Search</button>
      </GlassCard>
      <GlassCard live={!away} surface="clear" adaptive={false} style={{ ...box(17.5, 822, 405.5, 116.5), ...FAINT }} className="r-40 text-white!">
        <button type="button" aria-label="UTube" onClick={() => onView('offline')} style={box(168.75, 24.5, 68, 68)} className={PRESS}><img src="/icon.png" alt="" draggable={false} className="size-full" /></button>
      </GlassCard>
      </div>
    </div>
  )
}

// ── The app ────────────────────────────────────────────────────────────────────

const Round = ({ x, y, label, onPress, on = false, children }: { x: number; y: number; label: string; onPress: () => void; on?: boolean; children: ReactNode }) => (
  <GlassCard surface="hybrid" style={box(x - 18.5, y - 18.5, 37, 37)} className="rounded-full text-black!">
    <button type="button" aria-label={label} aria-pressed={on || undefined} onClick={onPress} style={on ? { color: RED } : undefined} className={`grid size-full place-items-center rounded-full ${PRESS}`}>{children}</button>
  </GlassCard>
)
const Title = ({ children }: { children: ReactNode }) => <h3 style={box(16, 70, 220)} className="t-22 lh-28 font-bold tracking-[-0.01em]">{children}</h3>

/** A song in a list, 62 points of it. */
function Row({ song, y, onOpen, round = false, name }: { song: number; y: number; onOpen: () => void; round?: boolean; name?: string }) {
  const { at, playing } = useMusic()
  const { title, artist, length, style } = SONGS[song]
  const on = song === at
  return (
    <button type="button" aria-current={on || undefined} onClick={() => (on && playing ? onOpen() : void music.play(song))} style={box(0, y, 440, 62)} className={`flex cursor-pointer items-center gap-12 px-16 text-left active:bg-black/6 ${FOCUS}`}>
      <span className={`relative size-50 shrink-0 overflow-hidden ${round ? 'rounded-full' : 'r-6'}`}>
        <Cover song={song} className="size-full" />
        {on && !round && <span className="absolute inset-0 grid place-items-center bg-black/45 text-white"><I.Wave className="h-22 w-20" /></span>}
      </span>
      <span className="min-w-0 flex-1"><span className="t-15 lh-20 block truncate font-semibold" style={on ? { color: RED } : undefined}>{name ?? title}</span><span className={`t-12 lh-16 block truncate ${GREY}`}>{name ? style : artist}</span></span>
      <span className={`t-12 tabular-nums ${GREY}`}>{name ? title : clock(length)}</span>
    </button>
  )
}

function Offline({ onOpen, onSound }: { onOpen: () => void; onSound: () => void }) {
  const { playing, eq } = useMusic()
  const [sorted, setSorted] = useState(false)
  const [adds, setAdds] = useState(false)
  const songs = SONGS.map((_, i) => i)
  if (sorted) songs.sort((a, b) => SONGS[a].title.replace(/^\W/, '').localeCompare(SONGS[b].title.replace(/^\W/, '')))
  const big = `r-17 t-17 flex items-center justify-center gap-9 ${PRESS} active:scale-95`
  return (
    <>
      <Title>Offline</Title>
      <Round x={314} y={84} label="Sort by name" on={sorted} onPress={() => setSorted(!sorted)}><I.Sort className="h-17 w-19" /></Round>
      <Round x={360} y={84} label="Equalizer" on={eq} onPress={onSound}><I.Sliders className="size-17" /></Round>
      <Round x={406} y={84} label="Add music" onPress={() => setAdds(!adds)}><I.Plus className="size-15" /></Round>
      <button type="button" onClick={music.toggle} style={{ ...box(16, 114, 200, 34), background: RED }} className={`${big} text-white`}>{playing ? <I.Pause className="h-15 w-11" /> : <I.Play className="h-15 w-14" />}{playing ? 'Pause' : 'Play'}</button>
      <button type="button" onClick={music.mix} style={{ ...box(224, 114, 200, 34), background: '#ffd9da', color: RED }} className={big}><I.Shuffle className="h-15 w-20" />Shuffle</button>
      {songs.map((song, i) => <Row key={song} song={song} y={156 + i * 62} onOpen={onOpen} />)}
      {adds && (
        <GlassCard surface="frosted" tintAmount="tinted" style={box(176, 112, 248)} className="r-28 rounded-3xl p-18 text-black!" role="status">
          <p className="t-15 lh-20 font-semibold">Add your own music</p>
          <p className="t-13 lh-18 mt-3 text-[#5c5c61]">In the app you choose files from your iPhone here.</p>
          <button type="button" onClick={() => setAdds(false)} style={{ color: RED }} className={`t-15 mt-10 font-semibold ${PRESS}`}>OK</button>
        </GlassCard>
      )}
    </>
  )
}

const TOPICS: Record<string, readonly number[]> = { 'For you': [0, 4, 8], Pop: [2, 0, 5], Rap: [1, 3], Rock: [4, 7], Reggae: [6], Dance: [8, 2] }
function HomeTab({ onOpen }: { onOpen: () => void }) {
  const [topic, setTopic] = useState('For you')
  const [first, ...others] = TOPICS[topic]
  // (As many rows as there is room for over the small player.)
  const rest = [...others, ...SONGS.map((_, i) => i).filter((i) => !TOPICS[topic].includes(i))].slice(0, 5)
  return (
    <>
      <div style={box(16, 66, 420, 36)} className="z-10 flex gap-6">
        {Object.keys(TOPICS).map((name) => <button key={name} type="button" aria-pressed={name === topic} onClick={() => setTopic(name)} className={`t-15 h-33 shrink-0 rounded-full px-11.5 font-medium ${name === topic ? 'bg-black text-white' : 'bg-[#f3f3f5]'} ${PRESS}`}>{name}</button>)}
      </div>
      <button type="button" onClick={() => void music.play(first)} style={box(0, 112, 440, 312)} className={`cursor-pointer text-left active:opacity-70 ${FOCUS}`}>
        <span className="relative block h-247 overflow-hidden"><Cover song={first} size={600} className="size-full" /><span className="r-5 t-12 absolute right-8 bottom-8 bg-black/70 px-5 font-medium text-white tabular-nums">{clock(SONGS[first].length)}</span></span>
        <span className="flex gap-12 px-16 pt-10"><Cover song={first} className="mt-2 size-36 rounded-full" /><span><span className="t-16 lh-20 block font-semibold">{SONGS[first].title}</span><span className={`t-13 lh-18 block ${GREY}`}>{SONGS[first].artist} · {SONGS[first].style}, {SONGS[first].year}</span></span></span>
      </button>
      <p style={box(16, 428, 300)} className={`t-15 lh-20 font-semibold ${GREY}`}>More for you</p>
      {rest.map((song, i) => <Row key={song} song={song} y={452 + i * 62} onOpen={onOpen} />)}
    </>
  )
}

function You({ onOpen }: { onOpen: () => void }) {
  const { played } = useMusic()
  const [menu, setMenu] = useState(false)
  return (
    <>
      <Title>You</Title>
      <Round x={406} y={84} label="History" onPress={() => setMenu(!menu)}><I.Dots className="h-4 w-18" /></Round>
      {menu && (
        <GlassCard surface="frosted" tintAmount="tinted" style={box(204, 112, 220)} className="r-28 z-10 rounded-3xl p-6 text-black!">
          <button type="button" disabled={!played.length} onClick={() => { music.forget(); setMenu(false) }} style={{ color: RED }} className={`t-17 r-22 flex h-44 w-full cursor-pointer items-center px-14 active:bg-black/6 disabled:opacity-40 ${FOCUS}`}>Clear history</button>
        </GlassCard>
      )}
      {played.length > 0 ? <p style={box(16, 122, 300)} className={`t-15 lh-20 font-semibold ${GREY}`}>Played today</p> : <p style={box(60, 420, 320)} className={`t-17 lh-22 text-center ${GREY}`}>Songs you play show up here.</p>}
      {played.map((song, i) => <Row key={song} song={song} y={146 + i * 62} onOpen={onOpen} />)}
    </>
  )
}

function Search({ onOpen }: { onOpen: () => void }) {
  const [words, setWords] = useState('')
  const asked = words.trim().toLowerCase()
  const found = SONGS.flatMap((song, i) => (`${song.title} ${song.artist} ${song.style} ${song.year}`.toLowerCase().includes(asked) ? [i] : []))
  return (
    <>
      <GlassCard surface="hybrid" style={box(16, 64, 408, 42)} className="rounded-full text-black!">
        <label className="flex size-full items-center gap-8 px-14"><I.Find className={`size-17 shrink-0 ${GREY}`} />
          {/* (16 px at least: under that a phone zooms the page in when the field is touched.) */}
          <input value={words} onChange={(event) => setWords(event.target.value)} placeholder="Search songs" aria-label="Search songs" className="min-w-0 flex-1 bg-transparent text-[16px] outline-none placeholder:text-[#85858a]" />
        </label>
      </GlassCard>
      {found.map((song, i) => <Row key={song} song={song} y={118 + i * 62} onOpen={onOpen} />)}
      {!found.length && <p style={box(60, 420, 320)} className={`t-17 lh-22 text-center ${GREY}`}>No songs found</p>}
    </>
  )
}

function App({ tab, onView }: { tab: Tab; onView: (view: PhoneView) => void }) {
  const { at, playing } = useMusic()
  const open = () => onView('player')
  const song = SONGS[at]
  return (
    <div className="absolute inset-0 isolate bg-white">
      <div key={tab} className="absolute inset-0 overflow-hidden">
        {tab === 'offline' ? <Offline onOpen={open} onSound={() => onView('sound')} /> : tab === 'home' ? <HomeTab onOpen={open} /> : tab === 'you' ? <You onOpen={open} /> : tab === 'search' ? <Search onOpen={open} /> : (
          <><Title>Following</Title>{SONGS.map(({ artist }, i) => <Row key={artist} song={i} y={118 + i * 62} name={artist} round onOpen={open} />)}</>
        )}
      </div>
      <GlassCard live surface="hybrid" style={box(20.5, 816.5, 399, 48.5)} className="rounded-full text-black!">
        <button type="button" aria-label="Open the player" onClick={open} className={`absolute inset-0 cursor-pointer rounded-full ${FOCUS}`} />
        <span className="pointer-events-none flex size-full items-center pr-10 pl-12"><Cover song={at} className="r-5 size-36" /><span className="ml-10 min-w-0 flex-1"><span className="t-14 lh-17 block truncate font-semibold">{song.title}</span><span className={`t-11.5 lh-14 block truncate ${GREY}`}>{song.artist}</span></span></span>
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} style={box(262, 4, 44, 40)} className={`grid place-items-center ${PRESS}`}>{playing ? <I.Pause className="h-17 w-13" /> : <I.Play className="h-18 w-17" />}</button>
        <button type="button" aria-label="Next song" onClick={() => music.skip(1)} style={box(306, 4, 46, 40)} className={`grid place-items-center ${PRESS}`}><I.Forward className="h-13.5 w-23" /></button>
        <button type="button" aria-label="Stop" onClick={() => { music.pause(); music.seek(0) }} style={box(352, 4, 40, 40)} className={`grid place-items-center ${PRESS}`}><I.Cross className="size-13" /></button>
      </GlassCard>
      <div style={{ ...box(20.5, 872.5, 399, 62), ['--tab-bar-accent' as string]: RED }} className="tabs">
        <GlassTabBar items={TABS} value={tab} onValueChange={onView} aria-label="UTube" live className="w-full!" />
      </div>
    </div>
  )
}

function Sheet({ open, still, onClose }: { open: boolean; still: boolean; onClose: () => void }) {
  const { eq, bands } = useMusic()
  const name = Object.keys(SOUNDS).find((key) => SOUNDS[key].every((v, i) => v === bands[i])) ?? 'Custom'
  return (
    <>
      <div onClick={onClose} className={`absolute inset-0 bg-black ${still ? 'transition-none!' : ''} transition-opacity duration-400 ${open ? 'opacity-20' : 'pointer-events-none opacity-0'}`} />
      <div inert={!open} role="dialog" aria-label="Equalizer" className={`${still ? 'transition-none!' : ''} smooth r-46 absolute top-318.5 left-8 h-629.5 w-424 bg-white transition-[translate,visibility] duration-450 ease-[cubic-bezier(.32,.72,0,1)] motion-reduce:transition-none ${open ? '' : 'invisible translate-y-[110%]'}`}>
        <span aria-hidden className="absolute top-5.5 left-183 h-4 w-58 rounded-full bg-[#c4c4c6]" />
        <p style={box(100, 29.500, 224)} className="t-17 lh-22 text-center font-semibold">Equalizer</p>
        <GlassCard surface="hybrid" style={box(333, 19, 72, 43)} className="rounded-full"><button type="button" onClick={onClose} style={{ color: RED }} className={`t-17 size-full rounded-full font-semibold ${PRESS}`}>Done</button></GlassCard>
        <p style={box(19.5, 81.5, 200)} className="t-17 lh-22 font-semibold">Equalizer</p>
        <div style={box(330, 77, 76, 31)} ref={(el) => el?.querySelector('[role=switch]')?.setAttribute('aria-label', 'Equalizer')} className="flex items-center justify-end"><Switch size="sm" theme="light" label="" checked={eq} color={RED} onChange={(on) => music.equalize({ eq: on })} /></div>
        <p style={box(19.5, 133.5, 200)} className="t-17 lh-22">Sound</p>
        <label style={{ ...box(190, 122, 215, 45), color: RED }} className={`r-10 flex items-center justify-end gap-6 ${AROUND}`}><span className="t-17">{name}</span><I.Choose className="h-13 w-9" />
          <select aria-label="Sound" value={name} onChange={(event) => music.equalize({ eq: true, bands: SOUNDS[event.target.value] })} className="absolute inset-0 size-full cursor-pointer text-[16px] text-black opacity-0">{name === 'Custom' && <option disabled>Custom</option>}{Object.keys(SOUNDS).map((key) => <option key={key}>{key}</option>)}</select>
        </label>
        {BANDS.map((hz, i) => (
          <label key={hz} style={box(19.2 + i * 38.55, 182, 38.5, 226)} className={`t-11 r-10 text-center tabular-nums transition-opacity ${AROUND} ${GREY} ${eq ? '' : 'opacity-55'}`}>
            <span className="lh-15 absolute inset-x-0 top-0">{bands[i] > 0 ? `+${bands[i]}` : bands[i]}</span>
            <span className="absolute top-19.5 left-1/2 h-184 w-5 -translate-x-1/2 rounded-full bg-[#e5e5e7]" />
            <span className="absolute top-111 left-1/2 h-1 w-13 -translate-x-1/2 bg-[#b4b4b8]" />
            <span className="absolute left-1/2 w-5 -translate-x-1/2" style={{ background: RED, top: `calc((111.500 - ${Math.max(0, bands[i]) * 6.7}) * var(--pt))`, height: `calc(${Math.abs(bands[i]) * 6.7} * var(--pt))` }} />
            <span className="absolute left-1/2 size-24 -translate-x-1/2 -translate-y-1/2 rounded-full bg-white shadow-[0_1px_5px_rgb(0_0_0/0.24)]" style={{ top: `calc((111.500 - ${bands[i] * 6.7}) * var(--pt))` }} />
            <span className="lh-15 absolute inset-x-0 bottom-0">{hz < 1000 ? hz : `${hz / 1000}k`}</span>
            <input type="range" min={-12} max={12} step={1} value={bands[i]} aria-label={`${hz} hertz`} onChange={(event) => music.equalize({ eq: true, bands: bands.map((v, n) => (n === i ? Number(event.target.value) : v)) })} className="absolute top-19.5 left-0 m-0 h-184 w-full cursor-pointer touch-none opacity-0 [direction:rtl] [writing-mode:vertical-lr]" />
          </label>
        ))}
        <p style={box(19.5, 411.5, 160)} className={`t-12 lh-16 ${GREY}`}>Low sounds</p><p style={box(244.5, 411.5, 160)} className={`t-12 lh-16 text-right ${GREY}`}>High sounds</p>
        <button type="button" onClick={() => music.equalize({ bands: SOUNDS.Flat })} style={{ ...box(156.5, 443.5, 111.5, 33), background: '#ffd9da', color: RED }} className={`t-17 rounded-full ${PRESS}`}>Reset to flat</button>
        <p style={box(19.5, 492, 388)} className={`t-13 lh-17.4 ${GREY}`}>This works for the music in Offline. iOS doesn’t let apps change the sound of YouTube videos; with AirPods you can use Settings › AirPods › Audio &amp; Routing › Equalizer for those.</p>
      </div>
    </>
  )
}

/** iOS 26's slider: a thin line and a white knob, which turns into clear glass and swells while it is held. */
function Scrubber({ seconds, length }: { seconds: number; length: number }) {
  const [held, setHeld] = useState<number | null>(null)
  const now = held ?? seconds
  const at = Math.min(1, now / length)
  const let_ = () => {
    if (held !== null) music.seek(held)
    setHeld(null)
  }
  return (
    <>
    <span className={`relative block h-36 w-full rounded-full ${AROUND}`}>
      <span aria-hidden className="absolute inset-x-0 top-15.5 h-5 rounded-full bg-[#e5e5e7]" />
      <span aria-hidden className="absolute top-15.5 left-0 h-5 rounded-full" style={{ background: RED, width: `calc(${at} * (100% - 37 * var(--pt)) + ${18 * at + 9} * var(--pt))` }} />
      <span aria-hidden className={`absolute top-6 h-24 w-37 transition-transform duration-300 ease-[cubic-bezier(.2,1.500,.4,1)] ${held === null ? '' : 'scale-140'}`} style={{ left: `calc(${at} * (100% - 37 * var(--pt)))` }}>
        {held === null ? <span className="block size-full rounded-full bg-white shadow-[0_1px_7px_rgb(0_0_0/0.18)]" /> : <GlassCard live surface="clear" adaptive={false} className="size-full rounded-full" />}
      </span>
      <input type="range" aria-label="Place in the song" aria-valuetext={`${clock(held ?? seconds)} of ${clock(length)}`} min={0} max={length} step={0.5} value={held ?? seconds} onPointerDown={() => setHeld(seconds)} onChange={(event) => (held === null ? music.seek(Number(event.target.value)) : setHeld(Number(event.target.value)))} onPointerUp={let_} onPointerCancel={let_} className="absolute inset-0 m-0 size-full cursor-pointer touch-none opacity-0" />
    </span>
    <span className={`t-12 lh-16 absolute top-33 left-0.5 tabular-nums ${GREY}`}>{clock(now)}</span>
    <span className={`t-12 lh-16 absolute top-33 right-0.5 tabular-nums ${GREY}`}>-{clock(length - Math.min(length, Math.floor(now)))}</span>
    </>
  )
}

function Player({ open, sheet, still, onView, back }: { open: boolean; sheet: boolean; still: boolean; onView: (view: PhoneView) => void; back: Tab }) {
  const { at, playing, speed, sleep, eq, shuffle, repeat } = useMusic()
  const seconds = useSeconds()
  const song = SONGS[at]
  const down = useRef(0)
  const foot = (x: number, label: string, on: boolean, act: () => void, icon: ReactNode) => <button type="button" aria-label={label} aria-pressed={on} onClick={act} style={{ ...box(x - 24, 866, 48, 48), color: on ? RED : undefined }} className={`grid place-items-center ${PRESS}`}>{icon}</button>
  return (
    <div inert={!open} className={`absolute inset-0 isolate overflow-hidden bg-white ${still ? 'transition-none!' : ''} transition-[translate,visibility] duration-500 ease-[cubic-bezier(.32,.72,0,1)] motion-reduce:transition-none ${open ? '' : 'invisible translate-y-full'}`}>
      <div inert={sheet} className="absolute inset-0" onPointerDown={(event) => { down.current = (event.target as Element).closest('button,input,[role=slider]') ? NaN : event.clientY }} onPointerUp={(event) => { if (event.clientY - down.current > 70) onView(back) }}>
        {/* From here it is pulled down with a finger. (Elsewhere a finger scrolls the page.) */}
        <span aria-hidden className="absolute inset-x-0 top-0 h-178 touch-none" />
        <button type="button" aria-label="Close the player" onClick={() => onView(back)} style={box(8, 60, 48, 48)} className={`grid place-items-center ${PRESS}`}><I.Down className="h-10 w-18" /></button>
        <p style={box(80, 75, 280)} className={`t-13.5 lh-18 text-center font-semibold ${GREY}`}>{song.style}, {song.year}</p>
        <button type="button" aria-label={`Speed ${speed}`} onClick={music.speed} style={{ ...box(384, 60, 48, 48), color: speed === 1 ? undefined : RED }} className={`t-13 grid place-items-center font-bold ${PRESS}`}>{speed === 1 ? <I.Gauge className="size-20" /> : `${speed}×`}</button>
        <div style={box(32, 180.5, 376, 376)} className={`smooth r-32 overflow-hidden transition-[scale,box-shadow] duration-500 ease-[cubic-bezier(.2,1.400,.4,1)] ${playing ? '' : 'scale-86'}`}><Cover song={at} size={600} className="size-full" /></div>
        <p style={box(20, 630, 400)} className="t-20 lh-25 truncate text-center font-semibold tracking-[-0.01em]">{song.title}</p>
        <p style={box(20, 658, 400)} className={`t-17 lh-22 truncate text-center ${GREY}`}>{song.artist}</p>
        <div style={box(28, 690, 384, 36)} className="flex items-center"><Scrubber seconds={seconds} length={song.length} /></div>
        <button type="button" aria-label="Previous song" onClick={() => music.skip(-1)} style={box(88, 750, 65, 64)} className={`grid place-items-center ${PRESS}`}><I.Back className="h-22 w-38" /></button>
        <button type="button" aria-label={playing ? 'Pause' : 'Play'} onClick={music.toggle} style={box(188, 750, 64, 64)} className={`grid place-items-center ${PRESS}`}>{playing ? <I.Pause className="h-34 w-25.5" /> : <I.Play className="ml-4 h-36 w-33" />}</button>
        <button type="button" aria-label="Next song" onClick={() => music.skip(1)} style={box(286.500, 750, 65, 64)} className={`grid place-items-center ${PRESS}`}><I.Forward className="h-22 w-38" /></button>
        {foot(46, 'Shuffle', shuffle, music.shuffle, <I.Shuffle className="h-18 w-24" />)}
        {foot(133, 'Repeat', repeat, music.repeat, <I.Repeat className="h-18 w-22" />)}
        {foot(220, sleep ? `Sleep timer, ${sleep} minutes` : 'Sleep timer', !!sleep, music.sleep, <><I.Moon className="size-20" />{sleep > 0 && <span className="t-11 absolute top-38 font-semibold">{sleep} min</span>}</>)}
        {foot(307, 'Equalizer', eq, () => onView('sound'), <I.Sliders className="size-18" />)}
        {foot(394, 'Speakers', false, music.speakers, <I.AirPlay className="size-19" />)}
      </div>
      <Sheet open={open && sheet} still={still} onClose={() => onView('player')} />
    </div>
  )
}

// ── The phone ──────────────────────────────────────────────────────────────────

export function IPhone({ view, onView }: { view: PhoneView; onView: (view: PhoneView) => void }) {
  const home = view === 'widget' || view === 'classic'
  const page = useRef<'widget' | 'classic'>('widget')
  const tab = useRef<Tab>('offline')
  if (home) page.current = view
  if (isTab(view)) tab.current = view
  const screen = useRef<HTMLDivElement>(null)
  /** What the app shows. On the way home it goes on showing it: it is put away as it was. */
  const inApp = useRef<PhoneView>('offline')
  if (!home) inApp.current = view
  // The app is there from the first time it is opened. (Its glass costs nothing until then.)
  const [opened, setOpened] = useState(false)
  useEffect(() => {
    if (!home) setOpened(true)
    if (screen.current) followGlass(screen.current)
    // Glass keeps its picture of what is behind it while it stands still itself. So when what lay over it has gone, it is told.
    const again = () => screen.current?.querySelectorAll('[data-glass-host]').forEach((host) => host.dispatchEvent(new Event('glass-measure')))
    const ids = [60, 520, 700].map((ms) => setTimeout(again, ms))
    return () => ids.forEach(clearTimeout)
  }, [view, home])
  const from = useRef<{ x: number; y: number; foot: boolean } | null>(null)
  /** A swipe that ends over a button is not a press of it. */
  const swiped = useRef(false)
  // The keyboard goes along: what had the focus is put away with its screen, and what takes over gets it.
  const inside = useRef(false)
  const was = useRef(view)
  /** Straight from the Home Screen: the player is there as the app opens, and does not come up after it. */
  const wasHome = useRef(home)
  useEffect(() => {
    const before = was.current
    was.current = view
    wasHome.current = home
    const lost = () => { const el = document.activeElement; return !el || el === document.body || !!el.closest('[inert]') }
    if (before === view || !inside.current || !lost()) return
    const name = view === 'sound' ? 'Done' : view === 'player' ? (before === 'sound' ? 'Equalizer' : 'Close the player') : isTab(view) ? (before === 'player' || before === 'sound' ? 'Open the player' : '') : before === 'widget' || before === 'classic' ? 'Play' : 'UTube'
    // (A moment later: what is still coming in cannot take it yet.)
    const id = setTimeout(() => {
      if (!lost()) return
      const all = [...(screen.current?.querySelectorAll<HTMLElement>('button,[role=tab]') ?? [])].filter((el) => !el.closest('[inert]'))
      const next = name ? all.find((el) => (el.ariaLabel ?? el.textContent) === name) : all.find((el) => el.role === 'tab' && el.ariaSelected === 'true')
      next?.focus({ preventScroll: true })
    }, 80)
    return () => clearTimeout(id)
  }, [view, home])
  useEffect(() => {
    const at = (event: FocusEvent) => { inside.current = !!screen.current?.contains(event.target as Node) }
    addEventListener('focusin', at)
    return () => removeEventListener('focusin', at)
  }, [])
  const swipe = (event: PointerEvent<HTMLDivElement>) => {
    const start = from.current
    from.current = null
    if (!start) return
    const x = event.clientX - start.x
    const y = event.clientY - start.y
    swiped.current = Math.hypot(x, y) > 24
    setTimeout(() => { swiped.current = false }, 60)
    if (start.foot && y < -30) onView(page.current)
    else if (home && Math.abs(x) > 40 && Math.abs(x) > Math.abs(y) * 1.5) onView(x < 0 ? 'classic' : 'widget')
  }
  const key = 'absolute bg-linear-to-r from-[#b9bbc0] via-[#e9eaec] to-[#a9abb0]'
  return (
    <div role="group" aria-label="UTube on an iPhone" className="iphone relative h-986 w-470 shrink-0 text-black select-none">
      <span aria-hidden className={`r-2 ${key} top-176 -left-2.5 h-34 w-6`} />
      <span aria-hidden className={`r-2 ${key} top-246 -left-2.5 h-64 w-6`} />
      <span aria-hidden className={`r-2 ${key} top-326 -left-2.5 h-64 w-6`} />
      <span aria-hidden className={`r-2 ${key} top-290 -right-2.5 h-102 w-6`} />
      <div aria-hidden className="r-78 absolute inset-0 bg-[linear-gradient(100deg,#f4f5f6,#c6c8cc_8%,#eceded_20%,#d3d5d8_50%,#f1f2f3_80%,#b7b9be_93%,#e4e5e7)] shadow-[0_2px_3px_rgb(0_0_0/0.12),0_34px_70px_rgb(80_25_10/0.26)]" />
      <div aria-hidden className="r-75 absolute inset-3.5 bg-[#8d8f94]" />
      <div aria-hidden className="r-74 absolute inset-4.5 bg-black" />
      <div
        ref={screen}
        className="r-62 absolute inset-15 isolate overflow-hidden bg-black"
        onPointerDown={(event) => { from.current = (event.target as Element).closest('input,select,[role=tablist]') ? null : { x: event.clientX, y: event.clientY, foot: event.clientY > event.currentTarget.getBoundingClientRect().bottom - 40 } }}
        onPointerUp={swipe}
        onClickCapture={(event) => { if (swiped.current) { event.stopPropagation(); event.preventDefault() } }}
        onKeyDown={(event) => { if (event.key === 'Escape' && !home) { event.stopPropagation(); onView(view === 'sound' ? 'player' : view === 'player' ? tab.current : page.current) } }}
        onPointerCancel={() => { from.current = null }}
      >
        <HomeScreen page={page.current} away={!home} onView={onView} />
        {/* The app opens out of its icon in the dock, and goes back into it. */}
        <div inert={home} onTransitionEnd={() => { if (screen.current) followGlass(screen.current) }} className={`absolute inset-0 origin-[50%_92%] overflow-hidden bg-white ease-[cubic-bezier(.32,.72,0,1)] motion-reduce:transition-none ${home ? 'r-200 invisible scale-15 opacity-0 [transition:scale_.45s,border-radius_.45s,opacity_.12s_.3s,visibility_.45s]' : 'r-62 [transition:scale_.45s,border-radius_.45s,opacity_.1s,visibility_.45s]'}`}>
          {(opened || !home) && <div inert={!isTab(inApp.current)}><App tab={tab.current} onView={onView} /></div>}
          {(opened || !home) && <Player open={!isTab(inApp.current)} sheet={inApp.current === 'sound'} still={wasHome.current} onView={onView} back={tab.current} />}
        </div>
        <Status light={home} />
        <button type="button" aria-label="Go to the Home Screen" tabIndex={home ? -1 : 0} onClick={() => onView(page.current)} className={`absolute bottom-0 left-1/2 z-30 grid h-30 w-300 touch-none -translate-x-1/2 cursor-pointer place-items-end justify-center pb-8 ${FOCUS}`}><span className={`h-5 w-148 rounded-full bg-black transition-opacity ${home ? 'opacity-0' : ''}`} /></button>
      </div>
      {/* The black frame again, over the screen's edge: from below it alone, Chrome sometimes leaves a corner of it out. */}
      <div aria-hidden className="r-74 pointer-events-none absolute inset-4.5 border-[length:calc(10.75*var(--pt))] border-black" />
    </div>
  )
}
