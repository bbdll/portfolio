---
type: job-note
project: Skip and Summon
job: cute-forms-v6
date: 2026-12-17
commit: 142284e
status: "committed, waiting for re-upload approval"
tags: [roblox, blender, creatures, cute-form]
---

# Cute forms v6

[[SkipAndSummon]] · [[Creature-Models-v4]] · [[True-Forms-v5]]

## What changed

Yiğit asked for a stronger contrast between the cute forms and their scary reveals. All 33 creatures got new cute forms. Every true form matches v5.

The bodies are rounder and chubbier. The heads are bigger, with large glossy dark eyes, white catchlights, rosy cheeks and small, sweet mouths. The bright candy colours stayed.

Commit `142284e` (“Ship the v6 cute-form meshes.”) landed on `extra-cute`, which branched from `e720f24`. The safety branch is `extracute-pre-20261217`. Local `main` fast-forwarded to `142284e`. Nothing was pushed or uploaded. The `modelAssetId` values still point to Roblox v5 models with v4 cute forms and v5 true forms.

## Previews

![[img/extra_cute_compare.jpg]]

![[img/extra_cute_silhouettes_64.png]]

## Triangle counts

Counts include every object, including the true form. Common–Epic limits are 2,850 soft and 3,000 hard. Legendary–Secret limits are 5,700 soft and 6,000 hard.

| ID | Triangles | ID | Triangles | ID | Triangles |
|---|---:|---|---:|---|---:|
| 101 | 2708 | 201 | 2704 | 301 | 1662 |
| 102 | 2676 | 202 | 2818 | 302 | 2784 |
| 103 | 2534 | 203 | 2550 | 303 | 2674 |
| 104 | 2144 | 204 | 2796 | 304 | 2232 |
| 105 | 2798 | 205 | 2416 | 305 | 2418 |
| 106 | 2402 | 206 | 2030 | 306 | 2486 |
| 107 | 2612 | 207 | 2788 | 307 | 1922 |
| 108 | 4072 | 208 | 4752 | 308 | 3388 |
| 109 | 4212 | 209 | 4490 | 309 | 4732 |
| 110 | 4428 | 210 | 4712 | 310 | 4636 |
| 901 | 2684 | 902 | 4164 | 903 | 4568 |

## How it was made

Codex ran `gpt-6.3-astra` at high effort on a Morphy Codex account once at 02:09. The run used about 3.35M input tokens (3.23M cached) and 22k output tokens. There was no paid revision.

The brief is at `~/ai-jobs/extra-cute-20261217/astra-extracute/BRIEF.md`. Blender ran headless in one batch per iteration. The review included one contact sheet check.

- `art/models/creatures/` contains the FBX files and previews. The generator is `art/models/creatures/src/creature_gen.py`. Related files include the raw Codex output `creature_gen.astra_cute_v6.py`, `POLISH_cute_v6.md` and `MANIFEST.md`.
- `art/models/_old/creatures_v5/` holds the previous files.
- `art/models/sheets/` contains `creatures_cute_v6_compare.jpg` and `creatures_cute_v6_silhouettes_64.png`.

Grok Build integrated the changes and ran the checks. StyLua passed, Selene reported 0 errors, Rojo built successfully and Lune ran 11,094 assertions with 0 failures.

## True-form check

A headless Blender import compared every `_TrueForm` object across all 33 FBX files with v5. Vertex counts, triangle counts, material slots, colours and geometry hashes matched.

Object names stayed unchanged. The exports contain only meshes at scale 1, with at most 6 material slots per mesh and no red gore.

## Vault notes and skills used

Section 2 of `art-direction-and-quality-bar.md` covered signs of generic design. `blender-stylized-style` covered large heads and eyes. Both served as study references only. Our generator produced every mesh.

Shared skills used for the model job included `3d-asset-pipeline`, `paid-model-one-shot-brief`, `ai-usage-ledger` and `no-ai-slop`.

## Decisions and reasons

To save the scare for the reveal, v6 removed or toned down v4’s X-eyes, glowing cracks and drool. Where hints remain, there are only one or two, usually a tiny teal fleck or two small stitches in one eye.

Small accessories carry each creature’s theme. Creature 101 has a sprout, 106 has a lily, 204, 207 and 303 have bows, and 110 and 308 have crown details.

## Lessons and pitfalls

Reveal renders show the cute body under the true-form parts. Only the underlying body changed, so the reveals look different even though the true-form meshes match. Compare the FBX objects to verify the meshes.

Use reveal renders to judge coverage. A little more of the cute body shows on some creatures, including 206 and 301. The vertex-inside-mesh test flagged most vertices as outside even in v5, making it unreliable for this check.

Codex again reported a Blender Metal crash. Export checks ran afterward.

## Next

Yiğit reviews the previews and decides whether to approve re-uploading all 33 models, one per creature.
