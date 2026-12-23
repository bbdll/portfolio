import './style.css'
import { createExperience } from './experience'
import { beats } from './data/beats'
import { splitWords } from './ui/typeset'
import { runLoader } from './ui/loader'

// The loader always hands off to the beat 1 lockup, so a fresh load starts at the top (an HMR re-run keeps its place)
if (document.getElementById('loader')) {
  history.scrollRestoration = 'manual'
  window.scrollTo(0, 0)
}

const canvas = document.querySelector<HTMLCanvasElement>('#gl')
if (!canvas) throw new Error('Missing #gl canvas')

// One section per beat; their heights are the scroll track
const track = document.querySelector<HTMLElement>('#scroll-track')
if (!track) throw new Error('Missing #scroll-track')
track.replaceChildren() // HMR re-runs this module
beats.forEach((beat, i) => {
  const section = document.createElement('section')
  section.className = 'beat'
  section.dataset.act = String(beat.act)
  section.dataset.beat = beat.id
  section.setAttribute('aria-label', beat.label)
  section.style.height = `${beat.lengthVh}vh`
  if (beat.overlapVh) section.style.marginTop = `-${beat.overlapVh}vh`

  const text = document.createElement('div')
  const coda = i === beats.length - 1
  text.className = i === 0 ? 'beat-text is-lockup' : coda ? 'beat-text is-coda' : 'beat-text'
  if (beat.kicker) {
    const kicker = document.createElement('p')
    kicker.className = 'beat-kicker'
    kicker.textContent = beat.kicker
    text.append(kicker)
  }
  if (beat.display) {
    const heading = document.createElement(i === 0 ? 'h1' : 'h2')
    heading.className = 'beat-display'
    if (coda) {
      // One span per word for the coda's scroll-linked word reveal (experience.ts)
      heading.setAttribute('aria-label', beat.display)
      beat.display.split(' ').forEach((word, w) => {
        if (w) heading.append(' ')
        const span = document.createElement('span')
        span.className = 'coda-word'
        span.setAttribute('aria-hidden', 'true')
        span.textContent = word
        heading.append(span)
      })
    } else if (beat.typeset) {
      splitWords(heading, beat.display, true)
    } else {
      heading.textContent = beat.display
    }
    text.append(heading)
  }
  if (beat.caption) {
    const caption = document.createElement('p')
    caption.className = beat.hold ? 'beat-caption hold-hint' : 'beat-caption'
    if (beat.hold) caption.dataset.holdHint = beat.id
    if (beat.reveal) caption.dataset.reveal = beat.reveal
    if (beat.typeset) splitWords(caption, beat.caption, false)
    else caption.textContent = beat.caption
    text.append(caption)
  }
  section.append(text)
  track.append(section)
})

const experience = createExperience(canvas)

// Fonts: the Google stylesheet has to be in before document.fonts knows the faces (its load event may already have
// fired, and `link.sheet` is not a reliable signal, so look for the faces), and display=swap means each face loads
// only when asked. The loader's own type waits for its two faces; the page waits for the faces it uses
const sheetIn = new Promise<void>((resolve) => {
  const check = () => ([...document.fonts].some((f) => f.family.includes('IBM Plex Mono')) ? resolve() : void setTimeout(check, 50))
  check()
})
const loadFaces = (faces: string[]) => sheetIn.then(() => Promise.all(faces.map((f) => document.fonts.load(f))))
const loaderType = loadFaces(['400 1em "Cormorant Garamond"', '400 1em "IBM Plex Mono"'])
const pageType = Promise.all([
  loaderType,
  loadFaces(['600 1em "Cormorant Garamond"', '500 1em "IBM Plex Mono"']),
]).then(() => document.fonts.ready)

void runLoader({
  reduceMotion: window.matchMedia('(prefers-reduced-motion: reduce)').matches,
  ready: Promise.all([pageType, experience.warmup()]),
  type: loaderType,
  onExit: () => experience.enter(),
})

const navToggle = document.querySelector<HTMLButtonElement>('#nav-toggle')
const actsNav = document.querySelector<HTMLElement>('#acts-nav')
navToggle?.addEventListener('click', () => {
  const open = actsNav?.classList.toggle('is-open') ?? false
  navToggle.setAttribute('aria-expanded', String(open))
  navToggle.setAttribute('aria-label', open ? 'Close acts menu' : 'Open acts menu')
})

const audioBtn = document.querySelector<HTMLButtonElement>('#audio-toggle')
const audioLabel = audioBtn?.querySelector<HTMLElement>('.audio-label')
audioBtn?.addEventListener('click', () => {
  const next = audioBtn.getAttribute('aria-pressed') !== 'true'
  audioBtn.setAttribute('aria-pressed', String(next))
  if (audioLabel) audioLabel.textContent = next ? 'Sound on' : 'Sound off'
  void experience.setAudioEnabled(next).then((ok) => {
    if (!ok && next) {
      audioBtn.setAttribute('aria-pressed', 'false')
      if (audioLabel) audioLabel.textContent = 'Sound off'
    }
  })
})

if (import.meta.hot) {
  import.meta.hot.dispose(() => experience.destroy())
}
