import { useEffect } from 'react'
import { GlassAccordion, GlassAccordionContent, GlassAccordionItem, GlassAccordionTrigger } from '../components/liquid-glass/glass-accordion'
import { GlassActionButton } from '../components/liquid-glass/glass-action-button'
import { LiquidInk } from '../components/liquid-ink'
import { PageHead } from '../components/page-head'
import { CONTACT } from '../contact'
import { music } from '../music'
import { H2, LINK, PALE, Shell, WIDE } from '../shell'

const questions = [
  ['How do I get the app?', 'Install Apple’s free TestFlight app, then press “Get the app” at the top of this page on your iPhone. Tap Accept, then Install. You need iOS 26.1 or later.'],
  ['Does it play with the screen locked?', 'Yes. Start something, then lock the phone. Use the Lock Screen or the widget to pause or skip.'],
  ['How do I block a channel or a word?', 'Hold one of the channel’s videos and tap Block channel. For words, open You, then ⋯, then Your rules. There you can also take a channel back.'],
  ['I hide AI videos. Why do I still see some?', 'UTube only knows what YouTube has labelled as made with AI, and YouTube labels only some of them. You can block the channel, too.'],
  ['Can it skip intros and endings as well?', 'Yes. In the player, tap the gear and then Skip parts. The times come from viewers, so not every video has them.'],
  ['How do I make a group of channels?', 'Open Following and tap + on top. Give the group a name and tick its channels.'],
  ['How do I use it in the car?', 'Open You, then ⋯, then In the car, and follow the steps once. It works with CarPlay and with Bluetooth. During a call it waits until you hang up. This part is new: tell us how it does in your car.'],
  ['How do I add my own music?', 'Open the Offline tab, tap + and choose files from your iPhone. They play without internet.'],
  ['What does Auto-download do?', 'From version 3.13 it saves the sound of videos you watch, so you can listen without internet. It is on at first, works only on Wi‑Fi and keeps the newest 200. To change it or switch it off, open Offline and tap the arrow on top.'],
  ['How do I add the widget?', 'Hold an empty place on the Home Screen, tap Edit, then Add Widget, and search for UTube.'],
  ['How do I stop the music at night?', 'Tap Sleep under the video, or the moon in the music player, and choose a time.'],
  ['What can I do with taps?', 'Tap twice on a side of the video for 10 seconds back or ahead. Hold the video for double speed. Swipe it up for full screen, and down to make it small.'],
  ['Do I need an account?', 'No. Signing in to YouTube is optional. It brings in your own playlists, likes and subscriptions.'],
  ['The app says it is too old. What now?', 'A test version works for 90 days. Open TestFlight and tap Update.'],
  ['The sound doesn’t start. What can I do?', 'Check the internet connection, then close UTube and open it again. If it still fails, write to us.'],
]

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

export function Support() {
  useEffect(() => music.pause(), [])
  return (
    <Shell page="support">
      <main id="main">
        <PageHead title="Support" text="Short answers, and a person when you need one." seed={12} />
        <section id="help" className={`mt-5 ${WIDE}`}>
          <div className="relative isolate grid gap-10 overflow-hidden rounded-[calc(var(--k)*2.5rem)] px-7 py-12 md:grid-cols-[0.8fr_1.2fr] md:p-14">
            <LiquidInk colors={PALE} seed={47} gloss={0.5} pace={0.45} tells />
            <h2 className={H2}>Questions, answered</h2>
            <GlassAccordion variant="tiles" defaultValue={['0']} className="max-md:-mx-2 max-md:w-auto">
              {questions.map(([question, answer], i) => (
                <GlassAccordionItem key={question} value={String(i)}>
                  <GlassAccordionTrigger>{question}</GlassAccordionTrigger>
                  <GlassAccordionContent>{answer}</GlassAccordionContent>
                </GlassAccordionItem>
              ))}
            </GlassAccordion>
          </div>
        </section>
        <section id="contact" className="mx-auto mt-24 flex max-w-[calc(var(--k)*70rem)] flex-col items-center px-5 text-center md:mt-32">
          <h2 className={H2}>Need a hand?</h2>
          <p className="mt-5 mb-8 max-w-[44ch] text-balance text-[calc(var(--k)*1.125rem)] leading-snug text-soft">Write to us. Testers can also open TestFlight, choose UTube and tap Send Beta Feedback.</p>
            <GlassActionButton size="lg" material="tinted" className="bg-ink font-semibold text-white" pendingLabel="Copying" successLabel="Copied" errorLabel="Not copied, try again" resetAfter={2400} onAction={() => Promise.all([navigator.clipboard.writeText(CONTACT.slice(7).split('?')[0]), wait(500)])}>
            Copy our email
          </GlassActionButton>
          <a href={CONTACT} className={`mt-4 ${LINK}`}>Open your mail app</a>
        </section>
      </main>
    </Shell>
  )
}
