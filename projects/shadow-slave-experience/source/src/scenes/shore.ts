import * as THREE from 'three'
import { beatAt } from '../data/beats'
import { CUTS, CUT_BLACK } from '../ui/actCuts'
import { SHORE_PLATE as PLATE, cropUv } from '../data/artPlates'
import { PARALLAX } from '../core/signals'
import { disposeMeshes, layerMaterial, loadPlateTexture, mulberry32, noiseGlsl, plateGlsl, rectVertex, screenVertex, smoothstep } from './plateKit'

// Beats 12-14, the Forgotten Shore: NotEpic's painting of horned Sunny in pale fog over a crimson sea
// (plate and geometry in data/artPlates.ts, credits in public/art/CREDITS.md). Same 2.5D build as
// throne.ts, drawn in painter's order after the main scene and before the transition overlay (999).
//   bg         the painting (figure inpainted away), extended up into procedural fog and down into dark
//              ground; its shader grades it (fog to neutral grey, sea to the #270002..#8C1C22 family),
//              moves the fog and the sea, and grows six rows of branching procedural coral, dark until the punch
//              lights them; plus the horizon haze, the act-door ink vignette and the aftershock drain
//   tentacles  one InstancedMesh of black silhouettes rising from the horizon into the fog (12-13)
//   figure     the cloaked figure cut-out, its hem swaying, on a faster parallax plane
//   coral      the nearest coral row, in front of everything, on the fastest plane
//   spores     a few dozen coral points after the punch
// Loaded ahead of time by experience.ts; hidden outside late beat 11 to early beat 15, where the
// expanse plate (artBeats.ts) has dissolved in over it.

// The Shore swaps in for the valley under the Awaken -> Shore cut's black (ui/actCuts.ts)
export const SHORE_IN_START = CUTS[2].at - CUT_BLACK
const IN_START = SHORE_IN_START
const IN_END = CUTS[2].at
const VIG_END = beatAt(12, 0.1) // the ink vignette only lives across the act door
const RISE_START = beatAt(12, 0.05)
const RISE_END = beatAt(12, 0.5)
const SINK_START = beatAt(13, 0.55)
const SINK_END = beatAt(13, 1)
const DRAIN_START = beatAt(12, 0.88) // the punch has had its moment; the aftershock drains
const DRAIN_END = beatAt(14, 0.9)
const PULL_START = beatAt(13)
const PULL_END = beatAt(15, 0.18)
const OUT_END = beatAt(15, 0.18) // the expanse (artBeats.ts) has fully dissolved in over it by beat 15 at 0.15

const ORDER = 540
const PLATE_ASPECT = PLATE.width / PLATE.height
const FRAME = PLATE.frame
// The push zooms about the figure, so it holds still while the field swells around it
const PIVOT = new THREE.Vector2(...FRAME.pivot)
const FIG_RECT = new THREE.Vector4(...cropUv(PLATE, PLATE.figure))
const HORIZON = PLATE.horizon
const LAYERS = {
  bg: { push: 0.08, rate: 1 },
  fig: { push: 0.11, rate: 1.25 }, // only a thin rim of the inpaint behind it can show
  coral: { push: 0.14, rate: 1.6 },
}
// Pointer parallax at rate 1 (ndc): the painting ~mid, the figure a little more, the near coral ~near
const POINTER = PARALLAX.mid * 2 * 0.85
const EDGE = 0.022 // plate uv kept past each side of the screen (~30 px at 1440 wide)
const TENTACLES = 22
const SPORES = 36

