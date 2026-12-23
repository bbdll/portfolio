import { actRanges } from './beats'

/** Single looping site-wide track (public/audio/). */
export const soundtrack = {
  src: '/audio/04-shore.mp3',
  label: 'Forgotten Shore',
} as const

const actTitles = ['First Nightmare', 'Shadow Core', 'Awakening', 'Forgotten Shore'] as const

/** Footer `#cue-label` text from scroll act windows (`actRanges`). */
export function actTitleAtProgress(progress: number): string {
  const p = Math.min(1, Math.max(0, progress))
  for (let a = actRanges.length - 1; a >= 0; a--) {
    const r = actRanges[a]
    if (p >= r.start && (p < r.end || r.end === 1)) return actTitles[a]
  }
  return actTitles[0]
}