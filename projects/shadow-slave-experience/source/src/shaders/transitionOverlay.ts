import * as THREE from 'three'

// One fullscreen quad for the beat 4–7 transitions, the beat 14 inverse flash, the always-on scroll grain and the
// scroll-energy vignette that breathes with it.
// Clip-space vertex shader, so it ignores the camera. Colors are display-space hex
// (no colorspace/tonemapping chunks), like the sun shader.
const vertex = /* glsl */ `
void main() {
  gl_Position = vec4(position.xy, 0.0, 1.0);
}
`

const fragment = /* glsl */ `
uniform float uProgress;     // 0..1 from beat 4 start to beat 7 end
uniform float uTime;
uniform float uScroll;       // global progress, offsets the grain
uniform vec2 uResolution;    // drawing buffer px
uniform vec2 uCenter;        // sun on screen, uv
uniform float uInk;          // (a) bleed/hold ink amount; 0 skips the branch
uniform float uBleed;        // (a) edge height 0..1, 1 = full frame
uniform float uCrack;        // (b) crack gate; 0 skips the branch
uniform float uHold;         // (b) state.hold
uniform float uFlare;        // (b) one-shot flare on hold completion
uniform float uPortal;       // (c) disc growth 0..1, 1 = full frame
uniform float uPortalAlpha;  // (c) matte opacity; 0 skips the branch
uniform float uRadius;       // (c) disc radius in screen-height units
uniform float uBleedStrength;
uniform float uCrackScale;
uniform float uSoftness;
uniform float uGrain;
uniform vec3 uInkColor;
uniform vec3 uInkHaze;      // the haze that moves inside the ink and the portal's matte
uniform vec3 uCrackColor;
uniform vec3 uBoneColor;
uniform float uInverse;     // (d) beat 14 one-shot inverse flash; 0 skips it
uniform vec3 uInverseColor;
uniform float uBreath;      // |scroll velocity| with a slow decay (signals.energy), 0..1; 0 skips the vignette
uniform float uVignette;    // edge darkening at full breath, corners
uniform float uGrainBreath; // extra grain at full breath, as a fraction of uGrain
uniform vec4 uChrome[3];     // header, footer, beat type: x0 y0 x1 y1 in drawing-buffer px
uniform float uChromeFeather; // px

// 1 inside the box, 0 past the feather
float boxMask(vec4 b, vec2 p) {
  vec2 o = max(b.xy - p, p - b.zw);
  return 1.0 - smoothstep(0.0, uChromeFeather, max(o.x, o.y));
}

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.xx + p3.yz) * p3.zy);
}

float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash12(i);
  float b = hash12(i + vec2(1.0, 0.0));
  float c = hash12(i + vec2(0.0, 1.0));
  float d = hash12(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 0..1; per-octave rotation hides the lattice
float fbm(vec2 p) {
  const mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
  float v = 0.0;
  float amp = 0.5;
  float total = 0.0;
  for (int i = 0; i < OCTAVES; i++) {
    v += amp * valueNoise(p);
    total += amp;
    p = rot * p * 2.03 + 17.1;
    amp *= 0.5;
  }
  return v / total;
}

// Voronoi F2 - F1 over a 3x3 neighbourhood: 0 on cell borders
float voronoiEdge(vec2 p) {
  vec2 n = floor(p);
  vec2 f = fract(p);
  float f1 = 8.0;
  float f2 = 8.0;
  for (int j = -1; j <= 1; j++) {
    for (int i = -1; i <= 1; i++) {
      vec2 g = vec2(float(i), float(j));
      vec2 r = g + hash22(n + g) - f;
      float d = dot(r, r);
      if (d < f1) { f2 = f1; f1 = d; }
      else if (d < f2) { f2 = d; }
    }
  }
  return sqrt(f2) - sqrt(f1);
}

// The ink is opaque but not flat: a slow steel haze drifts inside it, heaviest low, so the frame it swallows
// stays a dark volume instead of a dead black
vec3 inkFill(vec2 uv, float aspect) {
  float h = fbm(uv * vec2(aspect, 1.0) * 1.6 + vec2(uTime * 0.015, -uTime * 0.01) + 3.0);
  float low = 1.0 - smoothstep(0.0, 0.8, uv.y);
  return mix(uInkColor, uInkHaze, smoothstep(0.3, 0.8, h) * (0.45 + 0.55 * low));
}

void main() {
  vec2 uv = gl_FragCoord.xy / uResolution;
  float aspect = uResolution.x / uResolution.y;
  vec2 q = (uv - uCenter) * vec2(aspect, 1.0);
  float d = length(q);

  // Premultiplied accumulation
  vec3 pm = vec3(0.0);
  float A = 0.0;

  // (a) Beat 4: jagged ink rises from the bottom; stays over beat 5 until cleared
  if (uInk > 0.0) {
    float ink = 1.0;
    if (uBleed < 1.0) {
      float n = fbm(vec2(uv.x * aspect * 4.0, uv.y * 2.5 - uProgress * 6.0) + uTime * 0.02);
      float reach = uBleedStrength + uSoftness;
      float h = mix(-reach, 1.0 + reach, uBleed);
      // Narrow smoothstep keeps the edge graphic, not misty
      ink = 1.0 - smoothstep(h - uSoftness * 0.3, h + uSoftness * 0.3, uv.y + (n - 0.5) * 2.0 * uBleedStrength);
    }
    ink *= uInk;
    pm = inkFill(uv, aspect) * ink;
    A = ink;
  }

  // (b) Beat 5: cold cracks spread out of the sun's position with the hold
  if (uCrack > 0.0 && uHold > 0.001) {
    vec2 dir = q / max(d, 1e-4);
    // Radial remap (seamless): cells come out ~2.5x longer than wide and dense at the centre,
    // so the cracks radiate
    vec2 cp = dir * pow(d, 0.4) * uCrackScale * 1.3;
    float e = voronoiEdge(cp);
    // Slow start, then the completion flare throws the front out to the corners once
    float front = pow(uHold, 1.6) * (0.42 + 0.7 * uFlare) + (valueNoise(dir * 3.0 + 5.0) - 0.5) * 0.08;
    float mask = 1.0 - smoothstep(front - 0.1, front, d);
    float taper = 1.0 - 0.6 * clamp(d / max(front, 0.01), 0.0, 1.0);
    float core = exp(-e * 90.0 / max(taper, 0.2));
    float glow = exp(-e * (22.0 - 8.0 * uFlare)) * (0.25 + 0.75 * uFlare);
    // Header, footer and the beat type stay clear of cracks and glow
    float chrome = max(max(boxMask(uChrome[0], gl_FragCoord.xy), boxMask(uChrome[1], gl_FragCoord.xy)), boxMask(uChrome[2], gl_FragCoord.xy));
    float c = clamp((core + glow * 0.45) * mask, 0.0, 1.0) * uCrack * (1.0 - chrome);
    // Cold steel; bone only in the thin core
    vec3 crackCol = mix(uCrackColor, uBoneColor, clamp(core * 1.2, 0.0, 1.0));
    pm = pm * (1.0 - c) + crackCol * c;
    A = A * (1.0 - c) + c;
  }

  // (c) Beats 6–7: the sun's disc grows into a matte that swallows the frame
  if (uPortalAlpha > 0.0) {
    float m = 1.0;
    // >= 0.98 counts as full fill, so the camera cut always lands under solid matte
    if (uPortal < 0.98) {
      vec2 dir = q / max(d, 1e-4);
      float n = fbm(dir * 2.2 + uTime * 0.05);
      float r = uRadius * (1.0 + (n - 0.5) * 0.12);
      m = 1.0 - smoothstep(r - uSoftness * 0.5, r + uSoftness * 0.5, d);
      // The last uncovered corners sink to ink as the disc closes, so no lit ground shows there
      m = max(m, smoothstep(0.7, 0.97, uPortal));
    }
    m *= uPortalAlpha;
    // Black while it is still the sun's disc growing; the haze shows inside once it has swallowed the frame
    pm = pm * (1.0 - m) + mix(uInkColor, inkFill(uv, aspect), smoothstep(0.55, 0.98, uPortal)) * m;
    A = A * (1.0 - m) + m;
  }

  // (d) Beat 14: a bone-white field for a couple of frames (the DOM type turns ink at the same time)
  if (uInverse > 0.0) {
    pm = pm * (1.0 - uInverse) + uInverseColor * uInverse;
    A = A * (1.0 - uInverse) + uInverse;
  }

  // (e) Scroll energy breathes the frame: an ink vignette from the edges, darken-only like the grain
  if (uBreath > 0.0) {
    vec2 e = (uv - 0.5) * 2.0;
    float v = smoothstep(0.55, 1.35, length(e * vec2(1.0, 0.85))) * uBreath * uVignette;
    pm = pm * (1.0 - v) + uInkColor * v;
    A = A * (1.0 - v) + v;
  }

  // Scroll-linked grain, darken-only (multiply-like): result = (scene*(1-A) + pm) * (1-g)
  float g = uGrain * (1.0 + uBreath * uGrainBreath) * hash12(floor(gl_FragCoord.xy) + vec2(0.0, floor(uScroll * 9000.0)));
  float outA = 1.0 - (1.0 - A) * (1.0 - g);
  if (outA <= 0.002) discard;
  gl_FragColor = vec4(pm * (1.0 - g) / outA, outA);
}
`

