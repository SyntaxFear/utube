// How the site goes from one page to another: behind the kit's wave of colour, every time.
import { useSyncExternalStore } from 'react'
import { flushSync } from 'react-dom'
import { getGlassEngine } from './components/liquid-glass/engine'
import { sweepFrom, sweepPage } from './components/liquid-glass/glass-sweep'
import { SONGS, music } from './music'

/** The kit's ring goes on glowing for two seconds after the page has turned, and plays no other wave until it is out. Here it is out as the page is there. */
const WAVE = { rimFade: 1.75, hairlineFade: 1.1, particleLife: 1.75, particleCount: 0 }
const light = (hex: string) => [1, 3, 5].reduce((sum, i, n) => sum + parseInt(hex.slice(i, i + 2), 16) * [0.3, 0.59, 0.11][n], 0)
/** The wave in the colours of a song: deep, vivid, light, pale. */
export const waveOf = (at: number) => [...SONGS[at].colors].sort((a, b) => light(a) - light(b))

/** Turns the page behind a ring out of `from`. A wave that is still on the screen is waited for, not skipped. */
export function turnPage(from: Element, change: () => void, colors: readonly string[]) {
  /** The kit's bar is in no glass's picture of the page, its own included. But in the wave's two pictures of it, it has to be, or it is gone before the wave is there. */
  const bar = (seen: boolean) => document.querySelectorAll('header').forEach((el) => el.toggleAttribute('data-glass-skip', !seen))
  const done = () => {
    flushSync(change)
    // Who goes by the keyboard or by ear is at the new page's name. (The player sees to its own.)
    if (!here().listening) document.querySelector<HTMLElement>('main h1')?.focus({ preventScroll: true })
    // (The picture of the new page is taken right after this, before anything else can run.)
    bar(true)
    setTimeout(() => bar(false))
  }
  const engine = getGlassEngine()
  if (document.hidden || !('startViewTransition' in document) || matchMedia('(prefers-reduced-motion: reduce)').matches || !engine) return done()
  const since = performance.now()
  const go = () => {
    const pressed = from.isConnected && from.getClientRects().length ? from : (document.querySelector('header a, main button') ?? document.body)
    // The picture of the old page is taken in the wave's own step of a frame: the bar is let in just before it, and out again just after, before any glass draws.
    let taken = false
    const before = engine.drive(() => { if (!taken) bar(true); return !taken })
    const plays = sweepPage({ ...sweepFrom(pressed, 'center'), colors, tune: { wave: WAVE }, work: Promise.resolve(), change: done })
    if (plays) return void engine.drive(() => { bar(false); taken = document.documentElement.hasAttribute('data-sweep'); return !taken })
    before()
    if (performance.now() - since > 2500) return done()
    requestAnimationFrame(go)
  }
  go()
}

export type PageName = 'index' | 'support' | 'privacy'
const TITLES: Record<PageName, string> = { index: 'UTube: listen without noise', support: 'UTube support', privacy: 'UTube privacy' }
export type Place = { page: PageName; listening: boolean; list?: boolean }
const pageOf = (path: string): PageName => (/^\/(support|privacy)(\.html)?\/?$/.exec(path)?.[1] as PageName | undefined) ?? 'index'
let place: Place | undefined
const told = new Set<() => void>()
const move = (to: Place) => {
  place = to
  document.title = TITLES[to.page]
  document.documentElement.dataset.entered = ''
  told.forEach((tell) => tell())
}
const here = () => (place ??= { page: pageOf(location.pathname), listening: false })
const same = (a: Place, b: Place) => a.page === b.page && a.listening === b.listening
export const usePlace = (first: PageName) => {
  return useSyncExternalStore((tell) => { told.add(tell); return () => void told.delete(tell) }, here, () => FIRST[first])
}
const FIRST: Record<PageName, Place> = { index: { page: 'index', listening: false }, support: { page: 'support', listening: false }, privacy: { page: 'privacy', listening: false } }

const top = () => scrollTo({ top: 0, behavior: 'instant' })
/** Where the site is going while a wave is on its way: the last that was asked for. One turn takes it there, however many were asked. */
let heading: Place | undefined

/** Whether a page is on its way already. */
export const isTurning = () => !!heading

/** To another page of the site. `colors` are the wave's. */
export function goTo(from: Element, to: Partial<Place>, colors: readonly string[], push = true) {
  const next = { page: to.page ?? here().page, listening: to.listening ?? false, list: to.list }
  if (same(next, heading ?? here())) {
    // Here already. A link to where one is goes to its top.
    if (push && !next.listening) scrollTo({ top: 0 })
    return
  }
  if (push) history.pushState({ listening: next.listening }, '', (next.page === 'index' ? '/' : `/${next.page}`) + location.search)
  const underway = !!heading
  heading = next
  if (underway) return
  const change = () => {
    const to = heading!
    heading = undefined
    if (same(to, here())) {
      // (There and back before the page turned: what was started for the player ends with it.)
      if (to.page !== 'index') music.pause()
      return
    }
    move(to)
    top()
  }
  turnPage(from, change, colors)
}

export function watchHistory() {
  history.scrollRestoration = 'manual'
  // (The page was loaded anew: it begins without the player, whatever this entry was.)
  if (history.state?.listening) history.replaceState({ listening: false }, '')
  const back = () => {
    const to = { page: pageOf(location.pathname), listening: !!history.state?.listening }
    // On the same page: from one place of it to another.
    if (same(to, heading ?? here())) return void (location.hash ? document.querySelector(location.hash)?.scrollIntoView() : scrollTo({ top: 0 }))
    goTo(document.querySelector('header a, main button') ?? document.body, to, waveOf(1), false)
  }
  addEventListener('popstate', back)
  return () => removeEventListener('popstate', back)
}
