import type { SignalState } from '../core/signals'

// The labelled hold cursor (beats 5 and 12 read HOLD, beat 14 reads CUT): one bone disc that rides the bus's
// lerped pointer. While held it shrinks to a dot and tight-follows the raw pointer, and its ring fills with the
// hold's own progress. It only exists inside an open window, for a mouse that is over the page and was the last
// input; keyboard and touch get the on-page hint (#hold-control) instead. The OS cursor is hidden only while
// the disc shows, and never over the chrome. Reduced motion: the disc sits on the raw pointer, no lag or scale.

export type CursorMode = 'hold' | 'cut' | null

const R = 21 // ring radius in the 48-unit viewBox
const RING = 2 * Math.PI * R
const HELD_FOLLOW = 0.3 // per 60 fps frame, toward the raw pointer while held

export function createHoldCursor({ reduceMotion, fine }: { reduceMotion: boolean; fine: boolean }) {
  const el = document.createElement('div')
  el.className = 'hold-cursor'
  el.setAttribute('aria-hidden', 'true')
  el.innerHTML = `<span class="hold-cursor__disc"><span class="hold-cursor__label"></span></span><svg class="hold-cursor__ring" viewBox="0 0 48 48"><circle class="hold-cursor__track" cx="24" cy="24" r="${R}" /><circle class="hold-cursor__fill" cx="24" cy="24" r="${R}" /></svg>`
  const label = el.querySelector<HTMLElement>('.hold-cursor__label')!
  const ring = el.querySelector<SVGCircleElement>('.hold-cursor__fill')!
  ring.style.strokeDasharray = String(RING)
  ring.style.strokeDashoffset = String(RING)
  document.getElementById('app')?.append(el)
  const root = document.documentElement

  let shown = false
  let mode: CursorMode = null
  let held = false
  let lastRing = -1
  // Screen position in px; `follow` blends the lerped pointer (0) into the raw one (1) while held
  const pos = { x: 0, y: 0 }
  let follow = 0

  const setShown = (on: boolean) => {
    if (on === shown) return
    shown = on
    el.classList.toggle('is-on', on)
    root.classList.toggle('has-hold-cursor', on)
  }

  return {
    /** Every frame. `want` is the open window's mode (null = none); progress 0..1 fills the ring */
    update(sig: SignalState, want: CursorMode, progress: number, isHeld: boolean, ratio: number) {
      const on =
        fine && want !== null && sig.mouseInside && sig.lastInput === 'mouse' && !sig.hoverTarget?.closest('.chrome, .hold-control')
      setShown(on)
      if (!on) {
        follow = 0
        return
      }
      if (want !== mode) {
        mode = want
        label.textContent = want === 'cut' ? 'Cut' : 'Hold'
      }
      if (isHeld !== held) {
        held = isHeld
        el.classList.toggle('is-held', held)
      }
      const w = window.innerWidth
      const h = window.innerHeight
      const tx = ((sig.pointerTarget.x + 1) / 2) * w
      const ty = ((1 - sig.pointerTarget.y) / 2) * h
      if (reduceMotion) {
        pos.x = tx
        pos.y = ty
      } else {
        follow += ((held ? 1 : 0) - follow) * (1 - (1 - HELD_FOLLOW) ** ratio)
        const lx = ((sig.pointer.x + 1) / 2) * w
        const ly = ((1 - sig.pointer.y) / 2) * h
        pos.x = lx + (tx - lx) * follow
        pos.y = ly + (ty - ly) * follow
      }
      el.style.transform = `translate3d(${pos.x.toFixed(1)}px, ${pos.y.toFixed(1)}px, 0)`
      const r = Math.round(progress * 200) / 200
      if (r !== lastRing) {
        lastRing = r
        ring.style.strokeDashoffset = String(RING * (1 - r))
      }
    },
    destroy() {
      root.classList.remove('has-hold-cursor')
      el.remove()
    },
  }
}
