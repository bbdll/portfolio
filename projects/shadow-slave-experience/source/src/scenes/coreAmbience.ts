import * as THREE from 'three'
import { beatAt } from '../data/beats'
import { PARALLAX } from '../core/signals'
import { CUTS, CUT_BLACK } from '../ui/actCuts'
import { createMotes, layerMaterial, noiseGlsl, screenVertex, smoothstep } from './plateKit'

// Beats 5-9, Core and Awakening: the air the black sun hangs in. A slow volumetric haze (steel in the Core,
// oxblood-grey after the Awaken cut, swapped under its black), heaviest low; a halo of rim light around the
// sun with faint rays (steel, crimson once the rim turns), never over the disc itself, so the sun stays black.
// Beat 5 adds three chains hanging in from the edges with a glint sliding down each, and sparse dust and
// embers (plateKit motes); the haze keeps off the hold hint there (bottom centre). Drawn after the transition
// overlay (999), so the ink and the portal's matte carry it too. Hidden before beat 5 and from beat 10.
// Reduced motion: time is frozen, so the haze, halo and chains hold one static frame; no glints, no motes.

const ORDER = 1000

const fragment = /* glsl */ `
uniform float uTime;
uniform float uAlpha;
uniform float uMotion;
uniform float uAspect;
uniform vec2 uLook;
uniform float uHaze;   // haze weight (thicker over the ink)
uniform float uChains; // beat 5's chains and its clear zone round the hold hint
uniform float uTint;   // 0 steel (Core), 1 oxblood-grey (Awakening)
uniform vec3 uSun;     // centre (content ndc), disc radius (ndc y units)
uniform float uGlow;   // halo strength: the sun's presence, gone as the portal swallows the frame
uniform float uRed;    // halo turns crimson with the rim
varying vec2 vNdc;
${noiseGlsl}
// A hanging chain from a to b (aspect space): faint links, and a glint sliding down it
float chain(vec2 p, vec2 a, vec2 b, float i, out float glint) {
  vec2 ab = b - a;
  float l = length(ab);
  float u = clamp(dot(p - a, ab) / (l * l), 0.0, 1.0);
  vec2 n = vec2(-ab.y, ab.x) / l;
  // A slight sag, and a slow sway growing toward the free end
  float off = dot(p - a, n) - 0.05 * sin(3.14159 * u) - 0.012 * u * u * sin(uTime * 0.35 + i * 2.1) * uMotion;
  // Links ~20 px long: face-on rings alternate with edge-on bars
  const float L = 0.042;
  float sl = u * l / L;
  float fs = fract(sl) - 0.5;
  float ring = abs(length(vec2(fs * L, off) / vec2(0.56 * L, 0.3 * L)) - 1.0) * 0.3 * L;
  float link = mod(floor(sl), 2.0) < 0.5
    ? 1.0 - smoothstep(0.0012, 0.0032, ring)
    : (1.0 - smoothstep(0.0015, 0.0035, abs(off))) * (1.0 - smoothstep(0.5, 0.62, abs(fs)));
  float line = link * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.82, 1.0, u));
  float head = fract(uTime * 0.035 + i * 0.37);
  float g = (u - head) * l * 7.0;
  glint = line * exp(-g * g) * uMotion;
  return line;
}
void main() {
  vec2 s = vNdc * 0.5 + 0.5;
  // Haze: two slow layers on the mid plane over a faint even veil, heaviest low
  vec2 q = (vNdc + uLook * ${(PARALLAX.mid * 2).toFixed(4)}) * vec2(uAspect, 1.0);
  float f1 = fbm(q * 1.1 + vec2(uTime * 0.012, 0.0));
  float f2 = fbm(q * 2.1 + vec2(-uTime * 0.019, uTime * 0.004) + 7.0);
  float low = 1.0 - smoothstep(0.05, 0.7, s.y);
  // Beat 5 keeps the hold hint (bottom centre) clear
  float keep = mix(1.0, smoothstep(0.7, 1.3, length((vNdc - vec2(0.0, -0.72)) / vec2(0.32, 0.2))), uChains);
  float fog = (smoothstep(0.38, 0.85, f1) * 0.65 + smoothstep(0.46, 0.88, f2) * 0.35) * (0.35 + 0.65 * low) * keep;
  float hz = clamp((fog * 0.62 + 0.14 + 0.04 * uTint) * uHaze, 0.0, 1.0);
  // #262C33 steel, #3A2224 oxblood-grey
  vec3 pm = mix(vec3(0.149, 0.173, 0.2), vec3(0.227, 0.133, 0.141), uTint) * hz;
  float A = hz;

  // Halo: rim light falling off outside the disc, broken into slow rays
  vec2 sq = (vNdc - uSun.xy) * vec2(uAspect, 1.0);
  float d = length(sq);
  float R = max(uSun.z, 1e-3);
  float out1 = max(d - R, 0.0) / R;
  float rays = 0.65 + 0.35 * valueNoise(vec2(atan(sq.y, sq.x) * 5.0, uTime * 0.06));
  float h = (exp(-out1 * 3.2) * 0.38 + exp(-out1 * 0.9) * 0.14 * rays) * uGlow;
  vec3 haloCol = mix(vec3(0.431, 0.478, 0.541), vec3(0.545, 0.102, 0.102), uRed); // #6E7A8A, #8B1A1A
  pm = pm * (1.0 - h) + haloCol * h;
  A = A * (1.0 - h) + h;

  // Chains on the far plane, away from the type block (lower left) and the sun's place (centre)
  if (uChains > 0.0) {
    vec2 p = (vNdc + uLook * ${(PARALLAX.far * 2).toFixed(4)}) * vec2(uAspect, 1.0);
    float g0; float g1; float g2;
    float c = chain(p, vec2(-1.05, 1.15) * vec2(uAspect, 1.0), vec2(-0.62, 0.05) * vec2(uAspect, 1.0), 0.0, g0);
    c = max(c, chain(p, vec2(0.62, 1.15) * vec2(uAspect, 1.0), vec2(0.86, -0.2) * vec2(uAspect, 1.0), 1.0, g1));
    c = max(c, chain(p, vec2(1.08, 0.7) * vec2(uAspect, 1.0), vec2(0.7, -0.75) * vec2(uAspect, 1.0), 2.0, g2));
    float g = max(g0, max(g1, g2));
    // #3A424C links, the glint #6E7A8A with a bone-ish core
    float ca = c * 0.55 * uChains;
    pm = pm * (1.0 - ca) + vec3(0.227, 0.259, 0.298) * ca;
    A = A * (1.0 - ca) + ca;
    float ga = g * 0.8 * uChains;
    pm = pm * (1.0 - ga) + mix(vec3(0.431, 0.478, 0.541), vec3(0.784, 0.733, 0.659), g * g) * ga;
    A = A * (1.0 - ga) + ga;
  }
  // Nothing lands on the black disc (uSun.z is 0 while there is no sun)
  float m = uSun.z > 0.0 ? smoothstep(R * 0.97, R * 1.05, d) : 1.0;
  float a = A * m * uAlpha;
  if (a <= 0.002) discard;
  gl_FragColor = vec4(pm / max(A, 1e-4), a);
}
`

