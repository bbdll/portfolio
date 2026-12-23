import * as THREE from 'three'

// Act 0 set: layered teal haze, a low-poly ridge with a bone key on its crest,
// and one distant red eye for beat 3. Unfogged shaders with display-space colors.

const planeVertex = /* glsl */ `
varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`

// A horizontal band of haze with slow sine wisps (no noise lookups)
const hazeFragment = /* glsl */ `
uniform vec3 uColor;
uniform float uAlpha;
uniform float uTime;
uniform float uOffset;
uniform vec2 uBand; // rise start, fade-out end (uv.y)
varying vec2 vUv;
void main() {
  float band = smoothstep(uBand.x, uBand.x + 0.08, vUv.y) * (1.0 - smoothstep(uBand.x + 0.08, uBand.y, vUv.y));
  float x = vUv.x + uOffset;
  float wisp = 0.7 + 0.3 * sin(x * 9.0 + uTime * 0.12 + sin(x * 23.0 - uTime * 0.09 + vUv.y * 7.0));
  gl_FragColor = vec4(uColor, band * wisp * uAlpha);
}
`

const ridgeVertex = /* glsl */ `
attribute float aTop; // crest height of this column
attribute float aLit; // how much the crest faces the key light
varying float vDown;
varying float vLit;
varying float vX;
void main() {
  vDown = aTop - position.y;
  vLit = aLit;
  vX = position.x;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`

const ridgeFragment = /* glsl */ `
uniform vec3 uBase;
uniform vec3 uRim;
uniform vec3 uBg;
uniform float uFade;
uniform vec2 uMouse; // the look, ndc; zero under reduced motion
varying float vDown;
varying float vLit;
varying float vX;
void main() {
  // The bone rim gathers on the side of the ridge the look turns to, and thickens a little looking up
  float side = 1.0 + 0.45 * uMouse.x * clamp(vX / 14.0, -1.0, 1.0);
  float rim = exp(-vDown * vDown * 40.0 * (1.0 - 0.2 * uMouse.y)) * vLit * side;
  vec3 col = uBase + uRim * rim * 0.5;
  gl_FragColor = vec4(mix(uBg, col, uFade), 1.0);
}
`

// One crimson glint, drawn additively: tight core, wide soft glow, faked in the shader
const eyeFragment = /* glsl */ `
uniform float uIntensity;
uniform vec2 uLean; // the glint's core leans toward the pointer (quad uv units)
varying vec2 vUv;
void main() {
  vec2 p = vUv * 2.0 - 1.0 - uLean;
  float d2 = dot(p, p);
  float core = exp(-d2 * 18.0);
  float glow = exp(-d2 * 2.2) * 0.55;
  vec3 crimson = vec3(0.545, 0.102, 0.102); // #8B1A1A
  vec3 bone = vec3(0.784, 0.733, 0.659);    // #C8BBA8
  vec3 col = mix(crimson, bone, core * 0.35);
  gl_FragColor = vec4(col, clamp((core + glow) * uIntensity, 0.0, 1.0));
}
`

const display = (hex: number) => new THREE.Color().setHex(hex, THREE.LinearSRGBColorSpace)

const RIDGE_Z = -14
const GROUND_Y = -1.2

function crest(x: number, i: number) {
  const h =
    1.3 +
    0.9 * Math.sin(x * 0.19 + 1) +
    0.5 * Math.sin(x * 0.47 + 0.3) +
    0.25 * Math.sin(x * 1.31 + 2) +
    (i % 2 ? 0.18 : -0.1)
  return GROUND_Y + Math.max(0.2, h)
}

function ridgeGeometry() {
  const cols = 49
  const pos: number[] = []
  const top: number[] = []
  const lit: number[] = []
  const tops: number[] = []
  for (let i = 0; i < cols; i++) tops.push(crest(-40 + (80 * i) / (cols - 1), i))
  const dx = 80 / (cols - 1)
  for (let i = 0; i < cols; i++) {
    const x = -40 + dx * i
    // Key comes from the upper left: slopes rising to the right face it
    const slope = (tops[Math.min(i + 1, cols - 1)] - tops[Math.max(i - 1, 0)]) / (2 * dx)
    const l = 0.3 + 0.7 * THREE.MathUtils.smoothstep(slope, -0.2, 0.6)
    pos.push(x, tops[i], 0, x, GROUND_Y - 0.1, 0)
    top.push(tops[i], tops[i])
    lit.push(l, 0)
  }
  const index: number[] = []
  for (let i = 0; i < cols - 1; i++) {
    const a = i * 2
    index.push(a, a + 1, a + 2, a + 2, a + 1, a + 3)
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3))
  geo.setAttribute('aTop', new THREE.Float32BufferAttribute(top, 1))
  geo.setAttribute('aLit', new THREE.Float32BufferAttribute(lit, 1))
  geo.setIndex(index)
  return geo
}

function hazeLayer(w: number, h: number, alpha: number, band: [number, number], offset: number) {
  const mat = new THREE.ShaderMaterial({
    uniforms: {
      uColor: { value: display(0x1a3a3c) },
      uAlpha: { value: alpha },
      uTime: { value: 0 },
      uOffset: { value: offset },
      uBand: { value: new THREE.Vector2(...band) },
    },
    vertexShader: planeVertex,
    fragmentShader: hazeFragment,
    transparent: true,
    depthWrite: false,
  })
  return { mesh: new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat), mat, alpha }
}

