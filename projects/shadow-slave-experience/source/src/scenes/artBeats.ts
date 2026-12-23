import * as THREE from 'three'
import { beatAt, totalVh } from '../data/beats'
import { CUTS, CUT_BLACK } from '../ui/actCuts'
import {
  BEAST_PLATE,
  CAVE_PLATE,
  CODA_PLATE,
  CORE_PLATE,
  EXPANSE_PLATE,
  REDSUN_PLATE,
  SERPENT_PLATE,
  TITLE_PLATE,
  VALLEY_PLATE,
  cropUv,
  type ArtPlate,
} from '../data/artPlates'
import {
  coverOf,
  createMotes,
  disposeMeshes,
  display,
  layerMaterial,
  loadPlateTexture,
  noiseGlsl,
  placeFocus,
  plateGlsl,
  ramp,
  rectVertex,
  screenVertex,
  smoothstep,
  type MoteSpec,
} from './plateKit'
import { PARALLAX } from '../core/signals'

// The single-plate beats: 1 title, 2 cave, 3 beast (Nightmare), 6 core fragment, 8 serpent and
// 9 red-sun fragments (beside / behind the black sun), 11 valley, 15 expanse, 16 coda. Plate beats 10
// and 12-14 have their own scenes (throne.ts, shore.ts).
// Each plate is a full-screen quad that maps screen to plate (so masks and grades work in plate uv), plus
// an optional figure layer and motes on faster parallax planes. In-shader: a grade onto the act's ramp
// (plate black lands on #050506), fog flow + drifting wisps, sea ripple, strand sway, light flicker, star
// twinkle. Beats hand over with a noise-masked dissolve and a slow dolly; reduced motion keeps the
// dissolves (opacity) and drops displacement, parallax, flicker and motes.
// Every layer is hidden (no draw call) outside its window; experience.ts loads and frees plates by act.

type Rect = readonly [number, number, number, number]
type Look = {
  /** lo, mid, hi: lo is always the scene black */
  ramp: [number, number, number]
  /** 0 keeps the painting's colour, 1 is the full ramp */
  grade: number
  /** luma gamma, gain */
  curve?: [number, number]
  fog?: { band: Rect; flow: number; wisp: number; tint: number }
  ripple?: { rect: Rect; hole?: Rect; amp: number }
  flicker?: { rect: Rect; amount: number }
  sway?: { rect: Rect; amp: number }
  twinkle?: { from: number; amount: number }
  /** ellipse centre xy, radii xy (plate uv); soft = feather as a fraction of the radius */
  mask?: { ellipse: Rect; soft: number }
  /** plate y: fully shown below x, gone above y */
  cut?: readonly [number, number]
  /** darkens the lower-left type block toward black */
  scrim?: number
  /** the scrim's falloff in screen 0..1: x from x0 (full) to x1 (none), y from y0 to y1 (default 0.05-0.6, 0.08-0.6) */
  scrimBox?: Rect
  /** plate-uv rect [x0, y0, x1, y1] where a painted vertical streak is healed with a horizontal blur */
  heal?: Rect
}

const VOID = 0x050506

const lookGlsl = /* glsl */ `
uniform float uTime;
uniform float uMotion;
uniform float uReveal;
uniform float uOpacity;
uniform float uSeed;
uniform vec3 uLo;
uniform vec3 uMid;
uniform vec3 uHi;
uniform float uGrade;
uniform vec2 uCurve;
uniform vec4 uFog;
uniform float uFlow;
uniform float uWisp;
uniform vec3 uFogTint;
uniform vec3 uSceneFog;
uniform float uSceneFogMix;
uniform float uDark;
uniform float uScrim;
uniform vec4 uScrimBox;
float fogBand(vec2 puv) {
  return smoothstep(uFog.x, uFog.y, puv.y) * (1.0 - smoothstep(uFog.z, uFog.w, puv.y));
}
vec3 look(vec3 c) {
  float l = clamp(pow(luma(c), uCurve.x) * uCurve.y, 0.0, 1.0);
  return mix(c * uCurve.y, gradeRamp(l, uLo, uMid, uHi), uGrade);
}
// Wisps drift through the plate's fog band; the type block darkens; the scene fog and the fade to black
vec3 finish(vec3 c, vec2 puv, vec2 ndc) {
  if (uWisp > 0.0) {
    float w = fbm(puv * vec2(PLATE_ASPECT, 1.0) * 1.7 + vec2(-uTime * 0.018, uTime * 0.004));
    c = mix(c, uFogTint, smoothstep(0.42, 0.85, w) * fogBand(puv) * uWisp);
  }
  if (uScrim > 0.0) {
    vec2 s = ndc * 0.5 + 0.5;
    c = mix(c, uLo, (1.0 - smoothstep(uScrimBox.x, uScrimBox.y, s.x)) * (1.0 - smoothstep(uScrimBox.z, uScrimBox.w, s.y)) * uScrim);
  }
  c = mix(c, uSceneFog, uSceneFogMix);
  return mix(c, uLo, uDark);
}
// Noise-masked dissolve in screen space, so a handoff reads as fog closing rather than a cut. The noise is
// stretched to 0..1 and the edge is wide, so coverage grows across the whole reveal window instead of
// snapping through its middle third
float revealMask(vec2 ndc) {
  float n = clamp((fbm(ndc * vec2(1.9, 1.2) + uSeed) - 0.5) * 1.8 + 0.5, 0.0, 1.0);
  return smoothstep(n - 0.35, n + 0.35, uReveal * 1.7 - 0.35);
}
`

