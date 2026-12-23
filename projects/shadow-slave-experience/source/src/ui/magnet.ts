import type { SignalState } from '../core/signals'

// Magnetic chrome: the act buttons and the sound toggle lean a few px toward a nearby mouse (lerped, clamped,
// released when it moves off). Fine pointers only, none under reduced motion. Rects are cached and re-measured
// when the buttons or their parents (the nav, the header) change size, so a frame never reads layout. Settled buttons cost nothing.

const REACH = 36 // px past the button's edge where the pull starts
const PULL = 0.22 // fraction of the pointer's offset from the centre
const MAX = 5 // px
const RATE = 0.18 // per 60 fps frame

type Item = { el: HTMLElement; cx: number; cy: number; hw: number; hh: number; x: number; y: number }

export function createMagnet(els: HTMLElement[], { enabled }: { enabled: boolean }) {
  const items: Item[] = els.map((el) => ({ el, cx: 0, cy: 0, hw: 0, hh: 0, x: 0, y: 0 }))
  // The band (px from the top or bottom) where any button sits, so a pointer elsewhere skips the loop
  let bandTop = 0
  let bandBottom = 0

  const measure = () => {
    bandTop = Infinity
    bandBottom = -Infinity
    for (const it of items) {
      // The rect includes the current lean, so take it back out
      const r = it.el.getBoundingClientRect()
      it.hw = r.width / 2
      it.hh = r.height / 2
      it.cx = r.left + it.hw - it.x
      it.cy = r.top + it.hh - it.y
      if (r.width > 0) {
        bandTop = Math.min(bandTop, it.cy - it.hh - REACH)
        bandBottom = Math.max(bandBottom, it.cy + it.hh + REACH)
      }
    }
  }

  const ro = enabled ? new ResizeObserver(measure) : null
  if (ro) {
    const boxes = new Set<Element>()
    for (const el of els) {
      boxes.add(el)
      if (el.parentElement) boxes.add(el.parentElement)
    }
    boxes.forEach((b) => ro.observe(b))
  }

  let settled = true

  return {
    measure,
    update(sig: SignalState, ratio: number) {
      if (!enabled) return
      const px = ((sig.pointerTarget.x + 1) / 2) * window.innerWidth
      const py = ((1 - sig.pointerTarget.y) / 2) * window.innerHeight
      const near = sig.mouseInside && py >= bandTop && py <= bandBottom
      if (!near && settled) return
      const a = 1 - (1 - RATE) ** ratio
      settled = true
      for (const it of items) {
        let tx = 0
        let ty = 0
        if (near && it.hw > 0) {
          const dx = px - it.cx
          const dy = py - it.cy
          if (Math.abs(dx) <= it.hw + REACH && Math.abs(dy) <= it.hh + REACH) {
            tx = Math.max(-MAX, Math.min(MAX, dx * PULL))
            ty = Math.max(-MAX, Math.min(MAX, dy * PULL))
          }
        }
        const nx = Math.abs(tx - it.x) < 0.05 ? tx : it.x + (tx - it.x) * a
        const ny = Math.abs(ty - it.y) < 0.05 ? ty : it.y + (ty - it.y) * a
        if (nx !== it.x || ny !== it.y) {
          it.x = nx
          it.y = ny
          it.el.style.transform = nx !== 0 || ny !== 0 ? `translate3d(${nx.toFixed(2)}px, ${ny.toFixed(2)}px, 0)` : ''
        }
        if (nx !== tx || ny !== ty || tx !== 0 || ty !== 0) settled = false
      }
    },
    destroy() {
      ro?.disconnect()
      for (const it of items) it.el.style.transform = ''
    },
  }
}
