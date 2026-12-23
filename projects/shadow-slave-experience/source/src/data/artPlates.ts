// Art plates: every painting on the site is by NotEpic (X @Logicsterrr). Credits live in public/art/CREDITS.md.
// Each folder holds `plate.webp` (4096 long side) and `plate-2k.webp`; layered plates add `bg` (figure
// inpainted away) and `figure` (RGBA crop of the figure), also in both sizes. scenes/plateKit.ts picks the
// size. Scenes read geometry from here and never hardcode plate numbers.
// Crops are pixels on the full-size frame (`width` x `height`, y from the top); every other anchor is
// plate uv (0..1, y up).

import type { ActIndex } from './beats'

export type Crop = { x0?: number; x1?: number; y0?: number; y1?: number }

/** Pixel crop (missing edges = frame edges) -> plate uv rect [x0, y0, x1, y1], y up */
export function cropUv(plate: { width: number; height: number }, { x0 = 0, x1 = plate.width, y0 = 0, y1 = plate.height }: Crop) {
  const { width: w, height: h } = plate
  return [x0 / w, 1 - y1 / h, x1 / w, 1 - y0 / h] as const
}

export type PlateFiles = { plate: string } | { bg: string; figure: string }

export type ArtPlate = {
  /** Folder under public/ */
  dir: string
  files: PlateFiles
  width: number
  height: number
  /** The act whose window loads this plate (experience.ts keeps the current act and the next one resident) */
  act: ActIndex
  /** figure.webp's crop on the frame */
  figure?: Crop
}

const DIR = 'art/notepic'
const LAYERED = { bg: 'bg.webp', figure: 'figure.webp' }
const PLAIN = { plate: 'plate.webp' }

