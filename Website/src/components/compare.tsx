// UTube beside the YouTube app. Only what is so, also where the other is better. Checked in December 2026.
import { WIDE, H2 } from '../shell'

type Cell = boolean | string
const rows: [what: string, utube: Cell, free: Cell, premium: Cell][] = [
  ['Plays on with the phone locked', true, false, true],
  ['No ads', true, false, true],
  ['Skips ads that people read out', 'By itself', false, 'With a button'],
  ['Blocks a channel everywhere', true, 'Partly', 'Partly'],
  ['Hides words you don’t want to see', true, false, false],
  ['Hides videos labelled as AI', true, false, false],
  ['Groups for your channels', true, false, false],
  ['Keeps speed and captions for each channel', true, false, false],
  ['Play buttons in a Home Screen widget', true, false, false],
  ['Your own music files, with an equalizer', true, false, false],
  ['No Shorts', true, 'Can be limited', 'Can be limited'],
  ['Sleep timer', true, true, true],
  ['Writing comments, uploading, casting to a TV', false, true, true],
  ['iPad, Android and TV', false, true, true],
  ['Price', 'Free', 'Free', 'Monthly fee'],
]

const Value = ({ of }: { of: Cell }) =>
  typeof of === 'string' ? <span className="text-[calc(var(--k)*.875rem)] leading-tight font-semibold md:text-[calc(var(--k)*1rem)]">{of}</span>
  : of ? <svg role="img" aria-label="Yes" viewBox="0 0 24 24" className="mx-auto size-[calc(var(--k)*1.5rem)]" fill="none" stroke="currentColor" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round"><path d="m5 12.500 4.500 4.500L19 7.500" /></svg>
  : <span role="img" aria-label="No" className="mx-auto block h-[2.5px] w-3.5 rounded-full bg-ink/25" />

export function Compare() {
  return (
    <section id="compare" className={`mt-24 md:mt-36 ${WIDE}`}>
      <h2 className={`${H2} px-2.5 text-center`}>UTube or the YouTube app?</h2>
      <p className="mx-auto mt-5 mb-10 max-w-[46ch] px-2.5 text-center text-[calc(var(--k)*1.25rem)] leading-snug text-balance text-soft">The same videos. UTube is for listening in peace, the YouTube app does more around them.</p>
      <div className="rounded-[calc(var(--k)*2.25rem)] bg-panel p-2 md:p-4">
        <table className="w-full table-fixed border-separate border-spacing-0 text-[calc(var(--k)*.9375rem)] leading-tight md:text-[calc(var(--k)*1.125rem)]">
          <colgroup><col className="w-[37%] md:w-[43%]" /><col /><col /><col /></colgroup>
          <thead>
            <tr className="align-bottom text-[calc(var(--k)*.875rem)] md:text-[calc(var(--k)*1.125rem)] [&_th]:px-1 [&_th]:pt-5 [&_th]:pb-4">
              <td />
              <th scope="col" className="rounded-t-[calc(var(--k)*1.5rem)] bg-white font-extrabold text-red">UTube</th>
              <th scope="col" className="font-semibold">YouTube<br />free</th>
              <th scope="col" className="font-semibold">YouTube<br />Premium</th>
            </tr>
          </thead>
          <tbody>
            {rows.map(([what, utube, free, premium], i) => (
              <tr key={what} className="[&>*]:border-t [&>*]:border-ink/8 [&>td]:px-1 [&>td]:py-3.5 [&>td]:text-center md:[&>td]:py-4">
                <th scope="row" className="py-3.5 pr-2 pl-3 text-left font-medium text-pretty md:py-4 md:pl-5">{what}</th>
                <td className={`bg-white text-red ${i === rows.length - 1 ? 'rounded-b-[calc(var(--k)*1.5rem)]' : ''}`}><Value of={utube} /></td>
                <td><Value of={free} /></td>
                <td><Value of={premium} /></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="mx-auto mt-6 max-w-[62ch] px-5 text-center text-[calc(var(--k)*1rem)] leading-snug text-balance text-soft">Checked in December 2026. YouTube Premium also pays the channels you watch and downloads whole videos. UTube does neither.</p>
    </section>
  )
}
