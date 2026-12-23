import gsap from 'gsap'

// Beat 14 "strings of fate": three tilted strips cross the frame. Each is two halves that wipe in from the screen
// edges to the cut line down the middle, scrubbed by the beat's local progress. While the reader drags to cut, the
// halves pull apart at the line; when the cut fires (drag, tap, key, or the passive trigger) they recoil along the
// strip and fade, and stay cut. DOM only, under the beat text; hidden outside beat 14. Reduced motion: the strips
// are simply there for the beat (no wipe, and the cut never fires)

const STRIPS = [
  { top: 41, height: 2, deg: -8, kind: 'line', from: 0 },
  { top: 50, height: 16, deg: -3.5, kind: 'band', from: 0.05 },
  { top: 60, height: 1, deg: 4.5, kind: 'line', from: 0.1 },
] as const
const WIPE = 0.2 // local progress each strip takes to reach the line
const PULL = 0.9 // vw each half gives at full drag
const RECOIL = 9 // vw each half travels when cut

export function createSeamStrips({ reduceMotion }: { reduceMotion: boolean }) {
  const root = document.createElement('div')
  root.className = 'seam'
  root.setAttribute('aria-hidden', 'true')
  const halves = STRIPS.map((s) => {
    const strip = document.createElement('div')
    strip.className = `seam-strip is-${s.kind}`
    strip.style.top = `${s.top}%`
    strip.style.height = `${s.height}px`
    strip.style.transform = `rotate(${s.deg}deg)`
    const l = document.createElement('span')
    const r = document.createElement('span')
    l.className = 'seam-half is-l'
    r.className = 'seam-half is-r'
    strip.append(l, r)
    root.append(strip)
    return { l, r, from: s.from, clip: '', move: '' }
  })
  // Under the beat text, over the canvas
  const app = document.getElementById('app')
  app?.insertBefore(root, document.getElementById('scroll-track'))

  const cut = { k: 0 }
  let shown = false
  let lastOpacity = ''

  return {
    /** Every frame. o: the beat's text opacity (0 outside beat 14); local: its progress; pull: drag progress 0..1 */
    update(o: number, local: number, pull: number) {
      const on = o > 0.001 && cut.k < 0.999
      if (on !== shown) {
        shown = on
        root.style.visibility = on ? 'visible' : 'hidden'
      }
      if (!on) return
      const op = o.toFixed(3)
      if (op !== lastOpacity) {
        lastOpacity = op
        root.style.opacity = op
      }
      for (const h of halves) {
        const r = reduceMotion ? 1 : Math.min(1, Math.max(0, (local - h.from) / WIPE))
        const t = 1 - (1 - r) ** 3
        const c = ((1 - t) * 100).toFixed(1)
        if (c !== h.clip) {
          h.clip = c
          h.l.style.clipPath = t >= 1 ? 'none' : `inset(0 ${c}% 0 0)`
          h.r.style.clipPath = t >= 1 ? 'none' : `inset(0 0 0 ${c}%)`
        }
        const dx = (pull * PULL + cut.k * RECOIL).toFixed(2)
        if (dx !== h.move) {
          h.move = dx
          h.l.style.transform = `translate3d(-${dx}vw, 0, 0)`
          h.r.style.transform = `translate3d(${dx}vw, 0, 0)`
          const fade = String(1 - cut.k)
          h.l.style.opacity = fade
          h.r.style.opacity = fade
        }
      }
    },
    /** The cut fired: the halves snap back along their strips */
    cut() {
      if (reduceMotion) return void (cut.k = 1)
      gsap.to(cut, { k: 1, duration: 0.7, ease: 'power3.out' })
    },
    destroy() {
      gsap.killTweensOf(cut)
      root.remove()
    },
  }
}