// Raw hex as uniform values: the shader writes display space directly
const display = (hex: number) => new THREE.Color().setHex(hex, THREE.LinearSRGBColorSpace)

export function createTransitionOverlay(coarse: boolean) {
  const uniforms = {
    uProgress: { value: 0 },
    uTime: { value: 0 },
    uScroll: { value: 0 },
    uResolution: { value: new THREE.Vector2(1, 1) },
    uCenter: { value: new THREE.Vector2(0.5, 0.56) },
    uInk: { value: 0 },
    uBleed: { value: 0 },
    uCrack: { value: 0 },
    uHold: { value: 0 },
    uFlare: { value: 0 },
    uPortal: { value: 0 },
    uPortalAlpha: { value: 0 },
    uRadius: { value: 0.95 },
    uBleedStrength: { value: 0.23 },
    uCrackScale: { value: 6.5 },
    uSoftness: { value: 0.055 },
    uGrain: { value: 0.06 },
    uInkColor: { value: display(0x050506) },
    uInkHaze: { value: display(0x232a31) },
    uCrackColor: { value: display(0x6e7a8a) },
    uBoneColor: { value: display(0xc8bba8) },
    uInverse: { value: 0 },
    uInverseColor: { value: display(0xd8cfc2) }, // #C8BBA8 lifted 30% toward white: ivory, low saturation
    uBreath: { value: 0 },
    uVignette: { value: 0.16 },
    uGrainBreath: { value: 0.5 },
    uChrome: { value: [new THREE.Vector4(), new THREE.Vector4(), new THREE.Vector4()] },
    uChromeFeather: { value: 24 },
  }
  const material = new THREE.ShaderMaterial({
    uniforms,
    vertexShader: vertex,
    fragmentShader: fragment,
    defines: { OCTAVES: coarse ? 2 : 4 },
    transparent: true,
    depthTest: false,
    depthWrite: false,
  })
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), material)
  mesh.frustumCulled = false
  mesh.renderOrder = 999
  return { mesh, uniforms }
}
