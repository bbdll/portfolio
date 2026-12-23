import * as THREE from 'three'
import { lensGlsl, lensUniforms } from '../core/lens'

// Shared by every art-plate scene (artBeats.ts, throne.ts, shore.ts): texture size and loading,
// GLSL helpers, the plate <-> screen mapping and a small mote (dust / ember / ash) layer.
//
// Plate mapping: a plate is fitted to the viewport with `cover` (plate half-extent in ndc at zoom 1,
// >= 1 on the axis it covers), then seen through a per-layer view: xy the centre in plate ndc, z the zoom.
//   plateToNdc(puv) = ((puv - 0.5) * 2 * cover - view.xy) * view.z

// --- Texture size ---
// 4096 on desktop; the -2k files on a coarse pointer, on a small 1x screen, or when the GPU caps below 4096
let fullSize = true
let anisotropy = 1

export function configurePlates(renderer: THREE.WebGLRenderer) {
  const coarse = window.matchMedia('(pointer: coarse)').matches
  const smallScreen = window.devicePixelRatio <= 1 && Math.max(window.innerWidth, window.innerHeight) < 1280
  fullSize = !coarse && !smallScreen && renderer.capabilities.maxTextureSize >= 4096
  anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy())
}

// Decoded off the main thread; ImageBitmap uploads ignore flipY / premultiplyAlpha, so the bitmap carries them
const opaqueLoader = new THREE.ImageBitmapLoader().setOptions({ imageOrientation: 'flipY', premultiplyAlpha: 'none' })
const premultLoader = new THREE.ImageBitmapLoader().setOptions({ imageOrientation: 'flipY', premultiplyAlpha: 'premultiply' })

/** sRGB, mipmapped, anisotropic. `premultiplied` for the RGBA figure cut-outs */
export async function loadPlateTexture(dir: string, file: string, premultiplied = false) {
  const name = fullSize ? file : file.replace(/\.webp$/, '-2k.webp')
  const bitmap = await (premultiplied ? premultLoader : opaqueLoader).loadAsync(`${import.meta.env.BASE_URL}${dir}/${name}`)
  const tex = new THREE.Texture(bitmap as ImageBitmap)
  tex.flipY = false
  tex.colorSpace = THREE.SRGBColorSpace
  tex.generateMipmaps = true
  tex.minFilter = THREE.LinearMipmapLinearFilter
  tex.magFilter = THREE.LinearFilter
  tex.anisotropy = anisotropy
  tex.needsUpdate = true
  tex.addEventListener('dispose', () => (bitmap as ImageBitmap).close())
  return tex
}

// --- GLSL ---
export const noiseGlsl = /* glsl */ `
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}
float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
             mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
  float s = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    s += a * valueNoise(p);
    p = p * 2.03 + 17.1;
    a *= 0.5;
  }
  return s / 0.9375;
}
float luma(vec3 c) {
  return dot(c, vec3(0.2126, 0.7152, 0.0722));
}
float rectMask(vec2 p, vec4 r, float f) {
  vec2 a = smoothstep(r.xy - f, r.xy + f, p) * (1.0 - smoothstep(r.zw - f, r.zw + f, p));
  return a.x * a.y;
}
// Luminance onto a three-stop ramp. Every ramp starts at the scene black, so plate blacks land on #050506
vec3 gradeRamp(float l, vec3 lo, vec3 mid, vec3 hi) {
  return mix(mix(lo, mid, smoothstep(0.0, 0.5, l)), hi, smoothstep(0.5, 1.0, l));
}
`

export const plateGlsl = /* glsl */ `
uniform vec2 uCover;
uniform vec3 uView;
vec2 plateToNdc(vec2 puv) {
  return ((puv - 0.5) * 2.0 * uCover - uView.xy) * uView.z;
}
vec2 ndcToPlate(vec2 ndc) {
  return (ndc / uView.z + uView.xy) / (2.0 * uCover) + 0.5;
}
`