const commonGlsl = /* glsl */ `
${noiseGlsl}
uniform float uMotion;
// Fog goes neutral grey (#6A6A6E-led), the reds onto the #270002..#8C1C22 family, foam a greyed rose
vec3 shoreGrade(vec3 c) {
  float l = luma(c);
  float red = smoothstep(0.04, 0.2, c.r - max(c.g, c.b));
  vec3 grey = vec3(0.02) + vec3(0.985, 0.985, 1.0) * l * 0.74;
  vec3 cr = mix(vec3(0.0196, 0.0196, 0.0235), vec3(0.153, 0.0, 0.008), smoothstep(0.0, 0.12, l));
  cr = mix(cr, vec3(0.29, 0.06, 0.067), smoothstep(0.1, 0.3, l));
  cr = mix(cr, vec3(0.43, 0.082, 0.098), smoothstep(0.28, 0.5, l));
  cr = mix(cr, vec3(0.5, 0.37, 0.38), smoothstep(0.55, 0.95, l));
  return mix(grey, cr, red);
}
// --- Procedural coral: branching sea-fan silhouettes in rows along the sea, far rows sunk in the haze ---
// p is plate uv with x scaled by the aspect (isotropic)
struct Coral {
  float cov;  // coverage
  float tip;  // 0 at the root .. 1 at the crown
  float halo; // soft glow around the upper limbs
  float rim;  // 0 in a limb's core .. 1 at its edge
  float tone; // per-coral value
};
// One limb: a tapering stroke rising h from base, its tip bent sideways by bend * h. x: coverage, y: t along it,
// z: halo, w: rim
vec4 limb(vec2 p, vec2 base, float h, float w0, float bend, float aa) {
  float t = (p.y - base.y) / h;
  if (t <= 0.0 || t >= 1.0) return vec4(0.0);
  float d = abs(p.x - base.x - bend * t * t * h);
  float w = w0 * (pow(1.0 - t, 0.7) * 0.88 + 0.12);
  return vec4(1.0 - smoothstep(w - aa, w + aa, d), t, exp(-d * d / (w * w * 9.0 + 1e-7)) * smoothstep(0.3, 1.0, t), smoothstep(0.2, 1.0, d / max(w, 1e-6)));
}
void addLimb(inout Coral c, vec4 l, float t0, float t1, float tone) {
  if (l.x > c.cov) {
    c.cov = l.x;
    c.tip = mix(t0, t1, l.y);
    c.rim = l.w;
    c.tone = tone;
  }
  c.halo = max(c.halo, l.z);
}
// Where along a limb (t) its centre line is
vec2 along(vec2 base, float h, float bend, float t) {
  return base + vec2(bend * t * t * h, t * h);
}
float pillarNear(float x) {
  vec3 d = (vec3(x) - vec3(${PLATE.pillars.map((v) => v.toFixed(3)).join(', ')})) / 0.045;
  return max(exp(-d.x * d.x), max(exp(-d.y * d.y), exp(-d.z * d.z)));
}
// A row of corals, up to two per cell, scattered back to front across \`jit\` below the row line (lower is
// nearer, so a little larger): a trunk, three alternating branches with twigs, and on some a lace fan between
// them. Each sways on its own phase, the bend growing toward the tips (t squared), so the roots stay planted
Coral coralRow(vec2 p, float baseY, float jit, float cell, float hMax, float dens, float seed, float aa, float t) {
  Coral c = Coral(0.0, 0.0, 0.0, 0.0, 1.0);
  if (p.y < baseY - jit - cell * 0.3 || p.y > baseY + hMax * 1.75) return c;
  float id0 = floor(p.x / cell);
  for (int k = -1; k <= 1; k++) {
    for (int j = 0; j < 2; j++) {
      float id = id0 + float(k);
      float sd = seed + float(j) * 13.1;
      vec4 r = vec4(hash12(vec2(id, sd)), hash12(vec2(id, sd + 3.7)), hash12(vec2(id, sd + 7.3)), hash12(vec2(id, sd + 11.9)));
      float x = (id + 0.1 + 0.8 * r.y) * cell;
      float px = x / ${PLATE_ASPECT.toFixed(4)};
      float pil = pillarNear(px);
      // Clusters at the pillars' feet, a clearing around the kneeling figure; the second coral of a cell is rarer
      float keep = (dens * (j == 0 ? 1.0 : 0.75) + 0.4 * pil) * smoothstep(0.035, 0.07, abs(px - ${PLATE.kneel[0].toFixed(3)}) + step(0.3, abs(baseY - ${PLATE.kneel[1].toFixed(3)})));
      if (r.x > keep) continue;
      float near = r.w * jit;
      float h = hMax * (0.4 + 0.6 * r.z) * (1.0 + 0.6 * pil) * (j == 0 ? 1.0 : 0.7) * (1.0 + near * 5.0);
      float w = cell * (0.1 + 0.05 * r.w) * (j == 0 ? 1.0 : 0.8);
      vec2 base = vec2(x, baseY - near);
      // Cheap reject: nothing of this coral reaches p
      if (abs(p.x - x) > h + w || p.y < base.y - w || p.y > base.y + h * 1.6) continue;
      float ph = id * 1.7 + sd * 5.3;
      float sway = (sin(t * (0.32 + 0.3 * r.y) + ph) * 0.65 + sin(t * (0.71 + 0.2 * r.z) + ph * 2.3) * 0.35) * 0.06 * uMotion;
      float tone = 0.72 + 0.56 * hash12(vec2(id, sd + 19.1));
      float bend = (r.w - 0.5) * 0.35 + sway;
      float side = r.y > 0.5 ? 1.0 : -1.0;
      addLimb(c, limb(p, base, h, w, bend, aa), 0.0, 1.0, tone);
      for (int b = 0; b < 3; b++) {
        float fb = float(b);
        float tb = 0.2 + 0.2 * fb + 0.06 * (r.z - 0.5);
        float sb = (mod(fb, 2.0) < 0.5 ? side : -side);
        float hb = h * (0.66 - 0.14 * fb) * (0.85 + 0.3 * r.x);
        float bb = sb * (0.55 + 0.3 * fract(r.w * 7.0 + fb * 0.37)) + sway * 1.3 + 0.015 * sin(t * 0.9 + ph + fb) * uMotion;
        vec2 o = along(base, h, bend, tb);
        addLimb(c, limb(p, o, hb, w * (0.72 - 0.12 * fb), bb, aa), tb, mix(tb, 1.0, 0.85), tone);
        // A twig off the branch's middle, back toward the trunk
        float tt = 0.4 + 0.2 * fract(r.x * 5.0 + fb * 0.61);
        addLimb(c, limb(p, along(o, hb, bb, tt), hb * 0.5, w * 0.42, -sb * 0.6 + sway * 1.5, aa), mix(tb, 1.0, 0.5), 1.0, tone);
      }
      if (r.z > 0.55) {
        // Sea fan: a lace web spread between the branches, thinning toward its scalloped rim
        vec2 v = p - base - vec2(bend * 0.3 * h, 0.0);
        float rad = length(v) / h;
        float ang = atan(v.x, v.y);
        float rim = 0.92 * (0.82 + 0.18 * cos(ang * 5.0 + r.w * 6.0));
        float inside = smoothstep(0.25, 0.4, rad) * (1.0 - smoothstep(rim - 0.08, rim, rad)) * (1.0 - smoothstep(0.75, 0.95, abs(ang)));
        float lace = valueNoise(vec2(ang * 9.0, rad * 14.0) + r.yz * 40.0);
        float fan = inside * smoothstep(0.45, 0.6, lace) * 0.55;
        if (fan > c.cov) {
          c.cov = fan;
          c.tip = rad;
          c.rim = 0.5;
          c.tone = tone * 0.85;
        }
      }
    }
  }
  return c;
}
// Dark (#0E0102 base, #270002 tips) until lit (#5F1515 base, #8C1C22 tips, the very tips burning brighter)
vec3 coralColor(float tip, float lit) {
  vec3 litc = mix(vec3(0.373, 0.082, 0.082), vec3(0.549, 0.11, 0.133), tip) + vec3(0.2, 0.05, 0.055) * tip * tip * tip;
  return mix(mix(vec3(0.055, 0.004, 0.008), vec3(0.153, 0.0, 0.008), tip), litc, lit);
}
// Darker cores, lighter rims, a value per coral; far rows sink toward the horizon haze
vec3 coralShade(Coral c, float lit, float depth) {
  vec3 col = coralColor(c.tip, lit) * c.tone * mix(0.62, 1.0, c.rim);
  col += vec3(0.24, 0.06, 0.065) * c.rim * c.rim * (0.45 + 0.55 * lit) * (0.5 + 0.5 * c.tip);
  return mix(col, vec3(0.36, 0.33, 0.34), depth);
}
// The lower-left type block sits on dark
float typeShade(vec2 ndc) {
  vec2 s = ndc * 0.5 + 0.5;
  return (1.0 - smoothstep(0.05, 0.55, s.x)) * (1.0 - smoothstep(0.1, 0.55, s.y));
}
`

