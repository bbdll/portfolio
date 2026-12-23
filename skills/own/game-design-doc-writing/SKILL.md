---
name: game-design-doc-writing
description: Use when writing or reviewing a game design document, feature spec, or direction doc: the structure, level of detail, numbers to include, decision logs, and handoff to code agents. Keeps docs short, testable and source-of-truth.
---

# Game design doc (GDD) writing

## Principles
- One **source of truth** `docs/DIRECTION.md` (concept, pillars, loop, numbers); features specs link to it. Other docs: `economy.md`, `art-style.md`, `ui-flow.md`, `live-ops.md`, `tech.md`, `decisions.md`.
- Write for a code agent: unambiguous, with numbers, edge cases and acceptance tests. No marketing prose.
- Mark each fact with tag [DECIDED] / [ASSUMPTION] / [OPEN] and each external number with source tag.

## DIRECTION.md outline
1. One-sentence pitch + target player + platform (mobile-first).
2. Pillars (3): e.g. "10-second readable", "something grows while away", "show off rare moments".
3. Core loop stack (see `game-core-loop-design`).
4. FTUE script (timeline, `ftue-first-60-seconds`).
5. Systems list with owner and status.
6. Economy summary (currencies, faucets/sinks, pity, prices).
7. Monetization with fairness rules.
8. Social and viral features.
9. Live ops calendar (first 8 weeks).
10. Metrics and gates (D1/D7, session; kill criteria).
11. Risks and mitigations.
12. Out of scope (for MVP).

## Feature spec template
~~~
Name / Goal metric (which KPI) / User story
Rules (numbered, with numbers) / Edge cases / Server vs client responsibilities
Data model (fields, types, limits) / Remotes (name, args, validation)
UI (screens, mobile layout) / Analytics events / Acceptance tests (given-when-then)
Out of scope / Dependencies
~~~

## Decision log
Date, decision, alternatives, reason, owner; update when direction changes; agents read it first.

## Review checklist
Can an agent implement from this without questions? Are all numbers defined? Is the KPI named? Are exploits considered? Is there a test? Is anything sourced from IP we can't use?

## Anti-patterns
50-page docs nobody reads; undated claims; conflicting numbers in two files; features without metrics.
