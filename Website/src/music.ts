// The music of the site: thirty seconds each of ten loved songs, one player. Everything that shows or steers it (the wheel, the iPhone's
// widgets, its list and its equalizer) reads and calls this file, so all of them always agree.
// `?quiet` in the address plays without sound, for testing.
import { useSyncExternalStore } from 'react'

export type Song = {
  title: string
  artist: string
  style: string
  year: string
  /** Seconds of the preview. */
  length: number
  colors: readonly [string, string, string, string]
  /** The same mood after dark: a wallpaper that white words read on. */
  night: readonly [string, string, string, string]
  /** Apple's own preview and cover, from Apple's servers, and the song on Apple Music. None of it is kept on this site. */
  src: string
  art: string
  link: string
}

export const SONGS: readonly Song[] = [
  { title: 'Billie Jean', artist: 'Michael Jackson', style: 'Pop', year: '1982', length: 30, colors: ['#ffd98f', '#eda843', '#fff3d6', '#86b8e6'], night: ['#1f3f78', '#3f82d0', '#132650', '#7a6fe0'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/dc/bc/8a/dcbc8a3e-4ce1-c00d-cc02-eda2212053c7/mzaf_8347559338388601510.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music115/v4/32/4f/fd/324ffda2-9e51-8f6a-0c2d-c6fd2b41ac55/074643811224.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/billie-jean/269572838?i=269573364' },
  { title: 'Lose Yourself', artist: 'Eminem', style: 'Rap', year: '2002', length: 30, colors: ['#ffb84f', '#d9741a', '#ffe5ad', '#93a9c0'], night: ['#24324f', '#d9772b', '#161f35', '#4f6a92'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/13/5a/61/135a6154-8ca2-0523-1fa2-f4ac0ea9e1e7/mzaf_13242749689945681184.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music125/v4/08/23/fc/0823fcd9-cb44-695b-32bf-b3bf51d9f800/00606949351229.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/lose-yourself/1440903339?i=1440903439' },
  { title: 'Blinding Lights', artist: 'The Weeknd', style: 'Synth pop', year: '2019', length: 30, colors: ['#ff7466', '#c4161c', '#ffbd8a', '#ee4a40'], night: ['#8c0f1c', '#e02a35', '#520815', '#ff5c4d'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/19/d6/60/19d660ff-e3a9-8377-15a3-ce4b28e89cac/mzaf_18422426156481158187.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music125/v4/6f/bc/e6/6fbce6c4-c38c-72d8-4fd0-66cfff32f679/20UMGIM12176.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/blinding-lights/1499378108?i=1499378607' },
  { title: 'California Love', artist: '2Pac, Dr. Dre', style: 'Hip-hop', year: '1995', length: 30, colors: ['#ffc978', '#dd7f33', '#fff0cf', '#d0603a'], night: ['#7d2412', '#e36a28', '#4a1208', '#c23b1e'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/62/70/83/62708320-c29a-05c1-444e-f54a4dc11b78/mzaf_180909787822676774.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music124/v4/72/00/89/720089d8-c063-a323-e0cc-de921e50b968/00602527051789.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/california-love-feat-roger-troutman-dr-dre/1440661662?i=1440662041' },
  { title: 'Bohemian Rhapsody', artist: 'Queen', style: 'Rock', year: '1975', length: 30, colors: ['#ff9fb6', '#6a7be0', '#ffe29a', '#5cc6d0'], night: ['#3a2f8f', '#c24a86', '#1d7f8f', '#5d63d6'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/bb/4e/34/bb4e34c4-4ab4-3e20-f540-ab21d4ffaeec/mzaf_4435862130650849095.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/dd/86/92/dd86925d-484d-8ee7-3985-ef3264214269/602527644264.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/bohemian-rhapsody/6781023399?i=6781023657' },
  { title: 'Crazy in Love', artist: 'Beyoncé, JAY-Z', style: 'R&B', year: '2003', length: 30, colors: ['#a9c8e6', '#5a86b4', '#d5e6f4', '#dcae98'], night: ['#2c4a70', '#6d94c4', '#8a5870', '#1f3452'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/7a/7f/b3/7a7fb397-c707-f7a6-93be-1db3cd1c7fcb/mzaf_10719026518601275807.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music/03/c5/d4/mzi.ldvrmhxt.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/crazy-in-love-feat-ja%C3%BF-z/201274359?i=201274644' },
  { title: 'Three Little Birds', artist: 'Bob Marley', style: 'Reggae', year: '1977', length: 30, colors: ['#8fd67a', '#eda63a', '#ffe57e', '#e05c3e'], night: ['#14603a', '#c98a1b', '#0d3f27', '#b03a26'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/af/fc/90/affc9056-e658-fe90-0f07-a8790d1d7265/mzaf_9608562567489878696.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/3c/c2/0d/3cc20dcc-8f4e-f060-36dd-7de52a7ec8fe/12UMGIM14712.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/three-little-birds/1469575763?i=1469575900' },
  { title: 'Smells Like Teen Spirit', artist: 'Nirvana', style: 'Grunge', year: '1991', length: 30, colors: ['#8fc0da', '#35719a', '#d8ebf2', '#5f9dbd'], night: ['#123f5e', '#3b86b0', '#0b2a41', '#5fa6c9'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/2d/62/33/2d62330f-6c10-dc3a-3ac5-b995e40e111e/mzaf_14207912607352697560.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music115/v4/7b/58/c2/7b58c21a-2b51-2bb2-e59a-9bb9b96ad8c3/00602567924166.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/smells-like-teen-spirit/1413920644?i=1413921155' },
  { title: 'One More Time', artist: 'Daft Punk', style: 'Electronic', year: '2000', length: 30, colors: ['#b7a4ff', '#ff7ac0', '#8fe3ff', '#ffd08a'], night: ['#3b2a8c', '#c23f97', '#1f6fa8', '#6a4fd6'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/5d/93/d8/5d93d83f-ad1e-da4d-1d79-9937bdff24ec/mzaf_14396932211949300852.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/fd/4a/77/fd4a77db-0ebc-d043-41a2-f32fa1bb0fb4/dj.qrikkdwj.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/one-more-time/697194953?i=697195462' },
  { title: 'Für Elise', artist: 'Beethoven, Lang Lang', style: 'Classical', year: '1810', length: 30, colors: ['#ecdcbc', '#c9a45e', '#f6e6cb', '#de7663'], night: ['#3d2f52', '#b0576a', '#2a2040', '#7a6aa0'], src: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/b5/93/0e/b5930ecb-2a73-0569-a2af-a20de4933c07/mzaf_4088218122371130521.plus.aac.p.m4a', art: 'https://is1-ssl.mzstatic.com/image/thumb/Music125/v4/20/f3/18/20f318ef-89d6-73a7-7c66-d0cd8b4d003c/18UMGIM83169.rgb.jpg/600x600bb.jpg', link: 'https://music.apple.com/us/album/bagatelle-no-25-in-a-minor-woo-59-f%C3%BCr-elise/1448483849?i=1448484233' },
]
/** Apple makes its covers in any size. */
export const artOf = (song: number, size: number) => SONGS[song].art.replace('600x600', `${size}x${size}`)

/** The middles of the ten bands, in Hz, and what the names stand for, in dB. */
export const BANDS = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
export const SOUNDS: Record<string, readonly number[]> = {
  Flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  'Bass boost': [7, 6, 4, 2, 0, 0, 0, 0, 0, 0],
  Bright: [0, 0, 0, 0, 0, 1, 3, 4, 6, 7],
  Voice: [-4, -3, -1, 1, 4, 5, 4, 2, 0, -1],
}
export const SPEEDS = [1, 1.25, 1.5, 0.75]
/** Minutes. 0 is off. */
export const SLEEPS = [0, 15, 30, 60]

export type Music = { at: number; playing: boolean; speed: number; sleep: number; eq: boolean; bands: readonly number[]; shuffle: boolean; repeat: boolean; played: readonly number[]
  /** With shuffle: what comes next, already drawn, so that what is shown as next is next. */
  queue: readonly number[]
  /** The song a wheel is at, played or not. */
  picked: number
  /** The last song that was asked for did not come. */
  failed: boolean }
let state: Music = { at: 0, playing: false, speed: 1, sleep: 0, eq: false, bands: SOUNDS['Bass boost'], shuffle: false, repeat: false, played: [], queue: [], picked: 0, failed: false }
const atFirst = state
const heard = new Set<() => void>()
const set = (next: Partial<Music>) => {
  state = { ...state, ...next }
  heard.forEach((tell) => tell())
}
const onMusic = (tell: () => void) => {
  heard.add(tell)
  return () => void heard.delete(tell)
}
export const useMusic = () => useSyncExternalStore(onMusic, () => state, () => atFirst)

let audio: HTMLAudioElement | undefined
let sound: { context: AudioContext; filters: BiquadFilterNode[]; room: GainNode } | undefined
let sleeping = 0
const quiet = () => new URLSearchParams(location.search).has('quiet')

/** Where the song is, in seconds, four times a second. */
const ticks = new Set<() => void>()
let second = 0
export const useSeconds = () =>
  useSyncExternalStore(
    (tell) => {
      ticks.add(tell)
      return () => void ticks.delete(tell)
    },
    () => second,
    () => 0,
  )
const tick = () => {
  second = audio && audio.src ? Math.round(audio.currentTime * 4) / 4 : 0
  ticks.forEach((tell) => tell())
}

function player() {
  if (audio) return audio
  audio = new Audio()
  audio.preload = 'none'
  // (Without it the equalizer would not be allowed to touch sound from another server.)
  audio.crossOrigin = 'anonymous'
  audio.muted = quiet()
  audio.addEventListener('timeupdate', tick)
  audio.addEventListener('seeked', tick)
  // (Only what the browser itself stops: a call, another app. Changing the song pauses too, for a moment.)
  audio.addEventListener('pause', () => { if (!audio!.ended && audio!.readyState > 2) set({ playing: false }) })
  audio.addEventListener('play', () => set({ playing: true }))
  // (Also in the middle of a song, when the connection goes.)
  audio.addEventListener('error', () => { if (audio!.error) set({ playing: false, failed: true }) })
  audio.addEventListener('ended', () => void music.play(state.repeat ? state.at : upNext(state)[0]))
  const session = navigator.mediaSession
  if (session) {
    session.setActionHandler('play', () => void music.play())
    session.setActionHandler('pause', () => music.pause())
    session.setActionHandler('nexttrack', () => music.skip(1))
    session.setActionHandler('previoustrack', () => music.skip(-1))
  }
  return audio
}
const load = (at: number) => {
  const el = player()
  const { title, artist, src } = SONGS[at]
  // (An element whose song did not come plays nothing any more until it is given one again.)
  if (el.src !== src || el.error) {
    el.src = src
    // (A place that was asked for before the last song was there would be this one's.)
    el.currentTime = 0
    el.defaultPlaybackRate = el.playbackRate = state.speed
    if (navigator.mediaSession) navigator.mediaSession.metadata = new MediaMetadata({ title, artist, album: 'UTube', artwork: [{ src: artOf(at, 600), sizes: '600x600', type: 'image/jpeg' }] })
    second = 0
    tick()
  }
  return el
}
const round = (at: number) => ((at % SONGS.length) + SONGS.length) % SONGS.length

const mixed = (songs: number[]) => songs.map((song) => [Math.random(), song]).sort(([a], [b]) => a - b).map(([, song]) => song)
/** The queue of a shuffle, without `at`, and long enough to be shown. */
const drawn = (queue: readonly number[], at: number) => {
  const left = queue.filter((song) => song !== at)
  return left.length > 4 ? left : [...left, ...mixed(SONGS.map((_, i) => i).filter((i) => i !== at && !left.includes(i)))]
}
/** The songs after this one, in the order they will come. */
export const upNext = (now: Music) => (now.shuffle ? now.queue : SONGS.slice(1).map((_, i) => (now.at + 1 + i) % SONGS.length))
/** Where a shuffle has been, for the way back. */
const past: number[] = []

/** The equalizer is put in the way of the sound the first time it is asked for: without it the browser plays the file itself, which goes on behind a locked screen. */
function wire() {
  if (sound) return sound
  const session = (navigator as Navigator & { audioSession?: { type: string } }).audioSession
  // (Safari: like a player's sound, not like a game's, which the switch at a phone's side silences.)
  if (session) session.type = 'playback'
  const context = new AudioContext()
  const filters = BANDS.map((frequency, i) => {
    const type = i === 0 ? 'lowshelf' : i === BANDS.length - 1 ? 'highshelf' : 'peaking'
    return new BiquadFilterNode(context, { type, frequency, Q: 1.1 })
  })
  // (Room for what the bands add, or loud places would crackle.)
  const room = new GainNode(context, { gain: 1 })
  const chain: AudioNode[] = [context.createMediaElementSource(player()), room, ...filters]
  chain.reduce((from, to) => from.connect(to))
  filters[filters.length - 1].connect(context.destination)
  return (sound = { context, filters, room })
}
const tune = () => {
  if (!sound && !state.eq) return
  const { context, filters, room } = wire()
  void context.resume()
  room.gain.setTargetAtTime(state.eq ? 0.6 : 1, context.currentTime, 0.03)
  filters.forEach((filter, i) => filter.gain.setTargetAtTime(state.eq ? state.bands[i] : 0, context.currentTime, 0.03))
}

export const music = {
  /** Plays a song, or goes on with the one that is on. Tells whether it sounds; call it from a press. */
  async play(at = state.at, back = false) {
    const to = round(at)
    const el = load(to)
    if (state.shuffle && !back && to !== state.at) past.push(state.at)
    set({ at: to, picked: to, playing: true, failed: false, queue: state.shuffle ? drawn(state.queue, to) : [], played: [to, ...state.played.filter((song) => song !== to)] })
    void sound?.context.resume()
    try {
      await el.play()
      return true
    } catch (error) {
      // (Another song was asked for before this one began: that one has the say.)
      if ((error as Error).name === 'AbortError') return true
      set({ playing: false, failed: (error as Error).name === 'NotSupportedError' || !!el.error })
      return false
    }
  },
  pause() {
    audio?.pause()
    set({ playing: false })
  },
  toggle: () => (state.playing ? music.pause() : void music.play()),
  /** To another song: it plays if one was playing. Back goes to the beginning of the song first, once it is three seconds in. */
  skip(by: number) {
    if (by < 0 && audio && audio.currentTime > 3) return music.seek(0)
    const before = by < 0 && state.shuffle ? past.pop() : undefined
    const to = round(by > 0 ? upNext(state)[0] : (before ?? state.at + by))
    if (state.playing) return void music.play(to, by < 0)
    if (state.shuffle && by > 0) past.push(state.at)
    set({ at: to, picked: to, failed: false, queue: state.shuffle ? drawn(state.queue, to) : [] })
    if (audio) load(to)
  },
  seek(to: number) {
    const el = load(state.at)
    const { length } = SONGS[state.at]
    el.currentTime = Math.max(0, Math.min(length - 0.5, to))
    // (Before the song is there the browser says nothing of it.)
    tick()
  },
  jump: (by: number) => music.seek((audio?.currentTime ?? 0) + by),
  speed() {
    const speed = SPEEDS[(SPEEDS.indexOf(state.speed) + 1) % SPEEDS.length]
    if (audio) audio.defaultPlaybackRate = audio.playbackRate = speed
    set({ speed })
  },
  sleep() {
    const sleep = SLEEPS[(SLEEPS.indexOf(state.sleep) + 1) % SLEEPS.length]
    clearTimeout(sleeping)
    if (sleep) sleeping = window.setTimeout(() => { music.pause(); set({ sleep: 0 }) }, sleep * 60_000)
    set({ sleep })
  },
  shuffle() {
    past.length = 0
    set({ shuffle: !state.shuffle, queue: state.shuffle ? [] : drawn([], state.at) })
  },
  /** All of them, mixed, beginning with another one. */
  mix() {
    if (!state.shuffle) music.shuffle()
    void music.play(state.queue[0])
  },
  pick: (song: number) => { if (song !== state.picked) set({ picked: song }) },
  repeat: () => set({ repeat: !state.repeat }),
  forget: () => set({ played: [] }),
  /** The system's own list of speakers, where the browser has one. */
  speakers() {
    const el = load(state.at) as HTMLAudioElement & { webkitShowPlaybackTargetPicker?: () => void }
    if (el.webkitShowPlaybackTargetPicker) el.webkitShowPlaybackTargetPicker()
    else el.remote?.prompt().catch(() => {})
  },
  equalize(next: { eq?: boolean; bands?: readonly number[] }) {
    set(next)
    tune()
  },
}

export const clock = (seconds: number) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`

/** The small tick of a click wheel. Made here, not a recording. */
let clicker: AudioContext | undefined
export function click() {
  if (quiet()) return
  try {
    clicker ??= new AudioContext()
    if (clicker.state !== 'running') return void clicker.resume()
    const length = Math.round(clicker.sampleRate * 0.006)
    const buffer = clicker.createBuffer(1, length, clicker.sampleRate)
    const data = buffer.getChannelData(0)
    for (let i = 0; i < length; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / length) ** 5
    const source = new AudioBufferSourceNode(clicker, { buffer })
    source.connect(new GainNode(clicker, { gain: 0.12 })).connect(clicker.destination)
    source.start()
  } catch {}
}
