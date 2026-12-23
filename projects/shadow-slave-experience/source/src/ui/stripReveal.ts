import type { PlacedBeat } from '../data/beats'

// Caption reveals for beats 2, 3, 9 and 14 (beats.ts `reveal`): a clip-path wipe scrubbed by the beat's local
// progress, so it runs backward when scrolled back. Clip only (no reflow), written only when the value changes.
// Reduced motion: open from the first frame of the beat

type Kind = NonNullable<PlacedBeat['reveal']>

// Local-progress window over which each wipe opens; the beat's own text fade-in runs 0..0.12
const OPEN: Record<Kind, readonly [number, number]> = { box: [0.03, 0.24], rise: [0.05, 0.3], slant: [0.02, 0.26] }
// The slant's leading edge leans this far (% of the width) from top to bottom, like the beat 14 strips
const LEAN = 14

function clipAt(kind: Kind, t: number) {
  if (t >= 1) return 'none'
  const c = ((1 - t) * 100).toFixed(1)
  if (kind === 'box') return `inset(0 ${c}% 0 0)`
  if (kind === 'rise') return `inset(${c}% 0 0 0)`
  const top = t * (100 + LEAN)
  return `polygon(-2% -20%, ${top.toFixed(1)}% -20%, ${(top - LEAN).toFixed(1)}% 120%, -2% 120%)`
}

export function createReveals(beats: PlacedBeat[], texts: HTMLElement[], reduceMotion: boolean) {
  const items = beats.flatMap((b, i) => {
    const el = b.reveal ? texts[i]?.querySelector<HTMLElement>('.beat-caption') : null
    return el && b.reveal ? [{ beat: i, kind: b.reveal, el, last: '' }] : []
  })
  return {
    /** From applyProgress: the current beat and how far through it */
    update(bi: number, local: number) {
      for (const it of items) {
        if (it.beat !== bi) continue
        const [a, b] = OPEN[it.kind]
        const r = Math.min(1, Math.max(0, (local - a) / (b - a)))
        // Strong ease-out on the scrub: the edge moves most as the beat comes in
        const v = clipAt(it.kind, reduceMotion ? 1 : 1 - (1 - r) ** 3)
        if (v !== it.last) {
          it.last = v
          it.el.style.clipPath = v
        }
      }
    },
    destroy() {
      items.forEach((it) => it.el.style.removeProperty('clip-path'))
    },
  }
}
