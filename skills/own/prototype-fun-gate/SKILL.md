---
name: prototype-fun-gate
description: >-
  Use when building or evaluating a playable prototype or vertical slice,
  setting up playtests, telemetry or feedback collection, checking mobile/UI
  usability and accessibility, or planning update and event cadence, for a
  Roblox or Steam game.
---
# Prototype fun gate

Goal: prove the core loop is fun before spending on hero assets or final art. Load this core + the platform file. Real playtesters are a gap AI can't close (`project-risk-and-money` needs table, row 1).

## Gate
1. Build a **graybox vertical slice** with zero final art: core loop, controls, feedback timing, one full session arc.
2. Instrument telemetry from the first build (plan below).
3. **5-10 testers**: qualitative "is it fun?" with session notes (template). Not numbers.
4. **20+ players** before trusting metrics: median session length, voluntary second session rate, "would wishlist" / "would return" %.
5. Decide go / iterate / kill against thresholds set in scope research (`game-research-playbook`). Record in `docs/decisions.md`.
6. Only after pass: hero-asset and final-art work (`3d-asset-pipeline`).

## Collection / creature-summon loops (added 2026-12-16)
- First-minute test: can a new player complete the core action and see a creature reveal within ~60 s without reading? Teach risk/rewards by play, not text.
- Reveal pacing: anticipation -> crack/burst -> rarity-scaled reveal; skippable in auto/repeat mode; presentation scales with rarity.
- One weighted table feeds both the roll and the odds display.
- Pacing is judged on median and p90/p99 waits per tier (median ~0.69/p, p90 ~2.3/p attempts), not the mean; the unlucky tail needs pity, tokens or fragments.
- Duplicates need a use (variants, fusion, index); keep inventories usable on phones; cap visible animated creatures and use client-side idle motion.
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Telemetry plan
- Events: session start/end, first-session milestones, onboarding steps, core-loop actions, deaths/fails, purchases/economy, quit point.
- Store raw events; Grok computes medians and funnels. Never collect personal data beyond what's needed.

## Feedback pipeline
Feedback (notes, comments, surveys) -> `feedback.csv` (`templates.md`) -> Grok tags by theme (fun, confusion, difficulty, controls, bugs, pacing, UI) -> counts per theme -> top issues to fix list.

## UI and accessibility (from the start)
- Touch targets, safe areas/notches, text scaling, input handling: platform file.
- Accessibility: key/button remapping, subtitles/captions for audio cues, colourblind modes, reduce-flashing (`audio-vfx-direction`), text size options.
- Test UI in the fun gate sessions.

## Cadence
Write an update and event cadence plan (update frequency, content per update, platform events) once the gate passes; track it against competitors (`platform-market-research`).

## User contact
Tester recruiting that posts publicly needs the user's approval. Results go into the single weekly message. Money items batched (`project-risk-and-money`).

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.

## Helpers
`roblox.md`, `steam.md`, `templates.md`.
