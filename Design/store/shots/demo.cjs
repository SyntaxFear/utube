// node demo.cjs FOLDER   Invented channels and videos with pictures drawn here, for QT_DEMO (App/DemoLists.swift).
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '../../..'), out = process.argv[2]
const L = require(process.env.HOME + '/Desktop/liquid-glass-work/tools/lib.cjs')
const CHANNELS = { // id: name, two colours, letter
  UCtrio: ['Quiet Trio', '#5a3ec8', '#ff7f6b', 'Q'], UCocean: ['Ocean School', '#0b6fb8', '#5fd3e0', 'O'], UCbrief: ['Daily Brief', '#111318', '#4a5568', 'D'],
  UCkitchen: ['Kitchen Stories', '#e2572b', '#ffc07a', 'K'], UCclub: ['Evening Club', '#ff6b4a', '#ffd38f', 'E'], UCprank: ['Prank Planet', '#7a1fd0', '#ff3d8b', 'P'],
  UCharbor: ['Soft Harbor', '#8f7bff', '#ffc4e6', 'S'], UCsky: ['Tiny Planet', '#26305f', '#ff9a6a', 'T'],
}
// id, channel, title, length, views, age, picture: a cover of covers.js, or words on four colours
const VIDEOS = [
  ['v-ocean', 'UCocean', 'How deep is the ocean, really?', '14:08', '860K views', '5 hours ago', { words: 'How deep\nis the ocean?', ink: ['#0a4f8f', '#0f86c4', '#5fd3e0', '#083a6b'], light: true, seed: 4.2 }],
  ['v-city', 'UCtrio', 'City Lights (official video)', '3:25', '1.2M views', '2 days ago', { cover: 'City Lights' }],
  ['v-prank', 'UCprank', '50 PRANKS in one day', '18:22', '3.4M views', '6 hours ago', { words: '50 pranks\nin 1 day!', ink: ['#ff2f7a', '#ff7a2f', '#ffd02f', '#8a1fd0'], light: true, seed: 11.4 }],
  ['v-bread', 'UCkitchen', 'Bread with only four ingredients', '9:46', '2.3M views', '1 week ago', { words: 'Only four\ningredients', ink: ['#fff0dc', '#ffd9a8', '#ffb27a', '#fff7ea'], seed: 7.7 }],
  ['v-news', 'UCbrief', 'The news in five minutes', '5:02', '41K views', '1 hour ago', { words: 'The news\nin 5 minutes', ink: ['#eef1f6', '#cdd6e6', '#ffffff', '#b9c6de'], seed: 2.9 }],
  ['v-morning', 'UCclub', 'Morning Light, live session', '4:11', '318K views', '3 days ago', { cover: 'Morning Light' }],
  ['v-sky', 'UCsky', 'Why the sky turns red', '11:30', '940K views', '4 days ago', { words: 'Why is\nit red?', ink: ['#ff7a5c', '#ff5470', '#ffc27a', '#5b2a86'], light: true, seed: 15.1 }],
  ['v-planes', 'UCharbor', 'Paper Planes', '3:07', '772K views', '1 month ago', { cover: 'Paper Planes' }],
  ['v-river', 'UCharbor', 'Slow River, one hour to relax', '1:02:14', '5.1M views', '1 year ago', { cover: 'Slow River' }],
]
const text = (t) => ({ runs: [{ text: t }] }), picture = (f) => ({ thumbnails: [{ url: 'https://demo.utube/' + f + '.jpg' }] })
const video = ([id, channel, title, length, views, age]) => ({ videoWithContextRenderer: {
  videoId: id === 'v-ocean' ? 'g4mHPeMGTJM' : id, headline: text(title), thumbnail: picture(id), lengthText: text(length), shortViewCountText: text(views), publishedTimeText: text(age),
  shortBylineText: { runs: [{ text: CHANNELS[channel][0], navigationEndpoint: { browseEndpoint: { browseId: channel } } }] },
  channelThumbnail: { channelThumbnailWithLinkRenderer: { thumbnail: picture(channel) } } } })
