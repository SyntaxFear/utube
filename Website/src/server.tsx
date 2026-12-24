import { renderToString } from 'react-dom/server'
import { Site } from './pages'
import type { PageName } from './turn'

export const render = (page: PageName) => renderToString(<Site first={page} />)
