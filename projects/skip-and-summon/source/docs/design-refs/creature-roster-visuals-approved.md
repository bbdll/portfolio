# Creature roster visuals — approved design ref (Grok review of the dot output, 2026-12-15)
Advisory; creature spec and GDD §3 win. For generator and art review. Grades are proposals until checked on renders.

## Spec anchors
Lengths L (torso, attachments excluded): Common 3, Uncommon 3.75, Rare 4.5, Epic 5.75, Legendary 7, Mythic 9, Secret 12; Huge ×2. Triangles ≤ 3,000 Common–Epic, ≤ 6,000 Legendary–Secret incl. Glow; live ≤ 1,500 each. Slots Body, Belly, Fin, Accent, Eye, Glow. Opaque meshes; Glow only on thin trims, bulbs, sparks, heart. Thunderbelly Toad is Legendary, L 7.

## Shape language per rarity
- Common: 0–1 small signature, 0–1 trim row; one compact mass + one limb family; broad eyes.
- Uncommon: +1 clear add-on, 1 trim row; lean or wider stance; no second competing accent.
- Rare: one signature repeated ×3, 1–2 trim rows; repeat direction readable, gaps kept.
- Epic: signature + raised surface layer, 2 trim rows; thicker body, shell or bell.
- Legendary: one big directional add-on, 2–3 quiet rows; wider base under a vertical or forward step.
- Mythic: broken edge or large body pattern, ≤ 2 trim groups; negative space, directional wings/folds.
- Secret: one sculptural focal system, 0–2 broad trims; low/wide or arched; no micro detail.

## Proof gate
64 px black silhouette, front and 3/4 at equal height (rays also top 3/4); then flat colour: signature ≥ 4 px, eyes ≥ 3 px. Check in reveal card, tank behind glass on phone, and Huge through the open roof. Compare first: 103 bubble vs 108 crown; 106 lily disc vs 306 crystal wedges; 204 bark steps vs 109 S-curve vs 309 ribbon folds vs 903 hook; 203 straight wings vs 209 double notches; 210 mist wrap vs 308 iceberg vs 310 chest gap; 104 stripe fins vs 206 long snout.

