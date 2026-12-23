import gsap from 'gsap'

// Split type for the act-door lines (beats 1, 8, 10; the coda splits its own words): words, and letters inside the
// display words, as aria-hidden spans under a parent that keeps the full line as its aria-label.

/** Replaces el's text with word spans (and letter spans when `letters`). Returns the word spans */
export function splitWords(el: HTMLElement, text: string, letters: boolean): HTMLElement[] {
  el.setAttribute('aria-label', text)
  el.classList.add('is-split')
  el.replaceChildren()
  return text.split(' ').map((word, i) => {
    if (i) el.append(' ')
    const w = document.createElement('span')
    w.className = 'tw'
    w.setAttribute('aria-hidden', 'true')
    if (letters) {
      for (const ch of word) {
        const l = document.createElement('span')
        l.className = 'tl'
        l.textContent = ch
        w.append(l)
      }
    } else w.textContent = word
    el.append(w)
    return w
  })
}

// Entrance: display letters rise into place, then the caption's words, on a strong ease-out. Plays when a
// beat is entered going forward; going back (or under reduced motion) the line is simply there
const EASE = 'power3.out'

export function createStagger(root: HTMLElement) {
  const letters = [...root.querySelectorAll<HTMLElement>('.beat-display .tl')]
  const words = [...root.querySelectorAll<HTMLElement>('.beat-caption .tw, .beat-kicker .tw')]
  let tl: gsap.core.Timeline | null = null
  return {
    /** `delay` in seconds: the from state applies at once, so the line stays hidden until it plays */
    play(delay = 0) {
      tl?.kill()
      tl = gsap.timeline({ delay })
      if (letters.length)
        tl.fromTo(letters, { opacity: 0, yPercent: 38 }, { opacity: 1, yPercent: 0, duration: 0.7, ease: EASE, stagger: 0.028 }, 0)
      if (words.length)
        tl.fromTo(words, { opacity: 0, y: 6 }, { opacity: 1, y: 0, duration: 0.5, ease: EASE, stagger: 0.05 }, letters.length ? 0.32 : 0)
    },
    /** Jump to the landed state */
    settle() {
      if (tl) {
        tl.progress(1).kill()
        tl = null
      }
    },
    destroy() {
      tl?.kill()
      gsap.set([...letters, ...words], { clearProps: 'opacity,transform' })
    },
  }
}

// Karaoke: with sound on and the track playing, one word at a time takes the act's accent, stepping with the
// track's currentTime from the moment the beat (or the sound) came in. It sweeps the line once, then rests.
// Muted, paused or off-beat: no highlight
const STEP = 0.46 // seconds of audio per word

export function createKaraoke() {
  let words: HTMLElement[] = []
  let root: HTMLElement | null = null
  let t0 = -1
  let lit = -1

  const clear = () => {
    if (lit >= 0) words[lit]?.classList.remove('is-said')
    lit = -1
    root?.classList.remove('is-singing')
  }

  return {
    /** The beat's text root and its words in reading order, or null when the beat has no karaoke */
    setBeat(next: HTMLElement | null, nextWords: HTMLElement[]) {
      if (next === root) return
      clear()
      root = next
      words = nextWords
      t0 = -1
    },
    update(media: HTMLAudioElement, playing: boolean) {
      if (!root || !words.length) return
      if (!playing) {
        clear()
        t0 = -1
        return
      }
      const now = media.currentTime
      if (t0 < 0 || now < t0) t0 = now // first frame with sound, or the loop wrapped
      const i = Math.floor((now - t0) / STEP)
      const next = i < words.length ? i : -1
      if (next === lit) return
      if (lit >= 0) words[lit].classList.remove('is-said')
      lit = next
      if (lit >= 0) words[lit].classList.add('is-said')
      root.classList.toggle('is-singing', lit >= 0)
    },
    destroy() {
      clear()
    },
  }
}