const bgFragment = /* glsl */ `
uniform sampler2D uMap;
uniform vec4 uRippleRect;
uniform vec4 uRippleHole;
uniform float uRipple;
uniform vec4 uFlickerRect;
uniform float uFlicker;
uniform vec4 uSwayRect;
uniform float uSway;
uniform float uTwinkle;
uniform float uSkyY;
uniform vec4 uMask;
uniform float uMaskSoft;
uniform vec2 uCut;
uniform vec4 uHeal;
uniform vec2 uPlx;
varying vec2 vNdc;
${noiseGlsl}
${plateGlsl}
${lookGlsl}
void main() {
  vec2 puv = ndcToPlate(vNdc);
  float t = uTime;
  vec2 d = vec2(0.0);
  if (uFlow > 0.0) {
    vec2 q = puv * vec2(PLATE_ASPECT, 1.0) * 2.0;
    d += (vec2(fbm(q + vec2(t * 0.03, 0.0)), fbm(q + vec2(4.7, -t * 0.025))) - 0.5) * uFlow * fogBand(puv);
  }
  if (uRipple > 0.0) {
    float m = rectMask(puv, uRippleRect, 0.03);
    if (uRippleHole.z > 0.0) m *= smoothstep(0.85, 1.25, length((puv - uRippleHole.xy) / uRippleHole.zw));
    float ph = puv.y * 220.0 + t * 1.4 + valueNoise(puv * vec2(6.0, 40.0) + vec2(t * 0.15, 0.0)) * 5.0;
    d += vec2(sin(ph), 0.35 * cos(ph * 0.6 + 1.3)) * uRipple * m;
  }
  if (uSway > 0.0) {
    // Bright, low-saturation strands inside the rect, judged on a blurred copy so their edges move too
    vec3 b = sRGBTransferOETF(textureLod(uMap, puv, 3.0)).rgb;
    float sat = max(b.r, max(b.g, b.b)) - min(b.r, min(b.g, b.b));
    float w = rectMask(puv, uSwayRect, 0.04) * smoothstep(0.4, 0.7, luma(b)) * (1.0 - smoothstep(0.08, 0.2, sat));
    vec2 q = puv * vec2(6.0, 3.0);
    float gust = sin(t * 0.8 + puv.x * 9.0) * 0.5;
    d += vec2(valueNoise(q + vec2(t * 0.3, 0.0)) - 0.5 + gust * 0.4, (valueNoise(q * 1.3 + vec2(3.1, t * 0.25)) - 0.5) * 0.7) * uSway * w;
  }
  // Pointer depth inside a single painting: the bottom (floor, water) is nearer than the top (walls, sky), so it
  // slides further against the pointer. Eased off at the plate's sides so no clamped edge texels show
  d += uPlx * (0.5 - puv.y) * smoothstep(0.0, 0.03, min(puv.x, 1.0 - puv.x));
  puv += d * uMotion;
  vec3 c = sRGBTransferOETF(texture2D(uMap, puv)).rgb;
  if (uHeal.z > 0.0) {
    // A painted vertical step: inside the rect, swap in a wide horizontal average so the edge becomes a ramp
    float hm = rectMask(puv, uHeal, 0.006);
    if (hm > 0.0) {
      vec3 avg = vec3(0.0);
      for (int k = -4; k <= 4; k++) avg += sRGBTransferOETF(texture2D(uMap, puv + vec2(float(k) * 0.0035, 0.0))).rgb;
      c = mix(c, avg / 9.0, hm);
    }
  }
  if (uFlicker > 0.0) {
    // Slow diagonal bands of light breathing through the shafts
    float m = rectMask(puv, uFlickerRect, 0.08) * smoothstep(0.3, 0.8, luma(c));
    c *= 1.0 + uFlicker * (valueNoise(vec2(t * 0.45, (puv.x - puv.y) * 3.0)) * 2.0 - 1.0) * m;
  }
  if (uTwinkle > 0.0) {
    // Stars: points brighter than their blurred surroundings
    vec3 b = sRGBTransferOETF(textureLod(uMap, puv, 3.0)).rgb;
    float star = smoothstep(0.06, 0.25, luma(c) - luma(b)) * smoothstep(uSkyY, uSkyY + 0.06, puv.y);
    c *= 1.0 + uTwinkle * (valueNoise(floor(puv * vec2(PLATE_ASPECT, 1.0) * 300.0) + t * 1.7) * 2.0 - 1.0) * star;
  }
  c = finish(look(c), puv, vNdc);
  float a = uOpacity * revealMask(vNdc);
  if (uMask.z > 0.0) a *= 1.0 - smoothstep(1.0 - uMaskSoft, 1.0, length((puv - uMask.xy) / uMask.zw));
  if (uCut.y > uCut.x) a *= 1.0 - smoothstep(uCut.x, uCut.y, puv.y);
  // Soft at the plate's own edges, so a fragment never shows a cut
  vec2 inside = smoothstep(vec2(0.0), vec2(0.03), puv) * smoothstep(vec2(0.0), vec2(0.03), 1.0 - puv);
  gl_FragColor = vec4(c, a * inside.x * inside.y);
}
`

