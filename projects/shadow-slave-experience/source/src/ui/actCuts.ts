import gsap from 'gsap'
import { beatAt, totalVh } from '../data/beats'

// Act-boundary cuts: the bars ease in to a letterbox tease, slam shut, hold a few vh of void (with a roman numeral on
// three of them), and snap open on the next act's composition, so the camera can change set under the black. Scroll-
// driven and reversible. They only ever darken: no flash, no luminance spike (the site's two flashes are spent at beats
// 12 and 14). The black itself is short (~12 vh of near-black); the tease and the release carry the cinema.
//   Nightmare -> Core:     letterbox bars close top and bottom, card "II"
//   Core -> Awaken:        the sun's portal swallows the frame; side doors close in from the edges, card "III"
//   Awaken -> Shore:       bars close to a slit and open wide on the Shore sky, card "IV"
//   Shore -> coda:         bars close through black and open only to a 2.39:1 letterbox, which the coda keeps
// One layer over the canvas and under the type (the beat text, the Spell HUD and the chrome stay readable on the black).
// Reduced motion: nothing moves; the black fades in and out over the same window (a crossfade) and the card fades.

type Mode = 'bars' | 'doors' | 'letterbox'
type Cut = { at: number; mode: Mode; mark: string | null }

const vh = (n: number) => n / totalVh
// Tease in, slam shut, black before the boundary, black after it, snap open, release (vh of scroll)
const TEASE_IN = vh(26)
const SLAM = vh(10)
const HOLD_IN = vh(3)
const HOLD_OUT = vh(3)
const SNAP = vh(10)
const TEASE_OUT = vh(22)
/** How far the bars stand in during the tease (fraction of the way to meeting) */
const TEASE = 0.16
/** Half-width of the full black around a cut's boundary: swaps keyed to the cut must sit inside it */
export const CUT_BLACK = Math.min(HOLD_IN, HOLD_OUT)

// Nightmare is act I (its own title card is the beat 1 lockup)
export const CUTS: Cut[] = [
  { at: beatAt(5), mode: 'bars', mark: 'II' },
  { at: beatAt(7, 0.9), mode: 'doors', mark: 'III' },
  { at: beatAt(12), mode: 'bars', mark: 'IV' },
  { at: beatAt(16), mode: 'letterbox', mark: null },
]

/** The act a progress belongs to for the cuts: the black's midpoint is the change */
export const cutActAt = (p: number) => CUTS.filter((c) => p >= c.at).length

/** 0..1 how far the black of `cut` has fallen at p (1 = full black). For particles and anything that swaps under it */
export function blackAt(i: number, p: number) {
  const c = CUTS[i]
  return slamAt(c, p) * (1 - snapAt(c, p))
}

const tease = gsap.parseEase('sine.inOut')
// The slam accelerates into the black and the snap decelerates out of it, so the near-black is only the last and
// first few vh of the travel
const slam = gsap.parseEase('power2.in')
const snap = gsap.parseEase('power2.out')
const ramp = (a: number, b: number, x: number) => Math.min(1, Math.max(0, (x - a) / (b - a)))
const slamStart = (c: Cut) => c.at - HOLD_IN - SLAM
const snapEnd = (c: Cut) => c.at + HOLD_OUT + SNAP
const teaseInAt = (c: Cut, p: number) => tease(ramp(slamStart(c) - TEASE_IN, slamStart(c), p))
const slamAt = (c: Cut, p: number) => slam(ramp(slamStart(c), c.at - HOLD_IN, p))
const snapAt = (c: Cut, p: number) => snap(ramp(c.at + HOLD_OUT, snapEnd(c), p))
const teaseOutAt = (c: Cut, p: number) => tease(ramp(snapEnd(c), snapEnd(c) + TEASE_OUT, p))

