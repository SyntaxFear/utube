import { renderToString } from 'react-dom/server'
import { PAGES } from './pages'

export const render = (page: keyof typeof PAGES) => {
  const Page = PAGES[page]
  return renderToString(<Page />)
}
