import { useRef, useState, type CSSProperties } from 'react'
import { useBrowse } from '../browse'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { GlassAccordion, GlassAccordionContent, GlassAccordionItem, GlassAccordionTrigger } from '../components/liquid-glass/glass-accordion'
import { GlassActionButton } from '../components/liquid-glass/glass-action-button'
import { GlassSwap } from '../components/liquid-glass/glass-layer'
import { GlassTabs } from '../components/liquid-glass/glass-tabs'
import { LiquidInk } from '../components/liquid-ink'
import { IPhone, type PhoneView } from '../components/iphone'
import { CONTACT } from '../contact'
import { SONGS, music, useMusic } from '../music'
import { Shell } from '../shell'
import { goTo, waveOf } from '../turn'

const IN_APP = { title: 'Everything in one place', text: 'Search, history, speed and sleep timer: tap around, it all works.' }
const views: Record<string, { label: string; title: string; text: string }> = {
  widget: { label: 'Widget', title: 'Music on your Home Screen', text: 'Pause, skip or set the sleep timer without opening the app. Try it: this iPhone works.' },
  classic: { label: 'Classic', title: 'The click wheel is back', text: 'A second widget that looks and works like an old music player.' },
  sound: { label: 'Sound', title: 'Shape your sound', text: 'A ten band equalizer for your own music. Move a slider and listen.' },
  offline: { label: 'Offline', title: 'No internet needed', text: 'Add your own files and they play anywhere.' },
}
const tabs: PhoneView[] = ['widget', 'classic', 'sound', 'offline']

const questions = [
  ['How do I add my own music?', 'Open the Offline tab, tap + and choose files from your iPhone. They play without internet.'],
  ['How do I add the widget?', 'Hold an empty place on the Home Screen, tap Edit, then Add Widget, and search for UTube.'],
  ['Does it play with the screen locked?', 'Yes. Start something, then lock the phone. Use the lock screen or the widget to pause or skip.'],
  ['How do I stop the music at night?', 'Tap the moon in the player and choose a time.'],
  ['Do I need an account?', 'No. Signing in to YouTube is optional and only brings in your own playlists and subscriptions.'],
  ['The sound doesn’t start. What can I do?', 'Check the internet connection, then close UTube and open it again. If it still fails, write to us.'],
]

/** What the recordings are, and who made them free. */
const credits = [
  ['Spring, from The Four Seasons', 'John Harrison and the Wichita State University Chamber Players', 'CC BY-SA 3.0', 'https://creativecommons.org/licenses/by-sa/3.0/'],
  ['The Entertainer', 'Kevin MacLeod (incompetech.com)', 'CC BY 4.0', 'https://creativecommons.org/licenses/by/4.0/'],
  ['Nocturne Op. 9 No. 2', 'Musopen', 'public domain'],
  ['In the Hall of the Mountain King', 'Musopen', 'public domain'],
  ['St. Louis Blues', 'Bessie Smith with Louis Armstrong, 1925', 'public domain'],
  ['’O sole mio', 'Enrico Caruso, 1916', 'public domain'],
  ['Rhapsody in Blue, first part', 'Paul Whiteman’s orchestra with George Gershwin, 1924', 'public domain'],
  ['El choclo', 'The Peerless Orchestra, 1914', 'public domain'],
  ['The Blue Danube', 'The Philadelphia Orchestra with Leopold Stokowski, 1919', 'public domain'],
  ['The Stars and Stripes Forever', 'Sousa’s Band, 1908', 'public domain'],
]

/** The first sleeve's colours, thinned out until words read on them. */
const PALE = ['#fff1ec', '#ffd9cc', '#ffe9c2', '#ffc9cb']
const H2 = 'text-[clamp(32px,4.4vw,52px)] leading-[1.05] font-extrabold tracking-[-0.035em] text-balance'
const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

