import * as THREE from 'three'
import { beatAt } from '../data/beats'
import { THRONE_PLATE as PLATE, cropUv } from '../data/artPlates'
import { PARALLAX } from '../core/signals'
import { disposeMeshes, layerMaterial, loadPlateTexture, mulberry32, noiseGlsl, placeFocus, plateGlsl, ramp, screenVertex, smoothstep } from './plateKit'

// Beat 10 centerpiece: Sunny enthroned in the blood void, NotEpic's painting (plate and geometry in
// data/artPlates.ts, credits in public/art/CREDITS.md). A 2.5D plate: the background (figure inpainted
// away), the figure cut-out (mane sway + head lift in its shader) and embers on the nearest plane.
// The plate is portrait; on a landscape screen it is height-fitted and the red void carries it out to
// the sides: the painting softens into its own blurred edge colour, which sinks to #050506 with distance.
// Layers are display-space ShaderMaterials drawn in painter's order (no depth), after the main scene and
// before the transition overlay (renderOrder 999). Loaded ahead of time by experience.ts; hidden outside
// beat 10 and the start of beat 11, where the drained figure falls into the grey valley.

export const THRONE_BEAT = 10

const IN_START = beatAt(9, 0.65)
const IN_END = beatAt(10, 0.04)
// The drained grey thins over the valley plate underneath (artBeats.ts) across ~65 vh, instead of lifting off it
const OUT_START = beatAt(10, 0.97)
const OUT_END = beatAt(11, 0.3)
const FALL_START = beatAt(10, 0.88) // once the void has mostly drained, so the shrinking figure doesn't uncover the inpaint
const FALL_END = beatAt(11, 0.7) // a shrinking dark speck outlives the set into early beat 11

const ORDER = 520
const PLATE_ASPECT = PLATE.width / PLATE.height
const FRAME = PLATE.frame
// Layer rects in plate uv (x0, y0, x1, y1; y up), from the source frame's pixel crops
const FIG_RECT = new THREE.Vector4(...cropUv(PLATE, PLATE.figure))
const FIG_PIVOT = new THREE.Vector2(...PLATE.seat) // the seat: the fall shrinks toward it
const FIG_ASPECT = ((FIG_RECT.z - FIG_RECT.x) * PLATE.width) / ((FIG_RECT.w - FIG_RECT.y) * PLATE.height)
const glslF = (x: number, digits = 4) => x.toFixed(digits)
// Per layer: push-in scale over the beat, and pan/tilt/pointer rate (parallax)
const LAYERS = {
  bg: { push: 0.045, rate: 0.6 },
  fig: { push: 0.06, rate: 1 },
  fg: { push: 0.085, rate: 1.5 },
}
const PAN = 0.012 // plate ndc, sideways creep through the sit
const TILT = 0.008 // camera tips up on the head lift (content sinks)
const RISE = 0.01 // and the figure rises against it
const POINTER = (PARALLAX.mid * 2) / 1.25 // pointer parallax at rate 1 (ndc): bg ~far, figure ~mid, embers ~near
const MANE_LEAN = 0.004 // mane tips toward the pointer, figure uv at the screen edge (~the sway's reach)
const EMBERS = 64

const commonGlsl = /* glsl */ `
${noiseGlsl}
vec3 drainTo(vec3 c, float k) {
  return mix(c, vec3(luma(c)), k);
}
// Per-pixel grain, re-rolled 12 times a second; holds still when time is frozen
float grain(float t) {
  return hash12(floor(gl_FragCoord.xy) + floor(t * 12.0) * vec2(17.0, 31.0)) - 0.5;
}
// Toward the palette: reds deepen to the #8B1A1A family, the grey ground sinks into the dark
vec3 voidGrade(vec3 c, float y) {
  vec3 crim = gradeRamp(luma(c), vec3(0.02, 0.02, 0.024), vec3(0.33, 0.055, 0.06), vec3(0.62, 0.16, 0.16));
  c = mix(c, crim, 0.5);
  return c * mix(0.32, 1.0, smoothstep(0.02, 0.5, y));
}
// Side feather: 0 at the plate's left/right edges, 1 a feather band inside
float sideIn(float x) {
  return smoothstep(0.0, FEATHER, min(x, 1.0 - x));
}
`