export function createNightmare(background: THREE.Color) {
  const group = new THREE.Group()
  group.visible = false

  // Back glow behind the crest, a ground mist band in front of it, and a wisp sheet on the camera
  const far = hazeLayer(120, 22, 0.85, [0.0, 0.45], 0)
  far.mesh.position.set(0, 9.5, -22)
  const mid = hazeLayer(90, 6, 0.4, [0.05, 0.7], 3.1)
  mid.mesh.position.set(0, 0.6, -8)
  const near = hazeLayer(6, 2.4, 0.16, [0.0, 0.55], 7.4)
  const layers = [far, mid, near]

  const ridgeMat = new THREE.ShaderMaterial({
    uniforms: {
      uBase: { value: display(0x060708) },
      uRim: { value: display(0xc8bba8) },
      uBg: { value: new THREE.Color() },
      uFade: { value: 0 },
      uMouse: { value: new THREE.Vector2() },
    },
    vertexShader: ridgeVertex,
    fragmentShader: ridgeFragment,
  })
  const ridgeMesh = new THREE.Mesh(ridgeGeometry(), ridgeMat)
  ridgeMesh.position.z = RIDGE_Z

  const eyeMat = new THREE.ShaderMaterial({
    uniforms: { uIntensity: { value: 0 }, uLean: { value: new THREE.Vector2() } },
    vertexShader: planeVertex,
    fragmentShader: eyeFragment,
    transparent: true,
    depthWrite: false,
    depthTest: false,
    blending: THREE.AdditiveBlending,
    toneMapped: false,
  })
  const eye = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 2.2), eyeMat)
  eye.position.set(3.1, crest(3.1, 1) - 0.55, RIDGE_Z + 0.3)
  eye.visible = false
  // Drawn after the haze bands so the mist in front can't wash it out
  eye.renderOrder = 2

  group.add(far.mesh, mid.mesh, ridgeMesh, eye, near.mesh)

  const forward = new THREE.Vector3()
  const right = new THREE.Vector3()
  const up = new THREE.Vector3()
  const ray = new THREE.Vector3()
  const ridgeEye = eye.position.clone()
  const EYE_DIST = 18 // about the ridge's distance in beat 3, so the glint keeps its size

  function dispose() {
    for (const l of layers) {
      l.mesh.geometry.dispose()
      l.mat.dispose()
    }
    ridgeMesh.geometry.dispose()
    ridgeMat.dispose()
    eye.geometry.dispose()
    eyeMat.dispose()
  }

  return {
    group,
    dispose,
    /** fade: set presence, ridge: crest reveal, eye: beat 3 glint, walk: forward travel (all 0..1).
     *  eyeNdc: where the beat 3 plate's eye is on screen; the glint sits on it (else on the ridge).
     *  plateUp: an art plate is the set, so the ridge stands down.
     *  look: the bus's lerped pointer, already windowed to beats 2-3 (zero under reduced motion).
     *  thin: 0..1, the back and ground haze thin to a third over a plate that has to read (beat 2's cave) */
    update(
      { fade, ridge, eye: eyeAmount, walk }: { fade: number; ridge: number; eye: number; walk: number },
      time: number,
      camera: THREE.Camera,
      eyeNdc: THREE.Vector2 | null = null,
      plateUp = false,
      look: THREE.Vector2 | null = null,
      thin = 0,
    ) {
      group.visible = fade > 0.001
      if (!group.visible) return
      for (const l of layers) {
        l.mat.uniforms.uAlpha.value = l.alpha * fade * (l === near ? 1 : 1 - 0.68 * thin)
        l.mat.uniforms.uTime.value = time
      }
      near.mat.uniforms.uOffset.value = 7.4 + walk * 1.5
      // Wisp sheet rides 2.5 units in front of the lens
      camera.getWorldDirection(forward)
      near.mesh.position.copy(camera.position).addScaledVector(forward, 2.5)
      near.mesh.quaternion.copy(camera.quaternion)
      const lx = look?.x ?? 0
      const ly = look?.y ?? 0
      if (lx !== 0 || ly !== 0) {
        // The nearest wisps slide against the look, so the haze reads in front of everything else
        right.set(1, 0, 0).applyQuaternion(camera.quaternion)
        up.set(0, 1, 0).applyQuaternion(camera.quaternion)
        near.mesh.position.addScaledVector(right, -lx * 0.14).addScaledVector(up, -ly * 0.06)
      }
      ridgeMat.uniforms.uMouse.value.set(lx, ly)
      ridgeMat.uniforms.uFade.value = fade * ridge
      // Fade toward the clear color as displayed (background is stored linear)
      ridgeMesh.visible = fade * ridge > 0.001 && !plateUp
      ridgeMat.uniforms.uBg.value.copy(background).convertLinearToSRGB()
      eye.visible = eyeAmount > 0.001
      if (eye.visible) {
        if (eyeNdc) {
          ray.set(eyeNdc.x, eyeNdc.y, 0.5).unproject(camera).sub(camera.position).normalize()
          eye.position.copy(camera.position).addScaledVector(ray, EYE_DIST)
        } else eye.position.copy(ridgeEye)
        eye.quaternion.copy(camera.quaternion)
        eyeMat.uniforms.uLean.value.set(lx * 0.08, ly * 0.08)
        eyeMat.uniforms.uIntensity.value = eyeAmount * (0.85 + 0.15 * Math.sin(time * 1.4))
      }
    },
  }
}