export function createActCuts({ reduceMotion }: { reduceMotion: boolean }) {
  const root = document.createElement('div')
  root.className = 'cine'
  root.setAttribute('aria-hidden', 'true')
  const bar = (side: string) => {
    const el = document.createElement('i')
    el.className = `cine-bar is-${side}`
    root.append(el)
    return el
  }
  const top = bar('top')
  const bottom = bar('bottom')
  const left = bar('left')
  const right = bar('right')
  const veil = document.createElement('i')
  veil.className = 'cine-veil'
  root.append(veil)
  const card = document.createElement('p')
  card.className = 'cine-card'
  root.append(card)
  // Over the canvas, under the beat text (the track) and the chrome
  document.getElementById('gl')?.after(root)

  // The coda letterbox: each bar's share of the viewport height at 2.39:1 (0 on a screen already that wide)
  let letterbox = 0
  const measure = () => {
    letterbox = Math.max(0, (1 - window.innerWidth / 2.39 / window.innerHeight) / 2)
  }
  measure()

  let lastKey = ''
  let lastMark: string | null = null

  return {
    /** Draws the cut for progress p. Returns how covered the frame is (0..1) and how far the card is up */
    update(p: number) {
      // The nearest cut owns the layer (their windows never overlap)
      let c = CUTS[0]
      for (const k of CUTS) if (Math.abs(p - k.at) < Math.abs(p - c.at)) c = k
      const black = blackAt(CUTS.indexOf(c), p)
      // 0..1 of the way to meeting in the middle: the tease, then the slam; mirrored after the boundary. The coda's
      // bars open only back to its letterbox and stay there
      const before = p < c.at
      const rest = letterbox * 2
      const amount =
        c.mode === 'letterbox' && !before
          ? rest + (1 - rest) * (1 - snapAt(c, p))
          : before
            ? TEASE * teaseInAt(c, p) + (1 - TEASE) * slamAt(c, p)
            : TEASE * (1 - teaseOutAt(c, p)) + (1 - TEASE) * (1 - snapAt(c, p))
      // The mark rides the black: in through the second half of the slam, out through the first half of the snap
      const cardIn = ramp(c.at - HOLD_IN - SLAM * 0.55, c.at - HOLD_IN, p)
      const cardOut = 1 - ramp(c.at + HOLD_OUT, c.at + HOLD_OUT + SNAP * 0.55, p)
      const cardO = c.mark ? cardIn * cardOut : 0

      if (c.mark !== lastMark) {
        lastMark = c.mark
        card.textContent = c.mark ?? ''
      }
      const key = `${amount.toFixed(4)}|${black.toFixed(4)}|${cardO.toFixed(3)}|${c.mode}`
      if (key === lastKey) return { black, card: cardO }
      lastKey = key
      root.style.visibility = amount > 0.0005 || cardO > 0.001 ? 'visible' : 'hidden'

      if (reduceMotion) {
        // No travel: the black fades over the window; the coda's letterbox fades in where it rests
        veil.style.opacity = String(black)
        // The letterbox appears under the full black and stays
        const lb = c.mode === 'letterbox' && !before ? 1 : 0
        const h = `${(letterbox * 100).toFixed(3)}%`
        top.style.transform = bottom.style.transform = 'none'
        top.style.height = bottom.style.height = h
        top.style.opacity = bottom.style.opacity = String(lb)
        left.style.opacity = right.style.opacity = '0'
        card.style.opacity = String(cardO)
        card.style.setProperty('--rule', '1')
        return { black, card: cardO }
      }

      // Bars are half the viewport deep and slide in; at amount 1 they meet. A thin bone edge rides the inner
      // edge while they travel and is gone once they meet
      // (the coda's letterbox rests without it)
      const edgeFade = c.mode === 'letterbox' && !before ? 1 - snapAt(c, p) : 1
      const edge = String(Math.min(1, amount * 6) * (1 - ramp(0.85, 1, amount)) * edgeFade)
      if (c.mode === 'doors') {
        // The sides close in toward the sun; top and bottom stay open
        left.style.transform = `translate3d(${(amount - 1) * 100}%, 0, 0)`
        right.style.transform = `translate3d(${(1 - amount) * 100}%, 0, 0)`
        top.style.transform = 'translate3d(0, -100%, 0)'
        bottom.style.transform = 'translate3d(0, 100%, 0)'
        left.style.setProperty('--edge', edge)
        right.style.setProperty('--edge', edge)
      } else {
        top.style.transform = `translate3d(0, ${(amount - 1) * 100}%, 0)`
        bottom.style.transform = `translate3d(0, ${(1 - amount) * 100}%, 0)`
        left.style.transform = 'translate3d(-100%, 0, 0)'
        right.style.transform = 'translate3d(100%, 0, 0)'
        top.style.setProperty('--edge', edge)
        bottom.style.setProperty('--edge', edge)
      }
      // The mark drifts up a few px while it is held and settles a touch smaller; its rule draws out from the centre
      card.style.opacity = String(cardO)
      const settle = ramp(c.at - HOLD_IN - SLAM * 0.55, c.at + HOLD_OUT + SNAP * 0.55, p)
      card.style.transform = `translate3d(-50%, calc(-50% + ${((0.5 - settle) * 8).toFixed(2)}px), 0) scale(${(1.03 - settle * 0.03).toFixed(4)})`
      card.style.setProperty('--rule', cardIn.toFixed(3))
      return { black, card: cardO }
    },
    measure() {
      measure()
      lastKey = ''
    },
    destroy() {
      root.remove()
    },
  }
}