// --- Back: the painted void and its extension. Drains to the Shore sky #6A6A6E with a tight #410E0F residual ---
const bgFragment = /* glsl */ `
uniform sampler2D uMap;
uniform float uLod;
uniform float uTime;
uniform float uAlpha;
uniform float uDrain;
uniform float uResidual;
uniform float uGrain;
uniform float uLight;
varying vec2 vNdc;
${plateGlsl}
${commonGlsl}
void main() {
  vec2 puv = ndcToPlate(vNdc);
  vec2 cuv = clamp(puv, vec2(0.001), vec2(0.999));
  // The edge colour, heavily blurred: the feather band softens into it and the void carries it outward
  // Averaged over a short vertical span too, so one bright row (the mane's) can't streak out as a line
  vec3 blur = vec3(0.0);
  for (int k = -2; k <= 2; k++) {
    float by = clamp(cuv.y + float(k) * 0.025, 0.001, 0.999);
    blur += sRGBTransferOETF(textureLod(uMap, vec2(clamp(puv.x, 0.02, 0.98), by), uLod)).rgb;
  }
  blur = voidGrade(blur / 5.0, cuv.y);
  blur *= min(1.0, 0.24 / max(luma(blur), 1e-3)); // the pale mane at the edge must not smear out into the void
  // nor its grey: at mane height the carried edge keeps the void's red (g, b ~0.36 of r) instead of a pink band
  blur = mix(blur, blur.r * vec3(1.0, 0.36, 0.37), 0.85 * smoothstep(${glslF(PLATE.maneBelow)}, ${glslF(PLATE.maneBelow + 0.1)}, cuv.y));
  vec3 col = voidGrade(sRGBTransferOETF(texture2D(uMap, cuv)).rgb, cuv.y);
  // The inpaint left a pale, grey patch where the mane ran off the left edge: sink it into the edge colour
  vec3 raw = sRGBTransferOETF(texture2D(uMap, cuv)).rgb;
  float rs = max(raw.r, max(raw.g, raw.b)) - min(raw.r, min(raw.g, raw.b));
  float residue = smoothstep(0.3, 0.5, luma(raw)) * (1.0 - smoothstep(0.12, 0.3, rs))
    * (1.0 - smoothstep(0.1, 0.24, puv.x)) * smoothstep(${glslF(PLATE.maneBelow)}, ${glslF(PLATE.maneBelow + 0.1)}, puv.y);
  col = mix(col, blur, residue);
  col = mix(blur, col, sideIn(puv.x));
  float out_ = max(-puv.x, puv.x - 1.0);
  if (out_ > 0.0) col = mix(vec3(0.0196, 0.0196, 0.0235), blur, exp(-out_ * 2.6));
  // Linear in the (already eased) drain, so the red-to-grey change spreads over the whole window
  col = drainTo(col, min(1.0, uDrain * 1.6));
  col = mix(col, vec3(0.416, 0.416, 0.431), uDrain);
  vec2 rq = (puv - vec2(${glslF(PLATE.residual[0])}, ${glslF(PLATE.residual[1])})) * vec2(${glslF(PLATE_ASPECT)}, 1.0);
  col = mix(col, vec3(0.255, 0.055, 0.059), uResidual * exp(-dot(rq, rq) * 18.0) * 0.35);
  col += grain(uTime) * 0.03 * uGrain * (1.0 - uDrain); // lands clean on #6A6A6E
  col = mix(vec3(0.0196, 0.0196, 0.0235), col, uLight);
  gl_FragColor = vec4(col, uAlpha);
}
`

// The figure also carries the fall: shrink toward the seat and drop into the valley
const figureVertex = /* glsl */ `
uniform vec4 uRect;
uniform vec2 uPivot;
uniform vec3 uFall; // x scale, y drop in ndc, z base dissolve
varying vec2 vUv;
varying vec2 vPuv;
${plateGlsl}
void main() {
  vUv = uv;
  vPuv = mix(uRect.xy, uRect.zw, uv);
  vec2 p = plateToNdc(vPuv);
  vec2 c = plateToNdc(uPivot);
  gl_Position = vec4(c + (p - c) * uFall.x + vec2(0.0, uFall.y), 0.0, 1.0);
}
`

