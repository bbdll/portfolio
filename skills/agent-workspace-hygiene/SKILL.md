---
name: agent-workspace-hygiene
description: >-
  Use when setting up or maintaining a repo or skill set that several AI coding
  agents (Grok Build/cursor-agent, Claude Code, Codex) work in: ignore files,
  short rule files, compact handoffs, fresh sessions, log archiving, skill
  hygiene and rule sunset, so no agent wastes tokens reading noise.
---
# Agent workspace hygiene

Most wasted tokens come from agents reading things they don't need. Set this up once and keep it up.

## Ignore noise
- `.cursorignore` (Cursor/cursor-agent): logs, build output, binaries, large generated files, archives, assets (e.g. `.orchestra/logs/`, `build/`, `*.rbxl`, `*.blend`, `refs/`, `node_modules/`).
- Claude Code: deny reads of the same paths via `.claude/settings.json`.
- Other tools: their ignore mechanism, or keep noise outside their folder.

## Short rule files
- AGENTS.md, CLAUDE.md and .cursor/rules under about 60 lines: goal, hard rules, where details live.
- Detail in docs and skills loaded on demand. Never repeat the whole design doc.

## Compact handoff and fresh sessions (CANONICAL)
- One current-state file (Goal / Done / Next / Files touched / Verify commands / Rules), rewritten rather than appended, with a soft target of about 40 lines.
- The handoff **links to decision records** (`docs/decisions.md`, `docs/key-jobs.md`) instead of restating them.
- Old progress lines go to `HANDOFF-archive.md`, which agents are told not to read.
- **Fresh session per job, for Grok too** (context rot). The next session starts from the handoff.

## Logs
- Job logs go to an ignored folder. Orchestrators read only the final result line, never the whole stream.
- Compress old logs regularly.

## Prompts
- Name exact files and sections; "do not read other files unless required"; edit only listed files.

## Skill hygiene (CANONICAL)
- Core SKILL.md around 80 lines as guidance; detail in helper files (`roblox.md`, `steam.md`, `templates.md`).
- Descriptions precise: one line on WHEN to use the skill.
- Each rule has ONE canonical home; other skills link to it (see CANONICAL-HOMES list kept with the skill drafts).
- **C1 consistency lint**: whenever any skill changes, Grok checks all skills for contradictions and duplicates before the change is final.

## Rule sunset (CANONICAL)
- Every rule records **date, reason and the failure it prevents**.
- Rules the owner stated himself never expire.
- Bot-made rules without a reason are flagged at the weekly review; never auto-deleted.

## Check weekly (part of the ledger routine)
Rule files still short, ignore lists cover new output folders, archives pruned, C1 lint clean, unreasoned bot rules flagged.