// --- The plate ---
const bgFragment = /* glsl */ `
uniform sampler2D uMap;
uniform float uLod;
uniform float uTime;
uniform float uLit;    // coral: 0 dark before the punch, 1 lit
uniform float uGlow;   // coral glow
uniform float uFlash;  // the punch: luminance lift on the coral, a softer lift on the fog
uniform float uDrain;  // aftershock: coral to embers, the world toward grey-black
uniform float uVig;    // act-door ink vignette
uniform float uHaze;
uniform float uAlpha;
varying vec2 vNdc;
${plateGlsl}
${commonGlsl}
void main() {
  vec2 puv = ndcToPlate(vNdc);
  float t = uTime;
  float fog = smoothstep(HORIZON + 0.01, HORIZON + 0.08, puv.y);
  float sea = smoothstep(0.08, 0.14, puv.y) * (1.0 - smoothstep(HORIZON - 0.02, HORIZON + 0.01, puv.y));
  // Fog flows; the sea ripples in fine horizontal streaks (the kneeling figure stays put)
  vec2 q = puv * vec2(PLATE_ASPECT, 1.0) * 2.0;
  vec2 d = (vec2(fbm(q + vec2(t * 0.03, 0.0)), fbm(q + vec2(4.7, -t * 0.025))) - 0.5) * 0.012 * fog;
  float kneel = smoothstep(0.8, 1.3, length((puv - vec2(${PLATE.kneel[0].toFixed(3)}, ${PLATE.kneel[1].toFixed(3)})) / vec2(0.045, 0.11)));
  float ph = puv.y * 240.0 + t * 1.3 + valueNoise(puv * vec2(6.0, 40.0) + vec2(t * 0.15, 0.0)) * 5.0;
  d += vec2(sin(ph), 0.3 * cos(ph * 0.6 + 1.3)) * 0.0013 * sea * kneel;
  puv += d * uMotion;

  // Above and below the painting, its blurred edge rows carry on (fog up top, dark ground below)
  vec2 cuv = clamp(puv, vec2(0.001), vec2(0.999));
  vec3 col = shoreGrade(sRGBTransferOETF(texture2D(uMap, cuv)).rgb);
  vec3 edge = shoreGrade(sRGBTransferOETF(textureLod(uMap, vec2(cuv.x, clamp(puv.y, 0.02, 0.98)), uLod)).rgb);
  float inY = smoothstep(0.0, FEATHER, min(puv.y, 1.0 - puv.y));
  col = mix(edge, col, inY);
  if (puv.y > 1.0) {
    vec3 sky = vec3(0.416, 0.416, 0.431) + (fbm(puv * vec2(3.0, 5.0) + vec2(t * 0.01, 0.0)) - 0.5) * 0.04;
    col = mix(edge, sky, smoothstep(1.0, SKY_TOP, puv.y));
  } else if (puv.y < 0.0) {
    col = mix(edge, vec3(0.0196, 0.0196, 0.0235), smoothstep(0.0, -0.3, puv.y));
  }
  col *= 1.0 - 0.3 * (1.0 - uLit) * sea; // the sea is duller before the punch

  // Drifting wisps through the fog and low over the sea
  float w = fbm(puv * vec2(PLATE_ASPECT, 1.0) * 1.6 + vec2(-t * 0.02, t * 0.005));
  col = mix(col, vec3(0.5, 0.5, 0.515), smoothstep(0.45, 0.85, w) * (fog * 0.3 + sea * 0.12) * uHaze);

  // Coral, back to front: six rows from the horizon (small, dense, sunk in the haze) to the near sea
  vec2 p = vec2(puv.x * PLATE_ASPECT, puv.y);
  float aa = max(fwidth(p.x), 1e-5);
  float lit = uLit;
  Coral c6 = coralRow(p, HORIZON - 0.004, 0.008, 0.016, 0.022, 0.85, 1.0, aa, t);
  Coral c5 = coralRow(p, HORIZON - 0.018, 0.014, 0.024, 0.032, 0.8, 5.0, aa, t);
  Coral c4 = coralRow(p, 0.37, 0.025, 0.034, 0.045, 0.75, 7.0, aa, t);
  Coral c3 = coralRow(p, 0.31, 0.035, 0.046, 0.06, 0.7, 2.0, aa, t);
  Coral c2 = coralRow(p, 0.24, 0.045, 0.062, 0.08, 0.65, 6.0, aa, t);
  Coral c1 = coralRow(p, 0.16, 0.06, 0.085, 0.105, 0.6, 3.0, aa, t);
  float halo = max(max(c1.halo, c2.halo), c3.halo * 0.7);
  col += vec3(0.549, 0.11, 0.133) * halo * uGlow * 0.45 * (1.0 - fog * 0.5);
  col = mix(col, coralShade(c6, lit, 0.62), c6.cov * 0.85);
  col = mix(col, coralShade(c5, lit, 0.5), c5.cov * 0.9);
  col = mix(col, coralShade(c4, lit, 0.38), c4.cov * 0.95);
  col = mix(col, coralShade(c3, lit, 0.26), c3.cov);
  col = mix(col, coralShade(c2, lit, 0.13), c2.cov);
  col = mix(col, coralShade(c1, lit, 0.0), c1.cov);
  float coral = max(max(max(c1.cov, c2.cov), max(c3.cov, c4.cov)), max(c5.cov, c6.cov));

  // Neutral lift, so the flash brightens without saturating
  col += uFlash * (coral * 0.22 + fog * 0.1);

  // Haze: a thin band on the horizon
  float hy = (puv.y - HORIZON) / 0.03;
  float band = exp(-hy * hy) * (0.55 + 0.45 * valueNoise(vec2(puv.x * 7.0 + t * 0.015, puv.y * 24.0)));
  col = mix(col, vec3(0.44, 0.44, 0.455), band * 0.35 * uHaze);

  // Aftershock: coral to embers, the ground darker, the fog grey-led
  vec3 drained = mix(col, vec3(luma(col)), 0.3 + 0.4 * (1.0 - coral)) * mix(0.66, 0.88, fog);
  col = mix(col, drained, uDrain);

  if (uVig > 0.001) {
    float e = length(vNdc * vec2(0.92, 1.0)) + (valueNoise(vNdc * 5.0) - 0.5) * 0.22;
    col *= 1.0 - uVig * 0.55 * smoothstep(0.7, 1.45, e);
  }
  col *= 1.0 - 0.55 * typeShade(vNdc);
  gl_FragColor = vec4(col, uAlpha);
}
`

