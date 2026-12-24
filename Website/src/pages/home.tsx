import { useState } from 'react'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { GlassAccordion, GlassAccordionContent, GlassAccordionItem, GlassAccordionTrigger } from '../components/liquid-glass/glass-accordion'
import { GlassButton } from '../components/liquid-glass/glass-button'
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

const H2 = 'text-[clamp(32px,4.4vw,52px)] leading-[1.05] font-extrabold tracking-[-0.035em] text-balance'

function Player() {
  const [at, setAt] = useState(0)
  const [playing, setPlaying] = useState(true)
  const song = songs[at]
  return (
    <div data-playing={playing || undefined} className="relative isolate flex h-[540px] flex-col items-center justify-between overflow-hidden rounded-[36px] p-7 transition-colors duration-700 sm:h-[600px] sm:p-9" style={{ backgroundColor: song.ground }}>
      <div aria-hidden className="absolute inset-0 -z-10">
        <span className="disc -bottom-[18%] -left-[22%] size-[78%]" style={{ background: song.discs[0] }} />
        <span className="disc top-[34%] -right-[20%] size-[62%]" style={{ background: song.discs[1] }} />
        <span className="disc bottom-[-6%] left-[38%] size-[34%]" style={{ background: song.discs[2] }} />
      </div>
      <div className="w-full" aria-live="polite">
        <p className="text-[clamp(34px,4.6vw,54px)] leading-none font-extrabold tracking-[-0.04em]">{song.title}</p>
        <p className="mt-2.5 text-lg font-medium">{song.artist}</p>
      </div>
      <GlassClickWheel playing={playing} onPlayPause={() => setPlaying(!playing)} onMenu={() => setAt(0)} onStep={(by) => setAt((now) => (now + by + songs.length) % songs.length)} />
    </div>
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
      <div className="relative h-[600px] w-full overflow-hidden rounded-[36px] bg-panel">
        {names.map((name) => (
          <img key={name} src={`/${name}.jpg`} alt={name === at ? screens[name].alt : ''} aria-hidden={name !== at} width={640} height={1390} loading="lazy" className={`absolute top-12 left-1/2 w-[300px] max-w-[78%] -translate-x-1/2 rounded-[44px] border-8 border-ink transition duration-500 ease-out motion-reduce:transition-opacity ${name === at ? '' : 'translate-y-8 opacity-0 motion-reduce:translate-y-0'}`} />
        ))}
      </div>
    </section>
  )
}

export function Home() {
  return (
    <Shell page="support">
      <main id="main">
        <section className="mx-auto grid max-w-[70rem] items-center gap-10 px-5 pt-10 md:grid-cols-[1.05fr_1fr] md:pt-12">
          <div>
            <h1 className="text-[clamp(50px,8vw,92px)] leading-[0.96] font-extrabold tracking-[-0.05em]">Listen without noise</h1>
            <p className="mt-6 mb-9 max-w-[28ch] text-xl leading-snug text-soft">A calm music player for iPhone. Press play, lock the phone and listen.</p>
            <GlassButton asChild material="tinted" size="xl" className="bg-red font-semibold text-white">
              <a href="#help">Get help</a>
            </GlassButton>
          </div>
          <Player />
        </section>

        <Screens />

        <section id="help" className="mx-auto mt-24 max-w-[72.500rem] px-2.5 md:mt-36">
          <div className="grid gap-10 rounded-[40px] bg-panel px-5 py-12 md:grid-cols-[0.8fr_1.2fr] md:p-16">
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

        <section id="contact" className="mx-auto mt-24 flex max-w-[70rem] flex-col items-center px-5 text-center md:mt-36">
          <h2 className={H2}>Need a hand?</h2>
          <p className="mt-5 mb-8 max-w-[44ch] text-lg leading-snug text-soft">Write to us. Testers can also open TestFlight, choose UTube and tap Send Beta Feedback.</p>
          <GlassButton asChild material="tinted" size="xl" className="bg-ink font-semibold text-white">
            <a href={CONTACT}>Send an email</a>
          </GlassButton>
        </section>
      </main>
    </Shell>
  )
}
