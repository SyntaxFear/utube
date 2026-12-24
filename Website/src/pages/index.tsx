import { useEffect } from 'react'
import { prepare, usePlace, watchHistory, type PageName } from '../turn'
import { Home } from './home'
import { Listening } from './listening'
import { Privacy } from './privacy'
import { Support } from './support'

/** The whole site: one app, so that every way in and out can be a wave. `first` is the page that was asked for. */
export function Site({ first }: { first: PageName }) {
  const { page, listening, list } = usePlace(first)
  useEffect(watchHistory, [])
  useEffect(prepare, [page, listening])
  return page === 'privacy' ? <Privacy /> : page === 'support' ? <Support /> : listening ? <Listening list={list} /> : <Home />
}
