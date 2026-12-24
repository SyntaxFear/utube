import { hydrateRoot, createRoot } from 'react-dom/client'
import './app.css'
import { PAGES } from './pages'

const root = document.getElementById('root')!
const Page = PAGES[root.dataset.page as keyof typeof PAGES]
if (root.firstElementChild) hydrateRoot(root, <Page />)
else createRoot(root).render(<Page />)