// Beat 1: the chained Sunny, portrait, one plate and no layers, so it moves in-shader. Height-fitted right
// of the title; outside the painting its blurred edge colour sinks to #050506 (as beat 10's void). Chains sway
// and shiver along their length, hair and coat tail flutter, smoke flows around the figure, and the figure
// rides a nearer plane (scroll push and pointer parallax grow inside the body ellipse)
const T = TITLE_PLATE
const f4 = (x: number) => x.toFixed(4)
const vec4Of = (r: readonly number[]) => `vec4(${r.map(f4).join(', ')})`
const titleFragment = /* glsl */ `
uniform sampler2D uMap;
uniform float uLod;
uniform float uDepth;
uniform vec2 uPar;
uniform float uStir; // the entrance: the chains and smoke move harder, then settle to 1
varying vec2 vNdc;
${noiseGlsl}
${plateGlsl}
${lookGlsl}
const vec2 ASPECT = vec2(PLATE_ASPECT, 1.0);
// A chain's pull: displacement across segment s (plate uv) at p. Fixed ends, a slow sway and a tension shiver in bursts
vec2 chain(vec2 p, vec4 s, float i, float t, inout float band) {
  vec2 a = s.xy * ASPECT;
  vec2 ab = s.zw * ASPECT - a;
  float l = length(ab);
  vec2 q = p * ASPECT - a;
  float u = dot(q, ab) / (l * l);
  vec2 n = vec2(-ab.y, ab.x) / l;
  float w = (1.0 - smoothstep(0.01, 0.032, abs(dot(q, n)))) * smoothstep(-0.02, 0.04, u) * (1.0 - smoothstep(0.96, 1.02, u));
  band = max(band, w);
  float env = sin(3.14159 * clamp(u, 0.0, 1.0));
  float burst = smoothstep(0.55, 0.9, valueNoise(vec2(t * 0.35, i * 7.3)));
  float off = 0.0022 * sin(t * 0.7 + i * 2.1 + u * 2.4) + 0.0009 * burst * sin(t * 23.0 + u * 70.0 + i);
  return n / ASPECT * off * env * w;
}
void main() {
  vec2 puv = ndcToPlate(vNdc);
  float t = uTime;
  vec2 bq = (puv - vec2(${f4(T.body[0])}, ${f4(T.body[1])})) / vec2(${f4(T.body[2])}, ${f4(T.body[3])});
  float body = 1.0 - smoothstep(0.7, 1.25, length(bq));
  vec2 d = -(puv - vec2(${f4(T.frame.focus[0])}, ${f4(T.frame.focus[1])})) * uDepth * body + uPar * body;
  float band = 0.0;
  vec2 m = vec2(0.0);
  ${T.chains.map((r, i) => `m += chain(puv, ${vec4Of(r)}, ${i}.0, t, band);`).join('\n  ')}
  // Hair and coat tail: noise flutter, growing away from the shoulders
  vec2 fr = (puv - vec2(${f4(T.flutterRoot[0])}, ${f4(T.flutterRoot[1])})) * ASPECT;
  float fw = rectMask(puv, ${vec4Of(T.flutter)}, 0.05) * smoothstep(0.03, 0.3, length(fr));
  vec2 fq = puv * vec2(7.0, 5.0);
  float gust = 0.6 + 0.4 * sin(t * 0.9 + puv.y * 6.0);
  m += vec2(valueNoise(fq + vec2(t * 0.45, 0.0)) - 0.5, valueNoise(fq * 1.2 + vec2(2.7, t * 0.38)) - 0.5) * 0.007 * gust * fw;
  // Smoke tendrils drift, around the figure and off the chains
  vec2 sq = puv * ASPECT * 2.2;
  vec2 flow = vec2(fbm(sq + vec2(t * 0.035, -t * 0.01)), fbm(sq + vec2(5.2, t * 0.028))) - 0.5;
  m += flow * 0.009 * (1.0 - body) * (1.0 - band);
  d += m * uStir;
  puv += d * uMotion;
  vec2 cuv = clamp(puv, vec2(0.001), vec2(0.999));
  // The edge column, heavily blurred (and averaged up and down, so no row streaks): the feather band softens
  // into it, and it sinks to #050506 on a smooth ramp that starts inside the painting (no seam at the edge)
  float ex = puv.x < 0.5 ? 0.02 : 0.98;
  vec3 blur = vec3(0.0);
  for (int k = -2; k <= 2; k++) blur += sRGBTransferOETF(textureLod(uMap, vec2(ex, clamp(cuv.y + float(k) * 0.035, 0.0, 1.0)), uLod + 1.0)).rgb;
  blur = pow(blur / 5.0, vec3(1.18));
  blur *= min(1.0, 0.22 / max(luma(blur), 1e-3)); // the rose sky at the left edge must not smear out under the title
  float e = min(puv.x, 1.0 - puv.x);
  // Deeper blacks than the pre-grade ships with, so the painting reads crisp rather than milky
  vec3 col = mix(blur, pow(sRGBTransferOETF(texture2D(uMap, cuv)).rgb, vec3(1.18)), smoothstep(0.0, ${f4(T.frame.feather)}, e));
  col = mix(vec3(0.0196, 0.0196, 0.0235), col, smoothstep(-0.5, 0.08, e));
  // The plate sits a little low, under the header: its top edge sinks into the void (air above the figure)
  col = mix(col, vec3(0.0196, 0.0196, 0.0235), smoothstep(0.92, 1.0, puv.y));
  col = finish(look(col), puv, vNdc);
  gl_FragColor = vec4(col, uOpacity * revealMask(vNdc));
}
`

