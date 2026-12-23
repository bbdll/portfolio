# Shadow Slave Experience — Design

Fan tribute scroll WebGL journey. Inspired by Santioni Spirits’ immersive structure, original in story beat, palette, and assets.

**Arc:** First Nightmare → Shadow Core → Awakening → Forgotten Shore

## Palette

| Token | Hex | Use |
|---|---|---|
| `--void` | `#050506` | Nightmare base |
| `--bone` | `#C8BBA8` | Cold highlight / type |
| `--teal-ghost` | `#1A3A3C` | Nightmare fill |
| `--shadow-sun` | `#0A0A0C` + rim `#6E7A8A` | Transparent black sun |
| `--rim-crimson` | `#8B1A1A` | Awakening rim |
| `--shore-sky` | `#6A6A6E` | Grey Shore sky |
| `--shore-earth` | `#0D0D0F` | Black earth |
| `--coral-sea` | `#8C1C22` | Crimson coral sea |

Avoid: purple gradients, cream+terracotta, Inter/Roboto/system stacks.

## Typography

- Display: **Cormorant Garamond** (Google Fonts) — elegant, not default UI
- UI / cues: **IBM Plex Mono** — sparse captions, audio markers

## Four acts

1. **Nightmare** — confined volume fog, low teal ambient, bone typography “Are you ready to dream?”
2. **Shadow Core** — hold interaction births transparent black sun; scrub-linked scale. The ink (beat 4-5) and the portal's matte (beat 7, once it fills the frame) stay opaque but carry a slow steel haze (#232A31 in #050506), so they read as a dark volume rather than dead black. Beats 5-9 share one ambience over it (`src/scenes/coreAmbience.ts`): a volumetric haze heaviest low (steel #262C33, oxblood-grey #3A2224 after the Awaken cut), a halo of rim light with faint rays around the black sun (steel, crimson once the rim turns; it rides the portal's edge out), and on beat 5 three chains with a glint sliding down each and sparse dust and embers. Nothing lands on the disc, so the sun stays black (luma ~6 inside it). Hidden before beat 5 and from beat 10. Brightness target for beats 4-9: mean frame luma ~18-25 of 255
3. **Awakening** — monochrome dissolve; crimson rim light climbs
4. **Shore** — NotEpic's horned Sunny in pale fog over a crimson sea; the fog is the grey sky (~40% of the frame). Coral is procedural (six rows of branching corals and lace sea fans, scattered in depth from the horizon to the near sea, thicker at the pillars, far rows sunk into the haze; darker cores, lighter rims, a value per coral, #270002–#8C1C22, dark until the punch, each swaying on its own phase), with haze, tentacle silhouettes and spores; second hold, then the coral punch. Then the expanse (beat 15) and the coda's light on black (beat 16)

## Chrome on the Shore

On beats 12-14 the header band clears so the sky runs to the top edge; the act and sound buttons keep their own fill. A soft full-width band along the top edge (void at ~0.5 behind the brand, fading to nothing ~4.5rem below the header) holds the brand at >= 4.5:1 over the palest fog (measured 5.6:1 at 1440x900 and 1440x780). No local scrim behind the brand: it read as a dark blob on the pale sky.

## Loader and caption panels