/** Full-screen quad (PlaneGeometry(1, 1)): the fragment shader maps screen to plate. DEPTH from defines.
 *  The quad stays on the screen; the lens moves what it shows (vNdc is content ndc) */
export const screenVertex = /* glsl */ `
varying vec2 vNdc;
void main() {
  vec2 s = position.xy * 2.0;
  vNdc = lensIn(s);
  gl_Position = vec4(s, DEPTH, 1.0);
}
`

/** A quad over a plate-uv rect (the figure crops), through this layer's view */
export const rectVertex = /* glsl */ `
uniform vec4 uRect;
varying vec2 vUv;
varying vec2 vPuv;
varying vec2 vNdc;
${plateGlsl}
void main() {
  vUv = uv;
  vPuv = mix(uRect.xy, uRect.zw, uv);
  vNdc = plateToNdc(vPuv);
  gl_Position = vec4(vNdc, DEPTH, 1.0);
}
`

/** Hex -> display-space vec3 uniform value (these shaders write display space directly) */
export const display = (hex: number) => new THREE.Color().setHex(hex, THREE.LinearSRGBColorSpace)

export function layerMaterial(
  vertexShader: string,
  fragmentShader: string,
  uniforms: Record<string, THREE.IUniform>,
  { premultiplied = false, far = false, defines = {} as Record<string, string | number> } = {},
) {
  // Every layer sees through the lens (core/lens.ts). A vertex shader that doesn't map through it itself (only the
  // full-screen quad does) gets its output position moved: its main() runs, then lensOut on the result
  const own = vertexShader.includes('lensIn(')
  const lensed = own
    ? `${lensGlsl}${vertexShader}`
    : `${lensGlsl}${vertexShader.replace(/void main\(\)/, 'void layerMain()')}
void main() {
  layerMain();
  gl_Position.xy = lensOut(gl_Position.xy / gl_Position.w) * gl_Position.w;
}
`
  const mat = new THREE.ShaderMaterial({
    uniforms: { ...uniforms, ...lensUniforms },
    vertexShader: lensed,
    fragmentShader,
    // far: drawn at the far plane and depth-tested, so opaque 3D (shards, ground) stays in front
    defines: { DEPTH: far ? '0.99999' : '0.0', ...defines },
    transparent: true,
    depthTest: far,
    depthWrite: false,
  })
  mat.premultipliedAlpha = premultiplied
  return mat
}

// --- Framing ---

/** Plate half-extent in ndc when it just covers the viewport */
export function coverOf(out: THREE.Vector2, plateAspect: number, aspect: number) {
  return out.set(Math.max(1, plateAspect / aspect), Math.max(1, aspect / plateAspect))
}

/** View that puts plate uv `focus` at screen point `at` (0..1 from the left and top) at zoom z.
 *  `contain` keeps the plate covering the screen (no edge shows). */
export function placeFocus(
  v: THREE.Vector3,
  cover: THREE.Vector2,
  focus: readonly [number, number],
  at: readonly [number, number],
  z: number,
  contain = true,
) {
  let vx = (focus[0] - 0.5) * 2 * cover.x - (at[0] * 2 - 1) / z
  let vy = (focus[1] - 0.5) * 2 * cover.y - (1 - at[1] * 2) / z
  if (contain) {
    const mx = Math.max(0, cover.x - 1 / z)
    const my = Math.max(0, cover.y - 1 / z)
    vx = Math.min(mx, Math.max(-mx, vx))
    vy = Math.min(my, Math.max(-my, vy))
  }
  return v.set(vx, vy, z)
}

// --- Motes: dust in light, embers, ash. Points in ndc riding a layer's view (with its parallax) ---

