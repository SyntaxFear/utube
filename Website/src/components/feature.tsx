// One feature: what it is, how to reach it, and the real screen of the app (features.json, pictures by Design/store/shots/features.cjs).
import { Fragment } from 'react'
import { features, waiting } from '../features.json'
import { LiquidInk } from './liquid-ink'

export type FeatureId = 'locked' | 'skipped' | 'block' | 'rules' | 'groups' | 'keep' | 'car' | 'sleep' | 'auto' | 'offline' | 'equalizer' | 'widget' | 'classic'
export const featureOf = (id: FeatureId) => features.find((feature) => feature.id === id)!

/** Where to tap, step by step. */
export function How({ steps, className = '' }: { steps: string[]; className?: string }) {
  return (
    <p className={`flex flex-wrap items-center gap-x-1.5 gap-y-2 text-[calc(var(--k)*.9375rem)] leading-tight font-semibold ${className}`}>
      <span className="sr-only">How: </span>
      {steps.map((step, i) => (
        <Fragment key={step}>
          {i > 0 && <svg role="img" aria-label="then" viewBox="0 0 8 12" className="h-2.5 shrink-0 opacity-55" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="m2 2 4 4-4 4" /></svg>}
          <span className="rounded-full bg-white/70 px-3 py-1.5" aria-label={step === '⋯' ? 'More' : undefined}>{step}</span>
        </Fragment>
      ))}
    </p>
  )
}

/** A bit more than half of the iPhone, its upper or its lower part. */
function Screen({ id, alt, upper }: { id: string; alt: string; upper: boolean }) {
  return (
    <div className={`@container absolute left-1/2 w-[min(76%,calc(var(--k)*21rem))] -translate-x-1/2 overflow-hidden border-[calc(var(--k)*.5rem)] border-[#08080a] bg-[#08080a] shadow-[0_24px_60px_rgb(20_10_40/0.3),0_0_0_1.5px_#8f9198] ${upper ? 'top-0 rounded-t-[calc(var(--k)*3.25rem)] border-b-0' : 'bottom-0 rounded-b-[calc(var(--k)*3.25rem)] border-t-0'}`}>
      <img src={`/app/${id}.webp`} alt={alt} width={900} height={1364} loading="lazy" decoding="async" className={`block w-full ${upper ? 'rounded-t-[calc(var(--k)*2.75rem)]' : 'rounded-b-[calc(var(--k)*2.75rem)]'}`} />
      {upper && <span aria-hidden className="absolute top-[3.1cqw] left-1/2 h-[8.4cqw] w-[28.4cqw] -translate-x-1/2 rounded-full bg-black" />}
    </div>
  )
}

export function Feature({ id }: { id: FeatureId }) {
  const { title, text, how, from, colors, seed, alt, ...rest } = featureOf(id)
  const upper = from === 'top'
  return (
    <article className={`relative isolate flex h-[calc(var(--k)*40rem)] overflow-hidden rounded-[calc(var(--k)*2.25rem)] md:h-[calc(var(--k)*43rem)] ${upper ? 'flex-col' : 'flex-col-reverse'}`}>
      <LiquidInk legible colors={colors} seed={seed} />
      <div className={`p-7 md:p-9 ${upper ? 'pb-8! md:pb-9!' : 'pt-8! md:pt-9!'}`}>
        <h3 className="max-w-[16ch] text-[clamp(30px,3.4vw,calc(var(--k)*2.625rem))] leading-[1.02] font-extrabold tracking-[-0.035em] text-balance">{title}</h3>
        <p className="mt-3 max-w-[42ch] text-[calc(var(--k)*1.125rem)] leading-snug font-medium text-pretty">{text}</p>
        <How steps={how} className="mt-5" />
        {'new' in rest && <p className="mt-4 text-[calc(var(--k)*.9375rem)] font-medium">New in version {waiting}</p>}
      </div>
      <div className="relative min-h-0 grow">
        <Screen id={id} alt={alt} upper={upper} />
      </div>
    </article>
  )
}
