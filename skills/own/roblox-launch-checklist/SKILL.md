---
name: roblox-launch-checklist
description: Use when preparing to launch, publish or update a Roblox game: pre-launch gates, store page, compliance, monitoring, rollback and post-launch week plan. P0/P1/P2 checklist with Saturday update runbook.
---

# Roblox launch checklist

## P0 (do not launch without)
- [ ] Core loop fun in greybox; FTUE: first reward < 20 s, >= 80% reach it.
- [ ] Saves tested: rejoin x50, shutdown, multi-server; migrations ready; backup plan for bad deploy.
- [ ] Server authority and rate limits verified with an exploit test script.
- [ ] Paid random items show odds; region restriction handled; ProcessReceipt idempotent.
- [ ] Maturity questionnaire honestly completed; no copyrighted IP; name check done (`game-name-trademark-check`).
- [ ] Mobile playable on a low-end phone at >= 30 FPS; no crash in 30 min.
- [ ] Analytics funnel/economy events live; Creator Hub dashboards open.
- [ ] Private servers, settings (audio, shake, flash), report/block UI present.
- [ ] No like/favourite rewards; no off-platform payment/links in game.

## Compliance and store-art additions (vault, 2026-12-16)
- [ ] Odds shown as final per-outcome percentages (tier x item x variant flattened), from the same table the server rolls; update live while a paid luck/boost (including a server-wide boost bought by someone else) is active; capped/unreachable rarities shown as 0%.
- [ ] Pity: show this player's next-roll odds and the pity rule; pity counters saved in the profile (never reset on rejoin).
- [ ] Maturity questionnaire answered for the maximum gore/violence the game can show; stylised non-blood gore (e.g. purple goo) documented.
- [ ] Thumbnails: one focal subject, readable face/creature emotion, passes a greyscale separation check, readable at phone tile size; store art matches in-game content level.

## P1 (strongly recommended)
- [ ] Experience Beta result: D1 >= 12%, avg session >= 8 min.
- [ ] Icon + 5 thumbnails + trailer; thumbnail A/B started.
- [ ] Offline income + daily streak + rotating shop live.
- [ ] Social surface (announcements, visits, gifts).
- [ ] Discord server with rules/mods; codes ready; FAQ pinned.
- [ ] Group set up with perks (group reward is allowed).
- [ ] 10+ clips banked; 20 creators contacted with private-server links.
- [ ] 2 updates of content in the buffer.

## P2
- [ ] Localisation (Turkish, Spanish, Portuguese, Indonesian, etc.).
- [ ] Controller support, tablet layout.
- [ ] Wiki and patch notes page.

## Launch-day runbook (Saturday)
1. T-24 h: freeze; build final place; smoke test on 3 devices.
2. T-2 h: publish to a test place -> copy to production; keep prior version ready for revert (Version History).
3. T-0: publish; verify load, save, purchase (own account), announcements.
4. T+1 h: check error rate, memory, crash, joins; Discord announcement; start small ads test.
5. T+6 h: review funnel; fix top bounce cause; hotfix only P0.
6. T+24 h: D1 first read; post thanks + celebration code.

## Update runbook (every Saturday)
Announce Thursday; patch notes in game; run manual playtest matrix (`roblox-testing-playtest`); publish before peak hours for main audience; monitor 2 hours; keep rollback ready.

## Post-launch week
Daily: D1/D7, funnel, top errors, economy inflation, support Q&A. Weekly: retrospective, one change per metric, decide next Saturday's content.

## Stop rules
If beta D1 stays < 12% or session < 8 min after two rounds: pivot the core action or stop. Don't ad-spend to rescue.
