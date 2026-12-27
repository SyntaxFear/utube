import { useRef, useState, type CSSProperties } from 'react'
import { useBrowse } from '../browse'
import { Compare } from '../components/compare'
import { Cover } from '../components/cover'
import { Feature, How, featureOf, type FeatureId } from '../components/feature'
import { GetButton } from '../components/get-button'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { IPhone, type PhoneView } from '../components/iphone'
import { GlassSwap } from '../components/liquid-glass/glass-layer'
import { GlassTabs } from '../components/liquid-glass/glass-tabs'
import { LiquidInk } from '../components/liquid-ink'
import { StartButton } from '../components/start-button'
import { features, waiting } from '../features.json'
import { SONGS, music, useMusic } from '../music'
import { H2, PALE, Shell, WIDE } from '../shell'
import { goTo, waveOf } from '../turn'

const IN_APP = { title: 'Everything in one place', text: 'Search, history, speed and sleep timer: tap around, it all works.' }
const views: Record<string, { label: string; title: string; text: string; id: FeatureId }> = {
  widget: { label: 'Widget', id: 'widget', title: 'Music on your Home Screen', text: 'Pause, skip or set the sleep timer without opening the app. Try it: this iPhone works.' },
  classic: { label: 'Classic', id: 'classic', title: 'The click wheel is back', text: 'A second widget that looks and works like an old music player.' },
  sound: { label: 'Sound', id: 'equalizer', title: 'Shape your sound', text: 'A ten-band equalizer for your own music. Move a slider and listen.' },
  offline: { label: 'Offline', id: 'offline', title: 'No internet needed', text: 'Add your own files and they play anywhere.' },
}
const tabs: PhoneView[] = ['widget', 'classic', 'sound', 'offline']


/** The first screen: what it is, the button that starts the music, and the sleeve with its wheel. */
function Hero() {
  const { at, playing } = useMusic()
  const [picked, turning] = useBrowse()
  const song = SONGS[picked]
  const here = picked === at
  const press = () => (here ? music.toggle() : void music.play(picked))
  const card = useRef<HTMLDivElement>(null)
  return (
    <section className="mx-auto grid max-w-[calc(var(--k)*70rem)] items-center gap-x-5 gap-y-10 px-5 pt-10 md:grid-cols-2 md:pt-12 low:gap-y-6 low:pt-4!">
      <div>
        <h1 tabIndex={-1} className="rise outline-none text-[clamp(50px,8vw,calc(var(--k)*5.75rem))] leading-[0.96] font-extrabold tracking-[-0.05em] md:max-w-[7ch] low:text-[2.75rem]!">Listen without noise</h1>
        <p style={{ '--d': '.12s' } as CSSProperties} className="rise mt-6 mb-9 max-w-[32ch] text-[calc(var(--k)*1.25rem)] leading-snug text-pretty text-soft low:mt-3 low:mb-5 low:text-[1.0625rem]">YouTube and your own music on your iPhone. Without ads, and it plays on when you lock the phone.</p>
        <div className="flex flex-wrap items-center gap-3">
          <GetButton />
          <StartButton className="bg-panel text-ink" />
        </div>
        <p className="mt-5 text-[calc(var(--k)*1rem)] text-soft low:mt-3">Free. For iPhones with iOS 26.1 or later.</p>
      </div>
      <div ref={card} className="relative isolate flex h-[calc(var(--k)*33.75rem)] flex-col items-center justify-between overflow-hidden rounded-[calc(var(--k)*2.25rem)] p-7 [--wheel:calc(var(--k)*16.5rem)] max-md:-mx-2.5 sm:h-[calc(var(--k)*37.5rem)] sm:p-9 sm:[--wheel:calc(var(--k)*18.75rem)] low:h-[max(15.5rem,calc(100svh-6rem))]! low:flex-row! low:p-6! low:[--wheel:min(50svh,14rem)]!">
        <LiquidInk legible colors={song.colors} turning={turning} middle={[0.5, 0.31]} calm={0.9} />
        <Cover song={picked} size={300} className="absolute top-7 right-7 size-[calc(var(--k)*5.75rem)] rounded-[calc(var(--k)*1.25rem)] shadow-[0_10px_26px_rgb(0_0_0/0.2)] sm:top-9 sm:right-9 sm:size-[calc(var(--k)*6.75rem)] low:top-auto! low:right-auto! low:bottom-6 low:left-6 low:size-14! low:rounded-xl!" />
        <div className="w-full pr-[calc(var(--k)*6.75rem)] sm:pr-[calc(var(--k)*8.125rem)] low:self-start low:pr-3!" aria-live="polite">
          <p className="text-[clamp(30px,3.6vw,calc(var(--k)*2.625rem))] leading-none font-extrabold tracking-[-0.045em] text-balance low:text-[1.375rem]!"><GlassSwap>{song.title}</GlassSwap></p>
          <p className="mt-2.5 text-[calc(var(--k)*1.125rem)] leading-snug font-medium low:text-base!"><GlassSwap>{song.artist}</GlassSwap></p>
          <p className="flex items-center gap-2 text-[calc(var(--k)*1rem)] font-medium text-ink/75">
            <span><GlassSwap>{`${song.style}, ${song.year}`}</GlassSwap></span>
            {playing && here && <span role="img" aria-label="Playing" className="beat"><i /><i /><i /></span>}
          </p>
        </div>
        <GlassClickWheel
          turning={turning}
          playing={playing && here}
          onPlayPause={press}
          onCentre={press}
          centre={playing && here ? 'Pause' : `Play ${song.title}`}
          onMenu={() => goTo(card.current!.querySelector('[aria-label="Click wheel"] button')!, { listening: true, list: true }, waveOf(picked))}
          menu="List of songs"
          onSkip={(by) => (playing ? music.skip(by) : turning.step(by))}
          className="size-(--wheel) shrink-0"
        />
      </div>
    </section>
  )
}

