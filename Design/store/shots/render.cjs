// node render.cjs [1,2,…] [large|medium]   Draws the store pictures into ../store-N.jpg (1320 × 2868) and ../medium-N.jpg (1206 × 2622).
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '../../..')
const L = require(process.env.HOME + '/Desktop/liquid-glass-work/tools/lib.cjs')
const { execFileSync } = require('child_process')
const only = (process.argv[2] || '1,2,3,4,5,6,7').split(','), sizes = { large: [440, 956, 'store'], medium: [402, 874, 'medium'] }
const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.tsx': 'text/plain', '.png': 'image/png', '.woff2': 'font/woff2' }
;(async () => {
  const b = await L.launch('chromium')
  for (const [name, [width, height, to]] of Object.entries(sizes)) {
    if (process.argv[3] && process.argv[3] !== name) continue
    const c = await b.newContext({ viewport: { width, height }, deviceScaleFactor: 6 })
    await c.route('http://shots.test/**', (r) => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); return fs.existsSync(f) ? r.fulfill({ body: fs.readFileSync(f), contentType: TYPE[path.extname(f)] }) : r.fulfill({ status: 404 }) })
    const p = await c.newPage(); p.on('pageerror', (e) => console.log('ERROR', e.message)); p.on('console', (m) => m.type() === 'error' && console.log('CONSOLE', m.text()))
    for (const s of only) {
      await p.goto('http://shots.test/Design/store/shots/index.html?s=' + s); await p.waitForSelector('html[data-ready]', { timeout: 20000 }); await p.waitForTimeout(150)
      // Drawn twice as large and made smaller: what is turned in space has clean edges only then.
      const big = path.join(require('os').tmpdir(), `utube-${to}-${s}.png`), out = path.join(process.env.OUT || path.join(__dirname, '..'), `${to}-${s}.jpg`)
      await p.screenshot({ path: big })
      execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', big, '-vf', `scale=${width * 3}:${height * 3}:flags=lanczos`, '-pix_fmt', 'yuvj444p', '-q:v', '2', out]); fs.unlinkSync(big)
    }
  }
  await b.close()
})()