// --- Mid: the figure. Premultiplied texture; mane sway and head lift displace the lookup, so colour and
// alpha move together and the strands' silhouettes actually sway. The mane weight is found in the
// painting itself: bright, low-saturation pixels above the hands, growing away from the crown ---
const figureFragment = /* glsl */ `
uniform sampler2D uMap;
uniform float uTime;
uniform float uAlpha;
uniform float uDrain;
uniform float uLift;
uniform float uSway;
uniform vec2 uLean;
uniform float uGrain;
uniform vec3 uFall;
uniform float uLight;
uniform vec2 uSweep; // band position along the diagonal, strength
varying vec2 vUv;
varying vec2 vPuv;
${commonGlsl}
float maneWeight(vec2 uv, float lod) {
  vec4 b = sRGBTransferOETF(textureLod(uMap, uv, lod));
  vec3 c = b.rgb / max(b.a, 1e-3);
  float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
  vec2 puv = mix(vec2(${glslF(FIG_RECT.x)}, ${glslF(FIG_RECT.y)}), vec2(${glslF(FIG_RECT.z)}, ${glslF(FIG_RECT.w)}), uv);
  vec2 r = (puv - vec2(${glslF(PLATE.maneRoot[0])}, ${glslF(PLATE.maneRoot[1])})) * vec2(${glslF(PLATE_ASPECT)}, 1.0);
  return smoothstep(0.42, 0.72, luma(c)) * (1.0 - smoothstep(0.14, 0.3, sat)) * smoothstep(0.08, 0.4, b.a)
    * smoothstep(${glslF(PLATE.maneBelow)}, ${glslF(PLATE.maneBelow + 0.08)}, puv.y)
    * smoothstep(0.02, 0.22, length(r));
}
void main() {
  vec2 uv = vUv;
  float t = uTime;
  // Mane: 0 at the roots and on the body, growing toward the trailing tips
  float w = maneWeight(uv, 3.0);
  vec2 q = uv * vec2(3.0, 2.4);
  float nx = valueNoise(q + vec2(t * 0.11, 0.0)) - 0.5;
  float ny = valueNoise(q * 1.3 + vec2(5.2, t * 0.09)) - 0.5;
  float gust = sin(t * 0.7 + uv.x * 7.0) * 0.5; // a slow wave running out along the strands
  uv += vec2(nx * 1.2 + gust * 0.6, ny + gust * 0.4) * vec2(1.0, ${glslF(FIG_ASPECT, 3)}) * uSway * w; // y scaled by the crop's aspect
  uv -= uLean * vec2(1.0, ${glslF(FIG_ASPECT, 3)}) * w; // the strands lean toward the look (pointer)
  // Head lift: everything above the shoulders rises a few px
  float above = smoothstep(${glslF(PLATE.headLift[0])}, ${glslF(PLATE.headLift[1])}, mix(${glslF(FIG_RECT.y, 6)}, ${glslF(FIG_RECT.w, 6)}, uv.y));
  uv.y -= uLift * above * 0.004;

  vec4 c = sRGBTransferOETF(texture2D(uMap, uv));
  float a = c.a;
  vec3 col = c.rgb / max(a, 1e-4);
  // Handoff: a dark grey silhouette, the mane a dull grey (~#3D3D3E) against the Shore sky
  float luma_ = luma(col);
  col = mix(col, vec3(0.035) + luma_ * 0.24, uDrain);
  if (uDrain > 0.001) {
    // Drained, the strands' dark painted outlines read as dashes on the grey: lift them to the mane's
    // own drained grey (~#383838). A wider blur reaches over the outlines; the cloak stays dark
    float mane = smoothstep(0.15, 0.3, maneWeight(uv, 4.5)) * uDrain;
    col = mix(col, max(col, vec3(0.22)), mane);
  }
  // The reveal: a band of bone light sweeps up across the figure; the mane catches it, and the silhouette's rim
  // (opaque here, thinning nearby) lights along its edge
  if (uSweep.y > 0.0) {
    float near = textureLod(uMap, uv, 4.0).a;
    float rim = smoothstep(0.2, 0.7, a) * (1.0 - smoothstep(0.55, 0.97, near));
    float along = dot(vPuv - vec2(0.5), vec2(0.75, 0.66));
    float band = exp(-pow((along - uSweep.x) / 0.1, 2.0));
    col += vec3(0.78, 0.72, 0.64) * band * uSweep.y * (w * 0.5 + rim * 0.45);
  }
  col += grain(t) * 0.03 * uGrain * (1.0 - uDrain);
  col = mix(vec3(0.0196, 0.0196, 0.0235), col, uLight);
  // The sides end with the painting's. A wide feather left a soft pale blob where the mane runs off the left
  // edge, so the strands end on a narrow, ragged edge instead: each strand at its own length, by noise across
  // the strands (they run down-left, ~(-0.85, -0.53) in plate uv), fine strands on coarser clumps
  float across = dot(vPuv, vec2(0.53, -0.85));
  float rag = (valueNoise(vec2(across * 90.0, 0.5)) * 0.6 + valueNoise(vec2(across * 260.0, 3.1)) * 0.4) * 0.07;
  float side = smoothstep(rag, rag + 0.006, min(vPuv.x, 1.0 - vPuv.x));
  a *= uAlpha * side * mix(1.0, smoothstep(0.0, 0.3, vUv.y), uFall.z);
  gl_FragColor = vec4(col * a, a);
}
`

