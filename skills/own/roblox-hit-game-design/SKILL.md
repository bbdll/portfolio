---
name: roblox-hit-game-design
description: Genre-agnostic playbook for designing Roblox games that the discovery algorithm promotes. Use when choosing or evaluating a game concept, designing onboarding/first 60 seconds, retention systems (login streaks, quests, rotations, offline rewards, events, update cadence), social/co-op features, economy (sources, sinks, curves, income targets, simulation), monetization (gamepasses, dev products, paid random items, PolicyService), optional gacha math, analytics (AnalyticsService funnels, economy, progression), icon/thumbnail testing, mobile-first UI and juice, live-ops and Experience Betas. Pair with roblox-luau-rojo for code.
---

# Roblox hit-game design

Project docs override this skill. When a project has `docs/DIRECTION.md`, its numbers and choices win. Evidence and sources for the platform facts below: `docs/hit-formula-research.md` in `~/Documents/Roblox/AnimeDefense` (Dec 2026). Formulas, event plans and benchmark tables: [reference.md](reference.md). Genre-specific packs (worked examples of one genre) live in a project's `docs/genre-packs/`.

## 1. What the algorithm rewards (design to these numbers)
Since Jun 15, 2026, Recommended-for-You (RFY) ranks on behaviour of users who **found the game on Home**. Ads, search and social traffic help retrieval (getting considered) but do not count toward ranking.

| Signal | Lever that moves it |
|---|---|
| **Play-through rate** (saw it in RFY → played) | Icon, thumbnails, title accuracy (§10) |
| **First-play bounce** <60 s and 61–180 s (negative) | Load time, first frame, the first 60 seconds (§2), no crashes |
| **Play days per user**: D1, D2–7, D8–28 | Daily reasons to return (§3), offline rewards, scheduled updates |
| **Playtime per user** (capped at 60 min/user/day) | Session depth: a loop with a next goal always visible |
| Intentional co-play days | Invites, friend joins, private/reserved servers, co-op (§4) |
| Qualified sessions, spend days, Robux per user | Fair monetization that many players use a little (§6) |

- Signals are per-user averages, so a small game with deep engagement is not penalised. Saturday is the platform traffic peak.
- Optimise **play days** over raw minutes: the playtime signal caps at 60 min/day, return visits do not.
- Quality filters cut exposure for giveaway-led titles, mismatched metadata, gambling imagery in thumbnails, and near-duplicate games. Clones of a hit are at risk; differentiate.
- Every hit shares four things: a one-sentence loop that clips well, something to chase, a scheduled reason to come back, and a social reason to play together.

## 2. The first 60 seconds
Bounce <60 s is a top negative signal. Roblox's own guidance: teach with arrows, highlights and contextual hints, never text walls.
- **0–10 s:** the first frame is gameplay, not a menu or cutscene. Preload only what that frame needs; stream the rest.
- **10–30 s:** the player does the core verb once and gets a loud, juicy result (§9).
- **30–60 s:** the first reward or reveal lands, and the next goal is visible ("Upgrade → beat level 2").
- **By minute 3–5:** second goal, daily-reward claim, one social prompt (group or invite). Notification opt-in only **after a win**, never on join.
- One popup on join at most. No forced reading. Skippable everything for returning players.
- Instrument every step with `LogOnboardingFunnelStepEvent` (§8). Find the step with the biggest drop and fix that first.
- Mobile-first: test on a phone before calling FTUE done.

