import type { ReactNode } from 'react'
import { SONGS, useMusic } from '../music'
import { WIDE } from '../shell'
import { LiquidInk } from './liquid-ink'

/** The top of a page: its name, large, on the colours of the song that is on. */
export function PageHead({ title, text, seed }: { title: string; text: ReactNode; seed: number }) {
  const { at } = useMusic()
  return (
    <div className={`mt-6 ${WIDE}`}>
      <div className="relative isolate flex min-h-[calc(var(--k)*26.25rem)] flex-col low:min-h-[15rem] justify-end overflow-hidden rounded-[calc(var(--k)*2.5rem)] p-7 md:p-14">
        <LiquidInk legible colors={SONGS[at].colors} seed={seed} />
        <h1 tabIndex={-1} className="rise outline-none text-[clamp(56px,11vw,calc(var(--k)*8.25rem))] leading-none font-extrabold tracking-[-0.055em]">{title}</h1>
        <p className="rise mt-5 max-w-[56ch] text-[calc(var(--k)*1.25rem)] leading-snug font-medium">{text}</p>
      </div>
    </div>
  )
}
