import { useState, type CSSProperties } from 'react'
import { useBrowse } from '../browse'
import { Cover } from '../components/cover'
import { GlassClickWheel } from '../components/glass-click-wheel'
import { IPhone, type PhoneView } from '../components/iphone'
import { GlassSwap } from '../components/liquid-glass/glass-layer'
import { GlassTabs } from '../components/liquid-glass/glass-tabs'
import { LiquidInk } from '../components/liquid-ink'
import { StartButton } from '../components/start-button'
import { SONGS, music, useMusic } from '../music'
import { H2, PALE, Shell } from '../shell'

const IN_APP = { title: 'Everything in one place', text: 'Search, history, speed and sleep timer: tap around, it all works.' }
const views: Record<string, { label: string; title: string; text: string }> = {
  widget: { label: 'Widget', title: 'Music on your Home Screen', text: 'Pause, skip or set the sleep timer without opening the app. Try it: this iPhone works.' },
  classic: { label: 'Classic', title: 'The click wheel is back', text: 'A second widget that looks and works like an old music player.' },
  sound: { label: 'Sound', title: 'Shape your sound', text: 'A ten band equalizer for your own music. Move a slider and listen.' },
  offline: { label: 'Offline', title: 'No internet needed', text: 'Add your own files and they play anywhere.' },
}
const tabs: PhoneView[] = ['widget', 'classic', 'sound', 'offline']


/** The first screen: what it is, the button that starts the music, and the sleeve with its wheel. */
function Hero() {
  const { at, playing } = useMusic()
  const [picked, turning] = useBrowse()
  const song = SONGS[picked]
  const here = picked === at
  const press = () => (here ? music.toggle() : void music.play(picked))
  return (
    <section className="mx-auto grid max-w-[calc(var(--k)*70rem)] items-center gap-10 px-5 pt-10 md:grid-cols-[1.05fr_1fr] md:pt-12">
      <div>
        <h1 className="rise md:max-w-[7ch] text-[clamp(50px,8vw,calc(var(--k)*5.75rem))] leading-[0.96] font-extrabold tracking-[-0.05em]">Listen without noise</h1>
        <p style={{ '--d': '.12s' } as CSSProperties} className="rise mt-6 mb-9 max-w-[28ch] text-[calc(var(--k)*1.25rem)] leading-snug text-soft">A calm music player for iPhone. Press play, lock the phone and listen.</p>
        <div className="flex flex-wrap items-center gap-x-7 gap-y-4">
          <StartButton song={picked} />
          <a href="#iphone" className="flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">See it on iPhone</a>
        </div>
      </div>
      <div className="relative isolate flex h-[calc(var(--k)*33.75rem)] flex-col items-center justify-between overflow-hidden rounded-[calc(var(--k)*2.25rem)] p-7 [--wheel:calc(var(--k)*16.5rem)] sm:h-[calc(var(--k)*37.5rem)] sm:p-9 sm:[--wheel:calc(var(--k)*18.75rem)]">
        <LiquidInk legible colors={song.colors} turning={turning} middle={[0.5, 0.31]} calm={0.9} />
        <Cover song={picked} size={300} className="absolute top-7 right-7 size-[calc(var(--k)*5.75rem)] rounded-[calc(var(--k)*1.25rem)] shadow-[0_10px_26px_rgb(0_0_0/0.2)] sm:top-9 sm:right-9 sm:size-[calc(var(--k)*6.75rem)]" />
        <div className="w-full pr-[calc(var(--k)*6.75rem)] sm:pr-[calc(var(--k)*8.125rem)]" aria-live="polite">
          <p className="text-[clamp(30px,3.6vw,calc(var(--k)*2.625rem))] leading-none text-balance font-extrabold tracking-[-0.045em]"><GlassSwap>{song.title}</GlassSwap></p>
          <p className="mt-2.5 text-[calc(var(--k)*1.125rem)] font-medium"><GlassSwap>{`${song.artist}, ${song.year}`}</GlassSwap></p>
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
    <section id="iphone" className="mx-auto mt-24 grid max-w-[calc(var(--k)*70rem)] items-center gap-10 px-5 md:mt-36 lg:grid-cols-[1fr_1.1fr]">
      <div className="max-lg:text-center">
        {/* All the texts lie in one place, the longest of them giving it its height: the page does not move when one takes over from another. */}
        <div className="mb-8 grid" aria-live="polite">
          {[...Object.values(views), IN_APP].map((words) => {
            const shown = words === (views[view] ?? IN_APP)
            return (
              <div key={words.title} aria-hidden={!shown} className={`[grid-area:1/1] flex flex-col justify-end transition-[opacity,translate] duration-300 ease-out max-lg:justify-start motion-reduce:transition-none ${shown ? '' : 'invisible translate-y-2 opacity-0'}`}>
                <h2 className={H2}>{words.title}</h2>
                <p className="mt-5 text-[calc(var(--k)*1.25rem)] leading-snug text-soft max-lg:mx-auto max-lg:max-w-[32ch] lg:max-w-[26ch]">{words.text}</p>
              </div>
            )
          })}
        </div>
        <GlassTabs aria-label="What UTube can do" size="lg" className="max-[359px]:[&_button]:px-2.5!" value={view in views ? view : null} onValueChange={setView} options={tabs.map((value) => ({ value, label: views[value].label }))} />
      </div>
      <div className="relative isolate flex justify-center overflow-hidden rounded-[calc(var(--k)*2.25rem)] py-10 max-lg:-mx-2.5 md:py-12">
        <LiquidInk colors={PALE} seed={20} gloss={0.5} />
        <IPhone view={view} onView={setView} />
      </div>
    </section>
  )
}

