// The app's real screens (../screens/*.png, 1320 × 2868), captured in the simulator with the demo songs of songs.cjs.
const image = async (n) => { const i = new Image(); i.src = `../screens/${n}.png`; await i.decode(); return i }
export const screens = async () => async (n) => {
  const c = document.createElement('canvas'); c.width = 1320; c.height = 2868; const x = c.getContext('2d')
  x.drawImage(await image(n), 0, 0)
  // (The Home Screen's name under the widget throws a shadow on it.)
  if (n === 'widget') { x.fillStyle = '#fff'; x.fillRect(440, 2072, 440, 41) }
  return c
}
