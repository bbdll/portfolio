export type ActIndex = 0 | 1 | 2 | 3

export type Hold = {
  /** Caption that replaces the hint once the hold completes or its fallback fires */
  done: string
  /** Fraction of the beat where the hold window closes and the quiet fallback fires */
  until: number
}

/** One Spell HUD line (ui/spellHud.ts). Novel Spell lines keep their [brackets]; site copy has none. `\n` breaks lines */
export type SpellCue = {
  text: string
  /** Local beat progress where the cue opens (default 0.04) */
  at?: number
  /** Where it closes (default: the next cue's `at`, else 0.82, as the beat text starts fading) */
  until?: number
  /** Waits for the beat's hold to complete (or its fallback) */
  afterHold?: true
}

export type Beat = {
  id: string
  act: ActIndex
  label: string
  lengthVh: number
  /** Pulls this beat up over the previous one so the handoff doesn't pop */
  overlapVh?: number
  /** A hold interaction (beats 5 and 12). The caption is the hint until the hold completes */
  hold?: Hold
  /** IBM Plex Mono line above the display (the coda's Spell line) */
  kicker?: string
  /** Cormorant display line */
  display?: string
  /** IBM Plex Mono caption */
  caption?: string
  /** Act-door type: the display's letters and the caption's words land staggered, then sing with the track (ui/typeset.ts) */
  typeset?: true
  /** Caption reveal, a clip-path wipe scrubbed by the beat's local progress (ui/stripReveal.ts): 'box' frames the
   *  caption in a thin mono box that opens left to right, 'rise' wipes it up a crimson edge, 'slant' sweeps a tilted edge across
   *  it like the beat 14 strips (ui/seamStrips.ts) */
  reveal?: 'box' | 'rise' | 'slant'
  /** Spell HUD cues, top left (ui/spellHud.ts) */
  spell?: SpellCue[]
}

/** The 16 scene beats, lengths from docs/SANTIONI_REFERENCE.md. Single source of truth for scroll ranges. */
const beatConfig: Beat[] = [
  // Act 0 — First Nightmare
  { id: 'dream', act: 0, label: 'Dream', lengthVh: 250, display: 'Are you ready to dream?', caption: 'First Nightmare', typeset: true },
  { id: 'fog', act: 0, label: 'Fog', lengthVh: 125, caption: 'The dark does not ask permission. It only waits.', reveal: 'box',
    spell: [{ text: '[Aspirant! Welcome to the Nightmare Spell. Prepare for your First Trial…]' }] },
  { id: 'walk', act: 0, label: 'Walk', lengthVh: 200, caption: 'Every step lands softer than the last.', reveal: 'box',
    spell: [
      { text: 'Aspect: [Temple Slave].' },
      { text: 'Aspect Description: [Slave is a useless wretch with no skills or abilities worth a mention. A temple slave is just the same, except much rarer.]', at: 0.34 },
    ] },
  { id: 'close', act: 0, label: 'Close in', lengthVh: 250,
    spell: [
      { text: '[You have offered yourself as a sacrifice to the gods.]' },
      { text: '[The gods are dead, and can not hear you.]', at: 0.3 },
      { text: '[Shadow God stirs in his eternal slumber.]\n[Child of Shadows, receive your blessing!]', at: 0.56, until: 0.9 },
    ] },
  // Act 1 — Shadow Core
  { id: 'hold', act: 1, label: 'Hold', lengthVh: 150, hold: { done: 'The black sun remembers', until: 1 }, display: 'Shadow Core', caption: 'Hold to awaken the black sun',
    spell: [{ text: '[The First Seal is broken.]\n[Awakening dormant powers…]', at: 0, afterHold: true }] },
  { id: 'born', act: 1, label: 'Born', lengthVh: 160, caption: 'It burns, and gives no light.',
    // Status panel: labels padded so the values line up in the mono face
    spell: [{ text: 'Name:             Sunless\nTrue Name:        —\nRank:             Dreamer\nShadow Core:      Dormant\nShadow Fragments: [12/1000]' }] },
  { id: 'threshold', act: 1, label: 'Threshold', lengthVh: 200, overlapVh: 10, spell: [{ text: '[Awakening Aspect Ability…]', at: 0.1, until: 0.78 }] },
  // Act 2 — Awakening
  { id: 'hall', act: 2, label: 'Hall', lengthVh: 200, overlapVh: 50, display: 'Awakening', caption: 'Something cold settles behind the ribs.', typeset: true,
    spell: [{ text: '[New Aspect acquired.]\n[Aspect Rank: Divine.]\n[Aspect Name: Shadow Slave.]', at: 0.12 }] },
  { id: 'climb', act: 2, label: 'Climb', lengthVh: 200, caption: 'Red climbs the edge of the dark.', reveal: 'rise',
    spell: [
      { text: '[All power has a price.]\n[You have received a Flaw.]' },
      { text: 'Flaw: [Clear Conscience].\nFlaw Description: [You cannot lie.]', at: 0.32 },
      { text: '[Wake up, Lost from Light!]', at: 0.6 },
    ] },
  { id: 'awake', act: 2, label: 'Awake', lengthVh: 250, display: 'Lost from Light', caption: 'HEIR OF NOTHING. BOUND TO NO ONE.', typeset: true,
    spell: [{ text: '[You have been bestowed a True Name: Lost from Light.]', at: 0.14 }] },
  { id: 'leak', act: 2, label: 'Leak', lengthVh: 190, spell: [{ text: '[Welcome to the Dream Realm, Sunless!]', at: 0.3 }] },
  // Act 3 — Forgotten Shore
  { id: 'shore', act: 3, label: 'Shore', lengthVh: 400, hold: { done: 'THE SEA OF DARKNESS RISES AT NIGHT.', until: 0.55 }, display: 'Forgotten Shore', caption: 'Hold to remember' },
  { id: 'aftershock', act: 3, label: 'Aftershock', lengthVh: 200, spell: [
    { text: '[You have slain an awakened monster, Stone Saint.]' },
    { text: '[You have received an Echo: Stone Saint.]', at: 0.42 },
  ] },
  { id: 'seam', act: 3, label: 'Seam', lengthVh: 125, caption: 'The strings of fate wrap tightly around you.', reveal: 'slant',
    // The rest of the fated rune: site copy, so no brackets
    spell: [{ text: 'There are those who are blessed, and there are those who are cursed… but rarely both.', at: 0.3 }] },
  { id: 'expanse', act: 3, label: 'Expanse', lengthVh: 325, spell: [{ text: '[Your shadow grows stronger.]', at: 0.08 }] },
  {
    id: 'coda',
    act: 3,
    label: 'Coda',
    lengthVh: 200,
    kicker: '[Wake up, Sunless! Your nightmare is over.]',
    display: 'You were dreaming. You still are.',
    caption: 'Unofficial fan experience — Shadow Slave © Guiltythree / Webnovel',
    // The kicker carries the wake-up line; the Spell follows with the appraisal
    spell: [
      { text: '[Prepare for appraisal…]', at: 0.3 },
      { text: '[Final appraisal: glorious. Your treachery truly knows no bounds.]', at: 0.48, until: 1.01 },
    ],
  },
]

