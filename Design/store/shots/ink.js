// The website's flowing colours (Website/src/components/liquid-ink.tsx: its shader is read from there), as a still picture of any size.
const source = await (await fetch('/Website/src/components/liquid-ink.tsx')).text()
const [vertex, fragment] = ['VERTEX', 'FRAGMENT'].map((n) => source.match(new RegExp('const ' + n + ' = `([^`]+)`'))[1])
const canvas = document.createElement('canvas'), gl = canvas.getContext('webgl2', { alpha: false, preserveDrawingBuffer: true })
const program = gl.createProgram()
for (const [type, code] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) { const s = gl.createShader(type); gl.shaderSource(s, code); gl.compileShader(s); gl.attachShader(program, s) }
gl.linkProgram(program); gl.useProgram(program)
const at = (n) => gl.getUniformLocation(program, n)
const rgb = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255)
export function ink(to, { colors, time = 0, calm = 0, gloss = 1, middle = [.5, .5], turn = 0 }) {
  canvas.width = to.width; canvas.height = to.height
  gl.viewport(0, 0, to.width, to.height)
  gl.uniform2f(at('size'), to.width, to.height); gl.uniform2f(at('middle'), ...middle); gl.uniform1f(at('time'), time); gl.uniform1f(at('turn'), turn)
  gl.uniform1f(at('swirl'), 0); gl.uniform1f(at('calm'), calm); gl.uniform1f(at('gloss'), gloss); gl.uniform3fv(at('c'), colors.flatMap(rgb))
  gl.drawArrays(gl.TRIANGLES, 0, 3)
  to.getContext('2d').drawImage(canvas, 0, 0)
  return to
}
