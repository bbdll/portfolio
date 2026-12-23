---
type: job-note
project: Skip and Summon
job: creature-models-v4
date: 2026-12-16
commit: 5cfbae1
status: committed, waiting for re-upload approval
tags: [roblox, blender, creatures, models]
---

# Creature models v4: cute-horror polish

Back to [[SkipAndSummon]].

All 33 creatures were rebuilt from the parametric Blender generator. Each one is a brighter, softer toy at first glance, with 2-3 creepy details you notice on the second look. Their true forms (the reveal) got sharper, denser teeth and goo strands. Commit `5cfbae1` is on branch `model-polish`, and main was fast-forwarded to it. Safety branch: `model-polish-pre-20261216` (3292bef). Nothing is uploaded to Roblox yet, so the live game still uses the v3 meshes.

## Before and after
![[img/creatures_v4_before_after.jpg]]
![[img/creatures_v4_cute_true_pairs.jpg]]
![[img/creatures_v4_silhouettes_64.png]]

## What changed
- Shading is smooth now: vertices are welded, edges sharper than 55 degrees stay hard, and the FBX exports normals (`mesh_smooth_type="OFF"`). v3 used flat facets and read as generator low-poly. Side-by-side renders showed the smooth version looks like glossy plastic toys.
- Candy palettes. Codex replaced the greys and pale ice colours. Grok then re-hued six bodies that came back purple (202, 302, 304, 305, 310, 902) to pink, lemon, peach, sky and apricot, so the purple true-form mouths stand out against the body and the roster doesn't turn into one purple blob.
- Second-look details on every cute form: button eyes, X-eyes, stitches, glowing cracks, goo drips and drool strings, tiny extra teeth, patches and extra small eyes, spread across the roster. Each creature's list is in `art/models/creatures/src/POLISH_v4.md`.
- New colour roles: Blush `#FF9EC7` and teal goo `#2FD6C3`. The gore roles stay Ichor `#5B2A86`, IchorGlow `#B44CFF` and Teeth `#FFF8EB`.
- Object names per creature are unchanged from v3 (`<key>`, `_Glow`, `_TrueForm`, `_TrueForm_JawL/JawR/Teeth`), so `TrueFormParts.prepare` and the ModelLibrary class allowlist work as before.

## Triangle counts
Soft target 2850 for Common to Epic and 5700 for Legendary to Secret. Hard limits are 3000 and 6000. All 33 are under the hard limits; 101 sits exactly at its soft target.

| Creature | Tris | Creature | Tris | Creature | Tris |
|---|---|---|---|---|---|
| 101 | 2850/2850 | 201 | 2350/2850 | 301 | 2008/2850 |
| 102 | 2688/2850 | 202 | 2388/2850 | 302 | 2604/2850 |
| 103 | 2786/2850 | 203 | 2466/2850 | 303 | 2642/2850 |
| 104 | 2156/2850 | 204 | 2166/2850 | 304 | 2188/2850 |
| 105 | 2564/2850 | 205 | 2776/2850 | 305 | 2674/2850 |
| 106 | 2784/2850 | 206 | 2200/2850 | 306 | 2612/2850 |
| 107 | 2180/2850 | 207 | 2624/2850 | 307 | 2328/2850 |
| 108 | 3664/5700 | 208 | 3674/5700 | 308 | 2572/5700 |
| 109 | 2918/5700 | 209 | 3922/5700 | 309 | 4210/5700 |
| 110 | 3892/5700 | 210 | 4024/5700 | 310 | 2770/5700 |
| 901 | 2174/2850 | 902 | 3198/5700 | 903 | 2958/5700 |

## How it was made
1. Codex `gpt-6.3-astra` at high effort rewrote the generator in one run from a short brief (`~/ai-jobs/model-polish-20261216/astra-polish/BRIEF.md`), using a Morphy Codex account. About 2.4M input tokens (2.32M of them cached) and 20.5k output tokens. No paid revision.
2. Grok ran it headless (`blender -b --factory-startup -P creature_gen.py -- --all creatures.json --out final --preview`, with `TRUE_PREVIEW=1` for reveal renders). It also patched in the smooth shading and fixed the palettes, then checked one contact sheet per iteration. There was no step-by-step Blender driving.
3. Grok Build (cursor-agent) checked all 33 FBX files in Blender (names, slots of 6 or fewer, scale 1, no red gore), synced the slot colours in `CreatureModels.luau`, and ran the gates: stylua, selene, rojo build, and Lune with 11089 assertions and 0 failures.

Files: generator `art/models/creatures/src/creature_gen.py`, raw Codex version `creature_gen.astra_v4.py`, table `creatures.json`, old v3 files in `art/models/_old/creatures_v3/`.

## Vault notes and skills used
- `Millionaires-Club/github/roblox-building-skill/references/art-pipeline-blender.md`: the "Import traps" table (FBX unit scale, `[A-Za-z0-9_]` names only, one colour attribute, headless operators). It shaped the FBX checks.
- `roblox-building-skill/references/art-direction-and-quality-bar.md` §2 "Slop tells by discipline": the generic-look check before accepting. The faceted v3 look and the purple-heavy palette were the two tells fixed.
- Codex skills on the Mac: blender-creature-artist, blender-stylized-style, blender-export-pipeline, blender-qa-review (the stylized-style table on head size and big eyes for cute creatures).
- Shared skills: 3d-asset-pipeline, paid-model-one-shot-brief, ai-usage-ledger, ai-token-efficiency-tactics, no-ai-slop.
All of them were read for technique only. No vault model or image was copied or traced, and every mesh comes from our own scripts.

## Decisions
- Smooth over flat shading: the toy look the owner asked for, at the same triangle count.
- The palette fix was a JSON edit by Grok, which was cheaper than a paid revision.
- Two fin colours sit in the red hue band (102 `#F46953`, 107 `#F46180`). They are body colours, not gore, so they were kept.
- No new objects in the FBX, so the loader, true-form hiding and the asset registry shape stay the same.

## Lessons and pitfalls
- Welding with `bmesh.ops.remove_doubles` drops coincident duplicate faces. Set `material_index` before welding and read the role back from it, because zipping faces against the role list breaks.
- A preview camera framed on the cute form crops the true form. Widen the ortho scale (x1.12) for reveal renders.
- Long waits in one tool call get cut off. Run Blender and agents detached (`nohup`) and poll in short steps.
- The triangle counts in the build log are taken before welding, so they slightly overstate the final meshes.

## Next
- Re-upload: replaces 33 Roblox model assets (one per creature) under the existing ids, after Yiğit approves.
- After upload, check in Studio that `ReplicatedStorage.CreatureModels` holds 33 models and that smooth normals came through.
