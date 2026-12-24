import { useEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react'
import { flushSync } from 'react-dom'
import { GlassClickWheel, useTurning } from '../components/glass-click-wheel'
import { LiquidInk } from '../components/liquid-ink'
import { GlassAccordion, GlassAccordionContent, GlassAccordionItem, GlassAccordionTrigger } from '../components/liquid-glass/glass-accordion'
import { GlassActionButton } from '../components/liquid-glass/glass-action-button'
import { GlassButton } from '../components/liquid-glass/glass-button'
import { GlassSwap } from '../components/liquid-glass/glass-layer'
import { sweepFrom, sweepPage } from '../components/liquid-glass/glass-sweep'
import { GlassTabs } from '../components/liquid-glass/glass-tabs'
import { CONTACT } from '../contact'
import { Shell } from '../shell'

const songs = [
  { title: 'City Lights', artist: 'Quiet Trio', ground: '#ff3b30', discs: ['#ff9f2e', '#ffd166', '#c40d1e'] },
  { title: 'Morning Light', artist: 'Sample Band', ground: '#ff9d5c', discs: ['#ffe08a', '#ff6f61', '#fff1d0'] },
  { title: 'Paper Planes', artist: 'Demo Artist', ground: '#ff8fc7', discs: ['#7b3ff2', '#ffd3ea', '#ff4f9a'] },
  { title: 'Slow River', artist: 'Demo Artist', ground: '#5fd3cf', discs: ['#1496b0', '#c9f7dc', '#2fb8c4'] },
  { title: 'Warm Rain', artist: 'Quiet Trio', ground: '#9bd48b', discs: ['#2c8c6b', '#f4f3a6', '#5fb878'] },
]

const screens = {
  widget: { label: 'Widget', title: 'Music on your Home Screen', text: 'Pause, skip or set the sleep timer without opening the app.', alt: 'The UTube widget with play buttons and the next songs' },
  classic: { label: 'Classic', title: 'The click wheel is back', text: 'A second widget that looks and works like an old music player.', alt: 'A widget that looks like a classic music player with a wheel' },
  equalizer: { label: 'Sound', title: 'Shape your sound', text: 'A ten band equalizer for your own music.', alt: 'The equalizer with ten sliders' },
  offline: { label: 'Offline', title: 'No internet needed', text: 'Add your own files and they play anywhere.', alt: 'The Offline tab with a list of songs' },
}
type Screen = keyof typeof screens
const names = Object.keys(screens) as Screen[]

const questions = [
  ['How do I add my own music?', 'Open the Offline tab, tap + and choose files from your iPhone. They play without internet.'],
  ['How do I add the widget?', 'Hold an empty place on the Home Screen, tap Edit, then Add Widget, and search for UTube.'],
  ['Does it play with the screen locked?', 'Yes. Start something, then lock the phone. Use the lock screen or the widget to pause or skip.'],
  ['How do I stop the music at night?', 'Tap the moon in the player and choose a time.'],
  ['Do I need an account?', 'No. Signing in to YouTube is optional and only brings in your own playlists and subscriptions.'],
  ['The sound doesn’t start. What can I do?', 'Check the internet connection, then close UTube and open it again. If it still fails, write to us.'],
]

/** The first sleeve's colours, thinned out until words read on them. */
const PALE = ['#fff1ec', '#ffd9cc', '#ffe9c2', '#ffc9cb']

const H2 = 'text-[clamp(32px,4.4vw,52px)] leading-[1.05] font-extrabold tracking-[-0.035em] text-balance'

/** The page's turn: a ring out of the button, in the colours of the first sleeve. Deep, vivid, light, pale. */
const WAVE = { from: 'center' as const, colors: ['#c40d1e', '#ff3b30', '#ff9f2e', '#ffe3a3'] }
const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

/** The sleeve of the song that is on, with the wheel over it. Its shapes turn as the wheel does. */
function Sleeve({ start = 0, onSong, className, wheel, middle, children }: { start?: number; onSong?: (at: number) => void; className: string; wheel: string; middle: [number, number]; children?: ReactNode }) {
  const [at, turning] = useTurning(songs.length, start)
  const [playing, setPlaying] = useState(true)
  useEffect(() => onSong?.(at), [at, onSong])
  const song = songs[at]
  return (
    <div className={`relative isolate flex flex-col items-center justify-between overflow-hidden ${className}`}>
      <LiquidInk colors={[song.ground, ...song.discs]} flowing={playing} turning={turning} middle={middle} calm={0.9} />
      <div className="flex w-full items-start justify-between gap-4">
        <div aria-live="polite">
          <p className="text-[clamp(36px,1.6em,120px)] leading-none font-extrabold tracking-[-0.045em]"><GlassSwap>{song.title}</GlassSwap></p>
          <p className="mt-2.5 text-lg font-medium"><GlassSwap>{song.artist}</GlassSwap></p>
        </div>
        {children}
      </div>
      <div>
        <GlassClickWheel turning={turning} playing={playing} onPlayPause={() => setPlaying(!playing)} className={wheel} />
      </div>
    </div>
  )
}

/** What the page turns into: the player, over the whole screen. */
function Listening({ start, onSong, onDone }: { start: number; onSong: (at: number) => void; onDone: () => void }) {
  const done = useRef<HTMLButtonElement>(null)
  const leave = () => {
    const change = () => flushSync(onDone)
    if (!sweepPage({ ...sweepFrom(done.current!, 'center'), colors: ['#8d8d96', '#c9c9d1', '#ececf0', '#ffffff'], work: Promise.resolve(), change })) change()
  }
  const go = useRef(leave)
  go.current = leave
  useEffect(() => {
    done.current?.focus({ preventScroll: true })
    const key = (event: KeyboardEvent) => { if (event.key === 'Escape') go.current() }
    addEventListener('keydown', key)
    return () => removeEventListener('keydown', key)
  }, [])
  return (
    <main id="main" aria-label="Listening">
      <h1 className="sr-only">Listening</h1>
      <Sleeve start={start} onSong={onSong} className="min-h-svh gap-10 p-6 pb-[max(2.5rem,env(safe-area-inset-bottom))] text-[clamp(28px,5.4vw,72px)] [--wheel:clamp(290px,min(80vw,56svh),460px)] sm:p-10" wheel="size-(--wheel)" middle={[0.5, 0.36]}>
        <GlassButton ref={done} size="lg" material="tinted" className="shrink-0 bg-white font-semibold text-ink" onClick={leave}>Done</GlassButton>
      </Sleeve>
    </main>
  )
}

function Screens() {
  const [at, setAt] = useState<Screen>('widget')
  return (
    <section className="mx-auto mt-24 grid max-w-[70rem] items-center gap-10 px-5 md:mt-36 md:grid-cols-[1.05fr_1fr]">
      <div className="max-md:text-center">
        <h2 className={H2}>{screens[at].title}</h2>
        <p className="mt-5 mb-8 min-h-14 text-xl leading-snug text-soft max-md:mx-auto md:max-w-[26ch]">{screens[at].text}</p>
        <GlassTabs aria-label="What UTube can do" size="lg" value={at} onValueChange={setAt} options={names.map((value) => ({ value, label: screens[value].label }))} />
      </div>
      <div className="relative h-[600px] w-full isolate overflow-hidden rounded-[36px]">
        <LiquidInk colors={PALE} seed={20} gloss={0.5} />
        {names.map((name) => (
          <img key={name} src={`/${name}.jpg`} alt={name === at ? screens[name].alt : ''} aria-hidden={name !== at} width={640} height={1390} loading="lazy" className={`absolute top-12 left-1/2 w-[300px] max-w-[78%] -translate-x-1/2 rounded-[44px] border-8 border-ink transition duration-500 ease-out motion-reduce:transition-opacity ${name === at ? '' : 'translate-y-8 opacity-0 motion-reduce:translate-y-0'}`} />
        ))}
      </div>
    </section>
  )
}

export function Home() {
  const [listening, setListening] = useState(false)
  const [song, setSong] = useState(0)
  if (listening) return <Listening start={song} onSong={setSong} onDone={() => setListening(false)} />
  return (
    <Shell page="support">
      <main id="main">
        <section className="mx-auto grid max-w-[70rem] items-center gap-10 px-5 pt-10 md:grid-cols-[1.05fr_1fr] md:pt-12">
          <div>
            <h1 className="rise text-[clamp(50px,8vw,92px)] leading-[0.96] font-extrabold tracking-[-0.05em]">Listen without noise</h1>
            <p style={{ '--d': '.12s' } as CSSProperties} className="rise mt-6 mb-9 max-w-[28ch] text-xl leading-snug text-soft">A calm music player for iPhone. Press play, lock the phone and listen.</p>
            <div className="flex flex-wrap items-center gap-x-7 gap-y-4">
              <GlassActionButton size="lg" material="tinted" className="bg-red font-semibold text-white" pendingLabel="Tuning in" successLabel="Enjoy" onAction={() => wait(900)} sweep={{ ...WAVE, change: () => { setListening(true); scrollTo({ top: 0, behavior: 'instant' }) } }}>
                Start listening
              </GlassActionButton>
              <a href="#help" className="flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">Get help</a>
            </div>
          </div>
          <Sleeve start={song} onSong={setSong} className="h-[540px] rounded-[36px] p-7 text-[34px] [--wheel:264px] sm:h-[600px] sm:p-9 sm:[--wheel:300px]" wheel="size-(--wheel)" middle={[0.5, 0.31]} />
        </section>

        <Screens />

        <section id="help" className="mx-auto mt-24 max-w-[72.500rem] px-2.5 md:mt-36">
          <div className="relative isolate grid gap-10 overflow-hidden rounded-[40px] px-5 py-12 md:grid-cols-[0.8fr_1.2fr] md:p-16">
            <LiquidInk colors={PALE} seed={47} gloss={0.5} flowing={false} />
            <h2 className={H2}>Questions, answered</h2>
            <GlassAccordion variant="tiles" defaultValue={['0']}>
              {questions.map(([question, answer], i) => (
                <GlassAccordionItem key={question} value={String(i)}>
                  <GlassAccordionTrigger>{question}</GlassAccordionTrigger>
                  <GlassAccordionContent>{answer}</GlassAccordionContent>
                </GlassAccordionItem>
              ))}
            </GlassAccordion>
          </div>
        </section>

        <section id="contact" className="mx-auto mt-5 max-w-[72.5rem] px-2.5">
          <div className="relative isolate flex flex-col items-center overflow-hidden rounded-[40px] px-5 py-16 text-center md:py-24">
          <LiquidInk colors={['#ff3b30', '#ff9f2e', '#ffd166', '#ff6a5e']} seed={8} />
          <h2 className={H2}>Need a hand?</h2>
          <p className="mt-5 mb-8 max-w-[44ch] text-lg leading-snug font-medium">Write to us. Testers can also open TestFlight, choose UTube and tap Send Beta Feedback.</p>
          <GlassActionButton size="lg" material="tinted" className="bg-ink font-semibold text-white" pendingLabel="Copying" successLabel="Copied" errorLabel="Not copied, try again" resetAfter={2400} onAction={() => Promise.all([navigator.clipboard.writeText(CONTACT.slice(7).split('?')[0]), wait(500)])}>
            Copy our email
          </GlassActionButton>
          <a href={CONTACT} className="mt-3 flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">Open your mail app</a>
          </div>
        </section>
      </main>
    </Shell>
  )
}