const features = [
  { title: 'Lock the phone. It plays on.', text: 'The next song too, from the lock screen or the widget.', song: 2 },
  { title: 'Falls asleep with you', text: 'The sleep timer stops the music by itself.', song: 8 },
  { title: 'Sounds the way you like', text: 'Ten bands to shape your own music.', song: 6 },
  { title: 'No signal, no problem', text: 'Your own files play without internet.', song: 5 },
]

export function Home() {
  const { at } = useMusic()
  return (
    <Shell page="index">
      <main id="main">
        <Hero />
        <Screens />

        <section className="mx-auto mt-24 max-w-[calc(var(--k)*72.5rem)] px-2.5 md:mt-36">
          <h2 className={`${H2} mb-10 px-2.5 text-center`}>Made for listening</h2>
          <div className="grid gap-5 md:grid-cols-2">
            {features.map(({ title, text, song }, i) => (
              <div key={title} className="relative isolate flex min-h-[calc(var(--k)*18.75rem)] flex-col justify-end overflow-hidden rounded-[calc(var(--k)*2.25rem)] p-7 md:min-h-[calc(var(--k)*22.5rem)] md:p-9">
                <LiquidInk legible colors={SONGS[song].colors} seed={60 + i * 13} />
                <h3 className="max-w-[15ch] text-[clamp(30px,3.6vw,calc(var(--k)*2.75rem))] text-balance leading-[1.02] font-extrabold tracking-[-0.035em]">{title}</h3>
                <p className="mt-3 text-[calc(var(--k)*1.125rem)] leading-snug font-medium">{text}</p>
              </div>
            ))}
          </div>
        </section>

        <section className="mx-auto mt-5 max-w-[calc(var(--k)*72.5rem)] px-2.5">
          <div className="relative isolate flex flex-col items-center overflow-hidden rounded-[calc(var(--k)*2.5rem)] px-5 py-24 text-center md:py-32">
            <LiquidInk legible colors={SONGS[at].colors} seed={8} />
            <h2 className="text-[clamp(48px,9vw,calc(var(--k)*7rem))] leading-[0.96] font-extrabold tracking-[-0.055em]">Just press play</h2>
            <p className="mt-6 mb-9 text-[calc(var(--k)*1.25rem)] leading-snug font-medium">UTube is in private testing on TestFlight.</p>
            <StartButton className="bg-ink text-white" />
          </div>
        </section>
      </main>
    </Shell>
  )
}
