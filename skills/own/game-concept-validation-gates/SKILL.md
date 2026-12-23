---
name: game-concept-validation-gates
description: Use when deciding whether to continue, pivot or kill a game concept, running an Experience Beta, setting go/no-go KPIs, or scoping an MVP. Provides gate criteria and kill rules.
---

# Concept validation gates

## Gates
| Gate | Evidence | Pass |
|---|---|---|
| G0 Paper | One-sentence loop, twist, clip moment, 3 competitors, differentiator | Team can explain in 10 s |
| G1 Greybox | Core verb playable with placeholder art | 5 testers play 10 min unprompted and ask to continue |
| G2 MVP (1-2 weeks small team) | Core loop + 1 progression axis + offline income + save | No data-loss bugs, FTUE funnel >= 80% to first reward |
| G3 Experience Beta (Creator Hub) | 50-300 real players | D1 >= 12%, avg session >= 8 min [our thresholds] |
| G4 Soft launch | Public, low ads | D1 >= 15%, D7 >= 3%, crash-free sessions >= 99% |
| G5 Scale | RFY traffic grows | Retention holds as traffic rises |

## Kill/pivot rules
- After 2 iteration rounds at G3 with D1 < 12% or session < 8 min: swap the core action (keep progression), or stop.
- If two top-3 complaint clusters are things you cannot fix in a week (e.g. needs networked physics): reduce scope.
- Do not spend on ads to rescue failing retention; ads don't count toward ranking.

## Experiment discipline
One variable per iteration; keep a changelog `docs/experiments.md` with hypothesis, change, metric, result. Compare cohorts of equal size and day-of-week.

## MVP scope guard
Include: core verb, 1 loop reward, 1 currency, 3-5 upgrades, 10-20 collectibles, offline income, saves, mobile UI, one social surface. Exclude: trading, guilds, complex quests, multiple maps. Add after G3.