- **Loader:** the wordmark over a thin IBM Plex Mono box ("Spell loading", a fake count; the box's bottom edge is the bar, scaleX only). It waits for the fonts, the act-0 plates (through their load-in) and a full shader compile, at most ~6 s, then fades while the beat 1 lockup rises in under it. Scroll is locked with the gutter reserved, so the unlock shifts nothing. No click-to-enter. Reduced motion: no count or bar, a 0.2 s fade.
- **Caption panels:** beats 2-3 frame their line in the same thin mono box (void fill 0.78, so bone type stays >= 4.5:1 over any plate); beats 2, 3, 9 and 14 open their caption with a clip-path wipe scrubbed by the beat (left to right, up a crimson edge, a slanted sweep). Beat 14's three tilted strips wipe from the edges to the cut line down the middle, part under the CUT drag, and recoil when the cut fires. Reduced motion: open at once, and the strips never cut.
- **Spell HUD:** one mono panel top left (header + 1.25rem, the beat text's 8vw column; phones 1.25rem), same box as the beat 2-3 captions, uppercase in CSS, sentence case in the DOM, left edge in the act accent (bone / #6E7A8A / crimson / coral). Cues are `spell` in `src/data/beats.ts`, 1-3 per beat, on local beat progress; only novel Spell lines carry [brackets]. A forward cue waits 0.22 s (a fast scroll types nothing), jolts the panel sideways for two frames (transform only), then types at 34 chars/s (2.4 s cap) behind a 3-glyph scramble; a hidden ghost of the full line fixes the box size. Back into a cue, or into one already typed: the whole line at once. Spell lines live in the HUD, not the captions (beats 13 and 15 lost theirs); the coda kicker keeps the wake-up line and the HUD adds the appraisal. Beat 5's line waits for the hold. A polite live region speaks each line once. Reduced motion: whole lines, no caret, opacity only.
- **Breath:** scroll energy from the signal bus faintly darkens the frame edges and lifts the grain, inside the existing overlay pass (no second composite). Static under reduced motion.

## Cinematics

- **Camera path:** one table in `src/data/cameraPath.ts`, two or three keys per beat (push, pan, roll, fov), each segment eased (sine.inOut in a beat, power2.inOut on a handoff) and sampled from the scrubbed progress, so it retraces exactly when scrolled back. Push-ins on hero beats (3 eye, 6-7 sun, 10 throne), lateral dollies across wide plates (2 cave, 11 valley, 13 sea), a crane up beat 9, roll of 2.4 degrees at most and only on tense beats (3, 8, 14), a pull-back into 15. Hard changes of framing sit under an act cut's black. Reduced motion: at rest.
- **Lens:** the plates are screen-space quads, so the path moves them through one 2D lens (`src/core/lens.ts`) that every `layerMaterial` maps through and the 3D projection is premultiplied by. Push is raised to cover the roll's corners and pan is clamped to what the push leaves, so no plate edge shows. Pointer look, wheel nod and depth parallax add on top. The overlay pass and the DOM stay outside it.
- **Act cuts** (`src/ui/actCuts.ts`): the bars ease in to a letterbox tease (16% of the way, over ~26 vh), slam shut (~10 vh, power2.in), hold 3 vh of black either side of the boundary, snap open (~10 vh, power2.out) and release the tease (~22 vh). Near-black (luma < 10) lasts ~0.1 screen per cut. Nightmare to Core: top and bottom bars, card "II". Core to Awaken: side doors close in on the sun's portal, card "III". Awaken to Shore: bars, card "IV". Shore to coda: bars through black that reopen only to a 2.39:1 letterbox the coda keeps, no card. Nightmare is act I; the marks are roman numerals so no card repeats the next display title. The card is Cormorant, bone, tracked, alone on the black, over a thin bone rule that draws out from the centre as the black lands. Everything that swaps at a cut (particle sets, haze tint, the Shore replacing the valley, the expanse handing to the coda, the Awakening reframe) sits inside the ±3 vh of full black (`CUT_BLACK`). A beat that starts before a cut (beat 8 overlaps beat 7) keeps its type hidden until the cut. The incoming beat's type waits under the black and the card, and its typeset entrance plays as they lift. The cuts only darken, so they spend no flash. The layer sits over the canvas and under the type and chrome. Reduced motion: the bars never travel; the black and the card crossfade, and the coda letterbox appears under the black.
- **Atmosphere** (`src/scenes/atmosphere.ts`): three depth layers per act (far, mid, near), one `Points` each. Nightmare ash, Core steel motes, Awakening embers (crimson edges, bone #D8CDBC cores), Shore spray with dark ash flecks. Bone #D8CDBC is the brightest core; a few hero motes per layer (1.2% far, 3.5% mid/near, none among the dark flecks) are 1.6x larger and burn #E6DCCB. Nearer layers slide further with the scroll and against the pointer (`PARALLAX`). Bus velocity streaks the sprites vertically, scroll energy speeds the drift, and both settle when idle. Each act's layers swap under the cut black. ~2.3k points built on desktop (about 600 draw at once), a third on a coarse pointer. Not built under reduced motion.
- **Hero reveals:** beat 1 rises out of the void after the loader (3 s, the one timed move): the plate climbs and lifts from black while the chains and smoke swing harder and settle, and the lockup lands at 0.8 s. Beat 10 comes up from the dark (30% light) as the push begins, then a band of bone light sweeps up the figure, catching the mane and the silhouette's rim, while the embers thicken. Beat 16 opens letterboxed on the blurred pillar and pans left across the duel to the two faces. The kicker and credit come first, and "You still are." lands last, after the pan settles. Beats 10 and 16 are scrolled. Reduced motion: no sweep or pan, the settled frames.

## Interactions

| Cue | Gesture | Act |
|---|---|---|
| `hold-shadow` | Hold pointer or Space/Enter 1.2s | Core (beat 5) |
| `hold-remember` | Hold pointer or Space/Enter | Shore (beat 12), triggers the punch |
| `scroll-scrub` | Scroll progress 0–1 | All |
| Audio | `public/audio/04-shore.mp3` | Single looping site-wide track |

## Audio sync

One soundtrack loops for the whole scroll (`src/data/audioCues.ts` → `soundtrack.src`). It does not seek or switch with scroll; the footer `#cue-label` only reflects the current act title from `actRanges`.

- First **Sound on** (user gesture) starts the track from the beginning; later toggles resume the same playhead.
- **Sound off** pauses after a ~0.6s volume fade (instant under `prefers-reduced-motion`).
- Tab hidden pauses; visible resumes only if sound is still on.

## Copyright

- Personal, non-commercial fan project. Fan art and official art are allowed (Yiğit's decision, 25 Nov 2026), and so are verbatim novel quotes (Spell lines in [brackets] only when they are Spell lines).
- Every shipped artwork is credited in `public/art/CREDITS.md` (artist, source link, what was changed).
- Credits: “Unofficial fan experience — Shadow Slave © Guiltythree / Webnovel”

## Art plates

- **One artist: NotEpic** (X @Logicsterrr). No other artist's work ships; AI-generated imagery is never the art (procedural shader work fills gaps, like the Shore coral).
- Placement: beat 1 title backdrop (b01 chained Sunny, height-fit right of the title, alive in-shader), 2 cave, 3 beast (the crimson glint sits on its eye), 6 core fragment, 8 serpent coiled round the black sun, 9 red-sun fragment (lower half only; its painted sun would compete with ours), 10 throne hero, 11 valley, 12–14 Shore, 15 expanse, 16 coda.
- Textures: WebP, 4096 px long side on desktop, the `-2k` (2048) files on a coarse pointer, a small 1x screen or a GPU capped below 4096. sRGB, mipmapped, anisotropy capped at 8, decoded off-thread (ImageBitmap). Loaded by act: the current act now, the next when idle; acts two away are freed.
- Grade in-shader to the act palette (Nightmare teal → Core steel → Awakening crimson/grey → Shore crimson/grey → expanse cool neutral); every ramp starts at #050506 so plate blacks sit in the scene.
- Alive: 2.5D parallax (pointer + scroll, damped; `PARALLAX` in `src/core/signals.ts`: far / mid / near ≈ 23 / 40 / 58 px total travel at 1440 wide, the world sliding against the pointer; single paintings shear so their bottom rides nearer than their top), fog flow, sea ripple, mane/cloak/hair sway, light flicker, star twinkle, motes; beats hand over with noise-masked dissolves, the camera path's moves and the act cuts (see Cinematics). Reduced motion keeps the dissolves and drops all displacement, parallax, flicker and motes.
- Art-led beats use a real art plate as the main image, split into 2.5D layers (background / figure / foreground) with parallax and light shader motion. Procedural work is for overlays (fog, glow, embers, tentacles, cracks, the sun, coral), not for redrawing a painted subject.
- `src/data/artPlates.ts` is the single manifest for plate folders, file names and per-image geometry (crops, anchors, horizon). Scenes never hardcode plate numbers; swapping an image is a `dir` change (plus crop numbers if the geometry changes).
- A plate that finishes decoding while on screen (an act-nav jump outrunning it) ramps in over 0.9 s instead of popping, the layered sets (throne, Shore) included; the act-nav buttons start their act's decode on hover or focus. Plates stay hidden and zero-cost outside their beat range; palette tokens above still govern every overlay and grade.

## Skill map

| Skill | Applied to |
|---|---|
| threejs-fundamentals / lighting / postprocessing | Scene, fog, lights, bloom-ish emissive |
| threejs-animation / geometry / interaction | Holds, art-plate layers, overlays |
| gsap-core / gsap-scrolltrigger | Scroll scrub timeline |
| gsap-scrolltrigger-storytelling | Act beats |
| threejs-webgl / web3d-integration-patterns | Canvas + DOM overlay |
| 3d-sky-background | Shore sky dome |
| design-taste-frontend / frontend-design / brand | Chrome, type, anti-slop |
| animate / animation-vocabulary | Motion intent |
| emil-design-eng / review-animations | Cuts and card: transform and opacity only, reduced-motion crossfade |