// --- Embers: rise slowly from the ground on the nearest plane, flicker, burn out ---
const emberVertex = /* glsl */ `
attribute float aSeed;
uniform float uTime;
uniform float uPx;
varying float vSeed;
varying float vLife;
uniform vec3 uView;
void main() {
  float sp = 0.035 + aSeed * 0.05;
  float life = fract(position.y + uTime * sp * 0.45);
  float y = mix(-1.1, 0.9, life);
  // Drift left with the wind that carries the mane, plus a lazy sway
  float x = position.x - life * 0.12 + sin(uTime * 0.5 + aSeed * 20.0) * 0.02;
  gl_Position = vec4((vec2(x, y) - uView.xy) * uView.z, 0.0, 1.0);
  gl_PointSize = (4.0 + 7.0 * aSeed) * uPx;
  vSeed = aSeed;
  vLife = life;
}
`

const emberFragment = /* glsl */ `
uniform float uTime;
uniform float uAlpha;
varying float vSeed;
varying float vLife;
void main() {
  float d = length(gl_PointCoord - 0.5);
  float core = smoothstep(0.26, 0.04, d);
  float halo = smoothstep(0.5, 0.0, d);
  float flick = 0.6 + 0.4 * sin(uTime * (3.0 + vSeed * 5.0) + vSeed * 40.0);
  float burn = smoothstep(0.0, 0.08, vLife) * (1.0 - smoothstep(0.55, 1.0, vLife));
  float a = min(1.0, core + halo * halo * 0.4) * flick * burn * uAlpha;
  if (a <= 0.002) discard;
  // #AF222A at the edge, #C51D1E toward the core (additive)
  vec3 col = mix(vec3(0.686, 0.133, 0.165), vec3(0.773, 0.114, 0.118), core);
  gl_FragColor = vec4(col, a);
}
`

const defines = { FEATHER: FRAME.feather.toFixed(4) }

