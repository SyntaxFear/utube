// node features.cjs [id,…]   One picture for each feature of Website/src/features.json, from the real screens (../screens):
// docs/features/<id>.jpg for the README (1600 × 1000), and Website/public/app/<id>.webp, the bare screen for the website.
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '../../..')
const L = require(process.env.HOME + '/Desktop/liquid-glass-work/tools/lib.cjs')
const { execFileSync } = require('child_process')
const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.tsx': 'text/plain', '.json': 'application/json', '.png': 'image/png', '.woff2': 'font/woff2' }
const only = process.argv[2]?.split(',')
const features = JSON.parse(fs.readFileSync(path.join(root, 'Website/src/features.json'))).features.filter(({ id }) => !only || only.includes(id))
const [readme, site] = ['docs/features', 'Website/public/app'].map((f) => path.join(root, f)); [readme, site].forEach((f) => fs.mkdirSync(f, { recursive: true }))
;(async () => {
  const b = await L.launch('chromium')
  const c = await b.newContext({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 2 })
  await c.route('http://shots.test/**', (r) => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); return fs.existsSync(f) ? r.fulfill({ body: fs.readFileSync(f), contentType: TYPE[path.extname(f)] }) : r.fulfill({ status: 404 }) })
  const p = await c.newPage(); p.on('pageerror', (e) => console.log('ERROR', e.message))
  for (const { id, from } of features) {
    await p.goto('http://shots.test/Design/store/shots/index.html?s=f-' + id); await p.waitForSelector('html[data-ready]', { timeout: 20000 }); await p.waitForTimeout(100)
    const big = path.join(require('os').tmpdir(), `utube-f-${id}.png`)
    await p.screenshot({ path: big })
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', big, '-vf', 'scale=1600:1000:flags=lanczos', '-q:v', '3', path.join(readme, id + '.jpg')]); fs.unlinkSync(big)
    // (The website shows a bit more than half of a phone, or the widget alone.)
    const cut = { top: 'crop=1320:2000:0:0', bottom: 'crop=1320:2000:0:868', card: 'crop=1131:1831:94:283' }[from]
    const png = path.join(require('os').tmpdir(), `utube-w-${id}.png`)
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', path.join(__dirname, `../screens/${id}.png`), '-vf', `${cut},scale=900:-2:flags=lanczos`, png])
    execFileSync('cwebp', ['-quiet', '-q', '82', png, '-o', path.join(site, id + '.webp')]); fs.unlinkSync(png)
  }
  await b.close(); console.log(features.length + ' features')
})()
