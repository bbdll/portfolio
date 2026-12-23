---
name: platform-market-research
description: >-
  Use when researching the market, competitors, platform rules, discovery,
  revenue estimates, pricing, localization or marketing for a Roblox or Steam
  game, or when running the weekly market watch or monthly research diff.
---
# Platform market research

Where to look and what numbers mean. Method, briefs, adversarial trio and verifier: `game-research-playbook`. Load this core plus the ONE platform file you need (`roblox.md` or `steam.md`). Roblox and Steam get equal value; Roblox is the current first priority, so research both where a decision touches both (art, names, tooling).

## Research wiki
- Location: `docs/research/*.md` in the project. First line after the title: `TL;DR:` with 1-3 sentences.
- One file per question (`scope-feasibility.md`, `competitors.md`, ...). Claims tables (`claims.csv`, `verified.csv`) sit next to the file they support.
- Cache conclusions with date and source ids so no agent re-derives them.

## Rules for every finding
- Tag every number: [OFFICIAL] / [TRACKER] / [EST] / [CLAIM] / [LOW]. Estimates are low/mid/high bands with the method written next to them.
- Flag any claim whose source is older than 12 months (`[STALE?]`) and prefer a newer source.
- Platform rules, fees and limits: always fetch live from official docs; never recall from memory. Tracker data is an estimate, never triangulation.
- Gaps an AI alone can't close (market truth, live rules): see `project-risk-and-money` needs table, row 6.
- Decision-critical questions: adversarial trio + blind verifier (`game-research-playbook`). Others: one agent + verifier.

## Watch (one routine, both platforms, not one per skill)
- **Weekly light scan**: new launches and breakouts in our tags/genre, platform rule or fee changes, AI-tool releases, our own analytics deltas. Append 3-10 lines to `docs/research/watch-log.md`.
- **Monthly deep diff**: compare watch-log with the wiki, update changed conclusions, list decisions affected, write `docs/research/monthly-<YYYY-MM>.md` (TL;DR first).
- Watch findings reach the user only inside the single weekly message (contact-sheet link + money asks, `project-risk-and-money`), unless something needs a public post or spending.

## Token rules
Grok does all research, prep and drafts. Claude/ChatGPT only for the final decision memo when it is a high-impact design call, as a one-shot brief (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). One-shot briefs in isolated folders. Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.

## Helper files
- `roblox.md`, `steam.md`: sources, metrics, budgets, export of findings, QA thresholds, compliance, money asks.
- Names: `name-collision-check`.