export function createThrone({
  reduceMotion,
  pointer,
  prepare,
}: {
  reduceMotion: boolean
  /** damped pointer in ndc, read every frame (zero under reduced motion) */
  pointer: THREE.Vector2
  prepare?: (group: THREE.Group, textures: THREE.Texture[]) => void
}) {
  const group = new THREE.Group()
  group.visible = false

  // Shared uniform objects: one write per frame reaches every layer
  const cover = new THREE.Vector2(1, 1)
  const u = {
    uTime: { value: 0 },
    uDrain: { value: 0 },
    uGrain: { value: reduceMotion ? 0 : 1 },
    uCover: { value: cover },
    uLight: { value: 1 },
  }
  const view = {
    bg: new THREE.Vector3(0, 0, 1),
    fig: new THREE.Vector3(0, 0, 1),
    fg: new THREE.Vector3(0, 0, 1),
  }
  const bgU = { ...u, uView: { value: view.bg }, uAlpha: { value: 0 }, uResidual: { value: 0 }, uLod: { value: 6 } }
  const figU = {
    ...u,
    uView: { value: view.fig },
    uAlpha: { value: 0 },
    uLift: { value: 0 },
    uSway: { value: reduceMotion ? 0 : 0.0045 }, // ~4px at 1440 wide, at the tips
    uLean: { value: new THREE.Vector2() },
    uFall: { value: new THREE.Vector3(1, 0, 0) },
    uSweep: { value: new THREE.Vector2(0, 0) },
  }
  const emberU = { uTime: u.uTime, uView: { value: view.fg }, uAlpha: { value: 0 }, uPx: { value: 1 } }

  let loading = false
  let token = 0
  let built = false
  let builtAt = 0
  let textures: THREE.Texture[] = []
  let meshes: THREE.Object3D[] = []
  // Layers toggled per frame so nothing draws at alpha 0 (filled in by assemble)
  const live = { bg: group as THREE.Object3D, fig: group as THREE.Object3D, embers: group as THREE.Object3D }

  function assemble([bgTex, figTex]: THREE.Texture[]) {
    const quad = new THREE.PlaneGeometry(1, 1)
    // Blur level for the void: the edge colour averaged over ~40 texels across the plate
    bgU.uLod.value = Math.log2((bgTex.image as ImageBitmap).width / 40)
    const bg = new THREE.Mesh(quad, layerMaterial(screenVertex, bgFragment, { ...bgU, uMap: { value: bgTex } }, { defines }))
    const fig = new THREE.Mesh(
      quad,
      layerMaterial(figureVertex, figureFragment, { ...figU, uMap: { value: figTex }, uRect: { value: FIG_RECT }, uPivot: { value: FIG_PIVOT } }, { premultiplied: true, defines }),
    )

    const rnd = mulberry32(37)
    const pos = new Float32Array(EMBERS * 3)
    const seed = new Float32Array(EMBERS)
    for (let i = 0; i < EMBERS; i++) {
      pos[i * 3] = (rnd() - 0.5) * 2.3 // ndc x, a little past both edges
      pos[i * 3 + 1] = rnd() // life phase
      seed[i] = rnd()
    }
    const emberGeo = new THREE.BufferGeometry()
    emberGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3))
    emberGeo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 1))
    const emberMat = layerMaterial(emberVertex, emberFragment, emberU)
    emberMat.blending = THREE.AdditiveBlending
    const embers = new THREE.Points(emberGeo, emberMat)

    meshes = [bg, fig, embers]
    meshes.forEach((m, i) => {
      m.frustumCulled = false
      m.renderOrder = ORDER + i
    })
    group.add(...meshes)
    Object.assign(live, { bg, fig, embers })
    built = true
    builtAt = performance.now()
    prepare?.(group, textures)
  }

  // Height-fit (cover-fit on portrait screens), `focus` at screen `at`, then pan/tilt/pointer in plate ndc.
  // Vertically (and sideways once the plate is wider than the screen) the plate always covers
  function frame(v: THREE.Vector3, z: number, dx: number, dy: number) {
    placeFocus(v, cover, FRAME.focus, FRAME.at, z, false)
    const my = Math.max(0, cover.y - 1 / z)
    v.y = Math.min(my, Math.max(-my, v.y + dy))
    v.x += dx
    if (cover.x * z > 1) {
      const mx = cover.x - 1 / z
      v.x = Math.min(mx, Math.max(-mx, v.x))
    }
  }

  return {
    group,
    act: PLATE.act,
    /** Loads the plate and builds the layers once. Nothing shows until every texture is in */
    load() {
      if (loading || built) return
      loading = true
      const my = ++token
      void Promise.all([loadPlateTexture(PLATE.dir, PLATE.files.bg), loadPlateTexture(PLATE.dir, PLATE.files.figure, true)])
        .then((tex) => {
          loading = false
          if (my !== token) return tex.forEach((t) => t.dispose())
          textures = tex
          assemble(tex)
        })
        .catch((err) => {
          loading = false
          console.warn('beat 10 plate failed to load', err)
        })
    },
    /** Frees the GPU copies (far from Act 2); load() rebuilds */
    unload() {
      token++
      loading = false
      if (!built) return
      disposeMeshes(meshes, textures)
      meshes = []
      textures = []
      built = false
      group.visible = false
    },
    update(p: number, time: number, aspect: number, bufferHeight: number) {
      // A plate that lands on screen (an act-nav jump outrunning the decode) ramps in over 0.9 s, as in artBeats
      const enter = smoothstep(IN_START, IN_END, p) * smoothstep(0, 900, performance.now() - builtAt)
      const presence = enter * (1 - smoothstep(OUT_START, OUT_END, p))
      const fall = ramp(FALL_START, FALL_END, p)
      // The falling figure outlives the set: it shrinks to a speck over the grey of early beat 11
      const figAlpha = (1 - smoothstep(0.7, 1, fall)) * enter
      group.visible = built && (presence > 0.001 || figAlpha > 0.001)
      if (!group.visible) return

      // Beat-10-local progress: 0-15% settle, 15-75% the sit, 75-85% head lift, 85-100% handoff
      const l = ramp(beatAt(THRONE_BEAT), beatAt(THRONE_BEAT, 1), p)
      const d = ramp(0, 0.85, l)
      const push = reduceMotion ? 0.3 : d * 0.5 + d * d * (3 - 2 * d) * 0.5
      const creep = reduceMotion ? 0 : smoothstep(0.15, 0.75, l)
      const lift = reduceMotion ? 0 : smoothstep(0.75, 0.85, l)
      const drain = smoothstep(0.74, 0.98, l) // ~60 vh, fully on the Shore grey before the beat ends
      // The reveal (scrolled): the set comes up from the dark as the push begins, then a band of light sweeps up
      // the figure, catching the mane and the rim, and the embers rise thicker while it passes
      const light = 0.3 + 0.7 * smoothstep(0, 0.3, l)
      const sweepT = ramp(0.06, 0.46, l)
      const sweep = reduceMotion ? 0 : Math.sin(Math.PI * sweepT) * 0.9
      u.uLight.value = light
      figU.uSweep.value.set(-0.75 + 1.5 * sweepT, sweep)

      // time is already frozen under reduced motion
      u.uTime.value = time
      u.uDrain.value = drain
      cover.set(PLATE_ASPECT / aspect, 1)
      for (const k of ['bg', 'fig', 'fg'] as const) {
        const { push: zoom, rate } = LAYERS[k]
        const z = FRAME.overscan * (1 + zoom * push)
        const dx = (PAN * creep + pointer.x * POINTER) * rate
        const dy = (TILT * lift + pointer.y * POINTER * 0.7) * rate
        if (k === 'fg') view.fg.set(dx, dy, 1 + zoom * push)
        else frame(view[k], z, dx, dy)
      }
      view.fig.y -= RISE * lift
      // The pointer is zero under reduced motion, so the lean is too
      figU.uLean.value.set(pointer.x * MANE_LEAN, pointer.y * MANE_LEAN * 0.6)

      bgU.uAlpha.value = presence
      bgU.uResidual.value = drain * (1 - smoothstep(beatAt(11, 0.05), OUT_END, p))
      figU.uAlpha.value = figAlpha
      figU.uLift.value = lift
      figU.uFall.value.set(1 - 0.94 * Math.pow(fall, 0.85), -0.7 * Math.pow(fall, 1.4), smoothstep(0, 0.08, fall))
      emberU.uAlpha.value = presence * (1 - smoothstep(0.82, 0.93, l)) * (0.35 + 0.65 * light + 0.5 * sweep)
      emberU.uPx.value = bufferHeight / 900

      live.bg.visible = presence > 0.001
      live.fig.visible = figAlpha > 0.001
      live.embers.visible = emberU.uAlpha.value > 0.001
    },
    dispose() {
      this.unload()
    },
  }
}
