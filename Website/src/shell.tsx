import type { MouseEvent, ReactNode } from 'react'
import { GlassNavbar, GlassNavbarAction, GlassNavbarActions, GlassNavbarBrand, GlassNavbarLink, GlassNavbarLinks } from './components/liquid-glass/glass-navbar'
import { CONTACT } from './contact'
import { useMusic } from './music'
import { goTo, waveOf, type PageName } from './turn'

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
  const support = useTo('index')
  const privacy = useTo('privacy')
  return (
    <>
      <GlassNavbar className="max-w-[70rem]">
        <GlassNavbarBrand href="/" onClick={support}>
          <img src="/icon.png" alt="" width={28} height={28} />
          UTube
        </GlassNavbarBrand>
        <GlassNavbarLinks>
          <GlassNavbarLink href="/" current={page === 'index'} onClick={support}>Support</GlassNavbarLink>
          <GlassNavbarLink href="/privacy" current={page === 'privacy'} onClick={privacy}>Privacy</GlassNavbarLink>
        </GlassNavbarLinks>
        <GlassNavbarActions>
          <GlassNavbarAction variant="solid" asChild className="bg-ink! hover:bg-[#2c2c30]!">
            <a href={CONTACT}>Email us</a>
          </GlassNavbarAction>
        </GlassNavbarActions>
      </GlassNavbar>
      {children}
      <footer className="mx-auto flex max-w-[70rem] flex-wrap justify-between gap-x-8 gap-y-2 px-5 py-12 text-sm text-soft">
        <p>© 2026 UTube. An independent app, not made by or connected with YouTube or Google.</p>
        {page === 'index' ? <a href="/privacy" onClick={privacy} className="underline underline-offset-3 hover:text-ink">Privacy</a> : <a href="/" onClick={support} className="underline underline-offset-3 hover:text-ink">Support</a>}
      </footer>
    </>
  )
}
