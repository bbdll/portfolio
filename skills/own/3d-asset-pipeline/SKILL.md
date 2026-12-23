---
name: 3d-asset-pipeline
description: >-
  Use when planning, generating, scripting, exporting or QA-checking 3D assets
  (models, kits, environments, characters, rigs) for a Roblox or Steam game,
  when writing or updating the 3D style bible, or when running the style stress
  test.
---
# 3D asset pipeline

3D only; 2D/pixel art: `pixel-art-direction`. Load this core + the target platform file. Third-party assets and the registry: `asset-intake-and-registry`.

## Blender rule (ALL AIs, user rule 2026-12-16)
- **No AI drives Blender through Blender MCP** (no step-by-step tool calls, screenshot, check, fix loops). It burns tokens on every round trip.
- Instead, every AI (Claude, ChatGPT/Codex, Grok, any other) writes ONE complete Blender Python (`bpy`) script for the job, then it runs headless: `blender -b -P script.py` (add `--disable-autoexec` when opening untrusted .blend files). Renders/exports are written to files and checked from those outputs.
- Iterate by editing the script and rerunning it, not by clicking in a live viewport. Grok runs reruns and variants; a paid model sees the final failing output at most once.

## Order of decisions
1. Scope and feasibility research first (`game-research-playbook`). **Engine choice is an OUTPUT of research**, not the first modeling step.
2. Write the style bible (`style-bible-template.md`) from research. Stylized styles (low-poly, flat/gradient textures, chunky shapes) hide AI weaknesses; prefer them unless research says otherwise.
3. **Style stress test before committing to a style**: 5 test assets incl. 1 hero-like, 1 animated, 1 modular kit piece, run through the full pipeline to the platform export.
   Pass = at least 4 of 5 pass QA, hours per asset at or under the budget from scope research, and the contact sheet shown to the user.
   Paid tools in the test (Meshy/Tripo/Rodin credits etc.) are spending: add to money asks first.
4. Fun gate on a graybox slice before any hero-asset spending (`prototype-fun-gate`).

## Source art (engine-neutral)
- Author in metres, master `.blend`, export glTF/FBX. Never author directly for one platform; each platform gets an export preset (scale, axis, tri cap and splitting, texture size, naming) in its platform file.
- Open any `.blend` with `blender --disable-autoexec`.

## Generation methods
- **Parametric generators** (Blender Python): paid design model or Grok writes the generator; Grok runs variants. They shine for modular kits and architecture; clean quads for hard-surface and simple creatures, not appealing organic forms.
- Nobody uses Blender MCP (see Blender rule). Scripts only, run with `blender -b -P script.py`. Paid runs: one-shot brief in an isolated folder (`paid-model-one-shot-brief`).
- **Hybrid** (clean parametric base + image-to-3D detail projected/baked via shrinkwrap + multires): CANDIDATE only. Works only when silhouettes and proportions already match closely; must pass the stress test.
- **Image-to-3D** (Meshy, Tripo, Rodin, Hunyuan3D, TRELLIS): small or distant props only; then remesh, re-UV, re-bake, de-light (lighting baked into albedo). Credits are paid: money ask.
- **Retopo**: no promises of clean retopo. Free: Instant Meshes, voxel/quadriflow remesh (mediocre). Quad Remesher is paid: ask.
- Write retopo, bake and LOD scripts when the first asset needs them, then keep them in the repo.
- **AI can't reliably do**: deforming characters (joint/face topology), facial rigs, hands, cloth, hair, hero/combat animation. Cover with base meshes, asset packs (via intake gate), Mixamo (humanoid only, check licence), mocap libraries, commissions (paid ask), or a style that avoids them. Tool/human options: `project-risk-and-money` needs table, row 4.

## QA (automated script + renders)
- Checks: poly count, non-manifold geometry, flipped normals, UV overlap, texel density, scale, pivot, naming. Output a turntable render.
- **Deformation test** for anything that animates: auto-rig, pose 5 extreme poses, render, check for collapsing joints. Clean topology that deforms badly is the real failure.
- Performance budgets per platform file.
- Vision checks are a coarse filter: Grok auto-rejects only clear failures (broken silhouette, wrong palette, obvious artifacts). Hero assets go on the weekly contact sheet, shown to the user, not asked. Taste judgement: `project-risk-and-money` needs table, row 3.
- Record results in the registry row (`asset-intake-and-registry`).

## Storage
- Git LFS for binaries with file locking; paid LFS tiers are an ask. `.cursorignore` (and agent ignore files) exclude binaries.
- Weekly encrypted off-machine backup of .blend and source art to Google Drive; the encryption key lives in the user's vault, never in the repo or a skill.
- Long jobs run visibly on the user's Mac.

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens.

## Helpers
`roblox.md`, `steam.md` (platform presets, budgets, QA), `style-bible-template.md`.

## Creature and stud-voxel modelling notes (vault, 2026-12-16)
- **Creature design prompts** (image tools): one creature per prompt, about 80-140 words; open with the style line (e.g. blocky voxel / stepped cubes, no round shapes, when that is the target style); state role ("the rarest creature of ..." raises effort), one clear pose, literal anatomy ("not a box body"), colours as main tone + lighter edges + one glow colour, signature features with size words, at most 2-3 small effects; end with "front, side and 3/4 view on a plain background". Leave studs/material textures out of the design image if the build adds them later.
- **Stud / voxel creatures**: one continuous model-wide grid of square studs so studs line up across neighbouring boxes; few big stepped boxes; one hue in about 4 tones with fixed jobs (light tops, main, side, dark underside) plus small saturated accents; cute look = head scaled ~1.3 around the neck. Glowing eyes are ONE flat glow colour (no hot centre or glint inside the glow). Keep glow to eyes, cores and lures; make markings and cracks solid bright colours instead.
- **Model quality bar before a prop/creature enters the game**: judge each asset in close-up renders (front + back, one asset per image), not only on a kit sheet. Reject bare boxes, single spheres, no bevels, one colour, floating/poking parts, blocky joints. Require a layered silhouette (base + body + top detail), 3+ palette materials, real joints and some secondary detail.
- **Big shapes first**: compare silhouettes against the concept/reference before detailing. Common misses: wings as flat triangles, necks too short, bodies too slim, eyes covered or protruding.
- **Roblox limits**: ~20k triangles per MeshPart; split rigged models per bone/region; separate simple collision boxes (visual mesh CanCollide off).
- Review side by side with the reference; when re-rendering to the same path, save under a new name so image viewers do not show a cached copy.
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.
