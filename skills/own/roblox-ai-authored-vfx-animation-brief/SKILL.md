---
name: roblox-ai-authored-vfx-animation-brief
description: >-
  Use when briefing a paid AI model (e.g. Codex) to author Roblox VFX or
  animations as parametric Luau/data in one shot, and when checking and
  integrating its output.
---
# Briefing AI models to author Roblox VFX and animations

Follow `paid-model-one-shot-brief` for the folder layout, brief lint, launch and revision rules, and `multi-ai-task-routing-token-budget` for whether the job is worth a paid run. This skill adds only the VFX/animation-specific content.

## Division of work
- **Prep (free/orchestrating agent)**: collect references (downscaled contact sheets), rig info (part names, hierarchy, joint type), existing preset/animation data formats, texture ids from the manifest, style rules, frame timings. Put them in the isolated job folder.
- **Paid model**: writes parametric Luau modules / data tables only.
- **Integration (code agent)**: runs the generators in Studio/Lune, previews, fixes technical issues, wires ids, runs gates.

## Output contract
Ask for **data + small builders**, never for a whole game system:
- VFX: `return { id = "...", lifetime = 1.2, tier = "combat", emitters = { { name = "Flash", props = {...}, emit = { count = 1, delay = 0 } }, ... }, beams = {...}, trails = {...} }` plus one shared builder that turns data into instances (written once by the code agent).
- Animation: a pose table (`{ {t = 0, poses = {UpperTorso = {0, 0, 0}}, ease = "CubicV2"}, ... }`, markers list) consumed by the project's KeyframeSequence builder (`roblox-code-authored-animation`).
- Cutscene: timeline data (`roblox-cinematic-cutscenes`).
Parametric: expose the few numbers that matter (scale, colour, timing) at the top of the file.

## Brief add-ons (paste into Specs / Constraints)
```
Specs:
- Rig: <R15 | custom>, joint type <Motor6D | AnimationConstraint>, part names: <list or file refs/rig_parts.txt>
- Frame rate basis: 60 fps; give timings in seconds.
- Move data: startup <n> f, active <n> f, recovery <n> f; markers required: HitStart, HitEnd, VFX, SFX, Cancel.
- Style: <flat 2D anime / stylised>, palette per meaning: <...>; blend modes: additive for glow, normal for ink/smoke.
- Textures available (ids in refs/textures.json): <names + grid, e.g. slash_ink_4x4>.
- Output schema: <path to schema file>; output files: out/<name>.luau
Constraints:
- Use current API names: ParticleEmitter.FlipbookLayout (Grid2x2/Grid4x4/Grid8x8/Custom), FlipbookMode OneShot for slashes,
  Animator:LoadAnimation (not Humanoid:LoadAnimation), AnimationTrack:GetMarkerReachedSignal (not KeyframeReached),
  PoseEasingStyle.CubicV2 (not Cubic).
- VFX must be client-spawnable presets; no server-side instance creation, no remotes.
- Budgets: <= <n> emitters per effect, <= <n> particles per burst, largest particle size <= <n> studs.
- No red blood/gore if the rating forbids it: <policy>.
Done-when:
- Files load in Luau (syntax check passes); data matches schema; markers present at active frames.
- Layer stack follows anticipation/impact/dissipation; timings within the move data.
```

## Token-lean tactics
- One effect family or one character's move set per run; batch similar items (e.g. all hit effects) in one run rather than many runs.
- Provide the schema and one example output instead of prose explanation.
- Ask for artifact-only output; no explanations.
- Reference images: small contact sheets, not videos.

## Example one-shot brief skeleton
```
## Goal
Author data modules for 3 hit effects (light, heavy, finisher) as layered 2D stylised VFX presets.
## Deliverable
out/hit_light.luau, out/hit_heavy.luau, out/hit_finisher.luau, each returning the VFX schema in refs/vfx_schema.luau
## Specs
... (add-ons above)
## Refs
refs/textures.json - available sheets and grids
refs/style_sheet.png - target look (shape language only)
refs/example_hit.luau - one approved preset showing format
## Constraints
... (add-ons above)
## Done-when
... (add-ons above)
## Creative freedom
Shape choice and secondary layers; not palette meaning or timings outside move data.
Output rules: write only the deliverable files.
```

## Checking the result (free first)
1. Syntax/type check (luau-analyze or Lune load).
2. Schema validation script: required keys, ranges, marker names, texture names exist in the manifest.
3. Budget check: emitter counts, burst sizes, lifetimes.
4. Build and preview in Studio: register animation temporarily (`AnimationClipProvider:RegisterAnimationClip`, Studio only), step frames, capture screenshots/GIF.
5. Run `roblox-vfx-animation-qa-checklist`.
6. Revision: at most one paid round with diff + critique + original brief (`paid-model-one-shot-brief`).

## Pitfalls
- Model invents API names or uses deprecated ones: list the allowed names in the brief.
- Model writes runtime systems (remotes, replication): forbid; integration owns that.
- Hard-coded asset ids that don't exist: give the manifest.
- Output that ignores the rig hierarchy: include the part list.

## Sources
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://create.roblox.com/docs/reference/engine/enums/ParticleFlipbookLayout
- https://create.roblox.com/docs/reference/engine/classes/AnimationTrack
- https://create.roblox.com/docs/reference/engine/enums/PoseEasingStyle
- https://create.roblox.com/docs/reference/engine/classes/AnimationClipProvider
- https://devforum.roblox.com/t/deprecating-loadanimation-on-humanoid-and-animationcontroller/857129
