# MANIFEST: Skip and Summon art assets (Grok, 2026-12-15, UTC+3; updated for model remake v2)

Generated with Grok only (no paid runs) from the Astra deliverables. The originals in `astra-hub/out/` and `astra-creatures/out/` are unchanged.
Blender used: 5.2.2 LTS at `/Applications/Blender.app/Contents/MacOS/Blender`. Units: 1 Roblox stud = 0.28 m. All FBX files are mesh-only, triangulated, +Y up, -Z forward (nose/front toward -Z), object scale 1, true-size vertices in metres.

## Roblox import notes (all assets)
- Import each FBX with the 3D Importer as **MeshPart(s)** at **scale 1** (sizes are already correct at 0.28 m per stud). Hub parts keep their authored positions relative to each other.
- Pivot: creature origin = torso bottom-centre (attachments may extend below it). Hub part origins = each part bottom-centre.
- Colours: flat colour per material slot, slot named by role (Body, Belly, Fin, Accent, Eye, Glow, Rarity; hub roles Stone, StoneRim, Water, Glow, Wood, Trim, Letter, Outline, Basin). If the importer does not carry the FBX slot colours over, assign them from the hex values below (MeshPart.Color only if a part is split per slot; otherwise a SurfaceAppearance per part is not needed for flat Plastic). `Glow` slots are meant for Roblox **Neon** (thin trims, bulbs, sparks, heart, eye glow).
- Stud look: apply the approved stud MaterialVariant; UVs (`StudUV`) are box-projected at 1 tile per stud.
- Creature Glow parts are separate meshes named `<id>_<slug>_Glow` and share the creature origin.
- `Rarity` slot = small rarity-colour studs (accent only). The Secret tier colour #1A1423 is not used for studs (it reads as holes); label and border carry Secret.
- Shiny and Huge are generator parameters (`shiny`, `huge` in the preset JSON), not separate exports. Huge = x2 about the torso pivot.

## Hub landmark
Generator: `hub/src/landmark_gen.py` (v3 brightened; the original generator is not stored here), a copy of the Astra output with 2 fixes: Eevee engine selection that works on Blender 5.x, and `apply_scale_options="FBX_SCALE_UNITS"` on FBX export. Command:

`/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python hub/landmark_gen.py -- --title "Skip and Summon" --out hub/export --preview`

| File | Contents | Triangles | Size (studs, X x Z x Y) |
|---|---|---:|---|
| `hub/export/hub_landmark.fbx` (241,164 B) | 12 named meshes | 7,912 | 39.6 x 27.96 x 50.55 |
| `hub/export/hub_landmark.blend` (230,101 B) | Blender source | - | - |
| `hub/export/hub_landmark_512.png` (306,356 B) | 512x512 icon preview | - | - |
| `hub/export/hub_landmark_1920.png` (2,029,213 B) | 1920x1080 thumbnail preview | - | - |

| Part | Triangles | Materials (hex) | Part size X/Z/Y studs | Pivot |
|---|---:|---|---|---|
| Basin | 1440 | Basin #5C6B7A, StoneRim #A9B6C8, Stone #6F7F95 | 39.6 x 20.4 x 5.38 | bottom centre |
| Eye | 560 | Water #E9F8FF, Trim #F2B33D, Outline #1A1423 | 12.0 x 2.54 x 9.9 | bottom centre |
| EyeGlow | 252 | Glow #5CEBFF | 13.0 x 1.46 x 10.9 | bottom centre |
| Posts | 720 | Wood #B07A45, Basin #5C6B7A, StoneRim #A9B6C8, Stone #6F7F95 | 30.0 x 3.96 x 16.3 | bottom centre |
| RingArch1 | 668 | Water #E9F8FF, Glow #5CEBFF | 10.85 x 4.29 x 22.14 | bottom centre |
| RingArch2 | 668 | Water #E9F8FF, Glow #5CEBFF | 13.54 x 4.69 x 30.94 | bottom centre |
| RingArch3 | 728 | Water #E9F8FF, Glow #5CEBFF | 24.13 x 5.69 x 38.08 | bottom centre |
| Stone | 188 | Disc #FFC64D, DiscRim #E8962E (v3, was Stone/StoneRim) | 23.3 x 12.64 x 9.61 | bottom centre |
| TitleBoard | 420 | Basin #5C6B7A, Wood #B07A45, Stone #6F7F95 | 30.0 x 3.07 x 14.65 | bottom centre |
| TitleLetters | 996 | Letter #FFE066, Trim #F2B33D | 21.85 x 1.5 x 11.05 | bottom centre |
| TitleOutline | 552 | Outline #1A1423 | 22.45 x 0.47 x 11.65 | bottom centre |
| Trims | 720 | Wood #B07A45 | 28.9 x 0.57 x 14.34 | bottom centre |

Hub checks: 12 parts, 7,912 tris (limit 20,000; largest part 1,440), all 12 object scales 1 with true-size vertices, 0 n-gons, 0 loose verts, 0 non-manifold edges, outward normals, pivots at bottom centre, UVs 1 per stud. Title "Skip and Summon" wraps to "SKIP AND" / "SUMMON". Both preview PNGs written.

