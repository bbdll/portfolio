---
type: job-note
project: Skip and Summon
job: true-forms-v5
date: 2026-12-17
commit: "9392ebe"
status: "uploaded: 33/33 v5 models on Roblox (commit e720f24); Studio check pending"
tags: [roblox, blender, creatures, true-form]
---

# True forms v5

[[SkipAndSummon]] · Previous version: [[Creature-Models-v4]]

## What changed

Yiğit asked for scarier reveals across all 33 creatures. The new true forms have darker shells, glowing interiors, larger jaws with needle teeth and extra eyes in unusual places. Some have spider-like legs, torn seams, taut stitches or spikes. Rarer creatures look more frightening.

The cute forms stayed identical to v4. Blender confirmed matching vertex counts, triangle counts and material slots for `<key>` and `<key>_Glow`. The cute previews matched pixel for pixel.

Commit `9392ebe` (“Ship the v5 true-form meshes”) landed on `true-fear`, branched from `0d0cba0`. The safety branch is `truefear-pre-20261217`. Local `main` fast-forwarded to `9392ebe`. Nothing has been pushed. The v5 models were uploaded later, see Upload below.

## Previews

![[img/true_fear_compare.jpg]]

![[img/true_fear_silhouettes_64.png]]

## Triangle counts

Totals include every object, including the true form. Common–Epic limits are 2,850 soft and 3,000 hard. Legendary–Secret limits are 5,700 soft and 6,000 hard.

| ID | Triangles | ID | Triangles | ID | Triangles | ID | Triangles |
|---|---:|---|---:|---|---:|---|---:|
| 101 | 2794 | 201 | 2818 | 301 | 1826 | 901 | 2414 |
| 102 | 2442 | 202 | 1910 | 302 | 2604 | 902 | 4170 |
| 103 | 2370 | 203 | 2832 | 303 | 2504 | 903 | 4468 |
| 104 | 2168 | 204 | 2636 | 304 | 2372 |  |  |
| 105 | 2710 | 205 | 2612 | 305 | 2464 |  |  |
| 106 | 2430 | 206 | 2382 | 306 | 2576 |  |  |
| 107 | 2250 | 207 | 2696 | 307 | 2374 |  |  |
| 108 | 3960 | 208 | 4266 | 308 | 3296 |  |  |
| 109 | 4032 | 209 | 4370 | 309 | 4832 |  |  |
| 110 | 4556 | 210 | 5200 | 310 | 4630 |  |  |

Welding removes duplicate faces on import. Imported loop counts fell to 2,342 for 206 and 4,622 for 310.

## How it was made

Codex ran `gpt-6.3-astra` at high effort on a Morphy Codex account. Approximate token use follows.

| Run | Input | Cached | Output |
|---|---:|---:|---:|
| 00:20 first pass | 3.49M | 3.39M | 25k |
| 00:32 revision | 1.93M | 1.85M | 14k |

The briefs were `~/ai-jobs/true-fear-20261217/astra-truefear/BRIEF.md` and `~/ai-jobs/true-fear-20261217/astra-truefear-rev1/REVISION.md`. Blender ran headless with one generator run per iteration and one contact sheet check. All meshes came from our generator. References were for study only.

Grok Build integrated the files and ran the checks. StyLua passed, Selene reported zero errors and Rojo built successfully. Lune passed all 11,094 assertions, including 11,091 baseline assertions and three new block fallback checks.

- `art/models/creatures/` holds the FBX files, previews, `trueform_previews/` and `src/creature_gen.py`. Related files include the raw `creature_gen.astra_true_v5.py`, `POLISH_true_v5.md` and `MANIFEST.md`.
- `art/models/_old/creatures_v4/` holds the previous files.
- `art/models/sheets/` holds `creatures_true_v5_compare.jpg` and `creatures_true_v5_silhouettes_64.png`.

## Vault notes and skills used

Section 2 of [[art-direction-and-quality-bar]] helped flag generic designs. [[art-pipeline-blender]] covered import problems from v4. Shared skills used on the project were `3d-asset-pipeline`, `paid-model-one-shot-brief`, `ai-usage-ledger` and `no-ai-slop`.

## Decisions and reasons

- To stay within the Moderate rating, gore is limited to purple or teal goo. No red gore or realistic wounds.
- Husk uses `#283F49`, `#373451` and `#304562`. Void darkens interiors with `#0C091C` so TealGlow (`#2FD6C3`) and IchorGlow (`#B44CFF`) stand out.
- Keeping object names unchanged, exporting only meshes and limiting each mesh to six material slots preserved compatibility with `ModelLibrary` and the hiding logic in `TrueFormParts`.

## Lessons and pitfalls

Compare each reveal with its previous version as well as its cute form. In the first pass, 201 Fogfin Perch had a small cheek ring that looked less threatening than v4. The revision gave it a large toothed funnel.

Ask for varied mouth shapes upfront. Many creatures shared a front-facing oval maw with needle teeth, often paired with spider legs. The revision varied 17 true forms.

Codex reported a Blender Metal crash. Grok verified the exports afterward.

## Leftovers fixed

- Updated `PARAMS.md` for v4 and v5 to cover smooth shading, `TRUE_PREVIEW` and the Blush and Teal roles.
- In `CreatureLook.luau`, the block fallback now gets the stud colour from `Rarities` when `slots.Rarity` is missing. It draws Blush cheeks and a Teal accent when those slots exist.
- Removed obsolete slot mappings for Pupil on some creatures, Belly on 302, Accent on 305 and 308, Eye on 903, Mint, Rose and some Ichor and IchorGlow slots. The configuration matched the FBX materials for all 33 creatures.

The v3 manifest flagged one remaining issue. The Secret stud colour (`#1A1423`) can make the stud look like a hole. Players see the block fallback only when a mesh fails to load.

## Next

Done: Yiğit approved the upload. In Studio, verify that all 33 models load, that the normals are smooth, and that each true form stays hidden until the reveal.

## Upload (2026-12-17, 02:05 UTC+3)
Yiğit approved uploading all 33 v5 models. They went up through the same Open Cloud script as v3 (upload_v3.py, copied to v5/upload_v5.py), as new Model assets. All 33 came back Approved, and no upload fee appeared.
Each creature got a new asset id. The 33 v3 ids are no longer wired; they stay on the account, unused. assets/uploaded_assets.json records the v3 id each entry replaces, and tools/assets/wire_ids.luau wrote the new ids into common/shared/Config/CreatureModels.luau.
Commit e720f24 is on upload-v5-models, and main was fast-forwarded to it. Safety branch: upload-v5-pre-20261217 (9392ebe). Gates passed: stylua, selene (0 errors), rojo build, and Lune with 11094 assertions and 0 failures.
Not checked yet: Studio. Nobody has confirmed there that ReplicatedStorage.CreatureModels holds 33 models, that the normals are smooth, or that true forms are hidden before the reveal.
