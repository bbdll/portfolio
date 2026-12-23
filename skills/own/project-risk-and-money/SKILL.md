---
name: project-risk-and-money
description: >-
  Use when a task might cost money or Robux, when preparing the batched money
  asks or the single weekly message to the user, when updating the project risk
  register, or when checking which gaps need a tool, a device, testers or a
  human.
---
# Project risk and money

Cross-project. Kept separate from `ai-usage-ledger` (token quota only), which stays lean.

## When to ask the user
Ask the user ONLY before spending money or Robux, or before public posts. Everything else: decide, do, report.

## Money asks
- File: `~/.ai-usage/money-asks.md` (format in `templates.md`). Every money item from any skill or project goes here with est. cost, why, decision point, status.
- **Batch**: ask all open items as ONE message at a decision point (style stress test, fun gate pass, engine choice, launch).
- **Blocking ask** (work can't continue without it): send right away, still as one message listing all open items.
- Before adding an item, check the needs table below: free tools first; paid only if the free path fails.
- Never spend, subscribe or pay without the user's explicit approval.

## Weekly message
At most ONE message to the user per week, combining: the hero-asset contact-sheet link (one link, not inline images), open money asks, and notable watch findings (`platform-market-research`). Exception: a blocking ask.

## Needs: tool or human (gaps an AI model alone can't close)
| # | Gap | Free tool | Paid tool (money ask) | Human |
|---|---|---|---|---|
| 1 | Fun | Free test place / itch / Discord builds (`prototype-fun-gate`) | Steam Playtest needs Direct fee | Real playtesters |
| 2 | Real performance | Physical low-end Android reference phone (Roblox); engine profilers, MicroProfiler | Buy the reference phone, a min-spec PC or a Steam Deck if not owned | - |
| 3 | Taste of hero assets, capsule, key art | Contact sheet link | - | Owner's eye on the weekly contact sheet |
| 4 | Organic retopo, rigging, face and hero animation | Instant Meshes, quadriflow, Mixamo or animation packs | Quad Remesher, animation packs, rigger/animator commission | Human rigger/animator |
| 5 | Legal clearance | Name collision check (not clearance) | Trademark professional before paid launch/marketing | Trademark professional |
| 6 | Market truth | Trackers (as [EST]) + own analytics + live fetch; platform rules always fetched live, never recalled | Paid tracker tiers if needed | - |
| 7 | Audio mastering and listening | QA script, phone-speaker check | Human composer or licensed main theme | Composer; real-speaker listening |
| 8 | Photosensitivity | PEAT | Harding FPA | - |
| 9 | Localization | Platform auto-translation, localization tables | Paid native review | Native reviewers for top languages; owner covers Turkish; community for the rest |
| 10 | Account and platform actions | - | Fees involved are asks | Owner only: publishing, fees, Steam forms, AI disclosure submission, Roblox maturity questionnaire, DevEx/payout |
| 11 | Image-to-3D and texture generators | Open-source local models (Hunyuan3D, TRELLIS) where hardware allows | Credit-based services (Meshy, Tripo, Rodin) | - |
Platform rules are always fetched live, never recalled (row 6).

## Risk register (monthly, docs/risks.md per project)
Format in `templates.md`. Categories: scope; legal / AI disclosure / copyright of pure AI output; platform rule changes; solo burnout / timeline; asset-licence drift. Update alongside the monthly research diff; link decisions.

## Routing
Routing: Grok does all code, prep, drafts and research; Claude/ChatGPT only for a few high-impact design jobs, as one-shot briefs in isolated folders (`multi-ai-task-routing-token-budget`, `paid-model-one-shot-brief`). Model ids only via aliases in `~/.ai-usage/models.md`. Never lower quality to save tokens. Long jobs run visibly on the user's Mac.

## Helpers
`templates.md`, `roblox.md`, `steam.md` (platform money items and risks).