// Premultiplied cut-out on its own parallax plane, graded and fogged like the plate behind it
const figFragment = /* glsl */ `
uniform sampler2D uMap;
varying vec2 vUv;
varying vec2 vPuv;
varying vec2 vNdc;
${noiseGlsl}
${lookGlsl}
void main() {
  vec4 s = sRGBTransferOETF(texture2D(uMap, vUv));
  float a = s.a;
  vec3 c = finish(look(s.rgb / max(a, 1e-4)), vPuv, vNdc);
  a *= uOpacity * revealMask(vNdc);
  gl_FragColor = vec4(c * a, a);
}
`

type PlateOpts = {
  order: number
  /** depth-tested at the far plane: opaque 3D (shards, ground) stays in front */
  far?: boolean
  look: Look
  seed: number
  motes?: MoteSpec
  reduceMotion: boolean
  /** replaces the generic plate shader (with its extra uniforms) */
  fragment?: string
  uniforms?: Record<string, THREE.IUniform>
  prepare: (group: THREE.Group, textures: THREE.Texture[]) => void
}

/** One plate: load/unload, its uniforms and per-layer views; the choreography below drives them */
function plateLayer(plate: ArtPlate, opts: PlateOpts) {
  const { look, reduceMotion } = opts
  const group = new THREE.Group()
  group.visible = false
  const cover = new THREE.Vector2(1, 1)
  const views = { bg: new THREE.Vector3(0, 0, 1), fig: new THREE.Vector3(0, 0, 1), motes: new THREE.Vector3(0, 0, 1) }
  const v4 = (r?: Rect) => new THREE.Vector4(...(r ?? [0, 0, 0, 0]))
  const time = { value: 0 }
  const shared = {
    uTime: time,
    uMotion: { value: reduceMotion ? 0 : 1 },
    uReveal: { value: 0 },
    uOpacity: { value: 1 },
    uSeed: { value: opts.seed },
    uCover: { value: cover },
    uLo: { value: display(look.ramp[0]) },
    uMid: { value: display(look.ramp[1]) },
    uHi: { value: display(look.ramp[2]) },
    uGrade: { value: look.grade },
    uCurve: { value: new THREE.Vector2(...(look.curve ?? [1, 1])) },
    uFog: { value: v4(look.fog?.band) },
    uFlow: { value: look.fog && !reduceMotion ? look.fog.flow : 0 },
    uWisp: { value: look.fog?.wisp ?? 0 },
    uFogTint: { value: display(look.fog?.tint ?? 0) },
    uSceneFog: { value: new THREE.Color() },
    uSceneFogMix: { value: 0 },
    uDark: { value: 0 },
    uScrim: { value: look.scrim ?? 0 },
    uScrimBox: { value: new THREE.Vector4(...(look.scrimBox ?? [0.05, 0.6, 0.08, 0.6])) },
    uPlx: { value: new THREE.Vector2() }, // bg shader only: pointer depth inside the painting
  }
  const bgU = {
    ...shared,
    uView: { value: views.bg },
    uMap: { value: null as THREE.Texture | null },
    uRippleRect: { value: v4(look.ripple?.rect) },
    uRippleHole: { value: v4(look.ripple?.hole) },
    uRipple: { value: look.ripple?.amp ?? 0 },
    uFlickerRect: { value: v4(look.flicker?.rect) },
    uFlicker: { value: reduceMotion ? 0 : (look.flicker?.amount ?? 0) },
    uSwayRect: { value: v4(look.sway?.rect) },
    uSway: { value: look.sway?.amp ?? 0 },
    uTwinkle: { value: reduceMotion ? 0 : (look.twinkle?.amount ?? 0) },
    uSkyY: { value: look.twinkle?.from ?? 1 },
    uMask: { value: v4(look.mask?.ellipse) },
    uMaskSoft: { value: look.mask?.soft ?? 0.5 },
    uCut: { value: new THREE.Vector2(...(look.cut ?? [0, 0])) },
    uHeal: { value: v4(look.heal) },
    uLod: { value: 6 },
    ...opts.uniforms,
  }
  const defines = { PLATE_ASPECT: (plate.width / plate.height).toFixed(4) }

  let meshes: THREE.Object3D[] = []
  let textures: THREE.Texture[] = []
  let moteU: ReturnType<typeof createMotes>['uniforms'] | null = null
  let loading = false
  let token = 0
  let readyAt = -1
  let failed = false

  function assemble([bgTex, figTex]: THREE.Texture[]) {
    const quad = new THREE.PlaneGeometry(1, 1)
    bgU.uMap.value = bgTex
    // Blur level for an edge extension: the edge colour averaged over ~40 texels across the plate
    bgU.uLod.value = Math.log2((bgTex.image as ImageBitmap).width / 40)
    meshes.push(new THREE.Mesh(quad, layerMaterial(screenVertex, opts.fragment ?? bgFragment, bgU, { far: opts.far, defines })))
    if (figTex && plate.figure) {
      const figU = { ...shared, uView: { value: views.fig }, uMap: { value: figTex }, uRect: { value: new THREE.Vector4(...cropUv(plate, plate.figure)) } }
      meshes.push(new THREE.Mesh(quad, layerMaterial(rectVertex, figFragment, figU, { premultiplied: true, far: opts.far, defines })))
    }
    if (opts.motes && !reduceMotion) {
      const m = createMotes(opts.motes, views.motes, time)
      moteU = m.uniforms
      meshes.push(m.points)
    }
    meshes.forEach((m, i) => {
      m.frustumCulled = false
      m.renderOrder = opts.order + i * 0.01
    })
    group.add(...meshes)
    readyAt = performance.now()
    opts.prepare(group, textures)
  }

  return {
    act: plate.act,
    group,
    cover,
    views,
    uniforms: shared,
    /** Fetch and build once; a later unload() cancels an in-flight load */
    load() {
      if (loading || readyAt >= 0) return
      loading = true
      failed = false
      const my = ++token
      const files = 'plate' in plate.files ? [loadPlateTexture(plate.dir, plate.files.plate)] : [loadPlateTexture(plate.dir, plate.files.bg), loadPlateTexture(plate.dir, plate.files.figure, true)]
      void Promise.all(files)
        .then((tex) => {
          loading = false
          if (my !== token) return tex.forEach((t) => t.dispose())
          textures = tex
          assemble(tex)
        })
        .catch((err) => {
          loading = false
          failed = true
          console.warn(`plate ${plate.dir} failed to load`, err)
        })
    },
    /** Free the GPU copies; load() can bring it back */
    unload() {
      token++
      loading = false
      if (readyAt < 0) return
      disposeMeshes(meshes, textures)
      meshes = []
      textures = []
      moteU = null
      readyAt = -1
      group.visible = false
    },
    setAspect(aspect: number) {
      coverOf(cover, plate.width / plate.height, aspect)
    },
    /** reveal 0..1 drives the dissolve; a fresh load ramps in over 0.9 s instead of popping */
    show(reveal: number, t: number, bufferHeight: number, motes = 1) {
      const loadIn = readyAt < 0 ? 0 : smoothstep(0, 900, performance.now() - readyAt)
      shared.uReveal.value = reveal * loadIn
      time.value = t
      group.visible = readyAt >= 0 && shared.uReveal.value > 0.001 && shared.uOpacity.value > 0.001
      if (moteU) {
        moteU.uAlpha.value = motes * shared.uReveal.value
        moteU.uPx.value = bufferHeight / 900
      }
      return group.visible
    },
    /** Fully opaque and on screen: the 3D world behind it can stop drawing */
    get opaque() {
      return group.visible && shared.uReveal.value >= 0.999 && shared.uOpacity.value >= 0.999
    },
    get loaded() {
      return readyAt >= 0
    },
    /** ms since the plate went up (its load-in ramp takes 900); Infinity once a load failed, -1 while pending */
    get readyFor() {
      return readyAt >= 0 ? performance.now() - readyAt : failed ? Infinity : -1
    },
  }
}