export function createCoreAmbience({ reduceMotion }: { reduceMotion: boolean }) {
  const group = new THREE.Group()
  group.visible = false
  const time = { value: 0 }
  const uniforms = {
    uTime: time,
    uAlpha: { value: 0 },
    uMotion: { value: reduceMotion ? 0 : 1 },
    uAspect: { value: 1 },
    uLook: { value: new THREE.Vector2() },
    uHaze: { value: 0 },
    uChains: { value: 0 },
    uTint: { value: 0 },
    uSun: { value: new THREE.Vector3() },
    uGlow: { value: 0 },
    uRed: { value: 0 },
  }
  const quadGeo = new THREE.PlaneGeometry(1, 1)
  const quad = new THREE.Mesh(quadGeo, layerMaterial(screenVertex, fragment, uniforms))
  quad.renderOrder = ORDER
  quad.frustumCulled = false
  group.add(quad)

  // Dust (steel) and a few embers (crimson), slow, on the near plane
  const view = new THREE.Vector3(0, 0, 1)
  const motes = reduceMotion
    ? []
    : [
        createMotes({ count: 26, seed: 71, spread: 2.4, path: [-1.05, 1.0, 0.06, 0.006], size: [2, 4.5], edge: 0x3a424c, core: 0xb4bcc6, flick: 0.3 }, view, time),
        createMotes({ count: 9, seed: 83, spread: 2.0, path: [-1.05, 0.6, -0.04, 0.009], size: [2, 4.5], edge: 0x5f1515, core: 0xb8302c, flick: 0.6 }, view, time),
      ]
  motes.forEach((m, i) => {
    m.points.renderOrder = ORDER + 1 + i
    group.add(m.points)
  })

  const IN_START = beatAt(4, 0.92)
  const IN_END = beatAt(5, 0.1)
  // The chains and motes belong to the hold (beat 5); the haze and halo stay until the beat 10 void
  const CHAINS_OUT_START = beatAt(5, 0.88)
  const CHAINS_OUT_END = beatAt(6, 0.06)
  const OUT_START = beatAt(9, 0.62)
  const OUT_END = beatAt(10, 0.02)
  const AWAKEN = CUTS[1].at

  return {
    group,
    /** ink: the overlay's ink amount (the haze is thicker over it); sun: the black sun in content ndc, its disc radius
     *  in screen heights (0: no sun), presence, how red its rim is, and the portal's growth (the halo goes as it fills) */
    update(
      p: number,
      t: number,
      aspect: number,
      bufferHeight: number,
      look: THREE.Vector2,
      ink: number,
      sun: { ndc: THREE.Vector2; radius: number; presence: number; red: number; portal: number; portalRadius: number },
    ) {
      const k = smoothstep(IN_START, IN_END, p) * (1 - smoothstep(OUT_START, OUT_END, p))
      group.visible = k > 0.001
      if (!group.visible) return
      const chains = 1 - smoothstep(CHAINS_OUT_START, CHAINS_OUT_END, p)
      time.value = t
      uniforms.uAspect.value = aspect
      uniforms.uLook.value.copy(look)
      uniforms.uAlpha.value = k
      uniforms.uHaze.value = 0.8 + 0.2 * ink
      uniforms.uChains.value = chains
      // The tint swaps inside the Awaken cut's black
      uniforms.uTint.value = smoothstep(AWAKEN - CUT_BLACK, AWAKEN + CUT_BLACK, p)
      // Keep off the disc, and off the portal's black while it grows out of it; once it fills the frame the haze is
      // the inside of the sun
      const disc = sun.presence > 0.15 && ink < 0.98 ? sun.radius : 0
      const portal = sun.portal > 0.001 && sun.portal < 0.98 ? sun.portalRadius : 0
      uniforms.uSun.value.set(sun.ndc.x, sun.ndc.y, Math.max(disc, portal) * 2)
      // The halo rides the portal's edge out, and goes as the black fills the frame
      uniforms.uGlow.value = sun.presence * (1 - smoothstep(0.5, 0.95, sun.portal)) * (1 - ink)
      uniforms.uRed.value = sun.red
      view.set(look.x * PARALLAX.near * 2, look.y * PARALLAX.near * 1.2, 1)
      for (const m of motes) {
        m.points.visible = chains > 0.001
        m.uniforms.uAlpha.value = k * chains * 0.85
        m.uniforms.uPx.value = bufferHeight / 900
      }
    },
    dispose() {
      quadGeo.dispose()
      ;(quad.material as THREE.Material).dispose()
      motes.forEach((m) => {
        m.points.geometry.dispose()
        ;(m.points.material as THREE.Material).dispose()
      })
    },
  }
}
