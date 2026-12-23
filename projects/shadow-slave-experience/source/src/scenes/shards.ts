import * as THREE from 'three'
import { beatAt } from '../data/beats'

// Beats 8-9: obsidian shards drifting out from behind the black sun and past the camera.
// One InstancedMesh parented to the camera. Each shard rides the sun's view ray outward:
// it starts behind the disc, its screen position radiates away from the sun as it nears,
// and it leaves the frame or dissolves well before the near plane. Motion lives in the
// vertex shader; the CPU writes four uniforms a frame. Opaque with dithered fades, so
// there is no sorting and nothing pops. Hidden outside beats 8-9 plus a short fade.

const IN_START = beatAt(7, 1) // the portal matte has cleared
const IN_END = beatAt(8, 0.45)
const OUT_START = beatAt(9, 0.7)
const OUT_END = beatAt(9, 0.9) // gone before the beat 10 void arrives
const COUNT = 300

const vertexShader = /* glsl */ `
attribute vec4 aPath;  // x heading around the sun (rad), y distance off the sun ray, z phase, w speed
attribute vec4 aSpin;  // xyz tumble axis, w rate
attribute vec3 aScale;
uniform float uTime;
uniform float uPresence;
uniform vec3 uOrigin;  // sun centre in camera space
uniform vec2 uTan;     // tan of the half-fov, x and y
uniform vec2 uLook;    // the bus's lerped pointer, ndc (zero under reduced motion)
uniform float uLean;   // the bus's scroll velocity, -1..1 (zero under reduced motion)
varying vec3 vN;
varying vec3 vView;
varying vec3 vToSun;
varying float vFade;

mat3 rotAxis(vec3 a, float t) {
  float c = cos(t);
  float s = sin(t);
  float k = 1.0 - c;
  return mat3(
    c + a.x * a.x * k, a.y * a.x * k + a.z * s, a.z * a.x * k - a.y * s,
    a.x * a.y * k - a.z * s, c + a.y * a.y * k, a.z * a.y * k + a.x * s,
    a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, c + a.z * a.z * k
  );
}

void main() {
  float s = fract(aPath.z + uTime * 0.04 * aPath.w);
  float z = mix(uOrigin.z - 8.0, -0.8, s);
  vec2 dir = vec2(cos(aPath.x), sin(aPath.x));
  vec3 centre = vec3(uOrigin.xy * (z / uOrigin.z) + dir * aPath.y, z);
  // Nearer shards slide further against the look (parallax), and the wheel leaves them trailing a little
  centre.xy -= uLook * vec2(0.5, 0.3) * s;
  centre.y += uLean * 0.25 * s;

  mat3 rot = rotAxis(normalize(aSpin.xyz), uTime * aSpin.w + aPath.z * 6.283);
  vec3 local = rot * (position * aScale);
  local.y *= 1.0 + abs(uLean) * 0.3; // and stretch along the scroll
  vec3 p = centre + local;
  vN = normalize(mat3(modelViewMatrix) * (rot * normalize(normal / aScale)));
  vec4 mv = modelViewMatrix * vec4(p, 1.0);
  vView = -mv.xyz;
  vToSun = uOrigin - mv.xyz;

  // Fades: born behind the disc, dissolved by z = -2.2 (far from the near plane),
  // and kept off the lower-left type block
  vec2 ndc = centre.xy / (-centre.z * uTan);
  float text = (1.0 - smoothstep(-0.22, -0.1, ndc.x)) * (1.0 - smoothstep(-0.26, -0.12, ndc.y));
  vFade = smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(-3.4, -2.2, z)) * (1.0 - text) * uPresence;
  gl_Position = projectionMatrix * mv;
}
`

const fragmentShader = /* glsl */ `
varying vec3 vN;
varying vec3 vView;
varying vec3 vToSun;
varying float vFade;
void main() {
  // Interleaved-gradient dither stands in for alpha: the shards stay opaque
  float dither = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
  if (vFade <= dither) discard;
  vec3 n = normalize(vN);
  vec3 v = normalize(vView);
  float fres = pow(1.0 - abs(dot(n, v)), 3.0);
  // Obsidian #010000: black glass, a dull warm sheen on faces turned up,
  // a crimson fresnel rim (#8B1A1A) and a hard glint on facets that face the sun.
  // Kept under the sun's own rim: the shards lift off the black, they don't glow
  vec3 col = vec3(0.004, 0.0, 0.0) + vec3(0.05, 0.042, 0.042) * max(n.y, 0.0);
  float sunFacet = pow(max(dot(n, normalize(vToSun)), 0.0), 10.0);
  col += vec3(0.545, 0.102, 0.102) * (fres * 1.45 + sunFacet * 0.35 + 0.035);
  gl_FragColor = vec4(col, 1.0);
}
`

