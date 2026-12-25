// node wide.cjs   Draws ../search.jpg (3840 × 2560) and ../header.mp4 (3840 × 1646, 15 seconds: the colours flow, the players float a little; silent).
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process'), root = path.join(__dirname, '../../..')
const L = require(process.env.HOME + '/Desktop/liquid-glass-work/tools/lib.cjs'), OUT = process.env.OUT || path.join(__dirname, '..')
const TYPE = { '.html': 'text/html', '.js': 'text/javascript', '.tsx': 'text/plain', '.png': 'image/png', '.woff2': 'font/woff2' }
;(async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'utube-')), b = await L.launch('chromium')
  const open = async (height, s, scale) => {
    const c = await b.newContext({ viewport: { width: 1920, height }, deviceScaleFactor: scale })
    await c.route('http://shots.test/**', (r) => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); return fs.existsSync(f) ? r.fulfill({ body: fs.readFileSync(f), contentType: TYPE[path.extname(f)] }) : r.fulfill({ status: 404 }) })
    const p = await c.newPage(); p.on('pageerror', (e) => console.log('ERROR', e.message))
    await p.goto('http://shots.test/Design/store/shots/index.html?s=' + s); await p.waitForSelector('html[data-ready]', { timeout: 20000 }); await p.waitForTimeout(200); return p
  }
  const ff = (...a) => execFileSync('ffmpeg', ['-v', 'error', '-y', ...a])
  let p = await open(1280, 'search', 4); await p.screenshot({ path: tmp + '/s.png' }); ff('-i', tmp + '/s.png', '-vf', 'scale=3840:2560:flags=lanczos', '-pix_fmt', 'yuvj444p', '-q:v', '2', OUT + '/search.jpg'); await p.close()
  p = await open(823, 'header', 4)
  for (const layer of ['text', 'phone', 'pod']) {
    await p.evaluate((l) => { document.documentElement.dataset.only = l }, layer)
    await p.screenshot({ path: `${tmp}/${layer}-big.png`, omitBackground: true }); ff('-i', `${tmp}/${layer}-big.png`, '-vf', 'scale=3840:1646:flags=lanczos', `${tmp}/${layer}.png`)
  }
  if (process.argv[2] !== 'still') {
    for (let i = 0; i < 225; i++) fs.writeFileSync(`${tmp}/i${i}.jpg`, Buffer.from((await p.evaluate((t) => frame(1280, 549, t), i / 15 * .42)).split(',')[1], 'base64'))
    ff('-framerate', '15', '-i', tmp + '/i%d.jpg', ...['phone', 'pod', 'text'].flatMap((l) => ['-loop', '1', '-framerate', '30', '-i', `${tmp}/${l}.png`]), '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-filter_complex',
      "[0]minterpolate=fps=30:mi_mode=blend,scale=3840:1646:flags=bicubic,setsar=1,format=yuv444p[a];[a][1]overlay=x=0:y='9+9*sin(2*PI*t/7.5)'[b];[b][2]overlay=x='6*sin(2*PI*t/7.5+1)':y='14*sin(2*PI*t/7.5+2.2)'[c];[c][3]overlay=0:0,scale=out_range=tv,format=yuv420p[v]",
      '-map', '[v]', '-map', '4:a', '-t', '15', '-r', '30', '-c:v', 'h264_videotoolbox', '-b:v', '4600k', '-maxrate', '6M', '-profile:v', 'high', '-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart', OUT + '/header.mp4')
  }
  await b.close(); fs.rmSync(tmp, { recursive: true })
})()