## Fix pass v3 (Grok only, 2026-12-15 ~19:10 UTC+3)
- 210 Fogwarden: the vertical ward ring behind the crown is replaced by a horizontal glowing mist halo floating just above the crown, tied to the crown by four short stems with beads. 3736 -> 3950 tris.
- `ice_cliff_segment`: rebuilt as a stepped ice cliff wall (strata ledges, snow caps, icicles, snow drifts at the foot), 12 studs wide with flat identical end faces so segments tile side by side.
- `shrine_mistwood`: rebuilt as a small shrine: stepped stone base, two carved wooden posts, lantern niche with a glowing lantern (`_Glow`), tiered mossy roof with upturned eave tips. `mist_stone` keeps the old stone builder. Budget for shrine pieces raised to 2,500.
- Hub landmark: brightened from the original (`hub/src/landmark_gen.py`): top disc now warm gold (Disc #FFC64D, rim DiscRim #E8962E) instead of grey; glow accents brighter cyan (Glow #5CEBFF instead of #5CEBFF). Same geometry, footprint 39.6 x 27.96 studs, same 12 part names, 7,912 tris. Chosen over the original and over the duller Astra regeneration. Previous landmark kept in `_old/hub/`. Comparison: `sheets/hub_before_after.png` (left original, right bright).
- Checks re-run on all 33 creatures, 73 env pieces and the hub: budgets, scale 1, clean manifold meshes, outward volumes, UVs, <= 6 slots per mesh.

## Model remake v2 (2026-12-15, ~18:50 UTC+3)
Yiğit found the creature models and the map's block-part modelling weak. One gpt-6.3-astra (high) run rewrote the creature generator and added an environment-kit generator, both parametric and sharing `common_mesh.py`. Grok ran Blender 5.2.2 headless, checked every FBX, and added the map-v2 prop variants.
Previous creatures (FBX + PNG) and their old generator/params are kept in `_old/`. The hub landmark in `hub/` was the unchanged original in v2 (the regenerated one came out duller); in v3 it was brightened, see "Fix pass v3" above.
Nothing here has been uploaded to Roblox.

Conventions (unchanged): 1 stud = 0.28 m; mesh-only FBX, triangulated, +Y up, -Z forward; object scale 1; flat colour per material slot named by role; box-projected `StudUV` at 1 tile per stud. Creature pivot = torso bottom-centre; env pivot = bottom centre of the footprint (origin on the ground).

Sheets: `sheets/creatures_before_512.png`, `sheets/creatures_after_512.png`, `sheets/creatures_before_after_64.png` (64 px tiles at 4x), `sheets/env_kit.png`.
Per-piece previews: `creatures/<id>_<slug>.png`, `env/<name>.png` (512x512).

## Creature redesign v3 (2026-12-15, ~20:50 UTC+3)
- Goal: Yiğit said every creature looked the same (same eyes). One gpt-6.3-astra (high) run rewrote the creature generator from the gore-v1 section 12 design language and the strong reference sheets (01, 02, 03, 05, 07, 08), keeping the chunky, bright, low-poly Roblox look. Style target added afterwards: the charm of Roblox "Steal An Egg" (chunky toy proportions, simple graphic faces, stud-textured plastic, neon only as accents), original designs only.
- Each creature now has its own silhouette, eye family and cute mouth. Each FBX also carries the true form as separate objects: `<id>_<slug>_TrueForm`, plus `_TrueForm_JawL`, `_TrueForm_JawR` and `_TrueForm_Teeth` where used. True-form mouths use Ichor #5B2A86 and IchorGlow #B44CFF, teeth are Teeth #FFF8EB (candy Rose/Mint on some). No red.
- IMPORT NOTE: the FBX stores the true-form objects visible. The client (GoreVfx) shows a _TrueForm descendant on reveal and restores its saved transparency afterwards, but nothing hides it before the first reveal. The game must set Transparency = 1 on every part whose name contains _TrueForm when a creature model is cloned, or the cute form shows the true form.
- Grok fixes after review: 205 Barkclaw Crab (chunkier blocky carapace, bigger eyes, bigger claw mouths), 306 Shardshell Turtle (longer lunge neck, bigger head and maw, taller true-form spines), 209 Moonveil Manta (veil lifts higher, bigger glowing eyes, bigger maw). The raw Astra generator is kept as `creatures/src/creature_gen.astra_v3.py`.
- Checks: all 33 pass (budgets counted over all objects including true form, scale 1, clean meshes, UVs, at most 6 slots per mesh).
- Previous v2 creatures, previews and generator: `_old/creatures_v2/`. True-form previews: `creatures/trueform_previews/<id>_<slug>_true.png`. Sheets: `sheets/creatures_v3_before_after.png`, `sheets/creatures_v3_cute_true_pairs.png`, `sheets/creatures_v3_silhouettes_64.png`.
- Slot colours in `common/shared/Config/CreatureModels.luau` synced to these materials.

## Creature polish v4 (2026-12-16)

Codex gpt-6.3-astra wrote the generator (`creatures/src/creature_gen.astra_v4.py`). Grok re-hued 6 palettes, added smooth shading (55 degree sharp edges, FBX normals export), and rendered true-form previews. The working generator is `creatures/src/creature_gen.py`. Notes are in `creatures/src/POLISH_v4.md`.

Cute forms use candy palettes. Each cute form has 2 or 3 second-look creepy details. True forms are stronger. Blush `#FF9EC7` and Teal `#2FD6C3` are on the meshes that use them. Ichor stays `#5B2A86` and IchorGlow stays `#B44CFF`. No v4 mesh has a Rarity slot.

v3 FBX, PNG, and true-form previews are in `_old/creatures_v3/`. Sheets: `sheets/creatures_v4_before_after.jpg`, `sheets/creatures_v4_cute_true_pairs.jpg`, `sheets/creatures_v4_silhouettes_64.png`. Uploaded model ids are still the v3 assets.

## True forms v5 (2026-12-17)

The true-form meshes were rebuilt. Cute object names match v4, and `<key>` plus `<key>_Glow` keep the same vertex counts, triangle counts, and material slots. True forms add Husk, Void `#0C091C`, and TealGlow `#2FD6C3`. Husk is `#283F49` on pond creatures, `#373451` on mist, `#304562` on frost, and `#3E2D4F` on the blood-moon three. Ichor stays `#5B2A86`. IchorGlow stays `#B44CFF`. Uploaded model ids are still the v3 assets.

v4 FBX, PNG, and true-form previews are in `_old/creatures_v4/`. Sheets: `sheets/creatures_true_v5_compare.jpg`, `sheets/creatures_true_v5_silhouettes_64.png`. Generator notes: `creatures/src/POLISH_true_v5.md`. Raw generator: `creatures/src/creature_gen.astra_true_v5.py`.

## Cute forms v6 (2026-12-17)

Cute meshes were rebuilt. True-form objects match the v5 FBX files: same names, vertices, triangles, material slots, and colours. Each mesh has at most 6 slots. Object scale is 1. Object and material names use only letters, digits, and underscores. Ichor, IchorGlow, Teal, and TealGlow are not red.

Uploaded model ids stay the v5 assets.

v5 FBX, PNG, and true-form previews are in `_old/creatures_v5/`. Sheets: `sheets/creatures_cute_v6_compare.jpg`, `sheets/creatures_cute_v6_silhouettes_64.png`. Generator notes: `creatures/src/POLISH_cute_v6.md`. Raw generator: `creatures/src/creature_gen.astra_cute_v6.py`.

Triangle counts below are the v6 generator totals. Imported meshes match those counts.

## Roblox-feel v7 (2026-12-17)

All 33 creatures were rebuilt in the Roblox-feel style: chunky toy-like forms, clean flat colour blocks and a readable silhouette at game distance. Both the cute form and the true-form reveal were redesigned. The work ran as seven Codex batches (b1 to b7), and every batch passed the Blender headless export and `verify.py`.

Triangle budgets are 5,000 for the smaller creatures and 6,000 for the larger ones. Every creature is within its limit. Each FBX has object scale 1.0 and at most 6 material slots, and the cute shell shows 0 leak pixels from all four sides.

The v6 FBX, PNG and true-form previews moved to `_old/creatures_v6/`. Sheets: `sheets/creatures_roblox_v7_cute.jpg`, `sheets/creatures_roblox_v7_true.jpg`. Generator notes: `creatures/src/POLISH_roblox_v7.md`. Raw generator: `creatures/src/creature_gen.astra_roblox_v7.py`, copied to `creatures/src/creature_gen.py`.

Uploaded model ids are still the v5 assets. `CreatureModels.luau` keeps the v5 ids until the Roblox upload is approved.

Triangle counts are in mesh order: base / `_Glow` / `_TrueForm` / `_TrueForm_Teeth`.

| # | Creature | Base | _Glow | _TrueForm | _TrueForm_Teeth | Total (limit) |
|---|---|---:|---:|---:|---:|---:|
| 101 | mossback minnow | 1502 | 364 | 1308 | 480 | 3654 (5000) |
| 102 | puddle newt | 2280 | 176 | 1496 | 768 | 4720 (5000) |
| 103 | bubble toad | 2597 | 391 | 1204 | 528 | 4720 (5000) |
| 104 | reedsnap pike | 1596 | 238 | 1249 | 408 | 3491 (5000) |
| 105 | dewfin axolotl | 2298 | 604 | 2070 | 720 | 5692 (6000) |
| 106 | lilyshell turtle | 2166 | 396 | 2126 | 852 | 5540 (6000) |
| 107 | pondlight koi | 2158 | 1128 | 1965 | 384 | 5635 (6000) |
| 108 | thunderbelly toad | 2192 | 606 | 2269 | 552 | 5619 (6000) |
| 109 | willowisp serpent | 1760 | 732 | 2815 | 300 | 5607 (6000) |
| 110 | mudcrown | 1806 | 692 | 2371 | 696 | 5565 (6000) |
| 201 | fogfin perch | 1626 | 438 | 1000 | 936 | 4000 (5000) |
| 202 | lantern tadpole | 1580 | 474 | 1349 | 384 | 3787 (5000) |
| 203 | mistray | 1648 | 284 | 1435 | 480 | 3847 (5000) |
| 204 | hollow eel | 1608 | 376 | 1583 | 432 | 3999 (5000) |
| 205 | barkclaw crab | 2398 | 232 | 2011 | 192 | 4833 (6000) |
| 206 | glimmer gar | 1608 | 820 | 1619 | 360 | 4407 (6000) |
| 207 | hush jelly | 1909 | 788 | 2568 | 432 | 5697 (6000) |
| 208 | stagfin sturgeon | 1925 | 808 | 2131 | 384 | 5248 (6000) |
| 209 | moonveil manta | 1620 | 694 | 2715 | 384 | 5413 (6000) |
| 210 | fogwarden | 1222 | 1254 | 2447 | 720 | 5643 (6000) |
| 301 | icicle smelt | 1402 | 392 | 1319 | 384 | 3497 (5000) |
| 302 | snowball puffer | 1652 | 458 | 2105 | 288 | 4503 (5000) |
| 303 | rime seal | 1456 | 306 | 1831 | 392 | 3985 (5000) |
| 304 | glint char | 1806 | 628 | 1679 | 512 | 4625 (5000) |
| 305 | aurora squid | 2432 | 748 | 2213 | 288 | 5681 (6000) |
| 306 | shardshell turtle | 2508 | 679 | 2099 | 264 | 5550 (6000) |
| 307 | prism narwhal | 1504 | 764 | 2031 | 336 | 4635 (6000) |
| 308 | bergback orca | 1790 | 940 | 1851 | 336 | 4917 (6000) |
| 309 | borealis wyrm | 1926 | 574 | 2276 | 768 | 5544 (6000) |
| 310 | hoarfrost titan | 1972 | 690 | 2589 | 432 | 5683 (6000) |
| 901 | crimson koi | 1656 | 792 | 2273 | 192 | 4913 (6000) |
| 902 | bloodfin shark | 1652 | 336 | 2116 | 984 | 5088 (6000) |
| 903 | eclipse serpent | 2014 | 380 | 2822 | 384 | 5600 (6000) |

## Creatures v6 (33)
Generator: `creatures/src/creature_gen.py` + `creatures/src/common_mesh.py`; params: `creatures/src/creatures.json` (one table for all 33); schema: `creatures/src/PARAMS.md`.

Command (in `creatures/src/`): `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python creature_gen.py -- --all creatures.json --out ../export --preview`

Checks on these FBX files: object names match the v5 files, true-form objects match the v5 meshes, object scale is 1, each mesh has at most 6 material slots, object and material names use only letters, digits, and underscores, and Ichor, IchorGlow, Teal, and TealGlow are not red. Triangle counts include the true-form meshes. Torso length is still the rarity length.

| # | Creature | Lake | Rarity | File | Triangles (limit) | Materials (hex) | Torso length | Pivot |
|---|---|---|---|---|---|---|---|---|
| 101 | mossback minnow | Pebble Pond | Common | `creatures/101_mossback_minnow.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2708 (2850) | Accent #75E940, Belly #FFF4BB, Blush #FF9EC7, Body #A8F679, Eye #42517E, Fin #35C993, Husk #283F49, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 102 | puddle newt | Pebble Pond | Common | `creatures/102_puddle_newt.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2676 (2850) | Belly #FFE7AA, Blush #FF9EC7, Body #FFB75D, Eye #844668, Fin #FF7564, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 103 | bubble toad | Pebble Pond | Uncommon | `creatures/103_bubble_toad.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2534 (2850) | Accent #8FDFFF, Belly #FFF4B0, Blush #FF9EC7, Body #77EDB7, Eye #3971A1, Fin #35C5AC, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 104 | reedsnap pike | Pebble Pond | Uncommon | `creatures/104_reedsnap_pike.fbx` (`_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2144 (2850) | Belly #FFF2AB, Blush #FF9EC7, Body #C7F875, Eye #302249, Fin #31CDA9, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Shine #FFFEF4, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 105 | dewfin axolotl | Pebble Pond | Rare | `creatures/105_dewfin_axolotl.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2798 (2850) | Belly #FFF1BC, Blush #FF9EC7, Body #97E5FF, Eye #4961AD, Fin #FA87BD, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 106 | lilyshell turtle | Pebble Pond | Rare | `creatures/106_lilyshell_turtle.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2402 (2850) | Accent #FF86B5, Belly #FFE398, Blush #FF9EC7, Body #8FE991, Eye #387C8B, Fin #38C8A2, Glow #FFBC42, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 107 | pondlight koi | Pebble Pond | Epic | `creatures/107_pondlight_koi.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2612 (2850) | Belly #FFF6D2, Blush #FF9EC7, Body #FFD786, Eye #9D4760, Fin #FF7586, Glow #FFE452, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 5.75 studs | torso bottom-centre |
| 108 | thunderbelly toad | Pebble Pond | Legendary | `creatures/108_thunderbelly_toad.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 4072 (5700) | Accent #FFE575, Belly #FFC475, Blush #FF9EC7, Body #60E5AB, Eye #5376A0, Fin #24A9B2, Glow #FFF085, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 7 studs | torso bottom-centre |
| 109 | willowisp serpent | Pebble Pond | Mythic | `creatures/109_willowisp_serpent.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 4212 (5700) | Belly #E4FFAC, Blush #FF9EC7, Body #74F0CC, Eye #3969A7, Fin #2DC6DA, Glow #89FFEC, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 9 studs | torso bottom-centre |
| 110 | mudcrown | Pebble Pond | Secret | `creatures/110_mudcrown.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 4428 (5700) | Belly #FFD56B, Blush #FF9EC7, Body #E59C68, Eye #89475A, Fin #2EC0AE, Glow #FFF370, Husk #283F49, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 12 studs | torso bottom-centre |
| 201 | fogfin perch | Plinkwillow Lake | Common | `creatures/201_fogfin_perch.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2704 (2850) | Accent #A2FFDF, Belly #9CF4FF, Blush #FF9EC7, Body #AAA6FF, Eye #655BA8, Fin #668BEA, Husk #373451, Ichor #5B2A86, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 202 | lantern tadpole | Plinkwillow Lake | Common | `creatures/202_lantern_tadpole.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2818 (2850) | Accent #FFB470, Belly #FFE0A0, Blush #FF9EC7, Body #FFB5CF, Eye #954A80, Fin #F26695, Glow #FFE45A, Husk #373451, Ichor #5B2A86, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 203 | mistray | Plinkwillow Lake | Uncommon | `creatures/203_mistray.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2550 (2850) | Belly #D5FFCB, Blush #FF9EC7, Body #73E8E1, Eye #306AA7, Fin #638AFA, Husk #373451, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 204 | hollow eel | Plinkwillow Lake | Uncommon | `creatures/204_hollow_eel.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2796 (2850) | Belly #FFF1AB, Blush #FF9EC7, Body #FFB776, Eye #915077, Fin #F17B71, Husk #373451, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 205 | barkclaw crab | Plinkwillow Lake | Rare | `creatures/205_barkclaw_crab.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2416 (2850) | Belly #FFE099, Blush #FF9EC7, Body #FF9D66, Eye #865568, Fin #52CF91, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 206 | glimmer gar | Plinkwillow Lake | Rare | `creatures/206_glimmer_gar.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2030 (2850) | Belly #DFFFAE, Blush #FF9EC7, Body #4FDEB0, Eye #387694, Fin #3098CE, Glow #FFF578, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 207 | hush jelly | Plinkwillow Lake | Epic | `creatures/207_hush_jelly.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2788 (2850) | Accent #91EFFF, Belly #FFE4A8, Blush #FF9EC7, Body #FFB4DB, Eye #8D4F91, Fin #C082FA, Glow #8FFFF1, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 5.75 studs | torso bottom-centre |
| 208 | stagfin sturgeon | Plinkwillow Lake | Legendary | `creatures/208_stagfin_sturgeon.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 4752 (5700) | Accent #FFD367, Belly #CEFFDE, Blush #FF9EC7, Body #56DAC3, Eye #287A88, Fin #4F81CF, Glow #FFEA6C, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 7 studs | torso bottom-centre |
| 209 | moonveil manta | Plinkwillow Lake | Mythic | `creatures/209_moonveil_manta.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 4490 (5700) | Accent #FFC568, Belly #B4F4FF, Blush #FF9EC7, Body #8597FF, Eye #5061AC, Fin #535CDB, Glow #FFF686, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 9 studs | torso bottom-centre |
| 210 | fogwarden | Plinkwillow Lake | Secret | `creatures/210_fogwarden.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 4712 (5700) | Accent #FFC960, Belly #AFFBE8, Blush #FF9EC7, Body #92DDFF, Eye #406699, Fin #6D8CEC, Glow #85FFF5, Husk #373451, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 12 studs | torso bottom-centre |
| 301 | icicle smelt | Blinkfrost Lake | Common | `creatures/301_icicle_smelt.fbx` (`_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 1662 (2850) | Belly #DBFFFF, Blush #FF9EC7, Body #88E7FF, Eye #30234D, Fin #7094F3, Husk #304562, Ichor #5B2A86, Shine #FFFEF4, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 302 | snowball puffer | Blinkfrost Lake | Common | `creatures/302_snowball_puffer.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2784 (2850) | Belly #FFFFF1, Blush #FF9EC7, Body #FFE687, Eye #875287, Fin #FFBE5B, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3 studs | torso bottom-centre |
| 303 | rime seal | Blinkfrost Lake | Uncommon | `creatures/303_rime_seal.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2674 (2850) | Belly #FFF6D9, Blush #FF9EC7, Body #A2E7FF, Eye #38699D, Fin #568DDC, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 304 | glint char | Blinkfrost Lake | Uncommon | `creatures/304_glint_char.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 2232 (2850) | Accent #FFAEE1, Belly #FFF3CD, Blush #FF9EC7, Body #FFB387, Eye #884E79, Fin #FF7667, Husk #304562, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, Teeth #FFF8EB, Void #0C091C | 3.75 studs | torso bottom-centre |
| 305 | aurora squid | Blinkfrost Lake | Rare | `creatures/305_aurora_squid.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2418 (2850) | Accent #93FFEA, Belly #D9FFF7, Blush #FF9EC7, Body #FFB8DC, Eye #825397, Fin #F474AF, Glow #FFF6B0, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 306 | shardshell turtle | Blinkfrost Lake | Rare | `creatures/306_shardshell_turtle.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2486 (2850) | Accent #BFAEFF, Belly #D3F7FF, Blush #FF9EC7, Body #81EAD3, Eye #376E9F, Fin #679FFA, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 4.5 studs | torso bottom-centre |
| 307 | prism narwhal | Blinkfrost Lake | Epic | `creatures/307_prism_narwhal.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 1922 (2850) | Belly #FFF1CE, Blush #FF9EC7, Body #96D6FF, Eye #5754A6, Fin #9084F8, Gold #FFE890, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Lilac #C4ABFF, Mint #89FFDF, Pupil #18152E, Rose #FFB7DF, Shine #FFFEF4, Sky #80DDFF, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 5.75 studs | torso bottom-centre |
| 308 | bergback orca | Blinkfrost Lake | Legendary | `creatures/308_bergback_orca.fbx` (`_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 3388 (5700) | Belly #D0FFF8, Blush #FF9EC7, Body #5372C5, Eye #221C48, Fin #73D4FC, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Shine #FFFEF4, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 7 studs | torso bottom-centre |
| 309 | borealis wyrm | Blinkfrost Lake | Mythic | `creatures/309_borealis_wyrm.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_Teeth`) | 4732 (5700) | Accent #65FFCF, Belly #C1F4FF, Blush #FF9EC7, Body #8497FC, Eye #5355A3, Fin #4760C8, Glow #6CFAD8, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 9 studs | torso bottom-centre |
| 310 | hoarfrost titan | Blinkfrost Lake | Secret | `creatures/310_hoarfrost_titan.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 4636 (5700) | Accent #FF86B5, Belly #D0FAFF, Blush #FF9EC7, Body #84E7FF, Eye #3975A7, Fin #51B1EE, Husk #304562, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 12 studs | torso bottom-centre |
| 901 | crimson koi | Blood Moon event | Epic | `creatures/901_crimson_koi.fbx` (`_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 2684 (2850) | Belly #FFECC6, Blush #FF9EC7, Body #FFB788, Eye #421F48, Fin #F65382, Husk #3E2D4F, Ichor #5B2A86, IchorGlow #B44CFF, Shine #FFFEF4, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 5.75 studs | torso bottom-centre |
| 902 | bloodfin shark | Blood Moon event | Legendary | `creatures/902_bloodfin_shark.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 4164 (5700) | Accent #FFACDF, Belly #C9F8FF, Blush #FF9EC7, Body #FFAB92, Eye #935375, Fin #FF7567, Husk #3E2D4F, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 7 studs | torso bottom-centre |
| 903 | eclipse serpent | Blood Moon event | Mythic | `creatures/903_eclipse_serpent.fbx` (`_Glow`, `_TrueForm`, `_TrueForm_JawL`, `_TrueForm_JawR`, `_TrueForm_Teeth`) | 4568 (5700) | Accent #FFC273, Blush #FF9EC7, Body #9478DC, Eye #715BA8, Fin #5B52B8, Glow #FFE674, Husk #3E2D4F, Ichor #5B2A86, IchorGlow #B44CFF, Pupil #18152E, Shine #FFFEF4, Teal #2FD6C3, TealGlow #2FD6C3, Teeth #FFF8EB, Void #0C091C | 9 studs | torso bottom-centre |

## Environment kit (art/models/env, 73 pieces)
Generator: `env/src/env_gen.py` + `env/src/common_mesh.py`; params: `env/src/env.json`. Same CLI as the creatures (`--all env.json --out <dir> --preview`).
Budgets: small props <= 400, medium <= 1,200, tanks/gates/cliff/leaderboard <= 2,500 tris. Pivot at bottom centre. Tanks export two meshes: `<name>_frame` (opaque) and `<name>_glass` (slot Glass #BFE9F2; set transparency in engine). Lanterns, mushrooms and crystal cores export a separate `<name>_Glow` mesh.
Pieces named after the map-v2 PropIds (world-zones `docs/design/map-v2.md` section 9) are sized to that spec: `tank_glass_large` 16x16 footprint, 20 tall, open top; `dock_large` 16x20; `fence_segment_14` is the 14-stud fence (the plain `fence_segment` is 8 studs). `lily_pad_flower` = lily pad with flower. Pieces are not placed in the world.
Checks: all 73 pass (budgets, scale 1, clean manifold meshes, outward volumes, UVs, <= 6 slots per mesh, pivot on the ground plane).

| Piece | Zone | File | Triangles (limit) | Size X x Y x Z (studs) | Materials (hex) | Notes |
|---|---|---|---|---|---|---|
| `bench` | Hub / Pebble Pond | `env/bench.fbx` | 828 (1200) | 7.0 x 4.3 x 3.32 | Dark #5C6B7A, Plank #B07A45, Wood #8A5A32 | map-v2 PropId |
| `bridge_arched` | Hub / Pebble Pond | `env/bridge_arched.fbx` | 984 (1200) | 8.0 x 5.11 x 16.0 | Fence #A86E3C, Plank #B07A45, Rope #F1E3C4, Wood #8A5A32 |  |
| `bridge_boardwalk` | Mistwood | `env/bridge_boardwalk.fbx` | 980 (1200) | 10.0 x 3.07 x 24.0 | Fence #A86E3C, Plank #6B5544, Rope #F1E3C4, Wood #5A4030 | map-v2 PropId |
| `bridge_ice` | Glacier | `env/bridge_ice.fbx` | 1116 (1200) | 10.0 x 4.21 x 24.0 | Fence #A86E3C, Plank #8C7A6B, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `buoy` | Hub / Pebble Pond | `env/buoy.fbx` | 280 (400) | 2.8 x 4.06 x 2.66 | Dark #5C6B7A, Rim #6F7F95, Roof #D8654A, Rope #F1E3C4 |  |
| `buoy_ring` | Hub / Pebble Pond | `env/buoy_ring.fbx` | 404 (1200) | 17.68 x 1.79 x 17.68 | Roof #D8654A, Rope #F1E3C4 | map-v2 PropId |
| `cattails` | Hub / Pebble Pond | `env/cattails.fbx` | 256 (400) | 3.1 x 6.07 x 2.97 | Dirt #C9A06A, Light #7FD657, Reed #4E9A3A, Wood #8A5A32 |  |
| `crate` | Hub / Pebble Pond | `env/crate.fbx` | 1200 (1200) | 4.02 x 4.01 x 4.08 | Dirt #C9A06A, Fence #A86E3C, Plank #B07A45, Wood #8A5A32 |  |
| `crystal_cluster` | Glacier | `env/crystal_cluster.fbx` | 368 (1200) | 5.03 x 7.0 x 4.76 | Crystal #9FF3FF, Deep #7FBDE0, Glow #9FF3FF, Ice #9FD3EE, Mint #5EF2B0, Teal #4FD1C5, Violet #8A7CFF | `_Glow` separate |
| `crystal_large` | Glacier | `env/crystal_large.fbx` | 368 (1200) | 5.88 x 12.0 x 5.47 | Crystal #9FF3FF, Deep #7FBDE0, Glow #9FF3FF, Ice #9FD3EE, Mint #5EF2B0, Teal #4FD1C5, Violet #8A7CFF | `_Glow` separate, map-v2 PropId |
| `crystal_small` | Glacier | `env/crystal_small.fbx` | 192 (1200) | 4.39 x 4.0 x 4.02 | Deep #7FBDE0, Edge #BFE6F5, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 | map-v2 PropId |
| `dock_glacier` | Glacier | `env/dock_glacier.fbx` | 848 (1200) | 14.0 x 3.47 x 18.0 | Fence #A86E3C, Plank #8C7A6B, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `dock_large` | Hub / Pebble Pond | `env/dock_large.fbx` | 892 (1200) | 16.0 x 3.47 x 20.0 | Fence #A86E3C, Plank #B07A45, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `dock_mistwood` | Mistwood | `env/dock_mistwood.fbx` | 848 (1200) | 14.0 x 3.47 x 18.0 | Fence #A86E3C, Plank #6B5544, Rope #F1E3C4, Wood #5A4030 | map-v2 PropId |
| `dock_post` | Hub / Pebble Pond | `env/dock_post.fbx` | 352 (400) | 1.66 x 5.02 x 1.58 | Dirt #C9A06A, Plank #B07A45, Rope #F1E3C4, Wood #8A5A32 |  |
| `dock_segment` | Hub / Pebble Pond | `env/dock_segment.fbx` | 760 (1200) | 10.0 x 3.47 x 14.0 | Fence #A86E3C, Plank #B07A45, Rope #F1E3C4, Wood #8A5A32 |  |
| `fallen_log` | Mistwood | `env/fallen_log.fbx` | 630 (1200) | 8.25 x 4.04 x 3.0 | Dirt #6E6258, Leaf #3F6B4A, Light #35593E, Plank #6B5544, Trunk #5A4030 |  |
| `fence_post` | Hub / Pebble Pond | `env/fence_post.fbx` | 136 (400) | 1.52 x 4.2 x 1.52 | Fence #A86E3C, Plank #B07A45, Wood #8A5A32 |  |
| `fence_segment` | Hub / Pebble Pond | `env/fence_segment.fbx` | 392 (400) | 8.0 x 4.2 x 0.98 | Fence #A86E3C, Plank #B07A45, Wood #8A5A32 | 8-stud variant |
| `fence_segment_14` | Hub / Pebble Pond | `env/fence_segment_14.fbx` | 392 (400) | 14.0 x 3.2 x 0.98 | Fence #A86E3C, Plank #B07A45, Wood #8A5A32 | map-v2 PropId fence_segment |
| `flower_bed` | Hub / Pebble Pond | `env/flower_bed.fbx` | 396 (400) | 3.46 x 0.95 x 3.21 | Amber #FFC46B, Flower #F4A7C8, Leaf #6CCB4A | map-v2 PropId |
| `flower_patch` | Hub / Pebble Pond | `env/flower_patch.fbx` | 396 (400) | 3.46 x 0.95 x 3.21 | Amber #FFC46B, Flower #F4A7C8, Leaf #6CCB4A |  |
| `gate_travel` | Hub / Pebble Pond | `env/gate_travel.fbx` | 1344 (2500) | 19.5 x 15.83 x 4.53 | Dark #5C6B7A, Plank #B07A45, Rim #6F7F95, Roof #D8654A, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `ice_chunk` | Glacier | `env/ice_chunk.fbx` | 104 (1200) | 5.34 x 4.17 x 4.24 | Deep #7FBDE0, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 |  |
| `ice_cliff_segment` | Glacier | `env/ice_cliff_segment.fbx` | 1292 (2500) | 12.0 x 36.2 x 25.5 | Deep #7FBDE0, Edge #BFE6F5, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 | map-v2 PropId; v3 wall segment, flat ends at x = +-6 studs, tiles side by side |
| `ice_shard_cluster` | Glacier | `env/ice_shard_cluster.fbx` | 324 (1200) | 4.86 x 6.0 x 4.8 | Deep #7FBDE0, Edge #BFE6F5, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 |  |
| `iceberg_small` | Glacier | `env/iceberg_small.fbx` | 312 (1200) | 12.73 x 6.25 x 8.63 | Deep #7FBDE0, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 |  |
| `lantern_hanging` | Mistwood | `env/lantern_hanging.fbx` | 302 (400) | 2.23 x 4.04 x 2.12 | Amber #FFD27A, Glow #FFD27A, Trunk #5A4030, Wood #5A4030 | `_Glow` separate |
| `lantern_ice` | Glacier | `env/lantern_ice.fbx` | 294 (400) | 2.29 x 5.0 x 2.29 | Deep #7FBDE0, Edge #BFE6F5, Glow #9FF3FF, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8, Teal #4FD1C5 | `_Glow` separate |
| `lantern_mistwood` | Mistwood | `env/lantern_mistwood.fbx` | 302 (400) | 2.23 x 7.45 x 2.12 | Amber #FFD27A, Glow #FFD27A, Trunk #5A4030, Wood #5A4030 | `_Glow` separate, map-v2 PropId |
| `lantern_post` | Hub / Pebble Pond | `env/lantern_post.fbx` | 260 (400) | 2.23 x 8.0 x 2.23 | Dark #5C6B7A, Glow #FFC46B, Plank #B07A45, Rim #6F7F95, Roof #D8654A, Wood #8A5A32 | `_Glow` separate |
| `lantern_post_hub` | Hub / Pebble Pond | `env/lantern_post_hub.fbx` | 260 (400) | 2.23 x 7.0 x 2.23 | Dark #5C6B7A, Glow #FFC46B, Plank #B07A45, Rim #6F7F95, Roof #D8654A, Wood #8A5A32 | `_Glow` separate, map-v2 PropId |
| `leaderboard` | Hub / Pebble Pond | `env/leaderboard.fbx` | 484 (2500) | 10.3 x 8.0 x 1.3 | Dark #5C6B7A, Plank #B07A45, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `lily_pad` | Hub / Pebble Pond | `env/lily_pad.fbx` | 68 (400) | 4.93 x 0.21 x 4.95 | Leaf #6CCB4A, Lily #5FB34A, Reed #4E9A3A | map-v2 PropId |
| `lily_pad_cluster` | Hub / Pebble Pond | `env/lily_pad_cluster.fbx` | 370 (400) | 8.45 x 0.98 x 6.63 | Amber #FFC46B, Flower #F4A7C8, Leaf #6CCB4A, Lily #5FB34A, Reed #4E9A3A |  |
| `lily_pad_flower` | Hub / Pebble Pond | `env/lily_pad_flower.fbx` | 370 (400) | 5.07 x 0.7 x 3.98 | Amber #FFC46B, Flower #F4A7C8, Leaf #6CCB4A, Lily #5FB34A, Reed #4E9A3A |  |
| `log_mossy` | Mistwood | `env/log_mossy.fbx` | 630 (1200) | 8.25 x 2.45 x 2.42 | Dirt #6E6258, Leaf #3F6B4A, Light #35593E, Plank #6B5544, Trunk #5A4030 | map-v2 PropId |
| `mist_stone` | Mistwood | `env/mist_stone.fbx` | 660 (1200) | 4.5 x 5.71 x 3.28 | Dark #5C6B7A, Leaf #3F6B4A, Light #35593E, Mist #A9BCC4, Rim #6F7F95, Stone #7D8494 |  |
| `mossy_stump` | Mistwood | `env/mossy_stump.fbx` | 672 (1200) | 6.77 x 3.34 x 5.97 | Dirt #6E6258, Leaf #3F6B4A, Light #35593E, Plank #6B5544, Trunk #5A4030 |  |
| `mushroom_cluster` | Mistwood | `env/mushroom_cluster.fbx` | 972 (1200) | 4.16 x 3.5 x 3.57 | Amber #FFD27A, Glow #FFD27A, Mist #A9BCC4, Plank #6B5544, Trunk #5A4030 | `_Glow` separate |
| `path_slab` | Hub / Pebble Pond | `env/path_slab.fbx` | 300 (400) | 6.0 x 0.5 x 4.0 | Dirt #C9A06A, Rim #6F7F95, Stone #7D8494 |  |
| `path_slab_glacier` | Glacier | `env/path_slab_glacier.fbx` | 300 (400) | 6.0 x 0.5 x 4.0 | Edge #BFE6F5, Shade #C9D9EA, Snow #E8F1F8 |  |
| `path_slab_mistwood` | Mistwood | `env/path_slab_mistwood.fbx` | 300 (400) | 6.0 x 0.5 x 4.0 | Dirt #6E6258, Rim #6F7F95, Stone #7D8494 |  |
| `pebble_scatter` | Hub / Pebble Pond | `env/pebble_scatter.fbx` | 312 (400) | 6.01 x 0.65 x 2.86 | Dark #5C6B7A, Rim #6F7F95, Stone #7D8494 |  |
| `pine_mistwood_l` | Mistwood | `env/pine_mistwood_l.fbx` | 636 (1200) | 9.0 x 22.0 x 8.77 | Pine #2F5A45, PineDark #274C3B, Trunk #5A4030 | map-v2 PropId |
| `pine_mistwood_m` | Mistwood | `env/pine_mistwood_m.fbx` | 636 (1200) | 7.0 x 16.0 x 6.82 | Pine #2F5A45, PineDark #274C3B, Trunk #5A4030 | map-v2 PropId |
| `reed_clump` | Hub / Pebble Pond | `env/reed_clump.fbx` | 360 (400) | 3.09 x 4.54 x 2.96 | Dirt #C9A06A, Leaf #6CCB4A, Light #7FD657, Reed #4E9A3A, Rope #F1E3C4 |  |
| `reed_cluster` | Hub / Pebble Pond | `env/reed_cluster.fbx` | 360 (400) | 3.08 x 4.05 x 2.96 | Dirt #C9A06A, Leaf #6CCB4A, Light #7FD657, Reed #4E9A3A, Rope #F1E3C4 | map-v2 PropId |
| `rock_cluster` | Hub / Pebble Pond | `env/rock_cluster.fbx` | 272 (1200) | 7.97 x 4.0 x 4.24 | Dark #5C6B7A, Rim #6F7F95, Stone #7D8494 |  |
| `rock_cluster_glacier` | Glacier | `env/rock_cluster_glacier.fbx` | 416 (1200) | 7.09 x 3.65 x 4.24 | Dark #5C6B7A, Rim #6F7F95, Shade #C9D9EA, Snow #E8F1F8, Stone #7D8494 |  |
| `rock_cluster_mistwood` | Mistwood | `env/rock_cluster_mistwood.fbx` | 416 (1200) | 7.09 x 3.65 x 4.24 | Dark #5C6B7A, Leaf #3F6B4A, Light #35593E, Rim #6F7F95, Stone #7D8494 |  |
| `rock_ice` | Glacier | `env/rock_ice.fbx` | 104 (1200) | 4.27 x 3.13 x 4.24 | Deep #7FBDE0, Ice #9FD3EE, Shade #C9D9EA, Snow #E8F1F8 | map-v2 PropId |
| `rock_moss` | Mistwood | `env/rock_moss.fbx` | 104 (1200) | 4.2 x 2.61 x 3.1 | Leaf #3F6B4A, Light #35593E, Rim #6F7F95, Stone #7D8494 | map-v2 PropId |
| `rock_pebble_l` | Hub / Pebble Pond | `env/rock_pebble_l.fbx` | 68 (1200) | 5.21 x 3.0 x 4.14 | Rim #6F7F95, Stone #7D8494 | map-v2 PropId |
| `rock_pebble_m` | Hub / Pebble Pond | `env/rock_pebble_m.fbx` | 68 (1200) | 3.13 x 2.0 x 3.1 | Rim #6F7F95, Stone #7D8494 | map-v2 PropId |
| `rock_pebble_s` | Hub / Pebble Pond | `env/rock_pebble_s.fbx` | 68 (1200) | 2.08 x 1.0 x 2.07 | Rim #6F7F95, Stone #7D8494 | map-v2 PropId |
| `rock_small` | Hub / Pebble Pond | `env/rock_small.fbx` | 68 (1200) | 3.13 x 2.0 x 2.59 | Rim #6F7F95, Stone #7D8494 |  |
| `shrine_mistwood` | Mistwood | `env/shrine_mistwood.fbx` + `_Glow` | 1820 (2500) | 14.16 x 17.0 x 10.1 | Glow #FFD27A, Leaf #3F6B4A, PineDark #274C3B, Rim #6F7F95, Stone #7D8494, Wood #5A4030 | map-v2 PropId; v3 shrine with stepped base, carved posts, glowing lantern niche, tiered mossy roof |
| `sign_zone` | Hub / Pebble Pond | `env/sign_zone.fbx` | 512 (1200) | 10.22 x 9.06 x 1.66 | Dark #5C6B7A, Plank #B07A45, Rim #6F7F95, Rope #F1E3C4, Wood #8A5A32 | map-v2 PropId |
| `signpost` | Hub / Pebble Pond | `env/signpost.fbx` | 512 (1200) | 8.22 x 7.06 x 1.66 | Dark #5C6B7A, Plank #B07A45, Rim #6F7F95, Rope #F1E3C4, Wood #8A5A32 |  |
| `snow_drift` | Glacier | `env/snow_drift.fbx` | 258 (1200) | 13.79 x 2.51 x 4.22 | Shade #C9D9EA, Snow #E8F1F8 | map-v2 PropId |
| `snow_mound` | Glacier | `env/snow_mound.fbx` | 86 (1200) | 6.21 x 3.0 x 5.22 | Shade #C9D9EA, Snow #E8F1F8 |  |
| `stump` | Mistwood | `env/stump.fbx` | 672 (1200) | 3.52 x 1.82 x 3.15 | Dirt #6E6258, Leaf #3F6B4A, Light #35593E, Plank #6B5544, Trunk #5A4030 | map-v2 PropId |
| `tank_glass_large` | Hub / Pebble Pond | `env/tank_glass_large.fbx` | 2012 (2500) | 16.0 x 20.0 x 16.24 | Dark #5C6B7A, Glass #BFE9F2, Plank #B07A45, Rim #6F7F95, Rope #F1E3C4, Water #3FB6D9, Wood #8A5A32 | glass separate, map-v2 PropId |
| `tank_large` | Hub / Pebble Pond | `env/tank_large.fbx` | 2012 (2500) | 20.0 x 14.0 x 16.24 | Dark #5C6B7A, Glass #BFE9F2, Plank #B07A45, Rim #6F7F95, Rope #F1E3C4, Water #3FB6D9, Wood #8A5A32 | glass separate |
| `tank_medium` | Hub / Pebble Pond | `env/tank_medium.fbx` | 2012 (2500) | 12.0 x 10.0 x 12.24 | Dark #5C6B7A, Glass #BFE9F2, Plank #B07A45, Rim #6F7F95, Rope #F1E3C4, Water #3FB6D9, Wood #8A5A32 | glass separate |
| `tree_pine_glacier` | Glacier | `env/tree_pine_glacier.fbx` | 636 (1200) | 9.0 x 19.0 x 8.77 | Pine #7FBDE0, PineDark #9FD3EE, Shade #C9D9EA, Snow #E8F1F8, Trunk #8C7A6B |  |
| `tree_pine_mistwood` | Mistwood | `env/tree_pine_mistwood.fbx` | 636 (1200) | 10.0 x 21.0 x 9.75 | Pine #2F5A45, PineDark #274C3B, Trunk #5A4030 |  |
| `tree_round_l` | Hub / Pebble Pond | `env/tree_round_l.fbx` | 944 (1200) | 11.79 x 16.0 x 11.76 | Leaf #6CCB4A, Light #7FD657, Lily #5FB34A, Reed #4E9A3A, Trunk #8A5A32 | map-v2 PropId |
| `tree_round_m` | Hub / Pebble Pond | `env/tree_round_m.fbx` | 944 (1200) | 8.57 x 12.0 x 8.56 | Leaf #6CCB4A, Light #7FD657, Lily #5FB34A, Reed #4E9A3A, Trunk #8A5A32 | map-v2 PropId |
| `tree_round_pond` | Hub / Pebble Pond | `env/tree_round_pond.fbx` | 944 (1200) | 11.79 x 16.0 x 11.76 | Leaf #6CCB4A, Light #7FD657, Lily #5FB34A, Reed #4E9A3A, Trunk #8A5A32 |  |
| `tree_snow_pine` | Glacier | `env/tree_snow_pine.fbx` | 636 (1200) | 8.0 x 18.0 x 7.8 | Pine #7FBDE0, PineDark #9FD3EE, Shade #C9D9EA, Snow #E8F1F8, Trunk #8C7A6B | map-v2 PropId |
| `zone_gate` | Hub / Pebble Pond | `env/zone_gate.fbx` | 1344 (2500) | 19.5 x 15.83 x 4.53 | Dark #5C6B7A, Plank #B07A45, Rim #6F7F95, Roof #D8654A, Rope #F1E3C4, Wood #8A5A32 |  |

### History: Creatures (33 = 30 roster + 3 Blood Moon event)
Generator: `creatures/creature_gen.py`, a copy of the Astra output extended by Grok with motif parameters `fog_fin`, `bark_steps`, `icicle`, `mirror_plates_tall`, `eclipse_hook`, `kite_plates`, `back_prop: fog_slab`, `body_shape` (round for puffer), `tail_fin: split`, a tadpole paddle tail, `horn_scale`, and a `Rarity` stud slot (`rarity_mark`: auto / studs / none). Presets: `creatures/params/*.json`. Check script: `creatures/check_roster.py` (writes `creatures/export/check.json`).

Command (in `creatures/`): `/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python creature_gen.py -- --all params --out export --preview`

Contact sheets (regenerated after the 202 tadpole retry, 07:35): `creatures/sheets/roster_512.png` and `creatures/sheets/roster_64.png` (64 px tiles shown at 4x, nearest-neighbour). Per-creature previews: `creatures/export/<id>_<slug>.png` (512x512).

| # | Creature | Lake | Rarity | Files | Triangles (limit) | Materials (hex) | Torso length | Pivot |
|---|---|---|---|---|---|---|---|---|
| 101 | mossback minnow | Pebble Pond | Common | `creatures/export/101_mossback_minnow.blend`, `creatures/export/101_mossback_minnow.fbx` | 1100 (3000) | Body #6CCB4A, Belly #DCEBB6, Fin #3F8E39, Accent #B9AFC9, Eye #1E2B22, Rarity #B9AFC9, Glow #FFD27A | 3.0 / 3 studs | torso bottom-centre |
| 102 | puddle newt | Pebble Pond | Common | `creatures/export/102_puddle_newt.blend`, `creatures/export/102_puddle_newt.fbx` | 1424 (3000) | Body #E8863A, Belly #F6D7A8, Fin #B5572A, Eye #1E2B22, Rarity #B9AFC9 | 3.0 / 3 studs | torso bottom-centre |
| 103 | bubble toad | Pebble Pond | Uncommon | `creatures/export/103_bubble_toad.blend`, `creatures/export/103_bubble_toad.fbx` | 1768 (3000) | Body #6CCB4A, Belly #DCEBB6, Fin #3F8E39, Accent #E8F1F8, Eye #22374A | 3.75 / 3.75 studs | torso bottom-centre |
| 104 | reedsnap pike | Pebble Pond | Uncommon | `creatures/export/104_reedsnap_pike.blend`, `creatures/export/104_reedsnap_pike.fbx` | 1056 (3000) | Body #7FAE3C, Belly #E3E7B0, Fin #4F7A2A, Accent #C9A06A, Eye #1E2B22 | 3.75 / 3.75 studs | torso bottom-centre |
| 105 | dewfin axolotl | Pebble Pond | Rare | `creatures/export/105_dewfin_axolotl.blend`, `creatures/export/105_dewfin_axolotl.fbx` | 1908 (3000) | Body #A9E0F2, Belly #EAF7FB, Fin #3FB6D9, Accent #E8F1F8, Eye #193649 | 4.5 / 4.5 studs | torso bottom-centre |
| 106 | lilyshell turtle | Pebble Pond | Rare | `creatures/export/106_lilyshell_turtle.blend`, `creatures/export/106_lilyshell_turtle.fbx` | 1188 (3000) | Body #5FA84A, Belly #E8D9A0, Fin #2F7A3A, Eye #1E2B22, Rarity #3E7BD6 | 4.5 / 4.5 studs | torso bottom-centre |
| 107 | pondlight koi | Pebble Pond | Epic | `creatures/export/107_pondlight_koi.blend`, `creatures/export/107_pondlight_koi.fbx` | 1020 (3000) | Body #F1E3C4, Belly #FFFFFF, Fin #D8654A, Eye #1E2B22, Rarity #A45DE0, Glow #FFD27A | 5.75 / 5.75 studs | torso bottom-centre |
| 108 | thunderbelly toad | Pebble Pond | Legendary | `creatures/export/108_thunderbelly_toad.blend`, `creatures/export/108_thunderbelly_toad.fbx` | 1912 (6000) | Body #477E3D, Belly #6B5544, Fin #2B5635, Accent #F2B33D, Eye #F5EBCF, Glow #FFD27A | 7.0 / 7 studs | torso bottom-centre |
| 109 | willowisp serpent | Pebble Pond | Mythic | `creatures/export/109_willowisp_serpent.blend`, `creatures/export/109_willowisp_serpent.fbx` | 1472 (6000) | Body #8FD9A8, Belly #DDF6C8, Fin #3F8E6A, Eye #1F4A55, Rarity #E23B4E, Glow #6CF0C2 | 9.0 / 9 studs | torso bottom-centre |
| 110 | mudcrown | Pebble Pond | Secret | `creatures/export/110_mudcrown.blend`, `creatures/export/110_mudcrown.fbx` | 1188 (6000) | Body #6B5544, Belly #C9A06A, Fin #3F6B4A, Accent #8A8F7A, Eye #1E2B22 | 12.0 / 12 studs | torso bottom-centre |
| 201 | fogfin perch | Plinkwillow Lake | Common | `creatures/export/201_fogfin_perch.blend`, `creatures/export/201_fogfin_perch.fbx` | 1316 (3000) | Body #8C9299, Belly #C9CDD1, Fin #5E6770, Accent #D8DDE2, Eye #1B2430 | 3.0 / 3 studs | torso bottom-centre |
| 202 | lantern tadpole | Plinkwillow Lake | Common | `creatures/export/202_lantern_tadpole.blend`, `creatures/export/202_lantern_tadpole.fbx` | 1052 (3000) | Body #4F5A55, Belly #A5B19E, Fin #3A4440, Eye #222E28, Rarity #B9AFC9, Glow #FFD27A | 3.0 / 3 studs | torso bottom-centre |
| 203 | mistray | Plinkwillow Lake | Uncommon | `creatures/export/203_mistray.blend`, `creatures/export/203_mistray.fbx` | 824 (3000) | Body #7D8791, Belly #C5CCD2, Fin #525C66, Eye #1B2430, Rarity #6EE07A | 3.75 / 3.75 studs | torso bottom-centre |
| 204 | hollow eel | Plinkwillow Lake | Uncommon | `creatures/export/204_hollow_eel.blend`, `creatures/export/204_hollow_eel.fbx` | 2256 (3000) | Body #6B5544, Belly #9A8468, Fin #4A3A2E, Accent #3A2C22, Eye #FFD27A, Glow #FFD27A | 3.75 / 3.75 studs | torso bottom-centre |
| 205 | barkclaw crab | Plinkwillow Lake | Rare | `creatures/export/205_barkclaw_crab.blend`, `creatures/export/205_barkclaw_crab.fbx` | 1308 (3000) | Body #6B5544, Belly #A8906F, Fin #3F6B4A, Eye #1B2430, Rarity #3E7BD6 | 4.5 / 4.5 studs | torso bottom-centre |
| 206 | glimmer gar | Plinkwillow Lake | Rare | `creatures/export/206_glimmer_gar.blend`, `creatures/export/206_glimmer_gar.fbx` | 984 (3000) | Body #3F6B4A, Belly #A9BFA0, Fin #2A4A34, Eye #FFD27A, Rarity #3E7BD6, Glow #FFD27A | 4.5 / 4.5 studs | torso bottom-centre |
| 207 | hush jelly | Plinkwillow Lake | Epic | `creatures/export/207_hush_jelly.blend`, `creatures/export/207_hush_jelly.fbx` | 2456 (3000) | Body #E6ECEF, Belly #F7FAFB, Fin #B9C6CF, Accent #A45DE0, Eye #4A5560, Rarity #A45DE0 | 5.75 / 5.75 studs | torso bottom-centre |
| 208 | stagfin sturgeon | Plinkwillow Lake | Legendary | `creatures/export/208_stagfin_sturgeon.blend`, `creatures/export/208_stagfin_sturgeon.fbx` | 1092 (6000) | Body #5C6B5A, Belly #B8BFA8, Fin #3F4F40, Accent #F2B33D, Eye #1B2430, Rarity #F2B33D | 7.0 / 7 studs | torso bottom-centre |
| 209 | moonveil manta | Plinkwillow Lake | Mythic | `creatures/export/209_moonveil_manta.blend`, `creatures/export/209_moonveil_manta.fbx` | 888 (6000) | Body #52655C, Belly #BBCAC0, Fin #2F4A3A, Accent #E8F1F8, Eye #DCE9C6 | 9.0 / 9 studs | torso bottom-centre |
| 210 | fogwarden | Plinkwillow Lake | Secret | `creatures/export/210_fogwarden.blend`, `creatures/export/210_fogwarden.fbx` | 2488 (6000) | Body #6F7F86, Belly #C9D3D6, Fin #46555C, Accent #E1E6EA, Eye #9FD3EE, Glow #9FE8FF | 12.0 / 12 studs | torso bottom-centre |
| 301 | icicle smelt | Blinkfrost Lake | Common | `creatures/export/301_icicle_smelt.blend`, `creatures/export/301_icicle_smelt.fbx` | 1660 (3000) | Body #D8EEF8, Belly #F4FBFF, Fin #9FD3EE, Accent #7FBDE0, Eye #1B2A3A | 3.0 / 3 studs | torso bottom-centre |
| 302 | snowball puffer | Blinkfrost Lake | Common | `creatures/export/302_snowball_puffer.blend`, `creatures/export/302_snowball_puffer.fbx` | 864 (3000) | Body #F2F7FA, Belly #FFFFFF, Fin #B9D6E8, Eye #1B2A3A, Rarity #B9AFC9 | 3.0 / 3 studs | torso bottom-centre |
| 303 | rime seal | Blinkfrost Lake | Uncommon | `creatures/export/303_rime_seal.blend`, `creatures/export/303_rime_seal.fbx` | 1260 (3000) | Body #C9DCE8, Belly #F4FBFF, Fin #8FB4CC, Accent #6EE07A, Eye #1B2A3A, Rarity #6EE07A | 3.75 / 3.75 studs | torso bottom-centre |
| 304 | glint char | Blinkfrost Lake | Uncommon | `creatures/export/304_glint_char.blend`, `creatures/export/304_glint_char.fbx` | 1288 (3000) | Body #8FB4CC, Belly #E8F1F8, Fin #5E8AA6, Accent #F4FBFF, Eye #1B2A3A | 3.75 / 3.75 studs | torso bottom-centre |
| 305 | aurora squid | Blinkfrost Lake | Rare | `creatures/export/305_aurora_squid.blend`, `creatures/export/305_aurora_squid.fbx` | 1020 (3000) | Body #7FA8C9, Belly #DCEAF2, Fin #4F7A9A, Eye #1B2A3A, Rarity #3E7BD6, Glow #F08CD8 | 4.5 / 4.5 studs | torso bottom-centre |
| 306 | shardshell turtle | Blinkfrost Lake | Rare | `creatures/export/306_shardshell_turtle.blend`, `creatures/export/306_shardshell_turtle.fbx` | 1424 (3000) | Body #A9C6D6, Belly #E8F1F8, Fin #6E94AC, Accent #D8EEF8, Eye #1B2A3A | 4.5 / 4.5 studs | torso bottom-centre |
| 307 | prism narwhal | Blinkfrost Lake | Epic | `creatures/export/307_prism_narwhal.blend`, `creatures/export/307_prism_narwhal.fbx` | 884 (3000) | Body #B9D6E8, Belly #F4FBFF, Fin #7FA8C9, Accent #E8F1F8, Eye #1B2A3A | 5.75 / 5.75 studs | torso bottom-centre |
| 308 | bergback orca | Blinkfrost Lake | Legendary | `creatures/export/308_bergback_orca.blend`, `creatures/export/308_bergback_orca.fbx` | 1060 (6000) | Body #1A1423, Belly #E8F1F8, Fin #343349, Accent #9FD3EE, Eye #9FD3EE | 7.0 / 7 studs | torso bottom-centre |
| 309 | borealis wyrm | Blinkfrost Lake | Mythic | `creatures/export/309_borealis_wyrm.blend`, `creatures/export/309_borealis_wyrm.fbx` | 2092 (6000) | Body #5E8AA6, Belly #C9E6F2, Fin #3E627C, Accent #6CF0C2, Eye #F08CD8, Glow #6CF0C2 | 9.0 / 9 studs | torso bottom-centre |
| 310 | hoarfrost titan | Blinkfrost Lake | Secret | `creatures/export/310_hoarfrost_titan.blend`, `creatures/export/310_hoarfrost_titan.fbx` | 1252 (6000) | Body #E8F1F8, Belly #9FD3EE, Fin #629AB9, Accent #1A1423, Eye #1A1423, Glow #6CF0C2 | 12.0 / 12 studs | torso bottom-centre |
| 901 | crimson koi | Blood Moon event | Epic | `creatures/export/901_crimson_koi.blend`, `creatures/export/901_crimson_koi.fbx` | 1884 (3000) | Body #E8D9B8, Belly #F7F1E3, Fin #4A2F45, Accent #9E3B4A, Eye #1E2B22 | 5.75 / 5.75 studs | torso bottom-centre |
| 902 | bloodfin shark | Blood Moon event | Legendary | `creatures/export/902_bloodfin_shark.blend`, `creatures/export/902_bloodfin_shark.fbx` | 732 (6000) | Body #4A4458, Belly #B9B3C4, Fin #343041, Accent #9E3B4A, Eye #E8E4EE | 7.0 / 7 studs | torso bottom-centre |
| 903 | eclipse serpent | Blood Moon event | Mythic | `creatures/export/903_eclipse_serpent.blend`, `creatures/export/903_eclipse_serpent.fbx` | 1424 (6000) | Body #343041, Belly #E3BDC8, Fin #23202C, Accent #E3BDC8, Eye #F2B33D | 9.0 / 9 studs | torso bottom-centre |

Creature checks (re-run after fix pass 2): all 33 pass. Triangle budgets, one mesh plus optional `_Glow`, 0 n-gons, 0 loose verts, 0 non-manifold edges, 0 degenerate faces, outward normals, FBX object scale 1, torso length equals the rarity length, pivot at torso bottom-centre, at most 6 material slots.

### History: Approved design fixes applied
- 201 Fogfin Perch: deeper body (0.48 L), forward-stepped slate dorsal fin with pale tip, pale side plates (motif `fog_fin`).
- 203 Mistray: straight wings (ray variant), central opaque fog slab with dark root (`back_prop: fog_slab`).
- 204 Hollow Eel: 3 oblique stepped back blocks with dark seam bands, Body #6B5544, straight stance (`bark_steps`).
- 301 Icicle Smelt: opaque pale facets, downward icicle point at the nose, blue underside (`icicle`; underside uses Belly #F4FBFF, side facets Accent #7FBDE0).
- 304 Glint Char: taller wedge body, three raised alternating light/dark plates (`mirror_plates_tall`).
- Accent-only rarity colours: small studs in a `Rarity` slot on creatures whose Accent is not a signature feature; skipped where Accent carries the signature (spec rule) and on 901-903.
- 901 Crimson Koi and 902 Bloodfin Shark: red #9E3B4A only on thin trims (plate edges on 901, dorsal fin edges on 902); bodies in lake palette with dark plum fins. 903 Eclipse Serpent: body #343041, collar #E3BDC8, hooked bend.
- Motif parameters so plain fish differ: moss tuft (101), reed stripes (104), lantern scales (107), firefly spots (206), plus the fixes above.
- Extra readability fixes by Grok: round body for the puffer (302), visible paddle tail and larger lantern bulb for the tadpole (202), narwhal horn x1.7 (307).

### History: Appeal pass (Grok + local Blender, 2026-12-15 ~06:45-06:52)
Goal: make the plainest creatures more appealing next to the heroes. New optional preset parameters, all off by default so untouched creatures are pixel-identical to the previous export: `appeal` (none / newt / tadpole / jelly / fogwarden / seal / eel / minnow / perch / narwhal / sturgeon / pike) and `eyes` (default / big: larger eyes, larger catchlight, second small highlight). Features are added in `appeal_features()` in `creature_gen.py`. Pre-pass backup: `~/AI-Jobs/_backups/appeal-0645/` (params, generator, export, MANIFEST.md).

| # | Creature | Changes | Triangles before -> after |
|---|---|---|---|
| 102 | puddle newt | Bigger expressive eyes; tall two-tone wavy sail crest (signature) running along the back; six Fin spot studs on the back; pale cheek blushes; slightly bigger head and taller paddle tail | 1088 -> 1424 |
| 202 | lantern tadpole | Round body, rounded tapered head cap; big lantern eyes with dark pupils and highlights; pale belly patch and cheek dots; fin nub; signature lantern moved to a stalk beside the head as a big glowing bulb (was hidden behind the tail) | 676 -> 1288 |
| 207 | hush jelly | Bell scallops around the rim plus a pale ruffled skirt; eyes rebuilt proud of the round bell (the enlarged eyes were being swallowed by the curve) as sleepy stud eyes with lids, highlights and blush; purple gem crown with two studs on top (signature) | 860 -> 2456 |
| 210 | fogwarden | Opaque mist mantle: pale mist blocks along both flanks and over the back, four-block mist crown; neon ward ring (Glow #9FE8FF) with four nodes lying on the mist (signature); dark pupils and highlights in the pale eyes; Glow changed to #9FE8FF | 1032 -> 2488 |
| 101 | mossback minnow | Bigger eyes; taller moss tuft with a pale flower gem and glow centre (signature) | 812 -> 1100 |
| 201 | fogfin perch | Bigger eyes; pale mist scarf band behind the head; taller stepped dorsal fin with pale tip | 1200 -> 1316 |
| 204 | hollow eel | Large hollow knot on the flank: pale ring, dark hollow, glowing amber core (signature); pale bark ridges on top; small leaf sprout | 1652 -> 2256 |
| 303 | rime seal | Bigger eyes; frost cap with three ice spikes (signature); pale belly patch | 984 -> 1188 |
| 104 | reedsnap pike | Bigger eyes; taller jagged reed dorsal fin; pale side stripes | 892 -> 1056 |
| 208 | stagfin sturgeon | Bigger eyes; mossy back ridge; gold brow ridges | 952 -> 1156 |
| 307 | prism narwhal | Bigger eyes; stepped prism sail on the back with pale tip; pale cheek blushes | 752 -> 884 |

The other 22 creatures are unchanged (render pixels identical to the pre-pass export). All 33 stay within triangle budgets (highest use 82% of the limit), scales 1, clean topology, correct torso lengths and pivots.

### History: Fix pass 2 (Grok + local Blender, 2026-12-15 ~07:28-07:35)
Source: `design-refs/creature-critique-approved.md` and `D9-creature-critique-REVIEW.md`. Backup before the pass: `~/AI-Jobs/_backups/fix2-0728/` (params, generator, export, sheets, MANIFEST.md). New optional preset flag `fix2` (default false) switches on the fix-pass geometry, so the other presets are unchanged.

| # | Creature | Changes | Triangles before -> after |
|---|---|---|---|
| 202 | lantern tadpole | Round body kept and rebuilt as a rounded loft; small rounded head cap step on top; eyes now dark pupils #222E28 with pale catchlights on pale pads, Belly changed to #A5B19E; bulb #FFD27A moved back to the tail tip on a short stalk rising above the tail, so the tail no longer hides it; wider rounded paddle tail | 1288 -> 1252 |
| 303 | rime seal | Body [.72,.58,1] -> [.80,.52,1] (wider, lower); broader flippers (`fore` [.46,.16,.5]); frost cap with 3 spikes kept; 3 whisker pairs, longer (about 0.14 L), roots in Fin #8FB4CC, pale Belly tips | 1188 -> 1260 |
| 307 | prism narwhal | horn_scale 1.7 kept; back sail lowered to low steps (about 0.09 L) in Fin #7FA8C9 with small pale step tops, so the horn reads first; optional aurora band not added (Glow is #FFD27A on this creature) | 884 -> 884 |
| 206 | glimmer gar | Long square snout projecting forward; low dorsal fin (below 0.13 L); 3 larger firefly spots per flank (about 0.07 L) in Glow; amber eyes #FFD27A kept; accent_stud_count 4 -> 0 | 976 -> 984 |
| 208 | stagfin sturgeon | 2 antler pairs kept, lifted to the top of the body above the mossy ridge and swept up, clear of the ridge; antlers in Belly #B8BFA8 (lighter than the requested #899B81, no spare slot for a new colour); gold brow ridges removed; one small Accent #F2B33D stud at each antler root | 1156 -> 1092 |

Secondary fixes tried and not kept, because none clearly improved the creature on the renders:
- 901 Crimson Koi: wider fan tail looked almost the same as before.
- 304 Glint Char: shoulder step behind the nose was barely visible.
- 203 Mistray: smaller fog slab weakened the signature, and changing Accent to #BBCAC0 also recoloured its rarity studs.
- 301 Icicle Smelt: underside is not visible in the 3/4 preview, so recolouring it would not show.
- 902 Bloodfin Shark: the dorsal already has a notch; softening the cheeks was not clearly an improvement.
All five are unchanged.

Checks after fix pass 2: all 33 pass. Triangle budgets (highest use 82%), FBX object scale 1, 0 n-gons, 0 loose verts, 0 non-manifold edges, 0 degenerate faces, outward normals, torso length equals the rarity length, pivot at torso bottom-centre, at most 6 slots plus the Rarity stud slot. Only 202, 206, 208, 303 and 307 differ from the backup renders. Sheets regenerated: `creatures/sheets/roster_512.png`, `creatures/sheets/roster_64.png`.

Remaining weakness: 202 still reads as a blocky head, because the amphibian head is a box as wide as the body and hides the round body from the front 3/4 view.

### History: 202 Lantern Tadpole retry (Grok + local Blender, 2026-12-15 ~07:34-07:36)
Backup before this try: `~/AI-Jobs/_backups/tadpole3-0734/`. New optional preset flag `blob` (default false, only used by 202). With `blob`, the separate box head is not drawn. Head and body become one bevelled block: full at the front, tapering to 0.74 toward the tail, with the stud-style chamfered corners. The eyes stay on the front-upper face of that mass. The small cap, the dark pupils on pale #A5B19E pads, the wide paddle tail and the tail bulb on its stalk are kept.
Result: kept. On the 3/4 render it reads as one rounded tadpole blob instead of a box with a lid, and the tail and lantern read clearly. It is cuter than the fix-pass-2 version, though still less cute than 105 and 103. Triangles 1252 -> 1052 (limit 3000).
Checks re-run: all 33 pass (budgets, scale 1, manifold, no n-gons/loose/degenerate faces, torso lengths, pivots, slots). Only 202 differs from the backup renders. Sheets regenerated at 07:35.

## Pets: Basic to Divine (Roblox-feel v7, 2026-12-17)

14 original lake-companion pets, 2 per tier: Basic, Uncommon, Rare, Epic, Legendary, Mythic, Divine. Codex gpt-6.3-astra (high) wrote the roster and the generator in 3 runs plus one revision (folders ~/ai-jobs/pets-basic-to-divine, pets-r2, pets-r3, pets-r4); Grok merged the parallel runs, renamed 3 pets after a name-collision check (Nibbun -> Bobbun, Corkle -> Jarnel, Chimekit -> Tinglet), built, rendered and reviewed.

Generator: `pets/src/pet_gen.py`; roster: `pets/src/pets.json` (also the source of `common/shared/Config/Pets.luau` via `pets/src/pets_to_luau.py`).
Command (in `pets/src/`): `/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P pet_gen.py -- --all pets.json --out .. --preview`
Each FBX has 2 meshes: `<key>` and `<key>_Glow`. Scale 1, at most 6 material slots per mesh. Triangle limits: Basic/Uncommon 3,500, Rare/Epic 4,000, Legendary+ 4,500 (checked by the script).
Sheet: `sheets/pets_basic_to_divine_sheet.jpg`. Not uploaded to Roblox yet; the client draws a stud-brick stand-in until `ReplicatedStorage.PetModels` holds the meshes.

| Key | Name | Tier | Triangles |
|---|---|---|---|
| 1101_dibbit | Dibbit | Basic | 2990 |
| 1102_bobbun | Bobbun | Basic | 2795 |
| 1201_jarnel | Jarnel | Uncommon | 3072 |
| 1202_scullby | Scullby | Uncommon | 3262 |
| 1301_wicksy | Wicksy | Rare | 3636 |
| 1302_tinglet | Tinglet | Rare | 3602 |
| 1401_scoopbill | Scoopbill | Epic | 3832 |
| 1402_spinstride | Spinstride | Epic | 3932 |
| 1501_sundial_ram | Sundial Ram | Legendary | 4485 |
| 1502_velvet_diver | Velvet Diver | Legendary | 4240 |
| 1601_ribbon_crane | Ribbon Crane | Mythic | 4288 |
| 1602_doze_bat | Doze Bat | Mythic | 4365 |
| 1701_orrery_stag | Orrery Stag | Divine | 4398 |
| 1702_atlas_whale | Atlas Whale | Divine | 4200 |

Pending: a revision pass for 1601 Ribbon Crane (too thin) and 1702 Atlas Whale (should outrank the Mythic pets) is briefed in ~/ai-jobs/pets-r4 (critique.md); it stopped on the Codex usage limit and can be relaunched after the reset.


## Night-only species v1 (2026-12-17)
Eight night-only creatures (ids 151-153, 251-253, 351-352). Two gpt-6.3-astra (high) batches added their builders to `creatures/src/creature_gen.py` (copy: `creature_gen.astra_night_v1.py`); the roster design came from one medium run. Grok added one fix: `FOOT_CAP` puts a dark cap around 251 Tippy Tuft's leg so the cute leg can't show through a crack in the reveal (+12 tris).
Build: `/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P creature_gen.py -- --all creatures.json --out builds --preview` (TRUE_PREVIEW=1 for true-form PNGs). The 33 v7 meshes hash identical to the v7 build.

| Key | Rarity | Base | Glow | TrueForm | Teeth | Total / limit | Slots |
|---|---|---:|---:|---:|---:|---:|---|
| 151_chimsy | Uncommon | 2200 | 356 | 1479 | 384 | 4419 / 5000 | 6,4,6,2 |
| 152_mittmoth | Epic | 2532 | 432 | 1851 | 456 | 5271 / 6000 | 6,4,6,2 |
| 153_gulp_gap | Mythic | 2258 | 342 | 2461 | 576 | 5637 / 6000 | 6,3,6,2 |
| 251_tippy_tuft | Rare | 2110 | 264 | 1986 | 360 | 4720 / 6000 | 6,3,6,2 |
| 252_swaykin | Legendary | 2066 | 362 | 1905 | 420 | 4753 / 6000 | 6,3,6,2 |
| 253_yawn_ferry | Secret | 1886 | 730 | 2531 | 540 | 5687 / 6000 | 6,3,6,2 |
| 351_skidbit | Rare | 1724 | 556 | 1716 | 408 | 4404 / 6000 | 6,3,6,2 |
| 352_nodloo | Mythic | 2198 | 508 | 2515 | 264 | 5485 / 6000 | 6,3,6,2 |

All 8 pass verify.py: scale 1, 4 named meshes, at most 6 slots, 0 reveal-leak pixels from 4 sides. Sheet: `sheets/creatures_night_v1.jpg`. Not uploaded to Roblox (CreatureModels modelAssetId 0).
