---
name: game-research-playbook
description: Use as an orchestrator when delegating and synthesising multi-bot or multi-agent game research: splitting questions among research agents, briefing them, requiring source tags, reconciling conflicting findings, and turning results into a decision and design doc inputs.
---

# Game research playbook (orchestrator)

## Delegation pattern
1. Split into **independent** research briefs (no shared conclusions): (a) current hits and chart data, (b) rules/traps of 2023-2026 breakouts, (c) platform rules and algorithm, (d) economy benchmarks, (e) art/UX references, (f) policy and IP risk.
2. Each brief states: the one question, deliverable path (`/workspace/shared/<game>/<topic>.md`), required **source tags** ([OFFICIAL]/[TRACKER]/[CLAIM]/[EST]/[LOW]), "list what you could not reach", length (2-4k words), and "end with a ranked recommendation".
3. Prefer two agents on the **same** decision-critical question independently, then compare.
4. Use cheap/large-limit tools for research; keep paid-plan tokens for decisions.

## Brief template
~~~
Question: ...
Context (1 paragraph, no leading conclusion): ...
Deliver: markdown at <path>, TL;DR first, tables for comparisons, inline source links
Rules: tag every number; flag unverifiable; no invented data; date everything (today = <date>)
Done when: <specific outputs, e.g. 10 rules, 12 traps, 3 concepts ranked>
~~~

## Reconciling findings
- Agreement across independent agents -> high confidence. Disagreement -> list both, check primary source, decide with an explicit reason.
- Discount [CLAIM] and bot-inflated peaks; prefer retention and playtime over peak CCU.
- Convert findings to **testable design rules** with numbers and a metric (`game-concept-validation-gates`).

## Decision record (docs/decisions.md)
Question / options (3) with scores on: retention potential, clip potential, build cost, differentiation, monetization fairness, risk / choice / kill criteria / date.

## Output to the user
Short: what was found (3-5 bullets), what you chose, what you need from them (if anything), and what happens next. Avoid pasting docs; link paths.

## Checks before announcing a decision
Name collision check done; policy risks checked (`roblox-monetization-ethics-policy`); plan within token budget (`multi-ai-task-routing-token-budget`).