/** The first screen: what it is, the button that starts the music, and the sleeve with its wheel. */
function Hero() {
  const { at, playing } = useMusic()
  const [picked, turning] = useBrowse()
  const start = useRef<HTMLDivElement>(null)
  const [run, setRun] = useState(0)
  const song = SONGS[picked]
  const here = picked === at
  const press = () => (here ? music.toggle() : void music.play(picked))
  const listen = () => goTo(start.current!.querySelector('button')!, { listening: true }, waveOf(picked))
  return (
    <section className="mx-auto grid max-w-[70rem] items-center gap-10 px-5 pt-10 md:grid-cols-[1.05fr_1fr] md:pt-12">
      <div>
        <h1 className="rise text-[clamp(50px,8vw,92px)] leading-[0.96] font-extrabold tracking-[-0.05em]">Listen without noise</h1>
        <p style={{ '--d': '.12s' } as CSSProperties} className="rise mt-6 mb-9 max-w-[28ch] text-xl leading-snug text-soft">A calm music player for iPhone. Press play, lock the phone and listen.</p>
        <div ref={start} className="flex flex-wrap items-center gap-x-7 gap-y-4">
          <GlassActionButton
            size="lg"
            material="tinted"
            className="bg-red font-semibold text-white"
            pendingLabel="Tuning in"
            successLabel="Enjoy"
            resetKey={run}
            // (The music is asked for in the press itself: later, a phone would not let it sound.)
            onAction={async () => {
              await Promise.all([Promise.race([music.play(picked), wait(5000)]), wait(800)])
              // The check is seen first, then the page turns.
              setTimeout(listen, 420)
              setTimeout(() => setRun((n) => n + 1), 6000)
            }}
          >
            Start listening
          </GlassActionButton>
          <a href="#help" className="flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">Get help</a>
        </div>
      </div>
      <div className="relative isolate flex h-[540px] flex-col items-center justify-between overflow-hidden rounded-[36px] p-7 [--wheel:264px] sm:h-[600px] sm:p-9 sm:[--wheel:300px]">
        <LiquidInk colors={song.colors} turning={turning} middle={[0.5, 0.31]} calm={0.9} />
        <div className="w-full" aria-live="polite">
          <p className="text-[clamp(36px,4.200vw,50px)] leading-none font-extrabold tracking-[-0.045em]"><GlassSwap>{song.title}</GlassSwap></p>
          <p className="mt-2.5 text-lg font-medium"><GlassSwap>{`${song.artist}, ${song.year}`}</GlassSwap></p>
          <p className="font-medium text-ink/75"><GlassSwap>{song.style}</GlassSwap></p>
        </div>
        <GlassClickWheel
          turning={turning}
          playing={playing && here}
          onPlayPause={press}
          onCentre={press}
          centre={playing && here ? 'Pause' : `Play ${song.title}`}
          onMenu={() => turning.to(0)}
          menu="Back to the first song"
          onSkip={(by) => (playing ? music.skip(by) : turning.step(by))}
          className="size-(--wheel)"
        />
      </div>
    </section>
  )
}

function Screens() {
  const [view, setView] = useState<PhoneView>('widget')
  return (
    <section className="mx-auto mt-24 grid max-w-[70rem] items-center gap-10 px-5 md:mt-36 md:grid-cols-[1fr_1.1fr]">
      <div className="max-md:text-center">
        <h2 className={H2}>{(views[view] ?? IN_APP).title}</h2>
        <p className="mt-5 mb-8 min-h-20 text-xl leading-snug text-soft max-md:mx-auto md:max-w-[26ch]">{(views[view] ?? IN_APP).text}</p>
        <GlassTabs aria-label="What UTube can do" size="lg" value={view in views ? view : null} onValueChange={setView} options={tabs.map((value) => ({ value, label: views[value].label }))} />
      </div>
      <div className="relative isolate flex justify-center overflow-hidden rounded-[36px] py-10 max-md:-mx-2.5 md:py-12">
        <LiquidInk colors={PALE} seed={20} gloss={0.5} />
        <IPhone view={view} onView={setView} />
      </div>
    </section>
  )
}

export function Home() {
  return (
    <Shell page="index">
      <main id="main">
        <Hero />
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

        <section id="contact" className="mx-auto mt-5 max-w-[72.500rem] px-2.5">
          <div className="relative isolate flex flex-col items-center overflow-hidden rounded-[40px] px-5 py-16 text-center md:py-24">
            <LiquidInk colors={['#ff5a45', '#ff9f2e', '#ffd166', '#ff7a5e']} seed={8} />
            <h2 className={H2}>Need a hand?</h2>
            <p className="mt-5 mb-8 max-w-[44ch] text-lg leading-snug font-medium">Write to us. Testers can also open TestFlight, choose UTube and tap Send Beta Feedback.</p>
            <GlassActionButton size="lg" material="tinted" className="bg-ink font-semibold text-white" pendingLabel="Copying" successLabel="Copied" errorLabel="Not copied, try again" resetAfter={2400} onAction={() => Promise.all([navigator.clipboard.writeText(CONTACT.slice(7).split('?')[0]), wait(500)])}>
              Copy our email
            </GlassActionButton>
            <a href={CONTACT} className="mt-3 flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">Open your mail app</a>
          </div>
        </section>

        <details className="mx-auto mt-10 max-w-[70rem] px-5 text-sm text-soft">
          <summary className="inline-flex min-h-11 cursor-pointer items-center font-semibold text-ink">About the music on this page</summary>
          <ul className="mt-1 grid gap-x-10 gap-y-2 md:grid-cols-2">
            {credits.map(([title, who, licence, link]) => (
              <li key={title}>{title}: {who}. {link ? <a href={link} className="underline underline-offset-3">{licence}</a> : licence}</li>
            ))}
          </ul>
          <p className="mt-3">The recordings were made equally loud, and some had silence cut from their ends.</p>
        </details>
      </main>
    </Shell>
  )
}