// --- The cloaked figure (premultiplied): the hem and the trailing cape sway ---
const figFragment = /* glsl */ `
uniform sampler2D uMap;
uniform float uTime;
uniform float uDrain;
uniform float uAlpha;
varying vec2 vUv;
varying vec2 vNdc;
${commonGlsl}
void main() {
  vec2 uv = vUv;
  float t = uTime;
  float w = (1.0 - smoothstep(0.05, 0.55, uv.y)) * smoothstep(0.05, 0.4, textureLod(uMap, uv, 3.0).a);
  vec2 q = uv * vec2(3.0, 4.0);
  float gust = sin(t * 0.6 - uv.y * 6.0) * 0.5;
  uv += vec2(valueNoise(q + vec2(t * 0.2, 0.0)) - 0.5 + gust * 0.5, (valueNoise(q + vec2(2.3, t * 0.17)) - 0.5) * 0.4) * 0.012 * w * uMotion;
  vec4 c = sRGBTransferOETF(texture2D(uMap, uv));
  vec3 col = shoreGrade(c.rgb / max(c.a, 1e-4)) * mix(1.0, 0.75, uDrain) * (1.0 - 0.55 * typeShade(vNdc));
  // The crop's bottom edge melts into the dark ground
  float a = c.a * uAlpha * smoothstep(0.0, 0.06, vUv.y);
  gl_FragColor = vec4(col * a, a);
}
`

