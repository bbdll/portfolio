---
name: paid-model-one-shot-brief
description: >-
  Use right before launching any Claude or ChatGPT/Codex job (design, visuals,
  3D models, critical review) or a paid revision: builds and lints the minimal
  one-shot brief and isolated folder, picks rubrics, and checks the result, so
  the paid model finishes in one run with the fewest tokens and full quality.
---
# Paid-model one-shot brief

Goal: a Claude or ChatGPT job that gets it right in one run, reads nothing it doesn't need, and outputs only the artifact. Model ids only via aliases in `~/.ai-usage/models.md`.

## Before writing the brief
1. Is it a **key job** on the project's `docs/key-jobs.md`? Key jobs go to the paid model, never Grok (`multi-ai-task-routing-token-budget`). Non-key jobs follow the escalation ladder there.
2. Check the paid plan's status and reset time (`ai-usage-ledger`). If low or out, queue the job; never run a cut-down version.
3. Grok prepares every input: reference images, measurements, hex colors, blockout or skeleton, constraints, Grok's 3-5 directions for key jobs. The paid model should never research or explore.

## Isolated folder
Only `BRIEF.md`, `refs/` (small, compressed), `out/`. For a revision also the revision files below. `~/.ai-usage/paid-run.sh` refuses unexpected files and `refs/` over `REFS_MAX_MB` (default 8).

## BRIEF.md template (aim for under ~300 words)
The gate looks for these sections by name (synonyms in brackets).
```
## Goal            [Task]
<one sentence>  Surface: <claude | codex | chatgpt-chat-image>; alias: <alias>; effort: <level>
## Deliverable     [Deliverable path/format]
<exact file(s), format, path in out/>
## Specs
<numbers, colors, sizes, style rules>
## Refs            [References]
<refs/file - what to take from it>
## Constraints
<must / must not>
## Done-when       [Done when]
<checkable criteria>
## Creative freedom
<where the model may decide freely; "none" if none>
## Directions      (key jobs) Grok direction A..E, paths or short descriptions
Output rules: write only the deliverable files. No explanations, no summaries, no questions. If something is ambiguous outside the creative-freedom zone, pick the option closest to the references and continue.
```

## Brief lint (CANONICAL; run before every paid job)
- [ ] Every ref exists in `refs/` and is named in the brief; no unnamed refs.
- [ ] No contradictions between Goal, Specs, Constraints and Done-when.
- [ ] Done-when is checkable (observable pass/fail, numbers where possible).
- [ ] Exact deliverable path and format given.
- [ ] Creative-freedom zones explicit.
- [ ] Sections present: Goal, Refs, Deliverable, Done-when, Creative freedom (paid-run.sh checks presence automatically).
- **Grok dry-run** only lists gaps and ambiguities in the brief. It never role-plays or imitates the paid model.

## Rubrics (CANONICAL)
- Use a rubric only for deliverable types made 3+ times (e.g. hero creatures, UI screens).
- Rubric = criteria from Done-when + 2-3 reference examples showing the range (weak / good / excellent).
- Add an **appeal** item for hero items, judged by the owner on the weekly contact sheet; Grok never scores appeal.

## Surface
- 3D: Codex writes a parametric Blender Python script (not chat); paid runs never use Blender MCP; Grok runs `blender -b -P`.
- Image key visuals: ChatGPT image generation (its own limit), not `codex exec`.
- Design decisions: `claude -p --model <design alias>`.
State the surface in the brief.

## Launch
- Always through `~/.ai-usage/paid-run.sh <claude|codex> <folder> <alias|model> <effort>`: it lints the brief, checks refs size and folder contents, queues when the plan is low/out, passes an explicit effort and logs usage.
- Claude flags: explicit `--model`, `--effort`, tools limited to the folder, no MCP, `--output-format json`.
- Codex flags: explicit `-m`, `-c model_reasoning_effort=...`, `--json`, sandbox limited to the folder.
- Headless, one shot, fresh session.

## After the run
- Free checks first (open, render, lint, test).
- Grok scores against Done-when (and rubric if one exists). Only the owner's eye decides taste revisions on hero items.
- Grok makes technical fixes and exports.
- **Revision (CANONICAL)**: at most one paid round. Give the **diff + the critique + the original BRIEF.md**, never chat history, no new refs unless the critique needs one.
- If unusable, rewrite the brief (the brief was the problem) before one more run; log why.

## Logging
Record rounds, pass/fail, reason, effort and usage fields in the ledger (`ai-usage-ledger`).