## 3. Retention systems (one hook per window)
Design explicit hooks for **day 2**, **days 3–7** and **weeks 2–4**.
- **Daily login streak:** escalating 7-day loop, big day 7, grace day or partial reset instead of a full wipe. Claim prompt on join. Roblox's Engagement Rewards feature package is a usable base.
- **Quests:** 3–5 dailies that any mode can complete, an all-clear bonus, weeklies with a larger reward. Never quests that force one tedious mode.
- **Timed rotations:** shops or offers that restock on a visible timer (minutes to hours), daily/weekly featured content. The timer gives a reason to check back.
- **Offline / AFK rewards:** accrue while away, capped (e.g. 4–12 h) so daily return beats weekly return. Grow a Garden's "grows offline" is the model.
- **Collection index** with milestone rewards and "how to get it" for every entry.
- **Events:** limited content every 1–2 weeks with an event currency and a free track. Event rewards earnable without Robux.
- **Live events:** dev-hosted "admin abuse"/update parties with free rewards, announced 1–7 days ahead. Proven spike mechanic.
- **Update cadence:** weekly or biweekly drop on **Saturday** at an announced time, plus a larger monthly update. Ship an "update gift" claimable that day. Announce through Experience Events, group and Discord.
- Rewards are server-granted and idempotent (claimed flags in the profile).

## 4. Social and co-op
- **Allowed and encouraged:** friend invites (`SocialService:PromptGameInvite`), referral rewards for both sides (`Player:GetJoinData().ReferredByPlayerId`), friend-online bonuses, party/co-op modes, private and reserved servers with friend join, group-membership perks, Discord with rewards also reachable in-game, gifting, global announcement feeds for rare moments, trading only after anti-scam design.
- **Never** reward likes, favorites, follows or votes, per player or framed as "like to unlock". Asking without reward is fine ("Enjoying it? Leave a like"). Milestone codes ("thanks for 100K visits") must not say "like/favorite to unlock" and must not check like state.
- Design one **clip moment** (≤15 s, readable vertically): a reveal, a steal, a comeback. Creators need it.
- Co-op counts toward the intentional co-play signal. Support 2–4 player parties from launch when the genre allows it.

## 5. Economy design
1. Table every currency: role, sources, sinks, whether it persists. Every source needs a sink. Session-only currency resets each session/match.
2. Set **targets in time**, not amounts: "a free player reaches X in ~7 days at 30–45 min/day", "first big unlock in session 1".
3. Build a **typical-day model**: sessions × reward per session + quests + login/7 + offline. Convert to units/hour and units/day and check against targets.
4. Curves: geometric costs `cost(L) = base × g^(L−1) × tierMult`, totals in closed form (reference.md). Express every total in **days of free income**.
5. **Simulate** in Lune: the day model, any random outcome distributions, farming exploits (best repeatable activity per hour at max speed and multipliers). Assert targets in tests so a config change that breaks them fails CI.
6. Tuning order: global reward multiplier first, then quest/login values, then prices; structural limits (caps, pity) last.
7. Watch for self-funding loops (a sink that returns more than it costs) and for multipliers that stack unexpectedly (VIP × event × boost). Write the stacking rule down.

## 6. Monetization
- **Gamepass** = permanent entitlement (VIP, speed, slots, cosmetics). **Developer product** = consumable (currency, boosts, skips), needs idempotent `ProcessReceipt`. Subscriptions for recurring perks.
- Robux buys **time, convenience and cosmetics**, never exclusive power or content gates. Price anchors from the research: QoL passes 99–299 R$; avoid stacking many 799–4,999 R$ items. Free baseline for core QoL (2x speed free, 3x paid is a common pattern).
- One starter pack per player. Double-reward offers only after results are shown. No purchase prompt on join. Show a pending state while the server confirms.
- **Paid random items** (anything random bought with Robux, or with a currency purchasable with Robux): show every possible outcome and its exact odds **before** purchase, updated live for boosts and pity. Thumbnails/icons may not show gambling imagery.
- **PolicyService:** `GetPolicyInfoForPlayerAsync` in pcall on join. If `ArePaidRandomItemsRestricted`, the player cannot reach random outcomes through Robux or Robux-bought currency; check server-side, cache per session, fail closed. Also respect `IsPaidItemTradingAllowed` before paid-item trading.
- Monetization is a distribution signal (spend days, Robux per user): many small fair purchases beat a few whales.