// --- The nearest coral row: big blades along the bottom, kept off the lower-left type ---
const coralFragment = /* glsl */ `
uniform float uTime;
uniform float uLit;
uniform float uGlow;
uniform float uFlash;
uniform float uDrain;
uniform float uAlpha;
varying vec2 vNdc;
${plateGlsl}
${commonGlsl}
void main() {
  vec2 puv = ndcToPlate(vNdc);
  vec2 p = vec2(puv.x * PLATE_ASPECT, puv.y);
  float aa = max(fwidth(p.x), 1e-5);
  Coral c = coralRow(p, 0.02, 0.05, 0.15, 0.17, 0.6, 4.0, aa, uTime);
  float clear = smoothstep(-0.15, 0.25, vNdc.x); // clear of the type block
  c.cov *= clear;
  c.halo *= clear;
  vec3 glow = vec3(0.549, 0.11, 0.133) * uGlow;
  float g = c.halo * uGlow * 0.4;
  float a = max(c.cov, g);
  if (a <= 0.002) discard;
  vec3 col = mix(glow, coralShade(c, uLit, 0.0) * 0.9 + uFlash * 0.2, c.cov / a);
  col = mix(col, vec3(luma(col)) * 0.7, uDrain * 0.6);
  a *= uAlpha;
  gl_FragColor = vec4(col, a);
}
`

// --- Tentacles: tapered, swaying silhouettes, clipped at the horizon and behind the far coral ---
const tentacleVertex = /* glsl */ `
attribute vec4 aT; // plate x, height, width, seed
uniform float uRise;
uniform float uTime;
varying vec2 vQ;
varying vec2 vPuv;
varying float vSeed;
${plateGlsl}
void main() {
  vQ = uv;
  float rise = clamp(uRise * 1.6 - aT.w * 0.6, 0.0, 1.0); // staggered
  float x = aT.x + uTime * 0.0015 * (aT.w - 0.5); // a slow drift along the sea
  vec2 puv = vec2(x + (uv.x - 0.5) * aT.z * 6.0, HORIZON - 0.015 + uv.y * max(aT.y * rise, 1e-4));
  vPuv = puv;
  vSeed = aT.w;
  gl_Position = vec4(plateToNdc(puv), 0.0, 1.0);
}
`

