import { GlassButton } from './liquid-glass/glass-button'

/** Where the app is got: its public TestFlight link. */
export const GET = 'https://testflight.apple.com/join/z14XV5EZ'

const Down = () => (
  <svg aria-hidden viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round"><path d="M12 4v11m-5-4.500 5 5 5-5M5 20h14" /></svg>
)

/** The site's main button. */
export function GetButton({ className = 'bg-red text-white' }: { className?: string }) {
  return (
    <GlassButton asChild size="xl" material="tinted" icon={<Down />} iconPosition="start" className={`max-[374px]:px-6! max-[374px]:text-base! ${className}`}>
      <a href={GET}>Get UTube on TestFlight</a>
    </GlassButton>
  )
}