let cursor = 0
const placed = beatConfig.map((b) => {
  cursor -= b.overlapVh ?? 0
  const startVh = cursor
  cursor += b.lengthVh
  return { ...b, startVh, endVh: cursor }
})

/** Total scroll distance in vh (lengths minus overlaps). The track adds one viewport on top. */
export const totalVh = cursor

export type PlacedBeat = Beat & {
  startVh: number
  endVh: number
  /** Scroll progress 0–1 */
  start: number
  end: number
  /** Start of the next beat (1 for the last): the window where this beat owns text and camera drift */
  next: number
}

export const beats: PlacedBeat[] = placed.map((b, i) => ({
  ...b,
  start: b.startVh / totalVh,
  end: b.endVh / totalVh,
  next: (placed[i + 1]?.startVh ?? totalVh) / totalVh,
}))

/** Progress at fraction t through beat n (1-based, numbered as in the reference doc) */
export function beatAt(n: number, t = 0): number {
  const b = beats[n - 1]
  return b.start + (b.end - b.start) * t
}

/** Index of the latest beat that has started at progress p */
export function beatIndexAt(p: number): number {
  let i = 0
  while (i < beats.length - 1 && p >= beats[i + 1].start) i++
  return i
}

/** Contiguous act windows: each act runs from its first beat to the next act's first beat */
export const actRanges = ([0, 1, 2, 3] as const).map((act) => {
  const first = beats.findIndex((b) => b.act === act)
  const nextFirst = beats.findIndex((b) => b.act === act + 1)
  return { start: beats[first].start, end: nextFirst < 0 ? 1 : beats[nextFirst].start, first }
})

/** Nav targets: a little into each act's opening beat, once its title has faded in */
export const actNavTargets = actRanges.map((r) => beatAt(r.first + 1, 0.2))

/** Hold beats in scroll order: [0] births the black sun (beat 5), [1] is the Shore's "remember" (beat 12) */
export const holdBeats = beats.filter((b) => b.hold)
export const holdBeat = holdBeats[0]

/** Progress where a hold beat's window closes; its quiet fallback fires from here on */
export function holdEnd(b: PlacedBeat): number {
  return beatAt(beats.indexOf(b) + 1, b.hold?.until ?? 1)
}