const tentacleFragment = /* glsl */ `
uniform float uTime;
uniform float uAlpha;
varying vec2 vQ;
varying vec2 vPuv;
varying float vSeed;
${commonGlsl}
void main() {
  float y = clamp(vQ.y, 0.0, 1.0); // MSAA edge samples extrapolate past 1, and pow() of a negative is NaN
  // Centre line: an S-curve that sways and curls toward the tip, leaning with the seed
  float bend = sin(y * 4.5 + uTime * (0.22 + vSeed * 0.18) + vSeed * 20.0) * 0.16 * y
    + (vSeed - 0.5) * 0.18 * y * y;
  float d = abs(vQ.x - 0.5 - bend);
  float w = pow(1.0 - y, 0.9) * 0.08 + 0.004; // quad is 6 widths across
  float aa = abs(dFdx(vQ.x)) * 0.8; // across only: short (still rising) quads would smear with fwidth
  vec2 p = vec2(vPuv.x * PLATE_ASPECT, vPuv.y);
  float caa = max(fwidth(p.x), 1e-5);
  float a = 1.0 - smoothstep(w - aa, w + aa, d);
  a *= step(HORIZON, vPuv.y); // they rise from behind the horizon
  a *= 1.0 - coralRow(p, HORIZON - 0.004, 0.008, 0.016, 0.022, 0.85, 1.0, caa, uTime).cov; // and stand behind the far coral
  float hy = (vPuv.y - HORIZON) / 0.03;
  a *= (1.0 - 0.6 * exp(-hy * hy)) * uAlpha; // sunk in the horizon haze at the base
  if (a <= 0.002) discard;
  // #270002 low, #010101 above
  vec3 col = mix(vec3(0.153, 0.0, 0.008), vec3(0.004), smoothstep(0.0, 0.45, y));
  gl_FragColor = vec4(col, a);
}
`

// --- Spores: slow coral motes after the punch ---
const sporeVertex = /* glsl */ `
attribute float aSeed;
uniform float uTime;
uniform float uPx;
uniform vec3 uView;
varying float vSeed;
varying float vLife;
void main() {
  float life = fract(position.y + uTime * (0.012 + aSeed * 0.018));
  float y = mix(-1.05, 0.55, life);
  float x = position.x + life * 0.06 + sin(uTime * 0.3 + aSeed * 20.0) * 0.015;
  gl_Position = vec4((vec2(x, y) - uView.xy) * uView.z, 0.0, 1.0);
  gl_PointSize = (3.0 + 5.0 * aSeed) * uPx;
  vSeed = aSeed;
  vLife = life;
}
`

const sporeFragment = /* glsl */ `
uniform float uAlpha;
varying float vSeed;
varying float vLife;
void main() {
  float d = length(gl_PointCoord - 0.5);
  float core = smoothstep(0.28, 0.05, d);
  float halo = smoothstep(0.5, 0.0, d);
  float life = smoothstep(0.0, 0.1, vLife) * (1.0 - smoothstep(0.6, 1.0, vLife));
  float a = min(1.0, core + halo * halo * 0.35) * life * uAlpha * (0.5 + 0.5 * vSeed);
  if (a <= 0.002) discard;
  // #5F1515 edge to coral #8C1C22 core
  gl_FragColor = vec4(mix(vec3(0.373, 0.082, 0.082), vec3(0.549, 0.11, 0.133), core), a);
}
`

const defines = {
  HORIZON: HORIZON.toFixed(4),
  PLATE_ASPECT: PLATE_ASPECT.toFixed(4),
  SKY_TOP: FRAME.skyTop.toFixed(4),
  FEATHER: FRAME.feather.toFixed(4),
}

/** Punch state from experience.ts, all 0..1 */
export type ShoreFx = {
  /** Coral reveal: 0 dark, 1 lit (held at 1 once punched) */
  reveal: number
  glow: number
  flash: number
  shake: number
}

