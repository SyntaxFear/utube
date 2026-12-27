import { CONTACT } from '../contact'
import { useEffect } from 'react'
import { PageHead } from '../components/page-head'
import { music } from '../music'
import { Shell } from '../shell'

export function Privacy() {
  useEffect(() => music.pause(), [])
  return (
    <Shell page="privacy">
      <main id="main">
        <PageHead title="Privacy" text={<>UTube has no server of its own, no tracking and no ads.<br className="max-md:hidden" /> The developer does not receive what you search for or play.</>} seed={31} />
        <div className="words mx-auto max-w-[calc(var(--k)*46rem)] px-5 pt-12 pb-10 text-[calc(var(--k)*1.0625rem)] leading-relaxed">
        <p>Last updated 27 December 2026</p>
        <h2>What stays on your iPhone</h2>
        <ul><li>Your history, recent searches and settings</li><li>What you block, your channel groups and the settings you keep for a channel</li><li>The music files you add</li><li>The sound of videos you download, or that Auto-download saves (from version 3.13)</li><li>Your YouTube sign-in, if you choose to sign in</li></ul>
        <h2>What leaves your iPhone</h2>
        <ul>
        <li><strong>YouTube and Google</strong> receive your searches, the videos you play, and technical details such as your IP address. If you sign in, this is linked to your Google account. If you hide AI videos, YouTube is also asked, without your account, whether the videos in your lists are labelled as AI. Auto-download, which is on at first, also asks them for the sound of videos you watched, without your account. You can switch it off in the Offline tab. See the <a href="https://policies.google.com/privacy">Google privacy policy</a>.</li>
        <li><strong>SponsorBlock</strong> is asked which parts of a video to skip, such as spoken sponsor parts. It gets your IP address and a short scrambled piece of the video’s ID, which many videos share. See <a href="https://sponsor.ajay.app">SponsorBlock</a>.</li>
        <li><strong>Apple</strong> may share crash reports and the feedback you send in TestFlight with the developer.</li>
        </ul>
        <h2>Signing in</h2>
        <p>Signing in is optional. You type your password on Google’s own page. UTube does not save it.</p>
        <h2>How to delete your data</h2>
        <ul><li>Open You, then the menu, and tap Clear history</li><li>Open You, then your account, and tap Sign out</li><li>Delete a song or a saved video in the Offline tab</li></ul>
        <p>Deleting the app removes its history and music. A small note of what played last may stay in the iPhone’s secure storage. Data held by Google is managed in your <a href="https://myaccount.google.com">Google account</a>.</p>
        <h2>This website</h2>
        <p>These pages use no cookies and no analytics. The host, Vercel, handles basic technical details such as your IP address to deliver them. Song covers and short previews come from Apple’s servers, so Apple sees the same kind of details.</p>
        <h2>Changes and questions</h2>
        <p>If this text changes, the new version appears here with a new date. For questions, write to <a href={CONTACT}>{CONTACT.slice(7).split("?")[0]}</a>.</p>
        </div>
      </main>
    </Shell>
  )
}
