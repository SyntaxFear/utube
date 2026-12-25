// node songs.cjs FOLDER   Makes the demo songs (silent) with the covers of covers.js, to put into the app's folder in the simulator.
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process'), root = path.join(__dirname, '../../..'), out = process.argv[2]
const L = require(process.env.HOME + '/Desktop/liquid-glass-work/tools/lib.cjs')
const SONGS = { 'City Lights': ['Quiet Trio', 205], 'Morning Light': ['Evening Club', 214], 'Paper Planes': ['Soft Harbor', 187], 'Slow River': ['Soft Harbor', 198], 'Tbilisi at Night': ['Evening Club', 252], 'Warm Rain': ['Quiet Trio', 233] }
;(async () => {
  const b = await L.launch('chromium'), c = await b.newContext(), p = await c.newPage()
  await c.route('http://shots.test/**', (r) => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); return f.endsWith('blank.html') ? r.fulfill({ body: '<!doctype html>', contentType: 'text/html' }) : r.fulfill({ body: fs.readFileSync(f), contentType: f.endsWith('.js') ? 'text/javascript' : 'text/plain' }) })
  await p.goto('http://shots.test/Design/store/shots/blank.html')
  const art = await p.evaluate(async () => { const { covers } = await import('./covers.js'); return Object.fromEntries(Object.entries(await covers()).map(([n, c]) => [n, c.toDataURL('image/jpeg', .94)])) })
  for (const [title, [artist, seconds]] of Object.entries(SONGS)) {
    const j = path.join(out, title + '.jpg'); fs.writeFileSync(j, Buffer.from(art[title].split(',')[1], 'base64'))
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'lavfi', '-i', 'anullsrc=r=44100:cl=stereo', '-i', j, '-t', seconds, '-map', '0:a', '-map', '1:v', '-c:a', 'aac', '-b:a', '64k', '-c:v', 'copy', '-disposition:v', 'attached_pic', '-metadata', 'title=' + title, '-metadata', 'artist=' + artist, '-metadata', 'album=Evening Mix', path.join(out, title + '.m4a')])
  }
  await b.close()
})()
