import { useEffect } from 'react'
import { usePlace, watchHistory, type PageName } from '../turn'
import { Home } from './home'
import { Listening } from './listening'
import { Privacy } from './privacy'

/** The whole site: one app, so that every way in and out can be a wave. `first` is the page that was asked for. */
export function Site({ first }: { first: PageName }) {
  const { page, listening } = usePlace(first)
  useEffect(watchHistory, [])
  return page === 'privacy' ? <Privacy /> : listening ? <Listening /> : <Home />
}
