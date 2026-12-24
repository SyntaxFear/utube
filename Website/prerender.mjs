// Writes each page's words into its HTML, so it can be read before (or without) any script.
import { readFileSync, rmSync, writeFileSync } from 'node:fs'
const { render } = await import('./.ssr/server.js')
for (const page of ['index', 'support', 'privacy']) {
  const file = `dist/${page}.html`
  writeFileSync(file, readFileSync(file, 'utf8').replace('<!--page-->', () => render(page)))
}
rmSync('.ssr', { recursive: true })
