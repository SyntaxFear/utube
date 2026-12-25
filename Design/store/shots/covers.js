// Covers for the demo songs, drawn here: nobody else's art is on the store page.
import { ink } from './ink.js'
const N = 1200
const make = (colors, time, draw, o = {}) => {
  const c = document.createElement('canvas'); c.width = c.height = N
  ink(c, { colors, time, gloss: .6, ...o }); const x = c.getContext('2d'); draw(x)
  // A little grain, as on print.
  const g = document.createElement('canvas'); g.width = g.height = 300; const y = g.getContext('2d'), d = y.createImageData(300, 300); let r = 7
  for (let i = 0; i < d.data.length; i += 4) { r = (r * 16807) % 2147483647; const v = r % 255; d.data[i] = d.data[i + 1] = d.data[i + 2] = v; d.data[i + 3] = 13 }
  y.putImageData(d, 0, 0); x.globalCompositeOperation = 'overlay'; x.fillStyle = x.createPattern(g, 'repeat'); x.fillRect(0, 0, N, N); x.globalCompositeOperation = 'source-over'
  return c
}
const fade = (x, y0, y1, ...stops) => { const g = x.createLinearGradient(0, y0, 0, y1); stops.forEach((s, i) => g.addColorStop(i / (stops.length - 1), s)); return g }
const disc = (x, cx, cy, r, fill) => { x.fillStyle = fill; x.beginPath(); x.arc(cx, cy, r, 0, 7); x.fill() }
const wave = (x, y, h, len, off, fill) => { x.fillStyle = fill; x.beginPath(); x.moveTo(0, N); for (let i = 0; i <= N; i += 8) x.lineTo(i, y + Math.sin(i / len + off) * h + Math.sin(i / len / 2.3 + off * 2) * h * .5); x.lineTo(N, N); x.fill() }
export async function covers() {
  return {
    'City Lights': make(['#ff9a5a', '#ff5d73', '#ffcf7d', '#7b4bd0'], 2.2, (x) => {
      x.globalAlpha = .82; x.fillStyle = fade(x, 0, 950, '#5a3ec8', '#c552a8', '#ff7f6b', '#ffc071'); x.fillRect(0, 0, N, N); x.globalAlpha = 1
      disc(x, 600, 560, 330, fade(x, 230, 890, '#fff6d8', '#ffd07a', '#ff7d5e'))
      const row = (seed, top, ink_, lit, w0) => { let r = seed, px = -30; const rnd = () => (r = (r * 16807) % 2147483647) / 2147483647
        while (px < N) { const w = w0 + rnd() * 70, h = N - top - rnd() * 250 + 60; x.fillStyle = ink_; x.beginPath(); x.roundRect(px, N - h, w, h + 30, [10, 10, 0, 0]); x.fill()
          for (let wy = N - h + 30; wy < N - 30; wy += 46) for (let wx = px + 20; wx < px + w - 24; wx += 34) if (rnd() < lit) { x.fillStyle = rnd() < .5 ? '#ffd98a' : '#ffb06a'; x.beginPath(); x.roundRect(wx, wy, 14, 22, 3); x.fill() }
          px += w + 6 } }
      row(91, 700, '#8a3f86', .1, 96); row(17, 850, '#2a1a4a', .42, 104)
    }),
    'Morning Light': make(['#fff0d6', '#ffe0b0', '#ffc9a3', '#fff7ea'], 6, (x) => { ['#ff6b4a', '#ff9160', '#ffb47c', '#ffd49c', '#fff0cf'].forEach((c, i) => disc(x, 600, 1010, 640 - i * 122, c)); x.fillStyle = '#f0503c'; x.fillRect(0, 1010, N, 190) }),
    'Paper Planes': make(['#cdb7ff', '#8f7bff', '#ffb3dc', '#e8e0ff'], 11, (x) => {
      x.setLineDash([2, 34]); x.lineCap = 'round'; x.lineWidth = 13; x.strokeStyle = '#ffffffd0'; x.beginPath(); x.moveTo(70, 1010); x.bezierCurveTo(420, 1120, 560, 700, 330, 690); x.bezierCurveTo(150, 690, 260, 960, 560, 770); x.stroke(); x.setLineDash([])
      const f = (c, ...p) => { x.fillStyle = c; x.beginPath(); p.forEach(([a, b], i) => x[i ? 'lineTo' : 'moveTo'](a, b)); x.fill() }
      f('#ffffff', [1050, 210], [360, 500], [600, 610]); f('#d9ceff', [1050, 210], [600, 610], [640, 850]); f('#ffffff', [1050, 210], [700, 670], [900, 780]); f('#b7a4f5', [640, 850], [600, 610], [735, 705])
    }),
    'Slow River': make(['#c9fff0', '#7fe3e0', '#fff3c4', '#a8f0ff'], 15, (x) => { disc(x, 860, 330, 130, '#fff8dc'); ['#5fd4d6', '#31b3c4', '#178ea9', '#0d6a8c', '#0b4a6e'].forEach((c, i) => wave(x, 560 + i * 135, 48, 150 - i * 8, i * 1.9, c)) }),
    'Tbilisi at Night': make(['#1b1c56', '#3a2a86', '#8a3f9c', '#ff7d8f'], 4.2, (x) => {
      disc(x, 830, 300, 118, '#ffe9c4'); disc(x, 782, 272, 104, '#4a2f8c'); wave(x, 700, 70, 190, 1, '#2c2168'); wave(x, 850, 60, 150, 3.4, '#1a1548'); let r = 5
      for (let i = 0; i < 90; i++) { r = (r * 16807) % 2147483647; const a = r % N; r = (r * 16807) % 2147483647; disc(x, a, 900 + (r % 290), 4 + (r % 5), i % 3 ? '#ffd27a' : '#ff9f7a') }
    }),
    'Warm Rain': make(['#d8f7a8', '#7fd08a', '#2f9a86', '#fff6b0'], 19, (x) => { x.lineCap = 'round'; let r = 11; for (let i = 0; i < 46; i++) { r = (r * 16807) % 2147483647; const a = (r % 1500) - 100; r = (r * 16807) % 2147483647; const b = r % 1200, l = 70 + (r % 150); x.lineWidth = 12 + (r % 12); x.strokeStyle = i % 4 ? '#ffffffa8' : '#0f5e5cb0'; x.beginPath(); x.moveTo(a, b); x.lineTo(a - l * .42, b + l); x.stroke() } }),
  }
}
