import type { MouseEvent, ReactNode } from 'react'
import { GlassNavbar, GlassNavbarAction, GlassNavbarActions, GlassNavbarBrand, GlassNavbarLink, GlassNavbarLinks } from './components/liquid-glass/glass-navbar'
import { GET } from './components/get-button'
import { useMusic } from './music'
import { PANE_GLASS } from './components/liquid-glass/glass-dialog'
import { goTo, waveOf, type PageName } from './turn'

// The menu of a phone opens over large words: more of its own white, or they read through it.
PANE_GLASS.tint = 0.93

/** The first song's colours, thinned out until words read on them. */
export const PALE = ['#fff1ec', '#ffd9cc', '#ffe9c2', '#ffc9cb']
export const H2 = 'text-[clamp(32px,4.4vw,calc(var(--k)*3.25rem))] leading-[1.05] font-extrabold tracking-[-0.035em] text-balance'

/** Every part of a page has the same two edges. */
export const WIDE = 'mx-auto w-full max-w-[calc(var(--k)*70rem)] px-2.5 md:px-5'
export const LINK = 'inline-flex min-h-11 items-center font-semibold underline decoration-ink/25 decoration-2 underline-offset-[6px] transition-colors hover:decoration-ink'

/** A link inside the site: the page turns behind the wave. With a key held down it is an ordinary link. */
export function useTo(page: PageName) {
  const { at } = useMusic()
  return (event: MouseEvent<HTMLElement>) => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button) return
    event.preventDefault()
    const link = event.currentTarget
    // (The menu of a phone puts itself away first.)
    setTimeout(() => goTo(link, { page }, waveOf(at)), link.closest('[role="dialog"]') ? 280 : 0)
  }
}

/** The bar and the last line, the same on every page. */
export function Shell({ page, children }: { page: PageName; children: ReactNode }) {
  const home = useTo('index')
  const support = useTo('support')
  const privacy = useTo('privacy')
  return (
    <>
      <GlassNavbar className="max-w-[calc(var(--k)*70rem-1rem)]">
        <GlassNavbarBrand href="/" onClick={home}>
          <img src="/icon.png" alt="" width={28} height={28} />
          UTube
        </GlassNavbarBrand>
        <GlassNavbarLinks>
          <GlassNavbarLink href="/#features">Features</GlassNavbarLink>
          <GlassNavbarLink href="/#compare">Compare</GlassNavbarLink>
          <GlassNavbarLink href="/support" current={page === 'support'} onClick={support}>Support</GlassNavbarLink>
          <GlassNavbarLink href="/privacy" current={page === 'privacy'} onClick={privacy}>Privacy</GlassNavbarLink>
        </GlassNavbarLinks>
        <GlassNavbarActions>
          <GlassNavbarAction asChild variant="solid" className="bg-red! hover:bg-[#c51018]!">
            <a href={GET}>Get the app</a>
          </GlassNavbarAction>
        </GlassNavbarActions>
      </GlassNavbar>
      {children}
      <footer className="mx-auto flex max-w-[calc(var(--k)*70rem)] flex-wrap items-center justify-between gap-x-8 gap-y-2 px-5 py-10 text-[calc(var(--k)*.875rem)] text-soft">
        <p className="max-w-[60ch]">© 2026 UTube. An independent app, not made by or connected with YouTube or Google. Song previews and covers from Apple Music.</p>
        <span className="flex gap-6">
          <a href="/support" onClick={support} className="inline-flex min-h-11 items-center underline underline-offset-3 hover:text-ink">Support</a>
          <a href="/privacy" onClick={privacy} className="inline-flex min-h-11 items-center underline underline-offset-3 hover:text-ink">Privacy</a>
        </span>
      </footer>
    </>
  )
}
