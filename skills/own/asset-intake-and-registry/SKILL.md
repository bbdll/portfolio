---
name: asset-intake-and-registry
description: >-
  Use when considering, downloading, cleaning or approving any free third-party
  asset (Roblox Creator Store, asset stores, CC0, itch, Fab) for a Roblox or
  Steam game, when registering any asset (3D, UI, VFX, SFX, music) or changing
  its status, or when producing the asset registry, Steam AI-disclosure export
  or credits.
---
# Asset intake and registry

Free third-party assets are scanned widely, even for a 1% chance of use, but enter only through this strict gate. One registry, `assets.csv`, covers 3D, UI, VFX, SFX and music and every source (generated, scripted, store, commissioned). Load this core + the platform file.

## Candidate scan (cheap, always allowed)
Search widely and add promising finds to the candidates list: URL, thumbnail, one-line why. **No download.** Bookmarking is free; importing costs review time. A candidate enters quarantine only when a real task needs it.

## Gate order (licence before quarantine: never download what we can't use)
0. **Candidate list**: URL, thumbnail, why; no download.
1. **Free check**: must be free. Paid assets are a money ask.
2. **Licence + IP check + snapshot**: reject NC and ND; reject unclear terms (common on itch); CC-BY needs an attribution line; check engine restrictions and platform permissions (`allowed_platforms`); reject ripped franchise/game IP. Save a snapshot of the licence text/page at download time (`licence_snapshot_path`). AI status unstated -> `ai_content=unknown`.
3. **Quarantine**: separate empty project, place or folder. Never the main project.
4. **Whitelist rebuild + scan report**: rebuild only whitelisted content types (mesh, texture, audio, materials) into a fresh asset. The blacklist scan is a record only (`scan_report_path`), never the gate. Malware found -> reject, and reject that author's other assets.
5. **Clean intermediate export**: FBX / glTF / PNG / WAV. Only the intermediate enters the real project; the original package never does.
6. **Style fit or restyle**: Grok contact sheet against the style bible (`3d-asset-pipeline`). Restyle (material swap, palette remap) by Grok under a hard time cap (`restyle_minutes`); over the cap -> make it ourselves.
7. **Re-upload where the terms allow** (record new id) + registry row. Only then `status=approved`.

## Community Discord vaults and free drops (added 2026-12-16)
- Treat attachments from Discord resource servers (e.g. the Roblox Dev Vault archives) as untrusted third-party assets: candidate list only until a task needs them.
- Licence first: many free drops allow use in your own games but forbid reselling/redistributing the pack or skill; some skills are proprietary (personal use only, no derivative skills). No licence file = licence-unclear -> do not import until clarified.
- Skill/UI kits ship Luau source and installers: step 4 whitelist rebuild means strip ALL scripts from models; re-implement needed behaviour ourselves instead of running kit scripts or install_*.luau.
- ".rbxl/.rbxm maps" from other games can contain scripts even when posted as "clean" or "safe"; a poster's "safe" claim is not evidence. Decode and list Script/LocalScript/ModuleScript, `require(<id>)`, `loadstring`, HttpService use.
- Reject pirated copies ("leak" links to paid add-ons) and DM-only items.
- Free MCP plugins (Studio plugins) are never installed (existing rule).
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Registry (assets.csv)
Columns in `templates.md`. Every asset, including our own generated ones, gets a row with provenance (`source`, `tool_or_store`, `script_or_prompt_hash`). Update the row when status changes; don't keep side lists.

## Views (generated from the registry, never edited by hand)
- **Steam AI disclosure export**: assets with `ai_content` partial/full/unknown, split into pre-generated and live-generated. Submission is an owner action.
- **Credits file**: built from `attribution_line`.
- **Copyright-risk note**: pure AI output may not be copyright-protectable; list `ai_content=full` assets for `docs/risks.md` (`project-risk-and-money`).

## Rules
- Never install free plugins (a plugin can change the whole place or project).
- Assets owned by others can be moderated or deleted later; re-upload cleaned versions under our account where allowed.
- Free does not mean commercial.
- Back-audit: assets imported before this gate get a one-time pass through steps 2-7; record results.

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.

## Helpers
`roblox.md`, `steam.md` (platform rebuild rules, permissions), `templates.md` (columns, enums, view formats).