## 7. Gacha math (optional module, only if the genre uses random rewards)
- Rates sum to exactly 100 (test it). Expected pulls at rate p: `1/p`; with hard pity H: `(1 − (1−p)^H) / p`. Soft pity: sum survival probabilities (reference.md).
- Budget by whole batches: a player buys the entire 10-pull containing the hit, so batch cost ≠ prorated pulls.
- Pity lives in the profile, carries across banners of the same currency, never resets by time, never reduced by luck items. Define collision rules when two pity tiers trigger together.
- Server-only roll, one non-yielding transaction: busy lock → balance → deduct → roll → pity → grant → record → unlock. The client receives the result before the reveal animation.

## 8. Analytics plan (AnalyticsService, server-side)
Instrument before the first Experience Beta.
- **Onboarding funnel:** `LogOnboardingFunnelStepEvent(player, step, name)`, steps 1..N in order, once per player. One step per FTUE beat in §2.
- **Funnels:** `LogFunnelStepEvent(player, funnelName, funnelSessionId, step, name)` for shop purchase flow, first match, event participation.
- **Economy:** `LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source/Sink, currency, amount, endingBalance, transactionType, itemSku)` at every grant and spend, inside the economy service.
- **Progression:** `LogProgressionStartEvent / CompleteEvent / FailEvent(player, pathName, level)` for levels, stages, waves, chapters.
- **Custom:** `LogCustomEvent(player, name, value, customFields)` for design questions (feature usage, settings). Keep names and custom-field values from fixed lists (low cardinality).
- Read D1/D7/D30, session length, bounce buckets and Home Recommendation signals in Creator Analytics; compare against similar-game percentiles.
- Gates to leave beta (from research, estimates): D1 ≥18–20%, D7 ≥4–5%, D30 ≥1.5–2%, average session ≥15 min.

## 9. UI, juice, mobile-first
- `ScreenInsets = CoreUISafeInsets`; touch targets ≥44×44 px with 8 px gaps; primary action in the bottom thumb zone; no hover-only UI; ≤6 primary lobby buttons.
- Tap-then-confirm for any placement or destructive action on touch; never act on touch-down; second tap to confirm sells/deletes.
- Readable numbers (K/M/B suffix), ≥14 px body text, UIStroke over busy backgrounds. Never color-only state: pair with icon or label.
- Juice on every core verb: hit flash, squash/stretch, pooled damage/reward numbers, short sounds, small screen shake on big moments only. Settings: shake slider, reduced flashes, number toggle, separate volume sliders.
- Reveals and rewards: anticipation → flash → result, tap to skip, Skip All. Animations never block repeat taps.
- Pick one art style and a restricted palette per project and write it into the project's art guide.

## 10. Icon, thumbnails, metadata
- Custom icon and **2–5 distinct 16:9 thumbnails** (1920×1080, ≤3 MB) active for personalization; Roblox reports +8.5% average play-through lift, up to +50%. Keep key elements off the bottom edge (overlays).
- Show real gameplay and the clip moment; title and description must match the game. No gambling imagery, no fake UI, no giveaway bait.
- Compare creatives with Ads Manager CTR reporting on small budgets. Refresh the thumbnail set with each major update, then hold it.

## 11. Live-ops and launch
- **Experience Betas:** public-but-not-on-Home. Run friend/Discord/small-ad cohorts, fix the funnel, and leave beta only when D1 and session length hit the gates. Early betas target D1; later ones D7/D30.
- Ads don't hurt organic ranking and don't count toward RFY. Spend small, check ad-cohort retention, scale only when it matches organic.
- Launch publicly on Friday/Saturday with the next Saturday update already built, a code drop, and an Experience Event page.
- Live-ops calendar: weekly Saturday drop, monthly big update, an event every 1–2 weeks, a live event per month. Pre-announce 1–7 days ahead. Max one notification per user per day.
- Never ship licensed or look-alike IP (names, likenesses, signature moves). DMCA takedowns kill games overnight.
- After each update: check D1 of new users, bounce buckets, economy sinks vs sources, and funnel steps against the previous week.
