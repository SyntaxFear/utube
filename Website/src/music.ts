// The music of the site: ten recordings, one player. Everything that shows or steers it (the wheel, the iPhone's
// widgets, its list and its equalizer) reads and calls this file, so all of them always agree.
// `?quiet` in the address plays without sound, for testing.
import { useSyncExternalStore } from 'react'

export type Song = { id: string; title: string; artist: string; style: string; year: string; length: number; colors: readonly [string, string, string, string] }

export const SONGS: readonly Song[] = [
  { id: 'spring', title: 'Spring', artist: 'Vivaldi', style: 'Baroque', year: '1725', length: 213, colors: ['#8edb8a', '#2f9e6b', '#f6f3a3', '#5cc27c'] },
  { id: 'entertainer', title: 'The Entertainer', artist: 'Scott Joplin', style: 'Ragtime', year: '1902', length: 189.5, colors: ['#ff5a45', '#ff9f2e', '#ffd166', '#d3202c'] },
  { id: 'nocturne', title: 'Nocturne', artist: 'Chopin', style: 'Piano', year: '1832', length: 276.7, colors: ['#a9b8ff', '#5b6ee8', '#f3d9ff', '#7f8cf5'] },
  { id: 'blues', title: 'St. Louis Blues', artist: 'Bessie Smith', style: 'Blues', year: '1925', length: 189.6, colors: ['#5fb4ff', '#1668d6', '#c4ecff', '#2f8cf0'] },
  { id: 'king', title: 'Mountain King', artist: 'Grieg', style: 'Orchestra', year: '1875', length: 151.9, colors: ['#ffb14a', '#d9571d', '#ffe39a', '#f0812a'] },
  { id: 'caruso', title: '’O sole mio', artist: 'Enrico Caruso', style: 'Italian song', year: '1916', length: 202, colors: ['#ffcf4d', '#ff8a3c', '#fff0b3', '#ffa62b'] },
  { id: 'rhapsody', title: 'Rhapsody in Blue', artist: 'George Gershwin', style: 'Jazz', year: '1924', length: 261.1, colors: ['#5fd3e6', '#1b7fb0', '#d6f7f2', '#2fa6cf'] },
  { id: 'choclo', title: 'El choclo', artist: 'Peerless Orchestra', style: 'Tango', year: '1914', length: 187.5, colors: ['#ff7f9f', '#cf2456', '#ffd0c2', '#f0476f'] },
  { id: 'danube', title: 'Blue Danube', artist: 'Johann Strauss', style: 'Waltz', year: '1866', length: 263.3, colors: ['#b7a4ff', '#7449dc', '#ffd6ef', '#9470f0'] },
  { id: 'stars', title: 'Stars and Stripes', artist: 'Sousa’s Band', style: 'March', year: '1908', length: 141.8, colors: ['#ff8a80', '#e0343c', '#ffe9e2', '#6f9df2'] },
]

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

export type Music = { at: number; playing: boolean; speed: number; sleep: number; eq: boolean; bands: readonly number[]; shuffle: boolean; repeat: boolean; played: readonly number[] }
let state: Music = { at: 0, playing: false, speed: 1, sleep: 0, eq: false, bands: SOUNDS['Bass boost'], shuffle: false, repeat: false, played: [] }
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
let sound: { context: AudioContext; filters: BiquadFilterNode[] } | undefined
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
  audio.muted = quiet()
  audio.addEventListener('timeupdate', tick)
  audio.addEventListener('seeked', tick)
  // (Only what the browser itself stops: a call, another app. Changing the song pauses too, for a moment.)
  audio.addEventListener('pause', () => { if (!audio!.ended && audio!.readyState > 2) set({ playing: false }) })
  audio.addEventListener('play', () => set({ playing: true }))
  audio.addEventListener('ended', () => void music.play(state.repeat ? state.at : following()))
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
  const { id, title, artist } = SONGS[at]
  const src = `/music/${id}.m4a`
  if (!el.src.endsWith(src)) {
    el.src = src
    el.defaultPlaybackRate = el.playbackRate = state.speed
    if (navigator.mediaSession) navigator.mediaSession.metadata = new MediaMetadata({ title, artist, album: 'UTube', artwork: [{ src: '/icon.png', sizes: '256x256', type: 'image/png' }] })
    second = 0
    tick()
  }
  return el
}
const round = (at: number) => ((at % SONGS.length) + SONGS.length) % SONGS.length

/** What comes after this song: the next, or with shuffle any other. */
const following = () => (state.shuffle ? state.at + 1 + Math.floor(Math.random() * (SONGS.length - 1)) : state.at + 1)

/** The equalizer is put in the way of the sound the first time it is asked for: without it the browser plays the file itself, which goes on behind a locked screen. */
function wire() {
  if (sound) return sound
  const context = new AudioContext()
  const filters = BANDS.map((frequency, i) => {
    const type = i === 0 ? 'lowshelf' : i === BANDS.length - 1 ? 'highshelf' : 'peaking'
    return new BiquadFilterNode(context, { type, frequency, Q: 1.1 })
  })
  // (Room for what the bands add, or loud places would crackle.)
  const room = new GainNode(context, { gain: 0.6 })
  const chain: AudioNode[] = [context.createMediaElementSource(player()), room, ...filters]
  chain.reduce((from, to) => from.connect(to))
  filters[filters.length - 1].connect(context.destination)
  return (sound = { context, filters })
}
const tune = () => {
  if (!sound && !state.eq) return
  const { context, filters } = wire()
  void context.resume()
  filters.forEach((filter, i) => filter.gain.setTargetAtTime(state.eq ? state.bands[i] : 0, context.currentTime, 0.03))
}

export const music = {
  /** Plays a song, or goes on with the one that is on. Settles when it sounds; call it from a press. */
  async play(at = state.at) {
    const to = round(at)
    const el = load(to)
    set({ at: to, playing: true, played: [to, ...state.played.filter((song) => song !== to)] })
    void sound?.context.resume()
    try {
      await el.play()
    } catch (error) {
      // (Another song was asked for before this one began: that one has the say.)
      if ((error as Error).name !== 'AbortError') set({ playing: false })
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
    const to = by > 0 ? following() : state.at + by
    if (state.playing) return void music.play(to)
    set({ at: round(to) })
    if (audio) load(state.at)
  },
  seek(to: number) {
    const el = load(state.at)
    const { length } = SONGS[state.at]
    el.currentTime = Math.max(0, Math.min(length - 0.5, to))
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
  shuffle: () => set({ shuffle: !state.shuffle }),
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