const save = (name, data) => fs.writeFileSync(path.join(out, name + '.json'), JSON.stringify(data))
;(async () => {
  fs.mkdirSync(out, { recursive: true })
  save('home', { contents: VIDEOS.map(video) }); save('search', { contents: VIDEOS.map(video) })
  for (const [id, [name]] of Object.entries(CHANNELS)) save(id, {
    header: { pageHeaderViewModel: { title: { dynamicTextViewModel: { text: { content: name } } }, image: { a: { image: { sources: picture(id).thumbnails } } } } },
    contents: VIDEOS.filter((v) => v[1] === id).map(video) })
  // What the video page says. The video itself is ten hours of silence.
  const [, channel, title, , views, age] = VIDEOS[0]
  save('next', { currentVideoEndpoint: { watchEndpoint: { videoId: 'g4mHPeMGTJM' } }, contents: [
    { videoMetadataViewModel: { title: { content: title }, videoSubtitle: { videoSubtitleViewModel: { viewCount: { content: views }, date: { content: age }, likeCountIfIndifferent: { likeCount: { content: '32K likes' } } } } } },
    { channelBarHeaderViewModel: { title: { content: CHANNELS[channel][0] }, subtitle: { content: '1.4M' }, avatar: { image: { sources: picture(channel).thumbnails } }, a: { browseId: channel } } },
    VIDEOS.slice(1).filter((v) => v[1] !== 'UCprank').map(video)] })

  const b = await L.launch('chromium'), c = await b.newContext(), p = await c.newPage()
  p.on('pageerror', (e) => console.log('ERROR', e.message))
  await c.route('http://shots.test/**', (r) => { const f = path.join(root, decodeURIComponent(new URL(r.request().url()).pathname)); return f.endsWith('blank.html') ? r.fulfill({ body: '<!doctype html><style>@font-face{font-family:Onest;src:url(/Website/public/onest.woff2);font-weight:100 900}</style><p style="font:800 20px Onest">a', contentType: 'text/html' }) : r.fulfill({ body: fs.readFileSync(f), contentType: f.endsWith('.js') ? 'text/javascript' : f.endsWith('.woff2') ? 'font/woff2' : 'text/plain' }) })
  await p.goto('http://shots.test/Design/store/shots/blank.html')
  const art = await p.evaluate(async ({ VIDEOS, CHANNELS }) => {
    const [{ covers }, { ink }] = await Promise.all([import('./covers.js'), import('./ink.js')]); await document.fonts.load('800 100px Onest')
    const all = await covers(), to = {}
    for (const [id, , , , , , a] of VIDEOS) {
      const c = document.createElement('canvas'); c.width = 1280; c.height = 720; const x = c.getContext('2d')
      if (a.cover) x.drawImage(all[a.cover], 0, 262, 1200, 675, 0, 0, 1280, 720)
      else {
        ink(c, { colors: a.ink, time: a.seed, gloss: .8 }); x.fillStyle = a.light ? '#fff' : '#141416'; x.font = '800 168px Onest'; x.letterSpacing = '-9px'; x.textBaseline = 'alphabetic'
        a.words.split('\n').forEach((w, i) => x.fillText(w, 70, 380 + i * 170))
      }
      to[id] = c.toDataURL('image/jpeg', .93)
    }
    for (const [id, [, from, till, letter]] of Object.entries(CHANNELS)) {
      const c = document.createElement('canvas'); c.width = c.height = 200; const x = c.getContext('2d'), g = x.createLinearGradient(0, 0, 200, 200); g.addColorStop(0, from); g.addColorStop(1, till)
      x.fillStyle = g; x.fillRect(0, 0, 200, 200); x.fillStyle = '#fff'; x.font = '800 118px Onest'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(letter, 100, 108); to[id] = c.toDataURL('image/jpeg', .93)
    }
    return to
  }, { VIDEOS, CHANNELS })
  for (const [n, d] of Object.entries(art)) fs.writeFileSync(path.join(out, n + '.jpg'), Buffer.from(d.split(',')[1], 'base64'))
  await b.close(); console.log(Object.keys(art).length, 'pictures')
})()