function Screens() {
  const [view, setView] = useState<PhoneView>('widget')
  const phone = useRef<HTMLDivElement>(null)
  const { eq } = useMusic()
  const choose = (next: PhoneView) => {
    setView(next)
    if (next === 'sound' && !eq) music.equalize({ eq: true })
    // Where the phone is hardly in the window (a small screen), what was asked for is brought into it.
    const { top, bottom, height } = phone.current!.getBoundingClientRect()
    const bar = 72
    if (Math.min(bottom, innerHeight) - Math.max(top, bar) < 0.45 * Math.min(height, innerHeight - bar)) scrollBy({ top: top - (innerWidth >= 1024 || (innerWidth >= 740 && innerHeight <= 540) ? bar + 8 : 136), behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth' })
  }
  return (
    <section id="iphone" className="mx-auto mt-24 flex max-w-[calc(var(--k)*70rem)] flex-col gap-8 px-5 md:mt-36 lg:grid lg:grid-cols-2 lg:items-center lg:gap-5 min-[740px]:low:grid min-[740px]:low:grid-cols-[1fr_auto] min-[740px]:low:items-start">
      {/* On a small screen the tabs stay under the bar while the phone goes by; beside it, the words and the tabs do. */}
      <div className="max-lg:contents min-[740px]:low:sticky min-[740px]:low:top-20 min-[740px]:low:block!">
        {/* All the texts lie in one place, the longest of them giving it its height: the page does not move when one takes over from another. */}
        <div className="grid max-lg:text-center lg:mb-8 min-[740px]:low:mb-5 min-[740px]:low:text-start!" aria-live="polite">
          {[...Object.values(views), IN_APP].map((words) => {
            const shown = words === (views[view] ?? IN_APP)
            return (
              <div key={words.title} aria-hidden={!shown} className={`[grid-area:1/1] flex flex-col justify-end transition-[opacity,translate] duration-300 ease-out motion-reduce:transition-none max-lg:justify-start ${shown ? '' : 'invisible translate-y-2 opacity-0'}`}>
                <h2 className={`${H2} low:text-[1.75rem]!`}>{words.title}</h2>
                <p className="mt-5 text-[calc(var(--k)*1.25rem)] leading-snug text-balance text-soft max-lg:mx-auto max-lg:max-w-[32ch] lg:max-w-[28ch] low:mt-3 low:text-base! min-[740px]:low:mx-0!">{words.text}</p>
                {'id' in words && <How steps={featureOf(words.id as FeatureId).how} className="mt-5 max-lg:justify-center low:hidden! [&>span:not(.sr-only)]:bg-panel" />}
              </div>
            )
          })}
        </div>
        <div className="z-10 flex max-lg:sticky max-lg:top-[4.25rem] max-lg:justify-center min-[740px]:low:static! min-[740px]:low:justify-start!">
          <GlassTabs aria-label="What UTube can do" size="lg" className="max-[359px]:[&_button]:px-2.5!" value={view in views ? view : null} onValueChange={choose} options={tabs.map((value) => ({ value, label: views[value].label }))} />
        </div>
      </div>
      <div ref={phone} className="relative isolate flex justify-center overflow-hidden rounded-[calc(var(--k)*2.25rem)] py-10 max-md:-mx-2.5 md:py-12 low:px-6 low:py-6!">
        <LiquidInk colors={PALE} seed={20} gloss={0.5} />
        <IPhone view={view} onView={setView} />
      </div>
    </section>
  )
}

const parts: { title: string; ids: FeatureId[] }[] = [
  { title: 'Made for listening', ids: ['locked', 'skipped', 'auto', 'offline', 'car', 'sleep'] },
  { title: 'You decide what you see', ids: ['block', 'rules', 'groups', 'keep'] },
]
const small = [
  'Captions', 'Picture quality', 'Speed from 0.5× to 2×', 'Full screen', 'Live streams', 'Up next, in your order', 'Goes on where you stopped', 'Search, channels and playlists', 'Comments to read',
  'Tap twice for 10 seconds', 'Hold for double speed', 'Shuffle and repeat', 'Dark mode', 'Large text and VoiceOver', 'History only on your iPhone', 'Works without an account', 'Sign in for your playlists, likes and subscriptions',
]
const steps = [
  ['Install TestFlight', 'Apple’s free app for test versions.'],
  ['Open the UTube link', 'Press the button on your iPhone.'],
  ['Tap Accept, then Install', 'Now it is on your Home Screen.'],
]

/** The last part: the app itself. */
function Get() {
  const { at } = useMusic()
  return (
    <section id="get" className={`mt-24 md:mt-36 ${WIDE}`}>
      <div className="relative isolate grid items-center gap-x-10 gap-y-12 overflow-hidden rounded-[calc(var(--k)*2.5rem)] px-7 py-14 md:p-14 lg:grid-cols-[1fr_1.1fr]">
        <LiquidInk legible colors={SONGS[at].colors} seed={8} />
        <div>
          <h2 className="text-[clamp(48px,7vw,calc(var(--k)*5.75rem))] leading-[0.96] font-extrabold tracking-[-0.055em]">Just press play</h2>
          <p className="mt-6 mb-9 max-w-[36ch] text-[calc(var(--k)*1.25rem)] leading-snug font-medium text-pretty">Free, for iPhones with iOS 26.1 or later. UTube is shared as a test version through Apple’s TestFlight.</p>
          <GetButton className="bg-ink text-white" />
        </div>
        <div className="flex gap-8 rounded-[calc(var(--k)*2rem)] bg-white/70 p-7 max-sm:flex-col">
          <ol className="grid grow gap-6">
            {steps.map(([title, text], i) => (
              <li key={title} className="flex gap-4">
                <span aria-hidden className="grid size-8 shrink-0 place-items-center rounded-full bg-ink text-sm font-bold text-white">{i + 1}</span>
                <span className="text-[calc(var(--k)*1rem)] leading-snug"><strong className="mb-1 block pt-1 text-[calc(var(--k)*1.125rem)] leading-tight font-bold">{title}</strong>{text}</span>
              </li>
            ))}
          </ol>
          {/* (A phone cannot scan itself.) */}
          <figure className="hidden w-[calc(var(--k)*7.5rem)] shrink-0 self-center text-center text-sm leading-snug font-medium md:pointer-fine:block">
            <img src="/app/get.svg" alt="Code that opens UTube on TestFlight" width={120} height={120} className="mb-3 w-full" />
            <figcaption>Or point the iPhone’s camera here</figcaption>
          </figure>
        </div>
      </div>
      {/* (Only while a feature is marked `"new": true` in features.json.) */}
      {features.some((feature) => 'new' in feature) && <p className="mx-auto mt-6 max-w-[62ch] px-5 text-center text-[calc(var(--k)*1rem)] leading-snug text-balance text-soft">What is marked “New in version {waiting}” reaches TestFlight as soon as Apple has checked it.</p>}
    </section>
  )
}

export function Home() {
  return (
    <Shell page="index">
      <main id="main">
        <Hero />
        <Screens />
        {parts.map(({ title, ids }, i) => (
          <section key={title} id={i ? undefined : 'features'} className={`mt-24 md:mt-36 ${WIDE}`}>
            <h2 className={`${H2} mb-10 px-2.5 text-center`}>{title}</h2>
            <div className="grid gap-5 md:grid-cols-2">{ids.map((id) => <Feature key={id} id={id} />)}</div>
          </section>
        ))}
        <section className={`mt-5 ${WIDE}`}>
          <div className="relative isolate overflow-hidden rounded-[calc(var(--k)*2.25rem)] px-7 py-10 md:p-14">
            <LiquidInk colors={PALE} seed={33} gloss={0.5} />
            <h3 className="text-[clamp(30px,3.4vw,calc(var(--k)*2.625rem))] leading-[1.02] font-extrabold tracking-[-0.035em]">And the small things</h3>
            <ul className="mt-7 flex flex-wrap gap-2 text-[calc(var(--k)*1.0625rem)] leading-tight font-medium">
              {small.map((thing) => <li key={thing} className="rounded-full bg-white/75 px-4 py-2.5">{thing}</li>)}
            </ul>
          </div>
        </section>
        <Compare />
        <Get />
      </main>
    </Shell>
  )
}
