// The app's real screens (../screens/*.png, 1320 × 2868), with the drawn covers in the places of the flat demo ones.
const image = async (n) => { const i = new Image(); i.src = `../screens/${n}.png`; await i.decode(); return i }
const LIST = ['City Lights', 'Morning Light', 'Paper Planes', 'Slow River', 'Tbilisi at Night', 'Warm Rain']
const BANDS = { 'Morning Light': 'Evening Club', 'Paper Planes': 'Soft Harbor', 'Slow River': 'Soft Harbor', 'Tbilisi at Night': 'Evening Club' }
export async function screens(art) {
  const put = (x, name, l, t, w, h, r, dim = 1) => {
    x.save(); x.beginPath(); x.roundRect(l, t, w, h, r); x.clip()
    const k = Math.max(w, h) / 1200; x.drawImage(art[name], l + (w - 1200 * k) / 2, t + (h - 1200 * k) * .62, 1200 * k, 1200 * k)
    if (dim < 1) { x.fillStyle = `rgb(0 0 0 / ${1 - dim})`; x.fillRect(l, t, w, h) }
    x.restore()
  }
  return async (n) => {
    const c = document.createElement('canvas'); c.width = 1320; c.height = 2868; const x = c.getContext('2d', { willReadFrequently: true })
    const real = await image(n); x.drawImage(real, 0, 0)
    if (n === 'player') put(x, LIST[0], 96, 541, 1128, 1128, 66)
    if (n === 'widget') {
      put(x, LIST[0], 146, 335, 1028, 629, 62)
      // (The Home Screen's name under the widget throws a shadow on it.)
      x.fillStyle = '#fff'; x.fillRect(440, 2072, 440, 41)
    }
    if (n === 'classic') put(x, LIST[0], 164, 483, 593, 593, 0)
    if (n === 'equalizer') {
      // The sheet lies over the cover: only what is above it changes.
      x.save(); x.beginPath(); x.rect(0, 0, 1320, 955); x.clip(); put(x, LIST[0], 96, 541, 1128, 1128, 66, .79); x.restore()
    }
    if (n === 'offline') {
      const mark = x.getImageData(48, 487, 150, 150)
      LIST.forEach((name, i) => {
        const y = 487 + i * 186; put(x, name, 47, y - 1, 152, 152, 25)
        if (BANDS[name]) { x.fillStyle = '#fff'; x.fillRect(228, y + 78, 420, 58); x.fillStyle = '#8a8a8e'; x.font = '400 36px -apple-system, "SF Pro Text"'; x.textBaseline = 'alphabetic'; x.fillText(BANDS[name], 233, y + 112) }
      })
      // The playing song's little bars, taken from the real screen.
      x.save(); x.beginPath(); x.roundRect(47, 486, 152, 152, 25); x.clip(); x.fillStyle = 'rgb(0 0 0 / .42)'; x.fillRect(47, 486, 152, 152); x.restore()
      const now = x.getImageData(48, 487, 150, 150)
      for (let i = 0; i < mark.data.length; i += 4) { const px = (i / 4) % 150, py = i / 600 | 0; if (px < 38 || px > 112 || py < 38 || py > 112) continue; const a = Math.max(0, Math.min(1, (mark.data[i + 2] - 48) / 90)); for (let k = 0; k < 3; k++) now.data[i + k] += (255 - now.data[i + k]) * a }
      x.putImageData(now, 48, 487)
      put(x, LIST[0], 98, 2468, 110, 110, 22)
    }
    return c
  }
}
