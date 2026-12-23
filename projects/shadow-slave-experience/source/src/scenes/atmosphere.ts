import * as THREE from 'three'
import { PARALLAX, type SignalState } from '../core/signals'
import { CUTS, CUT_BLACK } from '../ui/actCuts'
import { layerMaterial, mulberry32 } from './plateKit'

// Atmosphere: three depth layers of particles per act, one THREE.Points each, over the plates and under the overlay.
//   Nightmare: ash, grey, falling slow and sideways      Core: steel motes, hanging, barely drifting
//   Awakening: embers, crimson edges on bone cores, rising and flickering
//   Shore: sea spray (pale, wind-borne) with dark ash flecks between
// They ride the scroll (nearer layers slide further), streak along it with the bus's velocity (a vertical stretch of
// the sprite), drift faster with scroll energy and settle when it decays, and slide against the pointer by depth.
// Each act's layers show only inside the act (they swap under the act cuts' black). Counts are capped: ~2.7k in all
// on desktop, a third on a coarse pointer; a few hundred draw at once. Not built under reduced motion.

type Layer = {
  depth: 'far' | 'mid' | 'near'
  count: number
  /** px at a 900 px buffer: min, max */
  size: [number, number]
  /** drift per second of phase, in wrap units (one unit is 1.2 screens) */
  drift: [number, number]
  sway: number
  edge: number
  core: number
  alpha: number
  flick: number
  /** additive light, or dark flecks drawn over */
  dark?: boolean
}

// Bone #D8CDBC is the brightest core anywhere; embers run crimson at the edge to bone at the core
const ACTS: Layer[][] = [
  // Nightmare ash
  [
    { depth: 'far', count: 380, size: [1.2, 2.2], drift: [0.006, -0.012], sway: 0.004, edge: 0x2e3e3f, core: 0xa3b2ae, alpha: 0.46, flick: 0 },
    { depth: 'mid', count: 170, size: [2, 3.4], drift: [0.01, -0.02], sway: 0.006, edge: 0x3a4a4a, core: 0xc4ccc6, alpha: 0.42, flick: 0 },
    { depth: 'near', count: 50, size: [5, 8.5], drift: [0.016, -0.032], sway: 0.01, edge: 0x2a3838, core: 0x9fb0ac, alpha: 0.24, flick: 0 },
  ],
  // Core motes
  [
    { depth: 'far', count: 340, size: [1, 2], drift: [0.002, 0.003], sway: 0.008, edge: 0x2c323b, core: 0xa4aebb, alpha: 0.46, flick: 0.3 },
    { depth: 'mid', count: 150, size: [1.8, 3], drift: [-0.002, 0.004], sway: 0.012, edge: 0x3a424c, core: 0xd8cdbc, alpha: 0.4, flick: 0.4 },
    { depth: 'near', count: 45, size: [5, 8], drift: [0.003, 0.006], sway: 0.016, edge: 0x2a3038, core: 0x9aa4b0, alpha: 0.22, flick: 0.2 },
  ],
  // Awakening embers
  [
    { depth: 'far', count: 330, size: [1.2, 2.2], drift: [-0.004, 0.02], sway: 0.006, edge: 0x6a1416, core: 0xc4564a, alpha: 0.55, flick: 0.5 },
    { depth: 'mid', count: 160, size: [2, 3.6], drift: [-0.008, 0.034], sway: 0.01, edge: 0x8b1a1a, core: 0xd8cdbc, alpha: 0.48, flick: 0.6 },
    { depth: 'near', count: 50, size: [5.5, 9], drift: [-0.012, 0.05], sway: 0.014, edge: 0x5f1515, core: 0xc0453c, alpha: 0.3, flick: 0.5 },
  ],
  // Shore spray and ash
  [
    { depth: 'far', count: 380, size: [1, 2], drift: [0.03, -0.004], sway: 0.004, edge: 0x4a4a50, core: 0xc4beb4, alpha: 0.32, flick: 0.15 },
    { depth: 'mid', count: 150, size: [1.6, 2.8], drift: [0.04, -0.014], sway: 0.008, edge: 0x0d0d0f, core: 0x1a1a1c, alpha: 0.42, flick: 0, dark: true },
    { depth: 'near', count: 50, size: [5, 8.5], drift: [0.06, -0.008], sway: 0.012, edge: 0x6a6a6e, core: 0xd8cdbc, alpha: 0.18, flick: 0.1 },
  ],
]

/** How far each depth slides with the scroll (wrap units per viewport scrolled) and how far it streaks */
const DEPTH = {
  far: { scroll: 0.05, streak: 0.6 },
  mid: { scroll: 0.12, streak: 1.4 },
  near: { scroll: 0.26, streak: 3 },
} as const

const vertex = /* glsl */ `
attribute vec3 aSeed; // x, y start in wrap units; z size/speed rand
uniform float uPhase;
uniform float uShift;
uniform vec2 uDrift;
uniform float uSway;
uniform vec2 uPtr;
uniform float uStretch;
uniform vec2 uSize;
uniform float uPx;
uniform float uHero;
varying float vSeed;
varying float vStretch;
varying float vHero;
void main() {
  // A few hero motes per layer: a touch larger, and brighter in the fragment
  vHero = step(1.0 - uHero, fract(aSeed.x * 53.7 + aSeed.y * 17.3));
  float sp = 0.6 + aSeed.z * 0.8;
  vec2 q = aSeed.xy + uDrift * uPhase * sp + vec2(0.0, uShift);
  q.x += sin(uPhase * 0.6 + aSeed.z * 40.0) * uSway;
  q = fract(q);
  vec2 ndc = q * 2.4 - 1.2 + uPtr;
  gl_Position = vec4(ndc, 0.0, 1.0);
  gl_PointSize = mix(uSize.x, uSize.y, aSeed.z) * uPx * (1.0 + uStretch) * (1.0 + 0.6 * vHero);
  vSeed = aSeed.z;
  vStretch = uStretch;
}
`