export function createShore({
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

  const cover = new THREE.Vector2(1, 1)
  const u = {
    uTime: { value: 0 },
    uCover: { value: cover },
    uDrain: { value: 0 },
    uMotion: { value: reduceMotion ? 0 : 1 },
  }
  const view = { bg: new THREE.Vector3(0, 0, 1), fig: new THREE.Vector3(0, 0, 1), coral: new THREE.Vector3(0, 0, 1), spores: new THREE.Vector3(0, 0, 1) }
  const fxU = { uLit: { value: 0 }, uGlow: { value: 0 }, uFlash: { value: 0 } }
  const bgU = {
    ...u,
    ...fxU,
    uView: { value: view.bg },
    uAlpha: { value: 0 },
    uVig: { value: 0 },
    uHaze: { value: 1 },
    uLod: { value: 6 },
  }
  const figU = { ...u, uView: { value: view.fig }, uAlpha: bgU.uAlpha }
  const coralU = { ...u, ...fxU, uView: { value: view.coral }, uAlpha: bgU.uAlpha }
  const tentU = { ...u, uView: { value: view.bg }, uRise: { value: 0 }, uAlpha: { value: 0 } }
  const sporeU = { uTime: u.uTime, uView: { value: view.spores }, uAlpha: { value: 0 }, uPx: { value: 1 } }

  let loading = false
  let token = 0
  let built = false
  let builtAt = 0
  let textures: THREE.Texture[] = []
  let meshes: THREE.Object3D[] = []
  const live = { tentacles: group as THREE.Object3D, spores: group as THREE.Object3D }
  const offset = new THREE.Vector2()

  function assemble([bgTex, figTex]: THREE.Texture[]) {
    const quad = new THREE.PlaneGeometry(1, 1)
    bgU.uLod.value = Math.log2((bgTex.image as ImageBitmap).width / 64)
    const bg = new THREE.Mesh(quad, layerMaterial(screenVertex, bgFragment, { ...bgU, uMap: { value: bgTex } }, { defines }))
    const fig = new THREE.Mesh(quad, layerMaterial(rectVertex, figFragment, { ...figU, uMap: { value: figTex }, uRect: { value: FIG_RECT } }, { premultiplied: true, defines }))
    const coral = new THREE.Mesh(quad, layerMaterial(screenVertex, coralFragment, coralU, { defines }))

    const rnd = mulberry32(12)
    const tentGeo = new THREE.PlaneGeometry(1, 1)
    const t = new Float32Array(TENTACLES * 4)
    for (let i = 0; i < TENTACLES; i++) {
      const s = rnd()
      // Spread along the horizon, skipping the kneeling figure
      let x = (i + 0.2 + rnd() * 0.6) / TENTACLES
      if (Math.abs(x - PLATE.kneel[0]) < 0.05) x += x < PLATE.kneel[0] ? -0.05 : 0.05
      t[i * 4] = x
      t[i * 4 + 1] = 0.05 + s * s * 0.13 // a few tall ones, most low
      t[i * 4 + 2] = 0.004 + s * 0.007
      t[i * 4 + 3] = rnd()
    }
    tentGeo.setAttribute('aT', new THREE.InstancedBufferAttribute(t, 4))
    // instanceMatrix stays identity and unused: aT places each one in plate uv
    const tentacles = new THREE.InstancedMesh(tentGeo, layerMaterial(tentacleVertex, tentacleFragment, tentU, { defines }), TENTACLES)

    const pos = new Float32Array(SPORES * 3)
    const seed = new Float32Array(SPORES)
    for (let i = 0; i < SPORES; i++) {
      pos[i * 3] = (rnd() - 0.5) * 2.2
      pos[i * 3 + 1] = rnd()
      seed[i] = rnd()
    }
    const sporeGeo = new THREE.BufferGeometry()
    sporeGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3))
    sporeGeo.setAttribute('aSeed', new THREE.BufferAttribute(seed, 1))
    const spores = new THREE.Points(sporeGeo, layerMaterial(sporeVertex, sporeFragment, sporeU))

    meshes = [bg, tentacles, fig, coral, spores]
    meshes.forEach((m, i) => {
      m.frustumCulled = false
      m.renderOrder = ORDER + i
    })
    group.add(...meshes)
    Object.assign(live, { tentacles, spores })
    built = true
    builtAt = performance.now()
    prepare?.(group, textures)
  }

  // Layer camera (plateToNdc = (plate ndc - v.xy) * v.z). Base framing: the horizon FRAME.horizonY down
  // the screen with the plate's bottom just past the screen's, at least FRAME.overscan wide; sideways it
  // keeps FRAME.span in frame, or centres on the figure when the screen is too narrow for both. Then
  // zoom by `zoom` about the pivot and shift the content by `offset` (ndc)
  function frame(v: THREE.Vector3, zoom: number, rate: number) {
    const c = cover
    const yH = 1 - 2 * FRAME.horizonY
    // Sideways the plate keeps EDGE of itself past both screen edges, so the pointer, the wander and the
    // shake (all under EDGE) never bring its edge in
    const z0 = Math.max(Math.max(FRAME.overscan, 1 / (1 - 2 * EDGE)) / c.x, (yH + 1 - 2 * FRAME.floorLift) / (2 * HORIZON * c.y))
    const wv = 1 / (c.x * z0)
    const [s0, s1] = FRAME.span
    const left = Math.min(1 - wv - EDGE, Math.max(EDGE, wv >= s1 - s0 ? (s0 + s1 - wv) / 2 : FRAME.figureX - wv * 0.35))
    const vx = (left - 0.5) * 2 * c.x + 1 / z0
    const vy = (HORIZON - 0.5) * 2 * c.y - yH / z0 // the horizon lands on yH
    const z = z0 * zoom
    const qx = ((PIVOT.x - 0.5) * 2 * c.x - vx) * z0
    const qy = ((PIVOT.y - 0.5) * 2 * c.y - vy) * z0
    v.set(vx - (qx * (1 - zoom)) / z - (offset.x * rate) / z, vy - (qy * (1 - zoom)) / z - (offset.y * rate) / z, z)
  }

  return {
    group,
    act: PLATE.act,
    /** Loads the plate and builds the layers once */
    load() {
      if (loading || built) return
      loading = true
      const my = ++token
      void Promise.all([loadPlateTexture(PLATE.dir, PLATE.files.bg), loadPlateTexture(PLATE.dir, PLATE.files.figure, true)])
        .then((tex) => {
          loading = false
          if (my !== token) return tex.forEach((x) => x.dispose())
          textures = tex
          assemble(tex)
        })
        .catch((err) => {
          loading = false
          console.warn('Shore plate failed to load', err)
        })
    },
    /** Frees the GPU copies; load() rebuilds */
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
    /** Returns true while the plate hides the 3D world behind it */
    update(p: number, time: number, aspect: number, bufferHeight: number, fx: ShoreFx): boolean {
      // A plate that lands on screen (an act-nav jump outrunning the decode) ramps in over 0.9 s, as in artBeats
      const enter = smoothstep(IN_START, IN_END, p) * smoothstep(0, 900, performance.now() - builtAt)
      group.visible = built && enter > 0.001 && p < OUT_END
      if (!group.visible) return false
      const drain = smoothstep(DRAIN_START, DRAIN_END, p)

      u.uTime.value = time
      u.uDrain.value = drain
      cover.set(Math.max(1, PLATE_ASPECT / aspect), Math.max(1, aspect / PLATE_ASPECT))

      // Beat 12 pushes in; 13-14 come unmoored (a slow zoom breath and a small wander), then pull back.
      // Offsets stay within ±0.0125 ndc (rate included); past the plate's bottom is procedural ground
      let push = 0.4
      offset.set(0, 0)
      if (!reduceMotion) {
        const s12 = smoothstep(beatAt(12), beatAt(12, 1), p)
        const wander = smoothstep(beatAt(13), beatAt(13, 0.3), p)
        const pull = smoothstep(PULL_START, PULL_END, p)
        push = (0.2 + 0.8 * s12) * (1 - pull) + wander * (1 - pull) * 0.25 * Math.sin(p * 31 + time * 0.07)
        // The pointer term is negative: like every other beat, the world slides against the pointer
        offset.set(wander * 0.004 * Math.sin(p * 37 + time * 0.05) - pointer.x * POINTER, wander * 0.003 * Math.sin(p * 23 + time * 0.04 + 1.7) - pointer.y * POINTER * 0.7)
        if (fx.shake > 0) {
          offset.x += (Math.sin(time * 47) * 0.6 + Math.sin(time * 83 + 1.3) * 0.4) * fx.shake * 0.006
          offset.y += (Math.sin(time * 59 + 2.1) * 0.6 + Math.sin(time * 97) * 0.4) * fx.shake * 0.005
        }
      }
      const zoom = 1 + LAYERS.bg.push * push
      frame(view.bg, zoom, LAYERS.bg.rate)
      frame(view.fig, 1 + LAYERS.fig.push * push, LAYERS.fig.rate)
      frame(view.coral, 1 + LAYERS.coral.push * push, LAYERS.coral.rate)

      fxU.uLit.value = fx.reveal
      fxU.uGlow.value = fx.glow * (1 - drain)
      fxU.uFlash.value = fx.flash
      bgU.uVig.value = smoothstep(IN_START, IN_END, p) * (1 - smoothstep(IN_END, VIG_END, p))
      bgU.uHaze.value = 1 - 0.5 * drain
      bgU.uAlpha.value = enter // fades in over the valley, then covers the frame

      tentU.uRise.value = smoothstep(RISE_START, RISE_END, p) * (1 - smoothstep(SINK_START, SINK_END, p))
      tentU.uAlpha.value = enter * (1 - drain * 0.5)
      live.tentacles.visible = tentU.uRise.value > 0.001

      sporeU.uAlpha.value = fx.reveal * (1 - 0.6 * drain) * 0.8
      sporeU.uPx.value = bufferHeight / 900
      view.spores.set(-offset.x * 0.8, -offset.y * 0.8, zoom)
      live.spores.visible = sporeU.uAlpha.value > 0.001

      return enter >= 0.999
    },
    dispose() {
      this.unload()
    },
  }
}
