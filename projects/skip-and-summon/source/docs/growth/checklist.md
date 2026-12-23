# Launch checklist

Mapped 15 Dec 2026 (MVP day 1, beta target Tue 29 Dec, public target Sat 9 Jan 2027). Source list: skill `roblox-launch-checklist`. Gates that differ from the skill use the GDD number, and the skill number is in the note.

Status is **done** only when the check is evidenced. Code on disk without a playtest stays **todo**.

Owners: **Yiğit** (publish, dashboard, devices, community, any Robux), **cursor-agent** (game code), **Studio** (map and the shot list in `docs/growth/icon-thumbnail-briefs.md`).

## P0 — do not open the beta without these

| Check | Status | Owner | Note |
|---|---|---|---|
| Core loop fun in a greybox. First reward fast, and most new players reach it | todo | cursor-agent, then Yiğit | Skip, meters, reveal and HUD exist in code. No measured playtest. Our bar is stricter than the skill's 20 s: first skip by about 4 s, first Rare by about 34 s, and ≥ 80% of a test group get the first catch (GDD §9.1 funnel) |
| Saves: rejoin ×50, shutdown, two servers, migration, rollback | todo | cursor-agent | `DataService` is in the repo. The ×50 / shutdown / multi-server matrix is not recorded. Version History is the bad-deploy backup, checked on 28 Dec |
| Server authority and rate limits, tried with an exploit script | todo | cursor-agent | `RateLimiter`, `AntiCheat` and server remotes exist. No scripted exploit pass on file |
| Paid random items show odds before pay. Region lock. Receipts idempotent | todo | cursor-agent | `PolicyGate` fails closed and `ReceiptService` is the only `ProcessReceipt`. Still need a screenshot of the Details odds panel and a duplicate-receipt test signed off (GDD day 10) |
| Maturity questionnaire honest. No copied IP. Name check | todo | Yiğit | Name check is **done** for the current title and five candidates (`docs/naming.md`, 15 Dec). Recheck on the day a title changes. Questionnaire answers are drafted in `docs/growth/store-page.md` and are not submitted. Asset audit (no borrowed meshes, no PackageLinks) still open |
| Phone play, low-end, ≥ 30 FPS, no crash for 30 min | todo | Yiğit, Studio | Skill bar is 30 FPS on a low-end phone. Project budget is 60 FPS on a mid phone (GDD §14.9). Map art is not signed off |
| Analytics funnel and economy events live. Dashboards open | todo | cursor-agent, Yiğit | Coin source/sink logs exist in `PlayerSync`. They are not the full §9.3 taxonomy. Onboarding funnel, custom `SessionStart`, and the Creator Analytics dashboards are not live. Dashboards need the published universe `10787681047` |
| Private servers. Settings for audio, shake and flashes. Report and block | todo | Yiğit, cursor-agent | Set private servers to 50 R$ / month on the dashboard. Settings UI is not in the client. Confirm the default player list (report / block) is still available |
| No like, favorite or follow rewards. No off-platform pay or links in the game | todo | cursor-agent | Server does not read likes or favorites (`BoostService`). Re-read UI and codes before publish so a link or a "like for a code" prompt cannot ship |

## P1 — before public launch (9 Jan), not all required on 29 Dec

| Check | Status | Owner | Note |
|---|---|---|---|
| Beta result: retention and session length | todo | Yiğit | Skill's "strongly recommended" floor is D1 ≥ 12% and session ≥ 8 min. That is our **kill** floor. **Exit** is D1 ≥ 20% and session ≥ 15 min, plus the bounce and play-through gates in `docs/growth/launch-plan.md` |
| Icon, thumbnails, trailer. Thumbnail test running | todo | Studio, Yiğit | We ship 3 icons and 3 thumbnails (GDD §9.2), not 5, and no trailer in the MVP. Briefs are written. Personalization starts 29 Dec. Trailer is a later P1, not a beta blocker |
| Offline income, daily streak, a rotating reason to return | todo | cursor-agent | Server modules exist for offline, login, quests, weather and Surging. Not playtested. The rotating piece is Surging (every 2 h) plus Saturday content, not a limited egg shop |
| Social: announcements, visits, gifts | todo | cursor-agent | `AnnouncementService`, `VisitService` and `GiftService` are in the repo. Client screens for them are not |
| Discord: rules, a mod, codes channel, FAQ | todo | Yiğit | Not created. Channel list is in the launch plan. Do not make Discord the only place to get the Saturday gift |
| Group, with the GDD perk only | todo | Yiğit, cursor-agent | Perk is +5% luck and a 🌊 tag, prompt once after the first Epic, dismissible. Perk code stays off until the group id is set. Group join is never required |
| 10+ clips banked. Creators contacted | todo | Yiğit | 10 capture recipes are in the launch plan. None are recorded. Do not contact creators in the beta. The skill's "20 creators" waits for a later yes |
| Two updates sitting ready | todo | cursor-agent | GDD buffer is stronger than two updates: **W2, W3 and W4** built and tested in the beta before 9 Jan. Not started |

## P2 — after launch

| Check | Status | Owner | Note |
|---|---|---|---|
| Localisation | todo | cursor-agent | GDD §13.2: ES, PT-BR, TR, DE. The skill also lists Indonesian. Not in the MVP |
| Gamepad and tablet layout | todo | cursor-agent | Console input is an MVP item (day 11) even though the skill files it as P2. Tablet layout is still P2 |
| Wiki and a patch-notes page | todo | Yiğit | Saturday notes live in-game and in Discord first. A wiki is not required for 9 Jan |

## Launch-day and Saturday runbook

All **todo**. Detail and dates: `docs/growth/launch-plan.md`.

| Step | Owner |
|---|---|
| T−24 h: freeze, smoke test on 3 devices | Yiğit |
| T−2 h: test-place publish, copy to production, previous version kept | Yiğit |
| T−0: load, save, own-account purchase, announcement, update gift | Yiğit |
| T+1 h: errors, memory, crashes, joins. Discord note. **No ad start** unless a separate written yes exists | Yiğit |
| T+6 h: funnel, P0 hotfix only | cursor-agent |
| T+24 h: first D1. Thanks post. `SKIPSTART` is the launch code | Yiğit |
| Every later Saturday: Thursday teaser, Friday notes, playtest, publish 15:00 UTC, watch 2 hours, rollback ready | Yiğit, cursor-agent |

## Stop rule

If beta D1 is under 12% or the average session is under 8 minutes after two fix rounds, pivot the verb or stop. Do not spend Robux to hide it.
