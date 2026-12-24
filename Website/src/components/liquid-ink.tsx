// LiquidInk — our own part: four colours that flow into each other like ink in oil, drawn by a shader.
// It fills the box it is in, and stands still while nobody sees it. Under a click wheel (`turning`) it turns with
// the wheel, and swirls while the wheel is moving. All inks of a page share one WebGL2 context and draw on the
// glass engine's own frame, so the glass over them bends the very picture that is on the screen.
// Without WebGL2 it is a plain gradient; with reduced motion it is one still picture.
import { useEffect, useRef } from 'react'
import type { Turning } from './glass-click-wheel'
import { getGlassEngine } from './liquid-glass/engine'

const VERTEX = `#version 300 es
void main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);}`
const FRAGMENT = `#version 300 es
precision highp float;
uniform vec2 size,middle; uniform float time,turn,swirl,calm,gloss; uniform vec3 c[4]; out vec4 o;
mat2 r(float a){float s=sin(a),k=cos(a);return mat2(k,-s,s,k);}
void main(){
  vec2 uv=gl_FragCoord.xy/size;
  vec2 p=(gl_FragCoord.xy-middle*size)/min(size.x,size.y);
  float d=length(p);
  // The whole of it turns with the wheel; its speed twists the middle ahead of the rest.
  p*=r(turn+swirl*exp(-d*d*2.6));
  vec2 q=p*1.75+vec2(.6,-.2);
  for(float i=1.;i<5.;i++){
    q.x+=.62/i*sin(i*1.55*q.y+time*.55+i*1.7);
    q.y+=.62/i*cos(i*1.45*q.x+time*.43+i*2.3);
  }
  float a=.5+.5*sin(q.x*1.35), b=.5+.5*sin(q.y*1.5+1.2), e=.5+.5*sin((q.x+q.y)*1.1+2.6);
  vec3 col=mix(c[0],c[1],smoothstep(.22,.78,a));
  col=mix(col,c[2],smoothstep(.48,.92,b));
  col=mix(col,c[3],smoothstep(.62,.97,e)*.9);
  // Light on its folds, as on something wet.
  float h=(a+b+e)*.5;
  vec3 n=normalize(vec3(-dFdx(h),-dFdy(h),7./min(size.x,size.y)));
  float wet=pow(max(dot(n,normalize(vec3(-.45,.75,.62))),0.),20.);
  col+=gloss*(wet*.34+(n.y*.5)*.12);
  // Words stand at the top: there it is calmer, near its first colour.
  col=mix(col,c[0],calm*smoothstep(.5,.92,uv.y));
  // (A grain too fine to see: without it a soft gradient shows steps.)
  col+=(fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453)-.5)/170.;
  o=vec4(clamp(col,0.,1.),1.);
}`

type Press = { canvas: HTMLCanvasElement; gl: WebGL2RenderingContext; at: Record<string, WebGLUniformLocation | null> }
let press: Press | null | undefined
function pressOf(): Press | null {
  if (press !== undefined && !press?.gl.isContextLost()) return press
  press = null
  const canvas = document.createElement('canvas')
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, preserveDrawingBuffer: true })
  if (!gl) return press
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]] as const) {
    const shader = gl.createShader(type)!
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return press
  gl.useProgram(program)
  const at = Object.fromEntries(['size', 'middle', 'time', 'turn', 'swirl', 'calm', 'gloss', 'c'].map((name) => [name, gl.getUniformLocation(program, name)]))
  return (press = { canvas, gl, at })
}

/** How many of its pixels an ink draws. It goes down, for all of them, where frames come late: a slow phone gets a softer picture, not a slower page. */
let detail = 1
let late = 0
let frames = 0
const tellPace = (dt: number) => {
  // (A page that comes back from the background has one long frame: that is not slowness.)
  if (dt > 0.2 || detail <= 0.4) return
  frames++
  if (dt > 0.024) late++
  if (frames < 90) return
  if (late > 40) {
    detail *= 0.7
    fits.forEach((fit) => fit())
  }
  frames = late = 0
}
const fits = new Set<() => void>()

const rgb = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
/** The colour, made lighter until the site's dark words read on it (4.5 to 1). */
const legibleOf = (hex: string) => {
  let c = rgb(hex)
  const shine = () => c.reduce((sum, v, i) => sum + (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4) * [0.2126, 0.7152, 0.0722][i], 0)
  while (shine() < 0.225) c = c.map((v) => v + (1 - v) * 0.06)
  return '#' + c.map((v) => Math.round(v * 255).toString(16).padStart(2, '0')).join('')
}

export type LiquidInkProps = {
  /** Four colours (#rrggbb). The first is the ground. A change flows over. */
  colors: readonly string[]
  /** Words stand on it: no colour of it is too dark for them. Default false. */
  legible?: boolean
  /** Default true. */
  flowing?: boolean
  /** Where its middle is, as shares of the box from its left and its bottom. Default the middle. */
  middle?: [number, number]
  /** The wheel it lies under. */
  turning?: Turning
  /** How much it keeps to its first colour at the top (0–1), for words that stand there. Default 0. */
  calm?: number
  /** How wet it looks (0–1). Default 1. */
  gloss?: number
  /** How fast it flows. Default 1. */
  pace?: number
  /** Glass that takes its picture of the page only when told lies on it: it is told, five times a second. */
  tells?: boolean
  /** Where in its flow it begins: two inks on a page should not be the same picture. */
  seed?: number
}