const fragment = /* glsl */ `
uniform float uPhase;
uniform float uAlpha;
uniform float uFlick;
uniform vec3 uEdge;
uniform vec3 uCore;
uniform vec3 uHot;
varying float vSeed;
varying float vStretch;
varying float vHero;
void main() {
  // Squeezed across by the stretch, so the grown sprite reads as a vertical streak of the same width
  vec2 c = gl_PointCoord - 0.5;
  c.x *= 1.0 + vStretch;
  float d = length(c) * 2.0;
  float core = 1.0 - smoothstep(0.15, 0.62, d);
  float halo = 1.0 - smoothstep(0.3, 1.0, d);
  float flick = 1.0 - uFlick * (0.5 + 0.5 * sin(uPhase * (2.0 + vSeed * 5.0) + vSeed * 40.0));
  // A streak spreads the same light over a longer mark
  float a = min(1.0, core + halo * halo * 0.35) * flick * uAlpha * mix(0.4 + 0.6 * vSeed, 1.6, vHero) / (1.0 + vStretch * 0.5);
  if (a <= 0.003) discard;
  gl_FragColor = vec4(mix(uEdge, mix(uCore, uHot, vHero), core), min(a, 1.0));
}
`

// The table's sizes and alphas are relative; these set the overall weight against the plates
const SIZE_GAIN = 2.3
const ALPHA_GAIN = 2

const display = (hex: number) => new THREE.Color().setHex(hex, THREE.LinearSRGBColorSpace)

export function createAtmosphere({ coarse }: { coarse: boolean }) {
  const group = new THREE.Group()
  const rnd = mulberry32(73)
  const scale = coarse ? 1 / 3 : 1

  const acts = ACTS.map((layers) =>
    layers.map((l) => {
      const n = Math.max(8, Math.round(l.count * scale))
      const seed = new Float32Array(n * 3)
      for (let i = 0; i < n * 3; i++) seed[i] = rnd()
      const geo = new THREE.BufferGeometry()
      geo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 3))
      // Positions are made in the vertex shader; three needs a position attribute for the draw count
      geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 3), 3))
      const uniforms = {
        uPhase: { value: 0 },
        uShift: { value: 0 },
        uDrift: { value: new THREE.Vector2(...l.drift) },
        uSway: { value: l.sway },
        uPtr: { value: new THREE.Vector2() },
        uStretch: { value: 0 },
        uSize: { value: new THREE.Vector2(l.size[0] * SIZE_GAIN, l.size[1] * SIZE_GAIN) },
        uPx: { value: 1 },
        uAlpha: { value: 0 },
        uFlick: { value: l.flick },
        uEdge: { value: display(l.edge) },
        uCore: { value: display(l.core) },
        // Dark flecks have no heroes; the others' heroes burn bone-white
        uHero: { value: l.dark ? 0 : l.depth === 'far' ? 0.012 : 0.035 },
        uHot: { value: display(0xe6dccb) },
      }
      const mat = layerMaterial(vertex, fragment, uniforms)
      mat.blending = l.dark ? THREE.NormalBlending : THREE.AdditiveBlending
      const points = new THREE.Points(geo, mat)
      points.frustumCulled = false
      points.renderOrder = 900 + (l.depth === 'far' ? 0 : l.depth === 'mid' ? 1 : 2)
      points.visible = false
      group.add(points)
      return { points, uniforms, spec: l }
    }),
  )

  // Act windows: each act runs from the black of the cut before it to the black of the cut after it (the coda has
  // none: its own motes are in artBeats). Fades sit inside the black, so the swap is never seen
  const FADE = CUT_BLACK * 1.6
  const weight = (a: number, p: number) => {
    const from = a === 0 ? -1 : CUTS[a - 1].at
    const to = CUTS[a].at
    return Math.min(1, Math.max(0, (p - from) / FADE + 0.5)) * Math.min(1, Math.max(0, (to - p) / FADE + 0.5))
  }

  let phase = 0

  return {
    group,
    /** p: smoothed progress; scrollVh: scroll position in viewport heights; intro: beat 1's entrance (0..1) */
    update(p: number, dt: number, sig: SignalState, pointer: THREE.Vector2, scrollVh: number, bufferHeight: number, intro: number) {
      // Drift speeds up with scroll energy and settles back as it decays
      phase += dt * (1 + sig.energy * 2.2)
      const v = Math.abs(sig.velocity)
      for (let a = 0; a < acts.length; a++) {
        const w = weight(a, p) * (a === 0 ? intro : 1)
        for (const { points, uniforms: u, spec } of acts[a]) {
          points.visible = w > 0.001
          if (!points.visible) continue
          const d = DEPTH[spec.depth]
          const par = PARALLAX[spec.depth] * 2
          u.uAlpha.value = Math.min(1, spec.alpha * ALPHA_GAIN) * w
          u.uPhase.value = phase
          u.uShift.value = (scrollVh * d.scroll) % 1
          u.uStretch.value = Math.min(3, v * d.streak)
          u.uPtr.value.set(-pointer.x * par, -pointer.y * par * 0.6)
          u.uPx.value = bufferHeight / 900
        }
      }
    },
    dispose() {
      for (const layers of acts)
        for (const { points } of layers) {
          points.geometry.dispose()
          ;(points.material as THREE.Material).dispose()
        }
    },
  }
}
