import { hydrateRoot, createRoot } from 'react-dom/client'
import './app.css'
import { Site } from './pages'
import type { PageName } from './turn'

const root = document.getElementById('root')!
const site = <Site first={root.dataset.page as PageName} />
if (root.firstElementChild) hydrateRoot(root, site)
else createRoot(root).render(site)
