import gsap from 'gsap'

// The two live signals every layer reads on the same frame: the pointer and the scroll speed.
// One set of listeners; `update()` runs first in the experience's gsap.ticker tick (no second rAF).
// Rates are per 60 fps frame and scaled by gsap's deltaRatio, so they hold at any refresh rate.
const POINTER_LERP = 0.09
const VELOCITY_LERP = 0.1
/** Scroll speed that reads as full velocity (1), in viewport heights per second */
const VELOCITY_FULL = 3
/** Energy keeps this much per frame after the scroll stops (~0.75 s half-life) */
const ENERGY_KEEP = 0.985
const EPS = 1e-4

/** Pointer parallax by depth: how far a layer slides, as a fraction of the viewport width, with the pointer at the
 *  frame edge (total travel is twice this: ~23 / 40 / 58 px at 1440 wide). Vertical travel is 0.6 of it.
 *  Layers read the damped pointer, which is zero on touch and under reduced motion */
export const PARALLAX = { far: 0.008, mid: 0.014, near: 0.02 } as const

type Vec = { x: number; y: number }

export type SignalState = {
  /** Pointer in ndc, -1..1 with y up. Mouse only; centred when it leaves the window or the window blurs */
  readonly pointerTarget: Readonly<Vec>
  /** The target lerped at POINTER_LERP; lands exactly on it */
  readonly pointer: Readonly<Vec>
  /** Raw scroll speed in viewport heights per second, positive down the page */
  readonly scrollVelocity: number
  /** Lerped scroll speed, clamped to -1..1 (1 = VELOCITY_FULL) */
  readonly velocity: number
  /** |velocity| with a slow decay, 0..1 */
  readonly energy: number
  /** A mouse has moved over the page and not left it (false on touch, blur, leave) */
  readonly mouseInside: boolean
  /** The last input kind: the hold cursor gives way to the on-page hint for keyboard and touch */
  readonly lastInput: 'none' | 'mouse' | 'touch' | 'key'
  /** Element under the mouse at its last move */
  readonly hoverTarget: Element | null
}

export type Signals = {
  /** Read-only view of the shared state; read it each frame, never write it */
  readonly state: SignalState
  update: () => void
  destroy: () => void
}

export function createSignals(): Signals {
  const pointerTarget = { x: 0, y: 0 }
  const pointer = { x: 0, y: 0 }
  const state = {
    pointerTarget,
    pointer,
    scrollVelocity: 0,
    velocity: 0,
    energy: 0,
    mouseInside: false,
    lastInput: 'none' as SignalState['lastInput'],
    hoverTarget: null as Element | null,
  }
  let lastY = window.scrollY

  const onPointerMove = (e: PointerEvent) => {
    if (e.pointerType !== 'mouse') {
      state.lastInput = 'touch'
      state.mouseInside = false
      return
    }
    pointerTarget.x = (e.clientX / window.innerWidth) * 2 - 1
    pointerTarget.y = 1 - (e.clientY / window.innerHeight) * 2
    state.mouseInside = true
    state.lastInput = 'mouse'
    state.hoverTarget = e.target as Element | null
  }
  const centre = () => {
    pointerTarget.x = 0
    pointerTarget.y = 0
    state.mouseInside = false
    state.hoverTarget = null
  }
  const onKey = () => {
    state.lastInput = 'key'
  }
  const root = document.documentElement
  window.addEventListener('pointermove', onPointerMove, { passive: true })
  // pointerdown too: a touch tap with no move still switches the hint, and a click re-arms the mouse
  window.addEventListener('pointerdown', onPointerMove, { passive: true })
  window.addEventListener('keydown', onKey, { passive: true })
  root.addEventListener('pointerleave', centre, { passive: true })
  window.addEventListener('blur', centre)

  const approach = (from: number, to: number, a: number) => (Math.abs(to - from) < EPS ? to : from + (to - from) * a)

  return {
    state,
    update() {
      const r = Math.min(gsap.ticker.deltaRatio(60), 6)
      if (r <= 0) return
      const y = window.scrollY
      state.scrollVelocity = (y - lastY) / window.innerHeight / (r / 60)
      lastY = y

      const pa = 1 - (1 - POINTER_LERP) ** r
      pointer.x = approach(pointer.x, pointerTarget.x, pa)
      pointer.y = approach(pointer.y, pointerTarget.y, pa)

      // The raw speed is capped at 3x full before the lerp, so a one-frame jump (scroll restore, a notched
      // wheel's 100 px step) moves it 0.3 at most, while steady notches still average up to full
      const target = Math.min(3, Math.max(-3, state.scrollVelocity / VELOCITY_FULL))
      const v = approach(state.velocity, target, 1 - (1 - VELOCITY_LERP) ** r)
      state.velocity = Math.min(1, Math.max(-1, v))
      const e = Math.max(Math.abs(state.velocity), state.energy * ENERGY_KEEP ** r)
      state.energy = e < EPS ? 0 : e
    },
    destroy() {
      window.removeEventListener('pointermove', onPointerMove)
      window.removeEventListener('pointerdown', onPointerMove)
      window.removeEventListener('keydown', onKey)
      root.removeEventListener('pointerleave', centre)
      window.removeEventListener('blur', centre)
    },
  }
}
