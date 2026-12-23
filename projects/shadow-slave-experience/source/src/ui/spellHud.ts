import gsap from 'gsap'
import type { PlacedBeat, SpellCue } from '../data/beats'

// The Spell HUD (beats.ts `spell`): one thin mono panel, top left, that types the current beat's Spell line.
// A cue is keyed by (beat, cue) and only re-evaluated when that key changes, so idle frames write nothing.
// Forward into a new cue: after a short wait (a fast scroll passes through without typing anything), the panel
// jolts sideways for two frames and the line decodes in left to right behind a short scrambled tail. Back into a cue,
// or into one already typed: the full line at once. Leaving mid-type cancels it. The panel's size comes from a hidden
// ghost copy of the full line, so typing never moves the box. Reduced motion: lines appear whole, opacity fades only

const CPS = 34 // characters per second
const MAX_TYPE = 2.4 // s; long lines type faster rather than keep the reader waiting
const ENTRY_DELAY = 0.22 // s before a forward cue starts
const INSTANT_DELAY = 0.08
const TAIL = 3 // scrambled glyphs running ahead of the typed text
const GLYPHS = '#%&*+=<>/\\|?!:;~^$@01'
const DEFAULT_AT = 0.04
const DEFAULT_UNTIL = 0.82 // the beat text starts fading here
const EASE_OUT = 'expo.out'

type Opts = {
  reduceMotion: boolean
  /** Whether the hold on beat `bi` has completed (cues marked afterHold wait for it) */
  held: (bi: number) => boolean
}

/** Last cue whose [at, until) window holds local progress, or -1 */
function cueIndexAt(cues: SpellCue[], local: number, held: boolean): number {
  for (let i = cues.length - 1; i >= 0; i--) {
    const c = cues[i]
    const at = c.at ?? DEFAULT_AT
    const until = c.until ?? cues[i + 1]?.at ?? DEFAULT_UNTIL
    if (local >= at && local < until) return c.afterHold && !held ? -1 : i
  }
  return -1
}

/** The typed prefix plus a short scrambled run ahead of it; spaces and breaks stay put so the wrap never changes */
function decoded(text: string, n: number) {
  let out = text.slice(0, n)
  for (let i = n; i < Math.min(text.length, n + TAIL); i++) {
    const ch = text[i]
    out += ch === ' ' || ch === '\n' ? ch : GLYPHS[(Math.random() * GLYPHS.length) | 0]
  }
  return out
}

export function createSpellHud(beats: PlacedBeat[], { reduceMotion, held }: Opts) {
  const root = document.getElementById('spell-hud')
  const live = document.getElementById('spell-hud-live')
  const ghost = root?.querySelector<HTMLElement>('.spell-hud__ghost')
  const out = root?.querySelector<HTMLElement>('.spell-hud__typed')
  const typed = document.createTextNode('')
  out?.replaceChildren(typed)

  let ready = false
  let key = ''
  let lastBi = -1
  let lastLocal = 0
  let lastN = -1
  const seen = new Set<string>()
  let pending: gsap.core.Tween | null = null
  let typing: gsap.core.Tween | null = null
  let jolt: gsap.core.Timeline | null = null

  const stop = () => {
    pending?.kill()
    pending = null
    typing?.kill()
    typing = null
    jolt?.kill()
    jolt = null
  }

  const show = (cue: SpellCue, k: string, act: number, instant: boolean) => {
    if (!root || !ghost) return
    stop()
    const text = cue.text
    root.dataset.act = String(act)
    ghost.textContent = text
    // Announced once per line, brackets dropped for the screen reader
    const said = text.replace(/[[\]]/g, '')
    if (live && live.textContent !== said) live.textContent = said
    typed.nodeValue = instant ? text : ''
    lastN = instant ? text.length : 0
    root.classList.toggle('is-typing', !instant)
    pending = gsap.delayedCall(instant ? INSTANT_DELAY : ENTRY_DELAY, () => {
      pending = null
      root.classList.add('is-on')
      gsap.to(root, { autoAlpha: 1, duration: 0.22, ease: EASE_OUT, overwrite: 'auto' })
      if (instant) {
        seen.add(k)
        return
      }
      // Two-frame slice jitter of the panel (transform only), then the decode runs
      jolt = gsap
        .timeline({ onComplete: () => void (jolt = null) })
        .set(root, { x: 5, skewX: -6 })
        .set(root, { x: -3, skewX: 3 }, 0.034)
        .set(root, { x: 0, skewX: 0 }, 0.068)
      const proxy = { n: 0 }
      typing = gsap.to(proxy, {
        n: text.length,
        duration: Math.min(text.length / CPS, MAX_TYPE),
        ease: 'none',
        onUpdate: () => {
          const n = proxy.n | 0
          if (n === lastN) return
          lastN = n
          typed.nodeValue = decoded(text, n)
        },
        onComplete: () => {
          typing = null
          typed.nodeValue = text
          root.classList.remove('is-typing')
          seen.add(k)
        },
      })
    })
  }

  const hide = () => {
    if (!root) return
    stop()
    root.classList.remove('is-typing')
    gsap.to(root, {
      autoAlpha: 0,
      x: 0,
      skewX: 0,
      duration: 0.18,
      ease: 'power2.out',
      overwrite: 'auto',
      onComplete: () => root.classList.remove('is-on'),
    })
  }

  const evaluate = (bi: number, local: number, backward: boolean) => {
    const cues = beats[bi]?.spell
    const ci = cues ? cueIndexAt(cues, local, held(bi)) : -1
    const k = ci < 0 ? '' : `${bi}:${ci}`
    if (k === key) return
    key = k
    if (ci < 0 || !cues) hide()
    else show(cues[ci], k, beats[bi].act, reduceMotion || backward || seen.has(k))
  }

  return {
    /** From applyProgress: early-outs unless the (beat, cue) pair changed */
    update(bi: number, local: number) {
      const backward = bi < lastBi || (bi === lastBi && local < lastLocal)
      lastBi = bi
      lastLocal = local
      if (ready) evaluate(bi, local, backward)
    },
    /** Once the loader is gone; nothing types under it */
    setReady() {
      ready = true
      key = '\u0000'
      evaluate(lastBi, lastLocal, false)
    },
    /** A hold just completed: its afterHold cue may open where the scroll already is */
    refresh() {
      if (ready) evaluate(lastBi, lastLocal, false)
    },
    destroy() {
      stop()
      if (root) {
        gsap.killTweensOf(root)
        gsap.set(root, { clearProps: 'all' })
        root.classList.remove('is-typing', 'is-on')
      }
      typed.nodeValue = ''
      if (ghost) ghost.textContent = ''
      if (live) live.textContent = ''
    },
  }
}
