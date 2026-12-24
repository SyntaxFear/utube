import type { ReactNode } from 'react'
import { GlassNavbar, GlassNavbarAction, GlassNavbarActions, GlassNavbarBrand, GlassNavbarLink, GlassNavbarLinks } from './components/liquid-glass/glass-navbar'
import { CONTACT } from './contact'

/** The bar and the last line, the same on every page. */
export function Shell({ page, children }: { page: 'support' | 'privacy'; children: ReactNode }) {
  return (
    <>
      <GlassNavbar className="max-w-[70rem]">
        <GlassNavbarBrand href="/">
          <img src="/icon.png" alt="" width={28} height={28} />
          UTube
        </GlassNavbarBrand>
        <GlassNavbarLinks>
          <GlassNavbarLink href="/" current={page === 'support'}>Support</GlassNavbarLink>
          <GlassNavbarLink href="/privacy" current={page === 'privacy'}>Privacy</GlassNavbarLink>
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
        <a href="/privacy" className="underline underline-offset-3 hover:text-ink">Privacy</a>
      </footer>
    </>
  )
}
