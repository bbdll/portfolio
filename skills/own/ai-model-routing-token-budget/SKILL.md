---
name: ai-model-routing-token-budget
description: Use when deciding which AI coding app or model should do a task (Claude Code, ChatGPT Codex, Cursor/Grok Build), budgeting tokens across plans (20 USD Claude and ChatGPT, large Grok Build limit), or splitting work between tools to cut cost without losing quality.
---

# Multi-AI routing and token budget

Context: owner has **small plans on Claude and ChatGPT (about 20 USD each)** and **very large limits on Grok Build (Cursor agent)**. Spend scarce tokens only where quality gain is highest.

## Default routing
| Task | Tool | Why |
|---|---|---|
| Bulk code (modules, UI, services, tests, refactors) | Grok Build / cursor-agent | big limit |
| Skill/rules/docs generation, scaffolding, migrations | Grok Build | volume |
| Research, web lookups, long reading | box/orchestrator tools or Grok Build | cheap |
| Design decisions, tricky architecture, final design doc | Claude (Sonnet default; Opus only for critical review) | quality |
| Roblox Studio interaction via MCP | Claude (connected to Studio) | tooling |
| Targeted debugging and independent code review of specific files | ChatGPT Codex (previous settled model, high reasoning; avoid the newest model if unstable) | second opinion |
| Image/video generation | image tools with their own limits | not chat tokens |

## Token-saving rules
1. Send **files and diffs, not the whole repo**. Use `@file` references or paste only relevant functions.
2. Keep `CLAUDE.md`, `AGENTS.md`, `.cursor/rules` short; push detail into skills loaded on demand.
3. Ask for **unified diffs or file-level edits**, not full-file rewrites, from paid-plan tools.
4. Use cheap model for lookups (`claude -p --model haiku` style flags if available) and bigger only for design.
5. Batch questions: one prompt with 5 specific questions beats 5 prompts.
6. Cache results into docs (`docs/decisions.md`) so other tools don't re-derive.
7. Never loop an expensive model on failing tests; have Grok Build iterate, then ask Claude/Codex once with the failing output.
8. Don't have two paid tools review the same thing; one reviews, one implements.
9. Stop long agent runs with a max-steps limit; summarise state in a file before handoff.
10. Prefer headless one-shot runs (`claude -p`, `codex exec`, `cursor-agent -p`) with scoped prompts for automation.

## Handoff template (file `docs/handoff.md`)
~~~
Goal / Done / Not done / Files touched / Commands to verify / Open questions / Constraints (strict Luau, server authority)
~~~

## Review loop
Grok Build writes -> run linters/tests locally -> Codex reviews only changed files with the checklist (`roblox-code-review-checklist`) -> Claude arbitrates design disputes. Total paid-tool calls per feature <= 2.

## Quality gates that don't cost tokens
selene, stylua, luau-lsp, Lune tests, rojo build, grep for banned APIs (`wait(`, `spawn(`, `loadstring`).