export type ArtFrame = {
  aspect: number
  bufferHeight: number
  /** damped pointer, ndc (-1..1); zero under reduced motion */
  pointer: THREE.Vector2
  /** the scene fog / clear colour as displayed */
  fog: THREE.Color
  /** black sun: centre in ndc, disc radius in screen heights */
  sun: { ndc: THREE.Vector2; radius: number }
  /** beat 1's post-loader entrance, linear 0..1 (1 at rest, and at once under reduced motion) */
  intro: number
}

export function createArtBeats({ reduceMotion, prepare }: { reduceMotion: boolean; prepare: PlateOpts['prepare'] }) {
  const base = { reduceMotion, prepare }

  // Act 0: teal mono, bone-grey highs (never cream). The title plate comes pre-graded: a light pull onto the ramp
  const titleU = { uDepth: { value: 0 }, uPar: { value: new THREE.Vector2() }, uStir: { value: 1 } }
  const title = plateLayer(TITLE_PLATE, {
    ...base,
    order: -100,
    seed: 1.3,
    fragment: titleFragment,
    uniforms: titleU,
    look: {
      ramp: [VOID, 0x1d3a39, 0x9fb4b0],
      grade: 0.2,
      curve: [1.0, 1.3],
      fog: { band: TITLE_PLATE.fog, flow: 0, wisp: 0.3, tint: 0x4f6a67 },
      scrim: 0.6,
    },
    motes: { count: 46, seed: 11, spread: 2.4, path: [-0.95, 0.95, 0.1, 0.018], size: [2, 5], edge: 0x2c4442, core: 0x8fa6a2, flick: 0.35 },
  })
  const cave = plateLayer(CAVE_PLATE, {
    ...base,
    order: -99,
    seed: 4.1,
    look: {
      // Lifted mids: the lit floor, the kneeling figure, the white tree and the eyes read; the walls stay near black
      ramp: [VOID, 0x2f4a48, 0xc9d6d2],
      grade: 0.9,
      curve: [0.82, 1.12],
      fog: { band: CAVE_PLATE.fog, flow: 0.01, wisp: 0.16, tint: 0x3a5452 },
      flicker: { rect: CAVE_PLATE.light, amount: 0.1 },
      scrim: 0.7,
      heal: CAVE_PLATE.streak,
    },
    motes: { count: 30, seed: 23, spread: 1.6, path: [-0.95, 0.15, 0.06, 0.012], size: [2, 4], edge: 0x2c4442, core: 0x93a8a4, flick: 0.3 },
  })
  const beast = plateLayer(BEAST_PLATE, {
    ...base,
    order: -98,
    seed: 7.7,
    look: {
      ramp: [VOID, 0x1a3333, 0xa9bbb7],
      grade: 1,
      curve: [1.1, 1.0],
      fog: { band: BEAST_PLATE.fog, flow: 0.012, wisp: 0.32, tint: 0x324a49 },
      scrim: 0.6,
    },
  })
  // Act 1: steel mono, a fragment the black sun still outranks (lifted mids, so the figure reads in the dark)
  const core = plateLayer(CORE_PLATE, {
    ...base,
    order: -50,
    far: true,
    seed: 2.9,
    look: {
      ramp: [VOID, 0x323a44, 0xa4aebb],
      grade: 1,
      curve: [1.0, 1.15],
      mask: { ellipse: [CORE_PLATE.mask[0], CORE_PLATE.mask[1], CORE_PLATE.mask[2] * 1.2, CORE_PLATE.mask[3] * 1.1], soft: 0.55 },
      sway: { rect: [0.4, 0.55, 0.78, 0.98], amp: 0.004 },
    },
  })
  // Act 2: the serpent coils around the black sun (grey, cold), then the red climbs from the bottom edge
  const serpent = plateLayer(SERPENT_PLATE, {
    ...base,
    order: -50,
    far: true,
    seed: 5.5,
    look: {
      ramp: [VOID, 0x2e3437, 0xb4bcc0],
      grade: 1,
      curve: [0.88, 1.4],
      fog: { band: [-1, 0, 1, 2], flow: 0.006, wisp: 0, tint: 0 }, // the water swirl, everywhere
      mask: { ellipse: [SERPENT_PLATE.coil[0], SERPENT_PLATE.coil[1], 0.6, 0.5], soft: 0.5 },
    },
  })
  const redsun = plateLayer(REDSUN_PLATE, {
    ...base,
    order: -50,
    far: true,
    seed: 8.2,
    look: {
      ramp: [VOID, 0x561416, 0xa8302e],
      grade: 0.85,
      curve: [0.8, 1.45],
      cut: REDSUN_PLATE.cut,
      mask: { ellipse: [0.52, 0.3, 0.58, 0.48], soft: 0.6 },
    },
    motes: { count: 24, seed: 41, spread: 1.2, path: [-1.05, 0.2, -0.05, 0.03], size: [3, 7], edge: 0x5f1515, core: 0xaf222a, flick: 0.5 },
  })
  // Beat 11: the drained void's #6A6A6E carries straight into the valley's greys
  const valley = plateLayer(VALLEY_PLATE, {
    ...base,
    order: 500, // under the throne set (the falling figure crosses it), under the Shore plate that replaces it
    seed: 3.3,
    look: {
      ramp: [VOID, 0x505055, 0x8a8a8e],
      grade: 1,
      curve: [1.1, 0.95],
      fog: { band: VALLEY_PLATE.fog, flow: 0.01, wisp: 0.22, tint: 0x7c7c80 },
    },
  })
  // Act 3 after the Shore: a cool, neutral sea of stars, then the coda's light on black
  const expanse = plateLayer(EXPANSE_PLATE, {
    ...base,
    order: 560,
    seed: 6.6,
    look: {
      // Lifted mids and a lighter grade: the figure, its reflection and the sea's streaks read; the sky stays night
      ramp: [VOID, 0x34434b, 0xd2dade],
      grade: 0.6,
      curve: [0.85, 1.15],
      ripple: { rect: EXPANSE_PLATE.water, hole: EXPANSE_PLATE.seated, amp: 0.0016 },
      twinkle: { from: EXPANSE_PLATE.sky, amount: 0.7 },
      flicker: { rect: [0.38, 0.84, 0.56, 1.0], amount: 0.08 }, // the moon's glow breathing
      scrim: 0.6,
    },
  })
  const coda = plateLayer(CODA_PLATE, {
    ...base,
    order: 570,
    seed: 9.4,
    look: {
      ramp: [VOID, 0x18181a, 0xb0b0b4],
      grade: 1,
      curve: [1.3, 1.22],
      sway: { rect: CODA_PLATE.hair, amp: 0.0035 },
      // The kicker and the display cross the white hair: a deep scrim over the whole type block keeps them >= 4.5:1
      scrim: 0.82,
      scrimBox: [0.46, 0.72, 0.42, 0.68],
    },
    motes: { count: 36, seed: 57, spread: 2.6, path: [-1.0, 1.0, 0.3, 0.01], size: [2, 4], edge: 0x1c1c1e, core: 0x6a6a6e, flick: 0.2 },
  })

  const plates = [title, cave, beast, core, serpent, redsun, valley, expanse, coda]
  const group = new THREE.Group()
  plates.forEach((pl) => group.add(pl.group))
  const eyeNdc = new THREE.Vector2()
  const eyeV = new THREE.Vector2()
  let lastAspect = 0

  // Screen point for a plate focus, nudged by the pointer (`par` in screen fractions; nearer planes move more)
  const at = (x: number, y: number, ptr: THREE.Vector2, par: number) => [x - ptr.x * par, y + ptr.y * par * 0.6] as const
  // Motes ride the nearest plane: their view offset in ndc (twice the screen fraction)
  const MOTE_PAR = PARALLAX.near * 2
  // In-painting depth for the single plates: the bottom rides the near plane, the top the far one (plate uv per ptr)
  const SHEAR = (PARALLAX.near - PARALLAX.mid) * 2
  const shear = (l: ReturnType<typeof plateLayer>, z: number, ptr: THREE.Vector2) =>
    l.uniforms.uPlx.value.set((ptr.x * SHEAR) / (l.cover.x * z), (ptr.y * SHEAR * 0.6) / (l.cover.y * z))

  return {
    group,
    plates,
    update(p: number, time: number, f: ArtFrame) {
      if (f.aspect !== lastAspect) {
        lastAspect = f.aspect
        plates.forEach((pl) => pl.setAspect(f.aspect))
      }
      const ptr = f.pointer
      const h = f.bufferHeight
      const still = reduceMotion ? 0 : 1

      // Beat 1: title backdrop. Height-fit right of the lockup; the push and the pointer move the figure more than the smoke
      // Each Nightmare plate dissolves in over the last, which holds until it is fully in (no gaps)
      // Linear: the dissolve mask does the easing, so coverage grows evenly across the window
      const cIn = ramp(beatAt(1, 0.78), beatAt(2, 0.25), p)
      const bIn = ramp(beatAt(2, 0.75), beatAt(3, 0.25), p)
      // The entrance after the loader: the plate rises out of the void and settles while the chains and smoke
      // swing harder and calm (timed, the one motion here that isn't scrolled)
      const it = f.intro
      const rise = (1 - it) ** 3 // 1 - power3.out: most of the rise is in the first third
      if (title.show(cIn < 0.999 ? 1 : 0, time, h, smoothstep(0.35, 1, it))) {
        const s = still * ramp(0, beatAt(2, 0.22), p)
        title.uniforms.uDark.value = 1 - smoothstep(0, 0.5, it)
        titleU.uStir.value = 1 + 2.6 * (1 - smoothstep(0.15, 1, it))
        title.uniforms.uSceneFog.value.copy(f.fog)
        title.uniforms.uSceneFogMix.value = 0.18 * smoothstep(beatAt(1, 0.4), beatAt(2, 0.2), p)
        const fr = TITLE_PLATE.frame
        const v = placeFocus(title.views.bg, title.cover, fr.focus, at(fr.at[0], fr.at[1], ptr, PARALLAX.far), (fr.overscan / title.cover.y) * (1 + 0.04 * s + 0.05 * rise), false)
        // The bottom always covers (the top fades into the void); sideways too once the plate is wider than the screen
        v.y = Math.max(v.y, 1 / v.z - title.cover.y) + 0.16 * rise
        if (title.cover.x * v.z > 1) {
          const mx = title.cover.x - 1 / v.z
          v.x = Math.min(mx, Math.max(-mx, v.x))
        }
        titleU.uDepth.value = 0.035 * s
        // The figure rides nearer than the smoke: ~10 px more travel at the frame edge
        titleU.uPar.value.set(ptr.x * 0.016, ptr.y * 0.008)
        title.views.motes.set(ptr.x * MOTE_PAR, ptr.y * MOTE_PAR * 0.6, 1 + 0.12 * s)
      }

      // Beat 2: the cave, inside the Nightmare haze
      if (cave.show(bIn < 0.999 ? cIn : 0, time, h)) {
        const s = still * ramp(beatAt(1, 0.82), beatAt(3, 0.22), p)
        cave.uniforms.uSceneFog.value.copy(f.fog)
        cave.uniforms.uSceneFogMix.value = 0.05
        shear(cave, placeFocus(cave.views.bg, cave.cover, [0.5, 0.42], at(0.55, 0.5, ptr, PARALLAX.mid), 1.05 * (1 + 0.09 * s)).z, ptr)
        cave.views.motes.set(ptr.x * MOTE_PAR - 0.1, ptr.y * MOTE_PAR * 0.6, 1 + 0.12 * s)
      }

      // Beat 3: the beast. The crimson glint lands on its eye
      const bOut = smoothstep(beatAt(3, 0.85), beatAt(4, 0.45), p)
      let eye: THREE.Vector2 | null = null
      if (beast.show(bIn * (1 - bOut), time, h)) {
        const s = still * ramp(beatAt(2, 0.82), beatAt(4, 0.45), p)
        beast.uniforms.uSceneFog.value.copy(f.fog)
        beast.uniforms.uSceneFogMix.value = 0.15
        const v = placeFocus(beast.views.bg, beast.cover, BEAST_PLATE.eye, at(0.56, 0.3, ptr, PARALLAX.mid), 1.05 * (1 + 0.12 * s))
        eyeV.set((BEAST_PLATE.eye[0] - 0.5) * 2 * beast.cover.x, (BEAST_PLATE.eye[1] - 0.5) * 2 * beast.cover.y)
        eye = eyeNdc.set((eyeV.x - v.x) * v.z, (eyeV.y - v.y) * v.z)
      }

      // Beat 6: steel fragment right of the sun, drifting with the scroll
      const coIn = smoothstep(beatAt(5, 0.9), beatAt(6, 0.3), p)
      const coOut = smoothstep(beatAt(6, 0.8), beatAt(7, 0.25), p)
      if (core.show(coIn * (1 - coOut), time, h)) {
        const s = still * ramp(beatAt(5, 0.9), beatAt(7, 0.25), p)
        core.uniforms.uOpacity.value = 0.7
        placeFocus(core.views.bg, core.cover, CORE_PLATE.focus, at(0.79 - 0.03 * s, 0.52, ptr, PARALLAX.mid), 1.1 * (1 + 0.06 * s), false)
      }

      // Beat 8: the serpent's coil sits on the black sun, a ring around the disc
      const sIn = smoothstep(beatAt(7, 0.95), beatAt(8, 0.3), p)
      const sOut = smoothstep(beatAt(8, 0.75), beatAt(9, 0.15), p)
      if (serpent.show(sIn * (1 - sOut), time, h)) {
        const s = still * ramp(beatAt(7, 0.95), beatAt(9, 0.15), p)
        serpent.uniforms.uOpacity.value = 1
        const z = (Math.max(f.sun.radius, 0.05) * 1.3 * (1 + 0.08 * s)) / (SERPENT_PLATE.coilRadius * serpent.cover.y)
        placeFocus(serpent.views.bg, serpent.cover, SERPENT_PLATE.coil, at(f.sun.ndc.x * 0.5 + 0.5, 0.5 - f.sun.ndc.y * 0.5, ptr, 0.006), z, false)
      }

      // Beat 9: the red rises from the bottom edge under the sun (its own painted sun stays cut away)
      const rIn = smoothstep(beatAt(8, 0.75), beatAt(9, 0.2), p)
      const rOut = smoothstep(beatAt(9, 0.8), beatAt(10, 0.02), p)
      if (redsun.show(rIn * (1 - rOut), time, h)) {
        const s = still * ramp(beatAt(8, 0.75), beatAt(9, 0.72), p)
        redsun.uniforms.uOpacity.value = 1
        placeFocus(redsun.views.bg, redsun.cover, REDSUN_PLATE.focus, at(0.68, 0.92 - 0.08 * s, ptr, PARALLAX.mid), 0.56, false)
        redsun.views.motes.set(ptr.x * MOTE_PAR - 0.35, ptr.y * MOTE_PAR * 0.6, 1)
      }

      // Beat 11: the valley comes up under the drained throne void, then the Shore covers it
      const vIn = smoothstep(beatAt(10, 0.9), beatAt(11, 0.1), p)
      // The valley holds until the cut's black, where the Shore replaces it
      const vOut = smoothstep(CUTS[2].at - CUT_BLACK, CUTS[2].at + CUT_BLACK, p)
      if (valley.show(vIn * (1 - vOut), time, h)) {
        const s = still * ramp(beatAt(10, 0.9), beatAt(12, 0.04), p)
        shear(valley, placeFocus(valley.views.bg, valley.cover, [0.45, 0.5], at(0.5, 0.5, ptr, PARALLAX.mid), 1.05 * (1 + 0.07 * s)).z, ptr)
      }

      // Beat 15: the expanse dissolves in over the drained Shore, then sinks to black as the coda cut's bars slam shut
      // A long dissolve (~120 vh): the Shore's drained fog closes into the night sea instead of cutting to it
      const CODA_CUT = CUTS[3].at
      const eIn = ramp(beatAt(14, 0.45), beatAt(15, 0.15), p)
      const eDark = smoothstep(CODA_CUT - 8 / totalVh, CODA_CUT - CUT_BLACK, p)
      expanse.uniforms.uDark.value = eDark
      if (expanse.show(eIn * (eDark < 0.999 ? 1 : 0), time, h)) {
        const s = still * ramp(beatAt(14, 0.45), beatAt(16, 0.3), p)
        const v = placeFocus(expanse.views.bg, expanse.cover, [EXPANSE_PLATE.seated[0], EXPANSE_PLATE.seated[1]], at(0.56, 0.42, ptr, PARALLAX.mid), 1.05 * (1 + 0.08 * s))
        shear(expanse, v.z, ptr)
      }

      // Beat 16: the duel, letterboxed (ui/actCuts.ts). Light on black, rising as the bars snap open on the blurred
      // pillar at the right, then a slow lateral move left across the clash to the two faces, which settles before the
      // last line
      const dIn = smoothstep(CODA_CUT + CUT_BLACK, CODA_CUT + 8 / totalVh, p)
      if (coda.show(dIn, time, h)) {
        const s = reduceMotion ? 1 : smoothstep(beatAt(16, 0.04), beatAt(16, 0.72), p)
        coda.uniforms.uOpacity.value = 0.88
        placeFocus(coda.views.bg, coda.cover, [0.74 - 0.36 * s, 0.6], at(0.56, 0.42, ptr, PARALLAX.mid), 1.06 * (1 + 0.14 * (1 - s)))
        coda.views.motes.set(ptr.x * MOTE_PAR, ptr.y * MOTE_PAR * 0.6, 1)
      }

      // The world behind can stop drawing while a plate covers the frame (and once the coda is on black)
      const covering = plates.some((pl) => pl.opaque) || p >= CODA_CUT + 8 / totalVh
      return {
        covering,
        eye,
        /** a Nightmare plate is up: the ridge would only show as a hole in the haze */
        nightmare: title.group.visible || cave.group.visible || beast.group.visible,
        /** 0..1: the cave plate holds the frame, so the Nightmare haze thins over it (the beast keeps its full haze) */
        hazeThin: cave.group.visible ? cIn * (1 - bIn) : 0,
        /** a fragment hangs behind the 3D: the ground must not cut it at the horizon */
        fragments: core.group.visible || serpent.group.visible || redsun.group.visible,
      }
    },
    dispose() {
      plates.forEach((pl) => pl.unload())
    },
  }
}
