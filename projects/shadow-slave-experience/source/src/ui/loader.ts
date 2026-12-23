import gsap from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'

// The loader (static markup in index.html; html.is-loading locks scroll from the first paint). A fake percentage
// crawls toward 90 while `ready` settles (fonts, shader compile, the act-0 plates), then runs to 100 and hands off:
// `onExit` fires as the loader starts to fade, so the beat 1 lockup plays in under it; scroll unlocks once it is
// gone (the gutter is reserved, so nothing shifts) and ScrollTrigger re-measures. Hard cap: the exit starts by
// ~5.5 s whatever is still pending. Reduced motion: no crawl, number or bar, a short opacity exit.

type LoaderOpts = {
  reduceMotion: boolean
  /** Everything the first frame needs */
  ready: Promise<unknown>
  /** The loader's own two faces: its type shows only once they are in, so it never swaps fonts on screen */
  type: Promise<unknown>
  onExit: () => void
  minMs?: number
  maxMs?: number
}

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms))

export async function runLoader({ reduceMotion, ready, type, onExit, minMs = 1400, maxMs = 5200 }: LoaderOpts) {
  const html = document.documentElement
  const root = document.getElementById('loader')
  if (!root) {
    // HMR re-run: the loader is already gone
    html.classList.remove('is-loading')
    onExit()
    return
  }
  const pctEl = document.getElementById('loader-pct')
  const barEl = document.getElementById('loader-bar')
  const typeIn = Promise.race([type.catch(() => {}), wait(1200)]).then(() => root.classList.add('has-type'))

  const proxy = { p: 0 }
  let last = -1
  const render = () => {
    const p = Math.round(proxy.p)
    if (barEl) barEl.style.transform = `scaleX(${(proxy.p / 100).toFixed(4)})`
    if (p === last) return
    last = p
    if (pctEl) pctEl.textContent = String(p).padStart(3, '0')
    root.setAttribute('aria-valuenow', String(p))
  }
  // Eases toward ~90 and never claims done on its own; it starts with the type, so the count is seen from 000
  if (!reduceMotion) void typeIn.then(() => gsap.to(proxy, { p: 90, duration: 2.8, ease: 'power3.out', onUpdate: render }))

  await Promise.race([Promise.all([ready.catch(() => {}), wait(minMs)]), wait(maxMs)])
  gsap.killTweensOf(proxy)
  if (reduceMotion) {
    proxy.p = 100
    render()
  } else await gsap.to(proxy, { p: 100, duration: 0.3, ease: 'power2.out', onUpdate: render })

  onExit()
  await gsap.to(root, { autoAlpha: 0, duration: reduceMotion ? 0.2 : 0.6, ease: 'power2.out' })
  html.classList.remove('is-loading')
  root.remove()
  ScrollTrigger.refresh()
}