const moteVertex = /* glsl */ `
attribute float aSeed;
uniform float uTime;
uniform float uPx;
uniform vec3 uView;
uniform vec4 uPath; // y from, y to, sideways drift over a life, speed
uniform vec2 uSize;
varying float vSeed;
varying float vLife;
void main() {
  float life = fract(position.y + uTime * uPath.w * (0.6 + aSeed * 0.8));
  float y = mix(uPath.x, uPath.y, life);
  float x = position.x + life * uPath.z + sin(uTime * 0.4 + aSeed * 20.0) * 0.015;
  gl_Position = vec4((vec2(x, y) - uView.xy) * uView.z, 0.0, 1.0);
  gl_PointSize = mix(uSize.x, uSize.y, aSeed) * uPx;
  vSeed = aSeed;
  vLife = life;
}
`

const moteFragment = /* glsl */ `
uniform float uTime;
uniform float uAlpha;
uniform vec3 uEdge;
uniform vec3 uCore;
uniform float uFlick;
varying float vSeed;
varying float vLife;
void main() {
  float d = length(gl_PointCoord - 0.5);
  float core = smoothstep(0.26, 0.04, d);
  float halo = smoothstep(0.5, 0.0, d);
  float flick = 1.0 - uFlick * (0.5 + 0.5 * sin(uTime * (2.0 + vSeed * 4.0) + vSeed * 40.0));
  float life = smoothstep(0.0, 0.12, vLife) * (1.0 - smoothstep(0.6, 1.0, vLife));
  float a = min(1.0, core + halo * halo * 0.4) * flick * life * uAlpha * (0.45 + 0.55 * vSeed);
  if (a <= 0.002) discard;
  gl_FragColor = vec4(mix(uEdge, uCore, core), a);
}
`

export type MoteSpec = {
  count: number
  seed: number
  /** ndc x spread (centred) */
  spread: number
  /** y from, y to (ndc), sideways drift per life, speed */
  path: [number, number, number, number]
  /** point size range in px at 900 px buffer height */
  size: [number, number]
  edge: number
  core: number
  /** 0 steady, 1 deep flicker */
  flick: number
}

export function createMotes(spec: MoteSpec, view: THREE.Vector3, time: THREE.IUniform) {
  const rnd = mulberry32(spec.seed)
  const pos = new Float32Array(spec.count * 3)
  const seed = new Float32Array(spec.count)
  for (let i = 0; i < spec.count; i++) {
    pos[i * 3] = (rnd() - 0.5) * spec.spread
    pos[i * 3 + 1] = rnd() // life phase
    seed[i] = rnd()
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3))
  geo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 1))
  const uniforms = {
    uTime: time,
    uView: { value: view },
    uAlpha: { value: 0 },
    uPx: { value: 1 },
    uPath: { value: new THREE.Vector4(...spec.path) },
    uSize: { value: new THREE.Vector2(...spec.size) },
    uEdge: { value: display(spec.edge) },
    uCore: { value: display(spec.core) },
    uFlick: { value: spec.flick },
  }
  const mat = layerMaterial(moteVertex, moteFragment, uniforms)
  mat.blending = THREE.AdditiveBlending
  const points = new THREE.Points(geo, mat)
  points.frustumCulled = false
  return { points, uniforms }
}

export function mulberry32(seed: number) {
  let a = seed
  return () => {
    a |= 0
    a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

export function smoothstep(e0: number, e1: number, x: number) {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)))
  return t * t * (3 - 2 * t)
}

export function ramp(e0: number, e1: number, x: number) {
  return Math.min(1, Math.max(0, (x - e0) / (e1 - e0)))
}

/** Free a built layer set: geometries, materials and the textures it owns */
export function disposeMeshes(meshes: THREE.Object3D[], textures: THREE.Texture[]) {
  const geos = new Set<THREE.BufferGeometry>()
  for (const m of meshes) {
    const mesh = m as THREE.Mesh
    if (mesh.geometry) geos.add(mesh.geometry)
    ;(mesh.material as THREE.Material | undefined)?.dispose()
    m.removeFromParent()
  }
  geos.forEach((g) => g.dispose())
  textures.forEach((t) => t.dispose())
}
