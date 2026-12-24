import { hydrateRoot, createRoot } from 'react-dom/client'
import './app.css'
import { Site } from './pages'
import type { PageName } from './turn'

const root = document.getElementById('root')!
const site = <Site first={root.dataset.page as PageName} />
if (root.firstElementChild) hydrateRoot(root, site)
else createRoot(root).render(site)

// Rings around what is steered through an unseen control are for who goes by the keyboard. (A browser also shows them after a click on a list.)
addEventListener('keydown', () => { document.documentElement.dataset.keys = '' }, true)
addEventListener('pointerdown', () => { delete document.documentElement.dataset.keys }, true)
