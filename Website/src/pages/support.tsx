import { useEffect } from 'react'
import { GlassAccordion, GlassAccordionContent, GlassAccordionItem, GlassAccordionTrigger } from '../components/liquid-glass/glass-accordion'
import { GlassActionButton } from '../components/liquid-glass/glass-action-button'
import { LiquidInk } from '../components/liquid-ink'
import { PageHead } from '../components/page-head'
import { CONTACT } from '../contact'
import { music } from '../music'
import { H2, PALE, Shell } from '../shell'

const questions = [
  ['How do I add my own music?', 'Open the Offline tab, tap + and choose files from your iPhone. They play without internet.'],
  ['How do I add the widget?', 'Hold an empty place on the Home Screen, tap Edit, then Add Widget, and search for UTube.'],
  ['Does it play with the screen locked?', 'Yes. Start something, then lock the phone. Use the lock screen or the widget to pause or skip.'],
  ['How do I stop the music at night?', 'Tap the moon in the player and choose a time.'],
  ['Do I need an account?', 'No. Signing in to YouTube is optional and only brings in your own playlists and subscriptions.'],
  ['The sound doesn’t start. What can I do?', 'Check the internet connection, then close UTube and open it again. If it still fails, write to us.'],
]

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

export function Support() {
  useEffect(() => music.pause(), [])
  return (
    <Shell page="support">
      <main id="main">
        <PageHead title="Support" text="Short answers, and a person when you need one." seed={12} />
        <section id="help" className="mx-auto mt-5 max-w-[calc(var(--k)*72.5rem)] px-2.5">
          <div className="relative isolate grid gap-10 overflow-hidden rounded-[calc(var(--k)*2.5rem)] px-5 py-12 md:grid-cols-[0.8fr_1.2fr] md:p-14">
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
        <section id="contact" className="mx-auto mt-24 flex max-w-[calc(var(--k)*70rem)] flex-col items-center px-5 text-center md:mt-32">
          <h2 className={H2}>Need a hand?</h2>
          <p className="mt-5 mb-8 max-w-[44ch] text-[calc(var(--k)*1.125rem)] leading-snug text-soft">Write to us. Testers can also open TestFlight, choose UTube and tap Send Beta Feedback.</p>
            <GlassActionButton size="lg" material="tinted" className="bg-ink font-semibold text-white" pendingLabel="Copying" successLabel="Copied" errorLabel="Not copied, try again" resetAfter={2400} onAction={() => Promise.all([navigator.clipboard.writeText(CONTACT.slice(7).split('?')[0]), wait(500)])}>
            Copy our email
          </GlassActionButton>
          <a href={CONTACT} className="mt-3 flex min-h-11 items-center font-semibold underline-offset-4 hover:underline">Open your mail app</a>
        </section>
      </main>
    </Shell>
  )
}
