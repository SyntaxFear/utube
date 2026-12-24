// How the site goes from one page to another: behind the kit's wave of colour, every time.
import { useSyncExternalStore } from 'react'
import { flushSync } from 'react-dom'
import { getGlassEngine } from './components/liquid-glass/engine'
import { sweepFrom, sweepPage } from './components/liquid-glass/glass-sweep'
import { SONGS } from './music'

/** The kit's ring goes on glowing for two seconds after the page has turned, and plays no other wave until it is out. Here it is out as the page is there. */
const WAVE = { rimFade: 1.75, hairlineFade: 1.1, particleLife: 1.75 }
const light = (hex: string) => [1, 3, 5].reduce((sum, i, n) => sum + parseInt(hex.slice(i, i + 2), 16) * [0.3, 0.59, 0.11][n], 0)
/** The wave in the colours of a song: deep, vivid, light, pale. */
export const waveOf = (at: number) => [...SONGS[at].colors].sort((a, b) => light(a) - light(b))

/** Turns the page behind a ring out of `from`. A wave that is still on the screen is waited for, not skipped. */
export function turnPage(from: Element, change: () => void, colors: readonly string[]) {
  const done = () => flushSync(change)
  if (document.hidden || !('startViewTransition' in document) || matchMedia('(prefers-reduced-motion: reduce)').matches || !getGlassEngine()) return done()
  const since = performance.now()
  const go = () => {
    const pressed = from.isConnected && from.getClientRects().length ? from : (document.querySelector('header a, main button') ?? document.body)
    if (sweepPage({ ...sweepFrom(pressed, 'center'), colors, tune: { wave: WAVE }, work: Promise.resolve(), change: done })) return
    if (performance.now() - since > 2500) return done()
    requestAnimationFrame(go)
  }
  go()
}

export type PageName = 'index' | 'support' | 'privacy'
const TITLES: Record<PageName, string> = { index: 'UTube: listen without noise', support: 'UTube support', privacy: 'UTube privacy' }
export type Place = { page: PageName; listening: boolean }
const pageOf = (path: string): PageName => (/^\/(support|privacy)(\.html)?\/?$/.exec(path)?.[1] as PageName | undefined) ?? 'index'
let place: Place | undefined
const told = new Set<() => void>()
const move = (to: Place) => {
  place = to
  document.title = TITLES[to.page]
  told.forEach((tell) => tell())
}
const here = () => (place ??= { page: pageOf(location.pathname), listening: false })
export const usePlace = (first: PageName) => {
  return useSyncExternalStore((tell) => { told.add(tell); return () => void told.delete(tell) }, here, () => FIRST[first])
}
const FIRST: Record<PageName, Place> = { index: { page: 'index', listening: false }, support: { page: 'support', listening: false }, privacy: { page: 'privacy', listening: false } }

const top = () => scrollTo({ top: 0, behavior: 'instant' })

/** To another page of the site. `colors` are the wave's. */
export function goTo(from: Element, to: Partial<Place>, colors: readonly string[], push = true) {
  const next = { page: to.page ?? here().page, listening: to.listening ?? false }
  const now = here()
  if (next.page === now.page && next.listening === now.listening) return
  if (push) history.pushState({ listening: next.listening }, '', (next.page === 'index' ? '/' : `/${next.page}`) + location.search)
  turnPage(from, () => { move(next); top() }, colors)
}

export function watchHistory() {
  history.scrollRestoration = 'manual'
  const back = () => goTo(document.querySelector('header a, main button') ?? document.body, { page: pageOf(location.pathname), listening: !!history.state?.listening }, waveOf(1), false)
  addEventListener('popstate', back)
  return () => removeEventListener('popstate', back)
}
