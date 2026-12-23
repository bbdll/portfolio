import gsap from 'gsap'
import { beatAt } from './beats'
import type { LensPose } from '../core/lens'

// The camera path: one authored move per beat and per handoff, sampled from the scrubbed scroll progress.
// Each key is a pose at a point in a beat; between two keys the pose eases along the later key's curve. A pure
// function of progress, so scrubbing back and forth retraces it with no jumps. Poses drive the lens (core/lens.ts:
// push, pan, roll on plates and 3D alike) and the 3D camera's fov. Fields a key leaves out are at rest.
// Roll stays within 2.5 degrees and only on tense beats (3 beast, 8 awakening, 14 cut); moves that change the
// composition hard (4 -> 5, 7 -> 8, 11 -> 12, 15 -> 16) sit under the act cuts' black (ui/actCuts.ts).

export type CamPose = LensPose & { fov: number }

const REST: CamPose = { push: 1, x: 0, y: 0, roll: 0, fov: 42 }

type Key = { p: number; pose: CamPose; ease: (t: number) => number }

const smooth = gsap.parseEase('sine.inOut')
const firm = gsap.parseEase('power2.inOut')

// [beat, t through the beat, pose, ease into this key ('firm' for the handoffs)]
const table: [number, number, Partial<CamPose>, 'smooth' | 'firm'][] = [
  // Act 0: the title holds (its own entrance moves the plate); a slow lean in as the lockup settles
  [1, 0, {}, 'smooth'],
  [1, 0.6, { push: 1.03 }, 'smooth'],
  // Cave: a lateral dolly across the wide plate, left to right
  [2, 0.1, { push: 1.07, x: -0.05 }, 'firm'],
  [2, 0.9, { push: 1.07, x: 0.05 }, 'smooth'],
  // Beast: the frame tips, then counter-rolls as the push closes on the eye
  [3, 0.12, { push: 1.07, roll: -1.6 }, 'firm'],
  [3, 0.85, { push: 1.12, roll: 1.4, y: 0.02 }, 'smooth'],
  // Close in: level again, tightening under the ink
  [4, 0.3, { push: 1.05 }, 'firm'],
  [4, 0.84, { push: 1.1, roll: -0.6 }, 'smooth'],
  // Cut 1 (black): the hold beat sits locked and level
  [5, 0, {}, 'firm'],
  [5, 1, {}, 'smooth'],
  // Born: push on the newborn sun, the lens narrowing
  [6, 0.2, { push: 1.02, fov: 41 }, 'smooth'],
  [6, 0.9, { push: 1.07, x: 0.03, fov: 39 }, 'smooth'],
  // Threshold: into the sun; the portal goes black at ~0.84
  [7, 0.25, { push: 1.06, x: 0.01, fov: 38 }, 'smooth'],
  [7, 0.84, { push: 1.14, fov: 36 }, 'smooth'],
  // Cut 2 (black): reset to the awakening's tilt, then it rights itself through the hall
  [7, 0.93, { push: 1.1, roll: 2.2, x: -0.03 }, 'firm'],
  [8, 0.9, { push: 1.04, roll: -0.5 }, 'smooth'],
  // Climb: a crane up the red
  [9, 0.12, { push: 1.06, y: -0.04 }, 'firm'],
  [9, 0.85, { push: 1.06, y: 0.04 }, 'smooth'],
  // Throne: a long push in from the dark (throne.ts lights it)
  [10, 0, {}, 'firm'],
  [10, 0.8, { push: 1.13 }, 'smooth'],
  // Valley: a lateral dolly the other way, right to left
  [11, 0.12, { push: 1.07, x: 0.05 }, 'firm'],
  [11, 0.86, { push: 1.07, x: -0.05 }, 'smooth'],
  // Cut 3 (black): the Shore lands wide and still for the hold
  [12, 0.02, { push: 1.02 }, 'firm'],
  [12, 0.6, { push: 1.05 }, 'smooth'],
  // Aftershock: a slow drift across the sea
  [13, 0.12, { push: 1.07, x: -0.04 }, 'firm'],
  [13, 0.9, { push: 1.05, x: 0.04 }, 'smooth'],
  // Seam: tips one way, then the other into the cut; then tight and level for the pull-back
  [14, 0.12, { push: 1.07, roll: -1.4 }, 'firm'],
  [14, 0.55, { push: 1.11, roll: 2.4 }, 'smooth'],
  [14, 0.9, { push: 1.15 }, 'firm'],
  // Expanse: the pull-back reveal
  [15, 0.12, { push: 1.15 }, 'smooth'],
  [15, 0.75, {}, 'smooth'],
  // Cut 4 (black) into the coda: the plate's own pan carries the lateral reveal (artBeats.ts); the lens rests
  [16, 0.05, {}, 'firm'],
]

const keys: Key[] = table.map(([beat, t, pose, ease]) => ({
  p: beatAt(beat, t),
  pose: { ...REST, ...pose },
  ease: ease === 'firm' ? firm : smooth,
}))
for (let i = 1; i < keys.length; i++) {
  if (keys[i].p < keys[i - 1].p) throw new Error(`cameraPath: key ${i} is out of order`)
}

const FIELDS = ['push', 'x', 'y', 'roll', 'fov'] as const

/** The pose at progress p, written into `out` (no allocation) */
export function cameraPoseAt(p: number, out: CamPose): CamPose {
  let i = 0
  while (i < keys.length && keys[i].p <= p) i++
  const a = keys[Math.max(0, i - 1)]
  const b = keys[Math.min(keys.length - 1, i)]
  const t = b.p > a.p ? b.ease(Math.min(1, Math.max(0, (p - a.p) / (b.p - a.p)))) : 1
  for (const f of FIELDS) out[f] = a.pose[f] + (b.pose[f] - a.pose[f]) * t
  return out
}

export const restPose = (): CamPose => ({ ...REST })
