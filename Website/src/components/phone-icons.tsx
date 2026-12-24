// The signs on the iPhone's screen, drawn for this page after what they mean (Apple's own may only be used on Apple's devices).
import type { ReactNode } from 'react'

type Icon = { className?: string }
const fill = (box: string, path: ReactNode) => ({ className = '' }: Icon) => <svg viewBox={box} aria-hidden className={`overflow-visible ${className}`} fill="currentColor">{path}</svg>
/** The same sign the other way round. (Inside the drawing: the wave's picture of the page does not know mirrored elements.) */
const back = (width: number, height: number, path: ReactNode) => fill(`0 0 ${width} ${height}`, <g transform={`matrix(-1 0 0 1 ${width} 0)`}>{path}</g>)
const line = (box: string, width: number, path: ReactNode) => ({ className = '' }: Icon) => <svg viewBox={box} aria-hidden className={`overflow-visible ${className}`} fill="none" stroke="currentColor" strokeWidth={width} strokeLinecap="round" strokeLinejoin="round">{path}</svg>

export const Play = fill('0 0 24 26', <path d="M2 3.200v19.600c0 1.900 2 3 3.600 2l16.200-9.800c1.500-.9 1.500-3.100 0-4L5.600 1.200C4 .2 2 1.300 2 3.200Z" />)
export const Pause = fill('0 0 24 32', <><rect x="0" width="9" height="32" rx="2" /><rect x="15" width="9" height="32" rx="2" /></>)
const forward = <path d="M0 2.300v17.400c0 1.600 1.700 2.500 3 1.700L18 12.700v7c0 1.600 1.700 2.500 3 1.700l15.700-9c1.300-.8 1.300-2.500 0-3.300L21 .6c-1.300-.8-3 .1-3 1.700v7L3 .6C1.700-.2 0 .7 0 2.300Z" />
export const Forward = fill('0 0 38 22', forward)
export const Back = back(38, 22, forward)
const end = <path d="M0 1.800v13.400c0 1.300 1.300 2 2.400 1.300L14.500 9.700v5.500c0 1.300 1.300 2 2.400 1.300L29.500 9.300v6.200c0 .8.700 1.500 1.500 1.500h2.500c.8 0 1.500-.7 1.500-1.500v-14C35 .7 34.300 0 33.500 0H31c-.8 0-1.500.7-1.500 1.500v6.200L16.900.5C15.800-.2 14.500.5 14.500 1.800v5.500L2.400.5C1.300-.2 0 .5 0 1.800Z" />
export const End = fill('0 0 35 17', end)
export const Start = back(35, 17, end)
export const Down = line('0 0 18 10', 2, <path d="m1.500 1.500 7.500 7 7.500-7" />)
export const Gauge = line('0 0 20 20', 1.7, <><circle cx="10" cy="10" r="9" /><path strokeWidth="2.200" d="m9.500 10.500 3.500-3.700" /><path strokeWidth="1.500" d="M10 4.200h0M4.200 10h0M15.800 10h0M5.900 5.900h0M5.900 14.100h0M14.100 14.100h0" /></>)
export const Shuffle = line('0 0 24 18', 1.9, <><path d="M1 3.500h3.200c2 0 3.300.9 4.400 2.600l4 5.800c1.100 1.700 2.400 2.600 4.400 2.600h5M1 14.500h3.200c2 0 3.300-.9 4.400-2.600l.7-1M12 7l.6-.9c1.100-1.700 2.400-2.600 4.400-2.600h5" /><path fill="currentColor" stroke="none" d="m18.700.4 4.700 2.500c.5.300.5.900 0 1.200l-4.700 2.500c-.5.300-1-.1-1-.6V1c0-.5.500-.9 1-.6ZM18.700 11.400l4.700 2.500c.5.300.5.900 0 1.200l-4.700 2.500c-.5.300-1-.1-1-.6v-5c0-.5.500-.9 1-.6Z" /></>)
export const Repeat = line('0 0 22 18', 1.9, <><path d="M1.200 8.500V7.700C1.200 5.300 2.800 3.900 5 3.900h8.500M20.800 9.500v.8c0 2.400-1.600 3.800-3.800 3.800H8.500" /><path fill="currentColor" stroke="none" d="m13.200.6 4.800 2.700c.5.300.5.900 0 1.200l-4.800 2.700c-.5.300-1-.1-1-.6V1.200c0-.5.500-.9 1-.6ZM8.800 10.800 4 13.500c-.5.300-.5.900 0 1.200l4.800 2.700c.5.300 1-.1 1-.6v-5.400c0-.5-.5-.9-1-.6Z" /></>)
export const Moon = line('0 0 20 20', 1.7, <path d="M8 1.200A9 9 0 1 0 18.900 12.800 8.500 8.500 0 0 1 8 1.200Z" />)
export const Sliders = line('0 0 18 18', 1.7, <><path d="M2.800 1v7.800M2.800 14v3M9 1v1.500M9 7.700V17M15.200 1v7.800M15.200 14v3" /><rect x="1" y="8.800" width="3.600" height="5.200" rx="1.800" strokeWidth="1.500" /><rect x="7.200" y="2.500" width="3.600" height="5.200" rx="1.800" strokeWidth="1.500" /><rect x="13.400" y="8.800" width="3.600" height="5.200" rx="1.800" strokeWidth="1.500" /></>)
export const AirPlay = line('0 0 20 20', 1.5, <><path d="M4.300 16.500a9 9 0 1 1 11.400 0M5.900 13.500a5.900 5.900 0 1 1 8.200 0M7.800 11a3 3 0 1 1 4.400 0" /><path fill="currentColor" stroke="none" d="m10.700 11.600 5 6.200c.4.500.1 1.200-.6 1.200H4.900c-.7 0-1-.7-.6-1.200l5-6.200c.4-.5 1-.5 1.400 0Z" /></>)
export const Sort = line('0 0 20 18', 2, <path d="M5.500 16.500v-15m0 0L1.300 5.700M5.500 1.500l4.200 4.200M14.500 1.500v15m0 0 4.200-4.200M14.500 16.500l-4.200-4.200" />)
export const Plus = line('0 0 16 16', 2, <path d="M8 1.500v13M1.500 8h13" />)
export const Cross = line('0 0 14 14', 2, <path d="m1.200 1.200 11.600 11.600M12.800 1.200 1.200 12.800" />)
export const Dots = fill('0 0 18 4', <><circle cx="2" cy="2" r="1.900" /><circle cx="9" cy="2" r="1.900" /><circle cx="16" cy="2" r="1.900" /></>)
export const Find = line('0 0 18 18', 1.900, <><circle cx="7.300" cy="7.300" r="6" /><path d="m12 12 4.700 4.700" /></>)
export const House = fill('0 0 28 25', <path d="M12.700.8.900 10.700c-1 .9-.3 2.300.9 2.300.5 0 .8-.2 1.200-.5l11-9.200 11 9.200c.4.300.7.500 1.200.5 1.200 0 1.900-1.400.9-2.300l-3-2.600V3.200c0-.7-.5-1.200-1.200-1.200h-1.500c-.7 0-1.200.5-1.200 1.200v1.600L15.300.8c-.8-.7-1.800-.7-2.600 0ZM14 5.500l-9.500 8v8.700C4.500 24 5.600 25 7.300 25h13.400c1.700 0 2.800-1 2.800-2.800v-8.700ZM11.300 16h5.400c.5 0 .8.300.8.800V23h-7v-6.200c0-.5.300-.8.800-.8Z" fillRule="evenodd" />)
export const People = fill('0 0 32 21', <><circle cx="9" cy="5.500" r="4.200" /><path d="M9 11.500c-4.600 0-8.500 3-8.500 6.700 0 1.600 1 2.500 2.800 2.500h9.500c-.6-2.600.3-5.700 2.600-7.800A9.500 9.500 0 0 0 9 11.500Z" /><circle cx="22" cy="4.900" r="4.700" /><path d="M22 11.200c-5 0-9.500 3.300-9.500 7.200 0 1.500 1 2.300 2.700 2.300h13.600c1.700 0 2.700-.8 2.700-2.300 0-3.900-4.500-7.200-9.500-7.200Z" /></>)
export const Saved = fill('0 0 24 24', <path fillRule="evenodd" d="M12 .3a11.700 11.700 0 1 0 0 23.400A11.700 11.700 0 0 0 12 .3Zm0 5.700c.6 0 1.100.5 1.100 1.100v7l2-2.100c.4-.5 1.100-.5 1.500-.1s.4 1.100 0 1.500l-3.800 4c-.5.500-1.100.5-1.600 0l-3.800-4a1.100 1.100 0 0 1 1.500-1.600l2 2.100v-7c0-.5.500-.9 1.100-.9Z" />)
export const Person = fill('0 0 24 24', <path fillRule="evenodd" d="M12 .3a11.700 11.700 0 1 0 0 23.400A11.700 11.700 0 0 0 12 .3Zm0 5a4.300 4.300 0 0 1 4.200 4.500c0 2.500-1.900 4.600-4.200 4.600s-4.200-2.100-4.200-4.600A4.300 4.300 0 0 1 12 5.300Zm0 16.300c-2.900 0-5.500-1.300-7.200-3.400 1-1.300 3.700-2.500 7.200-2.500s6.200 1.200 7.200 2.500A9.300 9.300 0 0 1 12 21.600Z" />)
export const Wave = line('0 0 20 22', 2.200, <path d="M1.500 9v4M5.800 5v12M10 1.500v19M14.200 6v10M18.500 8.500v5" />)
export const Choose = line('0 0 10 14', 1.700, <path d="m1.500 5 3.500-3.500L8.500 5M1.500 9 5 12.500 8.500 9" />)
export const Signal = fill('0 0 23 15', <><rect y="9.500" width="4.200" height="5.500" rx="1.300" /><rect x="6.200" y="6.600" width="4.200" height="8.400" rx="1.300" /><rect x="12.400" y="3.400" width="4.200" height="11.600" rx="1.300" /><rect x="18.600" width="4.200" height="15" rx="1.300" /></>)
export const Wifi = line('0 0 21 15', 2.500, <><path strokeLinecap="butt" d="M1.200 5.500a13.300 13.300 0 0 1 18.600 0M4.700 9a8.300 8.300 0 0 1 11.600 0" /><path fill="currentColor" stroke="none" d="M7.300 11.700a4.700 4.700 0 0 1 6.400 0c.2.200.2.500 0 .7l-2.700 2.400a.8.800 0 0 1-1 0l-2.700-2.400a.5.500 0 0 1 0-.7Z" /></>)
export const Fifteen = ({ back = false, className = '' }: Icon & { back?: boolean }) => (
  <svg viewBox="0 0 24 26" aria-hidden className={`overflow-visible ${className}`} fill="none" stroke="currentColor" strokeWidth="1.700" strokeLinecap="round">
    <g transform={back ? 'matrix(-1 0 0 1 24 0)' : undefined}><path d="M16.500 5.200A10.200 10.200 0 1 1 9 4.900" /><path fill="currentColor" stroke="none" d="M10.500 1.300v5.900c0 .6.600.900 1.100.600l5-3c.4-.3.4-.8 0-1.100l-5-3c-.5-.3-1.100 0-1.100.600Z" /></g>
    <text x="12" y="18.400" textAnchor="middle" fontSize="9.500" fontWeight="600" fill="currentColor" stroke="none">15</text>
  </svg>
)
