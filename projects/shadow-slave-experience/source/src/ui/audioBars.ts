// The sound toggle's four bars, sized by the soundtrack's level. The analyser is built on the first
// "Sound on" (a user gesture), from a capture of the <audio> element, so the element keeps playing exactly as
// before (volume fades, pause on hidden) and nothing is re-routed. Where captureStream is missing the bars
// stay flat. Muted, paused, hidden or reduced motion: flat and still.

const FLAT = 0.2
const BANDS = [
  [1, 2],
  [2, 5],
  [5, 10],
  [10, 20],
] as const // analyser bins per bar (fftSize 64 -> 32 bins of ~690 Hz)
const RISE = 0.45 // per 60 fps frame
const FALL = 0.12

type Capturable = HTMLAudioElement & { captureStream?: () => MediaStream }

export function createAudioBars(media: HTMLAudioElement, bars: HTMLElement[], { reduceMotion }: { reduceMotion: boolean }) {
  let ctx: AudioContext | null = null
  let analyser: AnalyserNode | null = null
  let bins: Uint8Array<ArrayBuffer> | null = null
  const level = bars.map(() => FLAT)
  let still = true

  const write = (i: number, v: number) => {
    bars[i].style.transform = `scaleY(${v.toFixed(3)})`
  }
  bars.forEach((_, i) => write(i, FLAT))

  return {
    /** Call from the click that turns sound on */
    arm() {
      if (reduceMotion) return
      if (ctx) return void ctx.resume().catch(() => {})
      const capture = (media as Capturable).captureStream
      if (typeof capture !== 'function' || typeof AudioContext === 'undefined') return
      try {
        ctx = new AudioContext()
        const source = ctx.createMediaStreamSource(capture.call(media))
        analyser = ctx.createAnalyser()
        analyser.fftSize = 64
        analyser.smoothingTimeConstant = 0.6
        source.connect(analyser) // not to the destination: the element is what you hear
        bins = new Uint8Array(analyser.frequencyBinCount)
      } catch {
        ctx = null
        analyser = null
      }
    },
    update(live: boolean, ratio: number) {
      const on = live && !!analyser && !reduceMotion
      if (!on && still) return
      if (on && analyser && bins) analyser.getByteFrequencyData(bins)
      still = true
      for (let i = 0; i < bars.length; i++) {
        let target = FLAT
        if (on && bins) {
          const [a, b] = BANDS[i]
          let sum = 0
          for (let k = a; k < b; k++) sum += bins[k]
          target = FLAT + (1 - FLAT) * Math.min(1, (sum / (b - a) / 255) * 1.25)
        }
        const k = 1 - (1 - (target > level[i] ? RISE : FALL)) ** ratio
        const v = Math.abs(target - level[i]) < 0.004 ? target : level[i] + (target - level[i]) * k
        if (v !== level[i]) {
          level[i] = v
          write(i, v)
        }
        if (on || v !== FLAT) still = false
      }
    },
    destroy() {
      void ctx?.close().catch(() => {})
      ctx = null
      analyser = null
    },
  }
}