/** Beat 1: Sunny mid-leap in chains over the Nightmare void (teal, a faint dusky-rose sky). No layers: it moves in-shader */
export const TITLE_PLATE = {
  dir: `${DIR}/b01-chains`,
  files: PLAIN,
  width: 2731,
  height: 4096,
  act: 0,
  // Plate-uv segments [x0, y0, x1, y1]: the two chains and the spear. They sway and shiver along their length
  chains: [
    [0.549, 1.0, 0.857, 0.546],
    [0.0, 0.531, 0.82, 0.297],
    [0.059, 0.712, 0.835, 0.292],
  ],
  flutter: [0.06, 0.4, 0.58, 0.95], // hair and coat tail streaming up-left (flutter rect)
  flutterRoot: [0.42, 0.64], // the shoulders: flutter grows with distance from here
  body: [0.5, 0.5, 0.26, 0.3], // the figure: ellipse centre xy, radii xy. The smoke flows around it; it rides nearer
  fog: [-0.2, 0.04, 0.3, 0.62], // the low smoke the Nightmare fog drifts through
  // Framing: portrait plate on a landscape screen, height-fit with `overscan`, `focus` placed at screen `at`
  // (x from the left, y from the top), right of the title lockup. Set a little low so the top edge (faded to the
  // void) sits at the header line and the head has air. The void extends it sideways; `feather` is the soft side
  // band (plate uv)
  frame: { overscan: 1.02, focus: [0.5, 0.56], at: [0.67, 0.535], feather: 0.22 },
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 2: tiny figures under a looming giant in a cave */
export const CAVE_PLATE = {
  dir: `${DIR}/b02-cave`,
  files: PLAIN,
  width: 4096,
  height: 1763,
  act: 0,
  fog: [0.0, 0.05, 0.22, 0.42], // the lit floor haze
  light: [0.3, 0.0, 0.8, 0.45], // the pool of light around the figures (flicker rect)
  // A faint painted vertical step under the beak tip (px x 2005-2015, y 990-1120 on the 4096 frame): healed in-shader
  streak: [0.483, 0.355, 0.498, 0.44],
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 3: roaring winged beast, grey-teal. The beat 3 crimson glint lands on its eye */
export const BEAST_PLATE = {
  dir: `${DIR}/b03-beast`,
  files: PLAIN,
  width: 4096,
  height: 1756,
  act: 0,
  eye: [0.507, 0.778],
  fog: [0.0, 0.05, 0.25, 0.45], // low cloud under the beast
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 6: Sunny with a white disc and shadow tendrils, a faint steel fragment beside the black sun */
export const CORE_PLATE = {
  dir: `${DIR}/b05-core`,
  files: PLAIN,
  width: 4096,
  height: 2458,
  act: 1,
  focus: [0.46, 0.55], // the figure's chest
  mask: [0.48, 0.45, 0.25, 0.55], // ellipse centre xy, radii xy (plate uv)
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 8: coiled serpent, wrapped around the black sun */
export const SERPENT_PLATE = {
  dir: `${DIR}/b06-serpent`,
  files: PLAIN,
  width: 3364,
  height: 4096,
  act: 2,
  coil: [0.53, 0.52], // centre of the coil: sits on the sun
  coilRadius: 0.27, // the bright body's ring, in plate heights
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 9: Sunny under a red sun. Only the lower part ships on screen (the painted sun would compete with ours) */
export const REDSUN_PLATE = {
  dir: `${DIR}/b08-redsun`,
  files: PLAIN,
  width: 2731,
  height: 4096,
  act: 2,
  cut: [0.5, 0.64], // plate y: fully shown below 0.5, gone above 0.64 (below the hand; the sun is ~0.64-0.96)
  focus: [0.55, 0.3],
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 10 hero: seated horned, masked Sunny with a white mane on red (the composition GRIMTHORN animated) */
export const THRONE_PLATE = {
  dir: `${DIR}/b10-throne`,
  files: LAYERED,
  width: 3072,
  height: 4096,
  act: 2,
  figure: { x0: 0, x1: 3072, y0: 322, y1: 322 + 3774 },
  seat: [0.5, 0.22], // the fall shrinks the figure toward it
  headLift: [0.62, 0.72], // plate y where the head lift ramps in, across the shoulders
  residual: [0.5, 0.45], // centre of the red residual left on the drained void
  maneRoot: [0.4, 0.8], // the mane's roots at the crown: sway grows with distance from here
  maneBelow: 0.38, // no mane below this plate y (hands and knees are pale too)
  // Framing: portrait plate on a landscape screen, height-fit with `overscan`, `focus` placed at screen `at`
  // (x from the left, y from the top). The red void extends it sideways; `feather` is the soft side band (plate uv)
  frame: { overscan: 1.06, focus: [0.5, 0.55], at: [0.57, 0.5], feather: 0.12 },
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 11: a figure walking through grey ruins */
export const VALLEY_PLATE = {
  dir: `${DIR}/b11-valley`,
  files: PLAIN,
  width: 4096,
  height: 1856,
  act: 2,
  fog: [0.15, 0.35, 0.7, 0.95], // the bright haze between the walls
} as const satisfies ArtPlate & Record<string, unknown>

/** Beats 12-14: horned Sunny in a red cloak in pale fog over a crimson sea, a kneeling figure far ahead */
export const SHORE_PLATE = {
  dir: `${DIR}/b12-shore`,
  files: LAYERED,
  width: 4096,
  height: 2012,
  act: 3,
  figure: { x0: 456, x1: 456 + 1171, y0: 407, y1: 407 + 1605 },
  horizon: 0.45, // plate y where the sea meets the fog, at the kneeling figure
  kneel: [0.545, 0.42], // the kneeling figure: tentacles and coral keep clear of it
  pillars: [0.07, 0.72, 0.96], // plate x of the crimson pillars: coral clusters at their feet
  // Framing (scenes/shore.ts), fix 1's intent: the pale fog is the sky and takes ~40% of the frame.
  //   horizonY   screen fraction from the top where the horizon lands at rest (the push lifts it ~2%); a little
  //              below the middle so the sky keeps its share under the header
  //   overscan   plate width / screen width at least
  //   span       plate x range kept in frame when the screen is wide enough (both figures)
  //   figureX    plate x kept centred when it isn't (portrait screens)
  //   pivot      plate uv the push zooms about: the cloaked figure's shoulders, so it holds still
  //   skyTop     plate y the procedural fog extends to above the painting
  //   floorLift  screen fraction of procedural dark ground left below the painting (keeps the figure from filling the frame)
  //   feather    plate uv band where the painting fades into either extension
  frame: { horizonY: 0.49, overscan: 1.04, span: [0.03, 0.8], figureX: 0.24, pivot: [0.26, 0.66], skyTop: 1.5, floorLift: 0.07, feather: 0.07 },
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 15: a figure at a dark, star-lit sea */
export const EXPANSE_PLATE = {
  dir: `${DIR}/b15-expanse`,
  files: PLAIN,
  width: 4096,
  height: 2014,
  act: 3,
  water: [0.3, 0.05, 1.0, 0.66], // ripple rect
  seated: [0.48, 0.58, 0.07, 0.14], // the seated figure: an ellipse the ripple keeps off (centre xy, radii xy)
  sky: 0.66, // stars twinkle above this plate y
} as const satisfies ArtPlate & Record<string, unknown>

/** Beat 16 coda: Sunny and a white-haired swordswoman clash, crushed to light on black */
export const CODA_PLATE = {
  dir: `${DIR}/b16-coda`,
  files: PLAIN,
  width: 4096,
  height: 1750,
  act: 3,
  hair: [0.26, 0.5, 0.7, 0.82], // the white hair streaming right (sway rect)
} as const satisfies ArtPlate & Record<string, unknown>
