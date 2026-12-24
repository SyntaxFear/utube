import { useEffect, useState } from 'react'
import { SONGS, artOf } from '../music'

/** A song's cover. Until it is there, the colours it has. `size` is what is asked of Apple, in px. */
export function Cover({ song, className, size = 200 }: { song: number; className: string; size?: number }) {
  const [a, b, c] = SONGS[song].colors
  const src = artOf(song, size)
  const [missing, setMissing] = useState('')
  // (Another time it may come.)
  useEffect(() => setMissing(''), [src])
  return (
    <span aria-hidden className={`block shrink-0 overflow-hidden ${className}`} style={{ background: `radial-gradient(circle at 18% 95%, ${b}, transparent 62%), radial-gradient(circle at 92% 22%, ${c}, transparent 58%), ${a}` }}>
      {/* (`crossOrigin`: the glass may only picture what the other server lets it read.) */}
      {/* (One that failed before the page woke up has told nobody: it is asked.) */}
      {missing !== src && <img key={src} ref={(img) => { if (img?.complete && !img.naturalWidth) setMissing(src) }} onError={() => setMissing(src)} src={src} crossOrigin="anonymous" alt="" draggable={false} decoding="async" className="size-full object-cover object-[50%_32%]" />}
    </span>
  )
}

export const PlayIcon = ({ playing, className = 'size-5' }: { playing: boolean; className?: string }) => (
  <svg viewBox="0 0 20 20" aria-hidden className={className} fill="currentColor">{playing ? <path d="M5 3.5h3.600v13H5zM11.400 3.500H15v13h-3.600z" /> : <path d="M5.500 3.600v12.800c0 .8.9 1.300 1.600.9l10.300-6.400c.7-.4.7-1.400 0-1.800L7.100 2.700c-.7-.4-1.600.1-1.600.9Z" />}</svg>
)

/** How far the song is; press or drag it to go to another place in it. */
export function Progress({ seconds, length, onSeek, className = '' }: { seconds: number; length: number; onSeek: (to: number) => void; className?: string }) {
  return (
    <span className={`relative flex h-6 items-center rounded-full has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-[#2788f5] ${className}`}>
      <span aria-hidden className="absolute inset-x-0 h-1.5 overflow-hidden rounded-full bg-current/18">
        <span className="block h-full origin-left bg-current transition-transform duration-250 ease-linear" style={{ transform: `scaleX(${Math.min(1, seconds / length)})` }} />
      </span>
      <input type="range" aria-label="Place in the song" min={0} max={Math.floor(length)} step={1} value={Math.min(Math.floor(seconds), Math.floor(length))} onChange={(event) => onSeek(Number(event.target.value))} className="absolute inset-0 size-full cursor-pointer opacity-0" />
    </span>
  )
}