export function LiquidInk({ colors: given, legible = false, flowing = true, middle = [0.5, 0.5], turning, calm = 0, gloss = 1, pace = 1, tells = false, seed = 0 }: LiquidInkProps) {
  const colors = legible ? given.map(legibleOf) : given
  const canvas = useRef<HTMLCanvasElement>(null)
  const want = useRef({ colors: colors.flatMap(rgb), flowing, middle, calm, gloss })
  const wake = useRef(() => {})
  const key = colors.join()
  useEffect(() => {
    want.current = { colors: colors.flatMap(rgb), flowing, middle, calm, gloss }
    wake.current()
  }, [key, flowing, middle[0], middle[1], calm, gloss])

  useEffect(() => {
    const el = canvas.current!
    const engine = getGlassEngine()
    if (!engine || !pressOf()) return
    // (Only now: a canvas without alpha is black, and would hide the plain gradient where there is no WebGL2.)
    const ctx = el.getContext('2d', { alpha: false })
    if (!ctx) return
    const still = matchMedia('(prefers-reduced-motion: reduce)')
    const now = { colors: [...want.current.colors], time: seed, pace: want.current.flowing ? 1 : 0, swirl: 0 }
    let seen = false
    let told = 0
    let stop: (() => void) | null = null

    const draw = () => {
      const p = pressOf()
      if (!p || !el.width) return
      const { gl, at } = p
      const { width: w, height: h } = el
      if (p.canvas.width < w || p.canvas.height < h) {
        p.canvas.width = Math.max(p.canvas.width, w)
        p.canvas.height = Math.max(p.canvas.height, h)
      }
      const { middle: [x, y], calm: c, gloss: g } = want.current
      gl.viewport(0, 0, w, h)
      gl.uniform2f(at.size, w, h)
      gl.uniform2f(at.middle, x, y)
      gl.uniform1f(at.time, now.time)
      gl.uniform1f(at.turn, ((turning?.motion.spring.x ?? 0) * Math.PI) / 180)
      gl.uniform1f(at.swirl, now.swirl)
      gl.uniform1f(at.calm, c)
      gl.uniform1f(at.gloss, g)
      gl.uniform3fv(at.c, now.colors)
      gl.drawArrays(gl.TRIANGLES, 0, 3)
      ctx.drawImage(p.canvas, 0, p.canvas.height - h, w, h, 0, 0, w, h)
    }
    const step = (dt: number) => {
      tellPace(dt)
      const t = Math.min(dt, 0.05)
      const { colors: to, flowing: flows } = want.current
      // Each goes the same share of what is left on every frame, whatever the screen's rate.
      const near = (rate: number) => 1 - Math.exp(-t * rate)
      let far = 0
      now.colors = now.colors.map((v, i) => { const left = to[i] - v; far = Math.max(far, Math.abs(left)); return v + left * near(5) })
      now.pace += ((flows ? 1 : 0) - now.pace) * near(3)
      const speed = turning?.motion.stop ? turning.motion.spring.v : 0
      now.swirl += (Math.max(-1.5, Math.min(1.5, speed / 210)) - now.swirl) * near(6)
      now.time += t * (now.pace * pace + Math.min(2.5, Math.abs(now.swirl) * 2))
      draw()
      if (tells && (told += t) > 0.2) {
        told = 0
        el.closest('section')?.querySelectorAll('[data-glass-host]').forEach((host) => host.dispatchEvent(new Event('glass-measure')))
      }
      const moves = seen && (flows || now.pace > 0.01 || far > 0.002 || Math.abs(now.swirl) > 0.002 || !!turning?.motion.stop)
      if (!moves) stop = null
      return moves
    }
    wake.current = () => {
      if (!seen || stop) return
      if (still.matches) {
        now.colors = [...want.current.colors]
        return draw()
      }
      stop = engine.drive(step)
    }
    if (turning) turning.motion.wake = () => wake.current()
    const size = () => {
      const { clientWidth: w, clientHeight: h } = el
      // (It is soft all over: fewer pixels than the screen has look the same and leave the glass its time.)
      const scale = Math.min(1, 1200 / Math.max(w, h, 1)) * detail
      const [width, height] = [Math.round(w * scale), Math.round(h * scale)]
      if (el.width === width && el.height === height) return
      el.width = width
      el.height = height
      draw()
      wake.current()
    }
    const fit = new ResizeObserver(size)
    fit.observe(el)
    fits.add(size)
    // (At once, not with the next frame: the wave takes its picture of a new page before there is one.)
    size()
    const eye = new IntersectionObserver(([entry]) => { seen = entry.isIntersecting; wake.current() }, { rootMargin: '80px' })
    eye.observe(el)
    return () => {
      stop?.()
      fit.disconnect()
      fits.delete(size)
      eye.disconnect()
      wake.current = () => {}
    }
  }, [turning, seed, pace, tells])

  return (
    <div aria-hidden className="absolute inset-0 -z-10" style={{ background: `radial-gradient(circle at 20% 90%, ${colors[1]}, transparent 55%), radial-gradient(circle at 90% 60%, ${colors[2]}, transparent 50%), ${colors[0]}` }}>
      <canvas ref={canvas} width={0} height={0} className="block size-full" />
    </div>
  )
}
