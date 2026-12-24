import { useRef, useState } from 'react'
import { music, useMusic } from '../music'
import { goTo, isTurning, waveOf } from '../turn'
import { GlassActionButton } from './liquid-glass/glass-action-button'

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

/** The one button of the site: the music starts, the check draws itself, and the page turns into the player. Its place keeps its width while the drop melts in, so nothing beside it moves. */
export function StartButton({ centred = false, className = 'bg-red text-white' }: { centred?: boolean; className?: string }) {
  const { picked: which } = useMusic()
  const box = useRef<HTMLSpanElement>(null)
  const [run, setRun] = useState(0)
  return (
    <span ref={box} className={`inline-flex min-w-[12.75rem] ${centred ? 'justify-center' : ''}`}>
      <GlassActionButton
        size="lg"
        material="tinted"
        className={`font-semibold ${className}`}
        pendingLabel="Tuning in"
        successLabel="Enjoy"
        errorLabel="Try again"
        resetKey={run}
        // (The music is asked for in the press itself: later, a phone would not let it sound.)
        onAction={async () => {
          const [sounds] = await Promise.all([Promise.race([music.play(which), wait(5000)]), wait(800)])
          if (sounds === false) throw new Error('The song did not come.')
          // The check is seen first, then the page turns.
          // (Unless another page was asked for meanwhile.)
          setTimeout(() => box.current && !isTurning() && goTo(box.current.querySelector('button')!, { page: 'index', listening: true }, waveOf(which)), 420)
          setTimeout(() => setRun((n) => n + 1), 6000)
        }}
      >
        Start listening
      </GlassActionButton>
    </span>
  )
}