## Colour rules
- Bodies from lake palettes: Pebble greens/oranges/pale blue (#6CCB4A, #3FB6D9); Mistwood greys/greens/bark (#3F6B4A, #6B5544, lantern #FFD27A); Glacier whites/ice blues (#E8F1F8, #9FD3EE, aurora #6CF0C2 / #F08CD8).
- Value gap ≥ 20/100 vs lake water/ground; darker Fin bases on Pebble and Glacier, lighter rim on Mistwood #1F4A55. Eye vs face ≥ 3:1. Pale Accent parts get a Fin-colour base.
- Rarity colour: one small mark, ≤ 5% of projected area, never body panels for Legendary gold or Mythic red. If Accent carries the signature, skip rarity studs; label and border carry the tier.
- Keep spec overrides: 103 bubble and 105 gills #E8F1F8; 108 Belly #6B5544, sparks Glow #FFD27A; 209 inlays #E8F1F8; 308 Body #1A1423, Belly #E8F1F8, iceberg #9FD3EE; 310 heart Glow #6CF0C2.

## Variants and mutations
- Shiny: alternate Body/Belly/Fin/Accent palette (may change override hexes); sparkle trail ≤ 6 sparks; Eye and Glow unchanged.
- Huge: ×2 about the torso pivot, re-project UVs.
- Glowing: thin soft emissive rim, no full-body Neon. Golden: gold material, Belly value split kept. Frosted: pale tint on trims + sparse flakes. Crystal: opaque flat facets with alternating values. Rainbow: slow hue drift on one band. Shadow: black body, purple rim; keep a silhouette rim on dark water. Celestial: thin halo trim or short star burst. Blood: dull red glow on thin trim only. Festive: small steady ornament lights, no flashing.
- Two mutation slots + Shiny + Huge stack: one overlay drives the body, others show on trims; both mutation names stay on the card. ≤ 1 emissive signature and 1 burst/trail per catch. Proposal: overlay FX on nearest 6 creatures; distant idles static.

## Idle personality (cycle ms; bob ≤ 0.05 L, roll ≤ 8°, squash 0.94–1.06; rig-free)
101 Mossback Minnow: quick bob → nose dip (1150) · 102 Puddle Newt: slow rock → peek (1500) · 103 Bubble Toad: squash → lean toward bubble (1800)
104 Reedsnap Pike: yaw → side hold (1300) · 105 Dewfin Axolotl: roll → gill hold (1650) · 106 Lilyshell Turtle: bob → shell notch tilt (2100)
107 Pondlight Koi: tail sway → scale glint (1950) · 108 Thunderbelly Toad: crouch → spark lift (2300) · 109 Willowisp Serpent: drift → edge pulse (2650)
110 Mudcrown: pitch → crown lift (2950) · 201 Fogfin Perch: bob → profile hold (1350) · 202 Lantern Tadpole: tilt → bulb pulse (1600)
203 Mistray: hover → roll (1850) · 204 Hollow Eel: yaw → seam flex (2000) · 205 Barkclaw Crab: sway → claw stop (1700)
206 Glimmer Gar: sway → spot hold (1550) · 207 Hush Jelly: compress → rebound (2200) · 208 Stagfin Sturgeon: tip → antler hold (2400)
209 Moonveil Manta: roll → inlay hold (2700) · 210 The Fogwarden: rise → wrap shift (3200) · 301 Icicle Smelt: pitch → facet glint (1200)
302 Snowball Puffer: bob → inflate (1750) · 303 Rime Seal: rock → whisker peek (1800) · 304 Glint Char: roll → scale glint (1450)
305 Aurora Squid: pulse → band glint (1950) · 306 Shardshell Turtle: sway → shell tilt (2150) · 307 Prism Narwhal: pitch → profile hold (2350)
308 Bergback Orca: heave → berg lift (2550) · 309 Borealis Wyrm: bank → trim dim (2750) · 310 Hoarfrost Titan: heave → heart pulse (3400)
901 Crimson Koi: bank → fan profile (1900) · 902 Bloodfin Shark: glide → fin bank (2100) · 903 Eclipse Serpent: sway → collar hold (2800)

## Five weakest designs and fixes
- 201 Fogfin Perch: grey body + misty fins can read as 101 or fade → deeper belly (~0.48 L high); forward-stepped slate fin with pale tip.
- 203 Mistray: fog trail may vanish; wings can look like 209 → straight wings, no notches; central opaque fog slab ~0.30 L with dark root.
- 204 Hollow Eel: "bark texture" not available (flat colours) → 2–3 oblique stepped back blocks; Body #6B5544, dark seam bands, low straight stance.
- 301 Icicle Smelt: "clear" conflicts with opaque; pale needle blends with ice water → opaque pale facets, downward point, underside #7FBDE0, dark eye.
- 304 Glint Char: mirror scales won't read at 64 px on a plain fish block → taller wedge body, three raised alternating light/dark plates, blunt chin.

## Blood Moon event creatures (proposals)
- 901 Crimson Koi (Epic): deep kite body, fan tail, raised plate row; lake-palette body with dark plum Fin; red only as thin plate-edge trim.
- 902 Bloodfin Shark (Legendary): blunt arrowhead, split swept dorsal; dark plum/grey body, red only on thin fin edges.
- 903 Eclipse Serpent (Mythic): tight hooked body, pale inner collar; body #343041, collar #E3BDC8.
No gore or exposed teeth; red areas stay small.

## Open decisions
Moonveil Manta: L 9 = wingtip span. LOD: compare source and ≤ 1,500-tri live silhouettes side by side. Confirm grades on silhouette sheets.
