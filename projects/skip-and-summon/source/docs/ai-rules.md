# AI tool rules (detail; AGENTS.md has the summary)

## Plans
- Grok Build / cursor-agent: large limit. Does all coding, reviews, UI copy, Studio MCP world build and play-tests (grok-4.7-xhigh).
- Claude Pro: low weekly limit; paused until reset.
- ChatGPT Plus / Codex: low; no code or review. Reserved for 2–3 one-shot gpt-6.3-astra design jobs after reset.
- Principle (Yigit): minimum tokens but never lower quality. Save by preparation, isolation and artifact-only output, not by cutting reasoning effort.

## Astra job protocol
1. Grok prepares everything first: reference images, dimensions, hex colors, blockout, style rule (docs/map-design-research.md stud style: stud MaterialVariants, trim bands, posts, chunky blocks, oversized props, outlined 3D letters).
2. Astra runs in an isolated empty folder containing only BRIEF.md + refs/ (never the repo, never the GDD).
3. One one-shot run per asset: `codex exec -m gpt-6.3-astra -c model_reasoning_effort=high` (keep full reasoning; savings come from the small context and no iteration).
4. Output only the .blend or a Blender Python script (Blender: /Applications/Blender.app/Contents/MacOS/Blender --background --python), no explanations.
5. All touch-ups and export fixes (FBX/OBJ, scale, pivots, Roblox import) by Grok. Never a second Astra round.

## Reviews
Diff-only, checklist-driven (roblox-code-review-checklist), max one per batch (combine small batches), none for trivial or docs-only changes, only after free gates pass. One fix pass for P0/P1; P2 to docs/reviews/p2-backlog.md for a later cleanup batch.

## Prompts
Short; point to files and GDD §§; batch all asks in one prompt; list editable files; forbid whole-repo/whole-GDD reads; iterate gate failures inside the same job.


## Astra efficiency extras
- Ask for parametric generators: e.g. one Blender Python script that builds creatures (or stones/launchers) from parameters in the stud style; Grok then creates every variant for free.
- Bundle the hero models into one brief where feasible.
- Grok dry-runs each brief first to remove ambiguities.
- Refs: 2–4 max, downscaled and cropped.
- Fresh session, stable prompt prefix; disable all MCP servers not needed in that run (e.g. -c mcp_servers={} or a clean CODEX_HOME profile).

## Grok model (Yigit 06:04: tokens limited, Grok included)
- grok-4.7-xhigh: hard logic (server, economy, data/receipts, anti-cheat), reviews of risky code, key design.
- grok-4.7-high: client UI/feel, Studio world build, normal feature work.
- grok-4.7-medium: docs, simple edits, mechanical tasks.
- Pass the model explicitly (run_cursor.sh NAME MODEL). Scoped prompts, free gates first, diff-only reviews. Quality of the game must still end up genuinely good.
