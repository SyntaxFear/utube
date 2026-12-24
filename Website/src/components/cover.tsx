import { SONGS, artOf } from '../music'

/** A song's cover. Until it is there, the colours it has. `size` is what is asked of Apple, in px. */
export function Cover({ song, className, size = 200 }: { song: number; className: string; size?: number }) {
  const [a, b, c] = SONGS[song].colors
  return (
    <span aria-hidden className={`block shrink-0 overflow-hidden ${className}`} style={{ background: `radial-gradient(circle at 18% 95%, ${b}, transparent 62%), radial-gradient(circle at 92% 22%, ${c}, transparent 58%), ${a}` }}>
      {/* (`crossOrigin`: the glass may only picture what the other server lets it read.) */}
      <img key={song} src={artOf(song, size)} crossOrigin="anonymous" alt="" draggable={false} decoding="async" className="size-full object-cover object-[50%_32%]" />
    </span>
  )
}

export const PlayIcon = ({ playing, className = 'size-5' }: { playing: boolean; className?: string }) => (
  <svg viewBox="0 0 20 20" aria-hidden className={className} fill="currentColor">{playing ? <path d="M5 3.5h3.600v13H5zM11.400 3.500H15v13h-3.600z" /> : <path d="M5.500 3.600v12.800c0 .8.9 1.300 1.600.9l10.300-6.400c.7-.4.7-1.400 0-1.800L7.100 2.700c-.7-.4-1.600.1-1.600.9Z" />}</svg>
)
export const SkipIcon = ({ back = false, className = 'h-4 w-6' }: { back?: boolean; className?: string }) => (
  <svg viewBox="0 0 24 16" aria-hidden className={`${className} ${back ? '-scale-x-100' : ''}`} fill="currentColor"><path d="M1 1.800v12.400c0 .8.8 1.200 1.400.8L12 9v5.200c0 .8.8 1.200 1.400.8l9.200-6.200c.6-.4.6-1.200 0-1.600L13.400 1c-.6-.4-1.400 0-1.400.8V7L2.400 1C1.800.6 1 1 1 1.800Z" /></svg>
)

/** How far the song is; press or drag it to go to another place in it. */
export function Progress({ seconds, length, onSeek, className = '' }: { seconds: number; length: number; onSeek: (to: number) => void; className?: string }) {
  return (
    <span className={`relative flex h-6 items-center ${className}`}>
      <span aria-hidden className="absolute inset-x-0 h-1.5 overflow-hidden rounded-full bg-current/18">
        <span className="block h-full origin-left bg-current transition-transform duration-250 ease-linear" style={{ transform: `scaleX(${Math.min(1, seconds / length)})` }} />
      </span>
      <input type="range" aria-label="Place in the song" min={0} max={Math.floor(length)} step={1} value={Math.min(Math.floor(seconds), Math.floor(length))} onChange={(event) => onSeek(Number(event.target.value))} className="absolute inset-0 size-full cursor-pointer opacity-0" />
    </span>
  )
}