function smoothstep(e0: number, e1: number, x: number) {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)))
  return t * t * (3 - 2 * t)
}

function mulberry32(seed: number) {
  let a = seed
  return () => {
    a |= 0
    a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

/** Jittered five-sided bipyramid, long tip up: flat-shaded facets read as knapped glass */
function shardGeometry(rnd: () => number) {
  const ring: THREE.Vector3[] = []
  for (let i = 0; i < 5; i++) {
    const a = (i / 5) * Math.PI * 2 + (rnd() - 0.5) * 0.7
    const r = 0.35 + rnd() * 0.25
    ring.push(new THREE.Vector3(Math.cos(a) * r, (rnd() - 0.5) * 0.3, Math.sin(a) * r))
  }
  const top = new THREE.Vector3(0.08, 1, 0)
  const bottom = new THREE.Vector3(-0.05, -0.55, 0.04)
  const pos: number[] = []
  for (let i = 0; i < 5; i++) {
    const a = ring[i]
    const b = ring[(i + 1) % 5]
    // Counter-clockwise from outside, so the face normals point out
    pos.push(...b.toArray(), ...a.toArray(), ...top.toArray())
    pos.push(...a.toArray(), ...b.toArray(), ...bottom.toArray())
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3))
  geo.computeVertexNormals() // non-indexed, so these are face normals
  return geo
}

export function createShards() {
  const rnd = mulberry32(808)
  const geo = shardGeometry(rnd)
  const path = new Float32Array(COUNT * 4)
  const spin = new Float32Array(COUNT * 4)
  const scale = new Float32Array(COUNT * 3)
  // Headings skip the lower-left wedge (about 190-265 deg), the side the type sits on
  const skipFrom = THREE.MathUtils.degToRad(190)
  const skipSpan = THREE.MathUtils.degToRad(75)
  for (let i = 0; i < COUNT; i++) {
    path[i * 4] = skipFrom + skipSpan + rnd() * (Math.PI * 2 - skipSpan)
    path[i * 4 + 1] = 2.0 + rnd() * rnd() * 3.5 // clear of the rim when level with the sun
    path[i * 4 + 2] = rnd()
    path[i * 4 + 3] = 0.7 + rnd() * 0.6
    const axis = new THREE.Vector3(rnd() - 0.5, rnd() - 0.5, rnd() - 0.5).normalize()
    spin.set([axis.x, axis.y, axis.z, (rnd() - 0.5) * 0.5], i * 4)
    const len = 0.22 + rnd() * rnd() * 0.5
    scale.set([len * (0.25 + rnd() * 0.25), len, len * (0.12 + rnd() * 0.12)], i * 3)
  }
  geo.setAttribute('aPath', new THREE.InstancedBufferAttribute(path, 4))
  geo.setAttribute('aSpin', new THREE.InstancedBufferAttribute(spin, 4))
  geo.setAttribute('aScale', new THREE.InstancedBufferAttribute(scale, 3))

  const uniforms = {
    uTime: { value: 0 },
    uPresence: { value: 0 },
    uOrigin: { value: new THREE.Vector3(0, 0, -10) },
    uTan: { value: new THREE.Vector2(1, 1) },
    uLook: { value: new THREE.Vector2() },
    uLean: { value: 0 },
  }
  const mesh = new THREE.InstancedMesh(geo, new THREE.ShaderMaterial({ uniforms, vertexShader, fragmentShader }), COUNT)
  // Instance matrices stay identity: the path lives in the shader, so the CPU bounds are meaningless
  mesh.frustumCulled = false
  mesh.visible = false

  return {
    mesh,
    /** time is already frozen under reduced motion, which holds every shard in place; the caller zeroes look and lean there */
    update(p: number, time: number, camera: THREE.PerspectiveCamera, sunWorld: THREE.Vector3, lookX = 0, lookY = 0, lean = 0) {
      const presence = smoothstep(IN_START, IN_END, p) * (1 - smoothstep(OUT_START, OUT_END, p))
      mesh.visible = presence > 0.001
      if (!mesh.visible) return
      camera.updateMatrixWorld()
      uniforms.uOrigin.value.copy(sunWorld).applyMatrix4(camera.matrixWorldInverse)
      const tanY = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2))
      uniforms.uTan.value.set(tanY * camera.aspect, tanY)
      uniforms.uTime.value = time
      uniforms.uPresence.value = presence
      uniforms.uLook.value.set(lookX, lookY)
      uniforms.uLean.value = lean
    },
  }
}
