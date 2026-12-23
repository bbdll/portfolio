---
type: job-note
project: Skip and Summon
job: roblox-feel-v7
date: 2026-12-17
commit: 83de9ea
status: "committed locally on main, waiting for Roblox upload approval"
tags: [roblox, blender, creatures, roblox-feel]
---

# Roblox-feel v7 creature models

[[SkipAndSummon]] · [[Cute-Forms-v6]] · [[True-Forms-v5]]

## What changed

Yiğit asked for the creatures to match the look of popular Roblox games, at a similar quality level. All 33 creatures were rebuilt in that Roblox-feel style: chunky toy-like forms, clean flat colour blocks and silhouettes that stay readable at game distance. Both the cute form and the true-form reveal were redesigned.

The work ran as seven Codex batches (b1: 6 creatures, b2 to b4: 5 each, b5 to b7: 4 each). Every batch passed the Blender 5.2.2 headless export and `verify.py`.

## Checks

- Triangle budgets: 5,000 for the smaller creatures, 6,000 for the larger ones. All 33 are within their limit. The highest count is 207 hush jelly at 5,697.
- Object scale is 1.0 on every FBX.
- Each mesh uses at most 6 material slots.
- The cute shell shows 0 leak pixels from all four sides.
- Repo gates after the rollout: `stylua --check .` clean, `selene common places tests` 0 errors and 0 warnings, `rojo build places/main/default.project.json` built, `lune run tests/run` (rokit lune 0.11.2) passed with 11,094 assertions.

## Previews

![[img/creatures_roblox_v7_cute.jpg]]

![[img/creatures_roblox_v7_true.jpg]]

Repo copies: `art/models/sheets/creatures_roblox_v7_cute.jpg` and `art/models/sheets/creatures_roblox_v7_true.jpg`. Source sheets on the Mac: `~/ssx/roblox-feel-all33/all33_roblox_cute.jpg` and `all33_roblox_true.jpg`.

## Files

- New meshes and previews: `art/models/creatures/`, true-form previews in `art/models/creatures/trueform_previews/`.
- v6 FBX, PNG and true-form previews moved to `art/models/_old/creatures_v6/`.
- Generator: `art/models/creatures/src/creature_gen.py` (copy kept as `creature_gen.astra_roblox_v7.py`). Notes: `art/models/creatures/src/POLISH_roblox_v7.md`.
- Triangle table for all 33: `art/models/MANIFEST.md`, section "Roblox-feel v7 (2026-12-17)".

## Git and upload status

Commit `83de9ea` ("Ship the Roblox-feel v7 creature meshes (33/33)") is on local `main` and contains only `art/models` changes. Nothing was pushed, and nothing was uploaded to Roblox.

`CreatureModels.luau` still points at the v5 model ids. The game keeps showing the uploaded v5 models until the v7 upload is approved and the ids are rewired.
