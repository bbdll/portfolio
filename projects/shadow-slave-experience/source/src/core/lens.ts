import * as THREE from 'three'

// The cinematic lens: one 2D camera move (push, pan, roll) on everything the frame draws, except the overlay pass
// and the DOM. The art plates are screen-space quads, so the three.js camera never moves them; every layer material
// (plateKit.layerMaterial) maps through these uniforms instead, and the 3D projection is premultiplied by the same
// matrix (applyLens), so the paintings and the world move as one camera.
//   screen = S * R(roll) * (content - pan)     rotation in pixel space, so it stays a rotation at any aspect
// S is the push times the overscan the roll needs to keep the screen's corners inside the content, and the pan is
// clamped to what the push leaves (1 - 1/push), so a layer that covers the screen at rest covers it at any pose.

export type LensPose = {
  /** zoom, >= 1 */
  push: number
  /** camera pan in ndc (x right, y up): the content slides the other way */
  x: number
  y: number
  /** degrees, counter-clockwise */
  roll: number
}

export const lensUniforms = {
  /** scale, aspect, pan x, pan y */
  uLens: { value: new THREE.Vector4(1, 1, 0, 0) },
  /** cos, sin of the roll */
  uLensRot: { value: new THREE.Vector2(1, 0) },
}

export const lensGlsl = /* glsl */ `
uniform vec4 uLens;
uniform vec2 uLensRot;
// content ndc -> screen ndc
vec2 lensOut(vec2 c) {
  vec2 p = (c - uLens.zw) * vec2(uLens.y, 1.0);
  p = vec2(p.x * uLensRot.x - p.y * uLensRot.y, p.x * uLensRot.y + p.y * uLensRot.x) * uLens.x;
  return p / vec2(uLens.y, 1.0);
}
// screen ndc -> content ndc
vec2 lensIn(vec2 s) {
  vec2 p = s * vec2(uLens.y, 1.0) / uLens.x;
  p = vec2(p.x * uLensRot.x + p.y * uLensRot.y, p.y * uLensRot.x - p.x * uLensRot.y);
  return p / vec2(uLens.y, 1.0) + uLens.zw;
}
`

const m = new THREE.Matrix4()
const s = { scale: 1, aspect: 1, x: 0, y: 0, c: 1, sn: 0 }

/** Sets the pose for this frame (aspect = width / height) */
export function setLens(pose: LensPose, aspect: number) {
  const r = THREE.MathUtils.degToRad(pose.roll)
  const c = Math.cos(r)
  const sn = Math.sin(r)
  const a = Math.abs(sn)
  // The rotated screen's corners, as a multiple of the screen's own half extents
  const cover = Math.max(c + a / aspect, c + a * aspect)
  const push = Math.max(1, pose.push)
  const room = 1 - 1 / push
  Object.assign(s, {
    scale: push * cover,
    aspect,
    x: Math.min(room, Math.max(-room, pose.x)),
    y: Math.min(room, Math.max(-room, pose.y)),
    c,
    sn,
  })
  lensUniforms.uLens.value.set(s.scale, aspect, s.x, s.y)
  lensUniforms.uLensRot.value.set(c, sn)
}

/** The lens's total zoom (push times the roll's overscan): screen size of a content length */
export const lensScale = () => s.scale

/** Premultiplies the camera's (fresh) projection by the lens, so 3D lands where the plates do */
export function applyLens(camera: THREE.PerspectiveCamera) {
  const { scale: S, aspect: a, x, y, c, sn } = s
  m.set(
    S * c, (-S * sn) / a, 0, -S * c * x + (S * sn * y) / a,
    S * sn * a, S * c, 0, -S * sn * a * x - S * c * y,
    0, 0, 1, 0,
    0, 0, 0, 1,
  )
  camera.projectionMatrix.premultiply(m)
  camera.projectionMatrixInverse.copy(camera.projectionMatrix).invert()
}

/** Content ndc -> screen ndc, in place */
export function lensOut(v: THREE.Vector2) {
  const { scale: S, aspect: a, x, y, c, sn } = s
  const px = (v.x - x) * a
  const py = v.y - y
  return v.set(((px * c - py * sn) * S) / a, (px * sn + py * c) * S)
}

/** Screen ndc -> content ndc, in place */
export function lensIn(v: THREE.Vector2) {
  const { scale: S, aspect: a, x, y, c, sn } = s
  const px = (v.x * a) / S
  const py = v.y / S
  return v.set((px * c + py * sn) / a + x, py * c - px * sn + y)
}
