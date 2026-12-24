import { CONTACT } from '../contact'
import { useEffect } from 'react'
import { LiquidInk } from '../components/liquid-ink'
import { SONGS, music, useMusic } from '../music'
import { Shell } from '../shell'

export function Privacy() {
  const { at } = useMusic()
  useEffect(() => music.pause(), [])
  return (
    <Shell page="privacy">
      <main id="main">
        <div className="mx-auto mt-6 max-w-[72.500rem] px-2.5">
          <div className="relative isolate flex min-h-[420px] flex-col justify-end overflow-hidden rounded-[40px] p-7 md:p-14">
            <LiquidInk colors={SONGS[at].colors} seed={31} />
            <h1 className="rise text-[clamp(56px,11vw,132px)] leading-none font-extrabold tracking-[-0.055em]">Privacy</h1>
            <p className="rise mt-5 max-w-[46ch] text-xl leading-snug font-medium">UTube has no server of its own, no tracking and no ads. The developer does not receive what you search for or play.</p>
          </div>
        </div>
        <div className="words mx-auto max-w-[46rem] px-5 pt-12 pb-10 text-[17px] leading-relaxed">
        <p>Last updated 24 December 2026</p>
        <h2>What stays on your iPhone</h2>
        <ul><li>Your history, recent searches and settings</li><li>The music files you add</li><li>Your YouTube sign-in, if you choose to sign in</li></ul>
        <h2>What leaves your iPhone</h2>
        <ul>
        <li><strong>YouTube and Google</strong> receive your searches, the videos you play, and technical details such as your IP address. If you sign in, this is linked to your Google account. See the <a href="https://policies.google.com/privacy">Google privacy policy</a>.</li>
        <li><strong>SponsorBlock</strong> is asked which spoken sponsor parts to skip. It gets your IP address and a short scrambled piece of the video’s ID, which many videos share. See <a href="https://sponsor.ajay.app">SponsorBlock</a>.</li>
        <li><strong>Apple</strong> may share crash reports and the feedback you send in TestFlight with the developer.</li>
        </ul>
        <h2>Signing in</h2>
        <p>Signing in is optional. You type your password on Google’s own page. UTube does not save it.</p>
        <h2>How to delete your data</h2>
        <ul><li>Open You, then the menu, and tap Clear history</li><li>Open You, then your account, and tap Sign out</li><li>Delete a song in the Offline tab</li></ul>
        <p>Deleting the app removes its history and music. A small note of what played last may stay in the iPhone’s secure storage. Data held by Google is managed in your <a href="https://myaccount.google.com">Google account</a>.</p>
        <h2>This website</h2>
        <p>These pages use no cookies and no analytics. The host, Vercel, handles basic technical details such as your IP address to deliver them.</p>
        <h2>Changes and questions</h2>
        <p>If this text changes, the new version appears here with a new date. For questions, write to <a href={CONTACT}>{CONTACT.slice(7).split("?")[0]}</a>.</p>
        </div>
      </main>
    </Shell>
  )
}
