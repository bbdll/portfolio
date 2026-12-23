# Creature motion — approved design ref (advisory; creature-roster-visuals-approved.md, summon-reveal-vfx-approved.md and GDD §14.9 win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to Controllers/AquariumController.luau, UI/CreatureStage.luau, RevealController, Util/AquariumLod.luau. L = torso length. Proposed values are marked.

## Technique
- Models are bone-free (single mesh + optional Glow mesh) or block placeholders, anchored and pooled by creature ID + Huge.
- One client clock; motion = anchor × local pose, applied with Model:PivotTo. Cache rest offsets once. Whole-body bob, pitch, yaw, roll; squash through model scale within 0.94–1.06 (D5) where the beat needs it, otherwise a small dip. Placeholder fins may hinge only in the hero reveal.
- No per-creature tweens, AnimationControllers, physics or constraints. Restore rest pose, glow and visibility on release.

## Families (P)
| Family / IDs | Idle bob (% L) / angle | Swim ellipse radii (studs) / period / yaw cap | Reveal flourish |
|---|---|---|---|
| Fish 101 104 107 110 201 206 208 301 304 901 902 | 3% / 7° yaw | 0.42 / 0.18, 3.4 s, 14° | 9° bank |
| Amphibians 102 103 105 108 202 | 3% / 6° rock | 0.28 / 0.16, 4.2 s, 10° | 6° nose-up peek |
| Turtles 106 306 | 2% / 4° roll | 0.24 / 0.12, 5 s, 8° | 5° shell tilt |
| Eels/serpents 109 204 309 903 | 2% / 8° yaw | 0.40 / 0.20, 4.6 s, 12° | 8° sweep |
| Rays 203 209 | 3% / 8° roll | 0.40 / 0.22, 4.8 s, 12° | 7° bank |
| Whales 210 308 310 | 3% / 5° pitch | 0.26 / 0.14, 6 s, 7° | 5° lift |
| Crab 205 | 1% / 4° sway | 0.28 / 0, 4 s, 4° | 5° lean |
| Jelly 207 | 4% / 3° pitch | 0.18 / 0.12, 4.8 s, 6° | dip 0.03 L |
| Squid 305 | 3% / 5° roll | 0.25 / 0.16, 4.2 s, 9° | 6° twist |
| Seal 303 | 2% / 5° rock | 0.30 / 0.15, 4 s, 10° | 5° head lift |
| Puffer 302 | 3% / 4° pitch | 0.20 / 0.13, 4.5 s, 7° | dip 0.02 L |
| Narwhal 307 | 2% / 6° pitch | 0.32 / 0.15, 5 s, 9° | 6° lift |
Idle periods and signature beats stay as in D5. Offset phase by slot. Combined bob ≤ 0.05 L, roll ≤ 8°. Swim speed ≤ about 0.8 studs/s.
Tank space: the code slot grid (6 columns × 3.2 studs) is wider than the 8-stud tank, so use the D15 display poses. Until those exist, tank drift ≤ 0.05 studs; clamp swept bounds inside the slot with 0.15-stud padding.

## Rarity scaling and splash-out (ms from final splash; rise/card fixed by D7)
| Rarity | Amplitude × | Swim period × | Rise / card | Rise height | Flourish after card |
|---|---|---|---|---|---|
| Common | 1.00 | 1.00 | 400 / 620 | 0.26 L | 180 ms |
| Uncommon | 0.95 | 1.05 | 450 / 700 | 0.24 L | 200 ms |
| Rare | 0.90 | 1.10 | 600 / 960 | 0.21 L | 240 ms |
| Epic | 0.85 | 1.15 | 750 / 1250 | 0.18 L | 280 ms |
| Legendary | 0.80 | 1.20 | 950 / 1550 | 0.16 L | 330 ms |
| Mythic | 0.75 | 1.25 | 1150 / 2000 | 0.14 L | 380 ms |
| Secret | 0.70 | 1.30 | 1500 / 2520 | 0.12 L | 420 ms |
Rise: 80% Quad Out to peak (≤ 0.08 studs overshoot), 20% Sine InOut settle; starts hidden in the splash; mutation/Shiny add-ons about two thirds into the rise; hold to the card. Flourish: one Sine InOut family move on the live preview or once on tank placement; the static card uses the held pose; never replay on pool reuse.

## Signature beats (D5, cycle ms)
101 quick bob → nose dip 1150 · 102 slow rock → peek 1500 · 103 squash → lean toward bubble 1800 · 104 yaw → side hold 1300 · 105 roll → gill hold 1650 · 106 bob → shell notch tilt 2100 · 107 tail sway → scale glint 1950 · 108 crouch → spark lift 2300 · 109 drift → edge pulse 2650 · 110 pitch → crown lift 2950
201 bob → profile hold 1350 · 202 tilt → bulb pulse 1600 · 203 hover → roll 1850 · 204 yaw → seam flex 2000 · 205 sway → claw stop 1700 · 206 sway → spot hold 1550 · 207 compress → rebound 2200 · 208 tip → antler hold 2400 · 209 roll → inlay hold 2700 · 210 rise → wrap shift 3200
301 pitch → facet glint 1200 · 302 bob → inflate 1750 · 303 rock → whisker peek 1800 · 304 roll → scale glint 1450 · 305 pulse → band glint 1950 · 306 sway → shell tilt 2150 · 307 pitch → profile hold 2350 · 308 heave → berg lift 2550 · 309 bank → trim dim 2750 · 310 heave → heart pulse 3400
901 bank → fan profile 1900 · 902 glide → fin bank 2100 · 903 sway → collar hold 2800
Glints turn existing accents into view; pulses use existing trim only; never hide both eyes.

## Variants and reduced motion
Huge ×2: same caps, periods and angles; framing pulled back. Shiny ≤ 6 sparks. Mutations reuse one accent beat; no extra motion stack. Reduced Flashes or Screen Shake 0: halve bob, bank and rise; static accents; no flourish.

## Performance
< 80 studs: reveal hero every frame; near tanks ≤ 30 Hz (P). 80–200 studs: 4 Hz. > 200: hidden. Stagger slots, share phase samples, skip unchanged poses. Targets: ≤ 120 pivots per frame, ≤ 1 ms motion CPU; freeze far poses first. Low-end: about 15 Hz nearby, no fin or glow updates. Test 8 tanks × 30 with Huge and reveals: 60 / ≥ 30 FPS, ≤ 900 MB.
