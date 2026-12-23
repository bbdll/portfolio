---
name: roblox-algorithm-retention-analytics
description: Use when designing features for Roblox discovery ranking, setting retention or session targets, planning analytics events and funnels, reading Creator Hub Analytics, or interpreting D1/D7 numbers. Covers Recommended-for-You signals (as of Jun 2026), benchmark medians, and an event schema.
---

# Roblox algorithm, retention and analytics

Facts tagged by source; re-verify on create.roblox.com/docs/discovery before betting a launch on them.

## Ranking model (Recommended-for-You, changed Jun 15 2026) [OFFICIAL]
- **Retrieval**: any traffic (ads, search, friends, links) can get a game *considered*.
- **Ranking**: only behaviour of players who found the game **via the RFY sort** counts. Ad traffic does not count toward ranking.
- Signals, roughly in priority: **play-through rate** (icon/thumb/title) > **first-play bounce** (<60 s and 61-180 s leaves are negative) > **play days per user** (D1, D2-7, D8-28) > **playtime per user** (capped 60 min/day) > intentional co-play days > qualified sessions, spend.
- Home traffic peaks on Saturdays: ship updates Saturday.

## Benchmarks [TRACKER, games >1M monthly users]
| Metric | Median | Top 1% |
|---|---|---|
| D1 retention | 10.3% | 22.2% |
| D7 | 1.6% | 9.1% |
| D30 | 0.5% | 4.7% |
| Avg session | 9.8 min | n/a |
| Payers | 3.8% | n/a |
Beta targets we use: D1 >= 12%, avg session >= 8 min after two iteration rounds, else stop or pivot.

## Design implications
- First 60 s decides bounce: playable in under 10 s of loading, first reward within 20 s (see `ftue-first-60-seconds`).
- D1: a visible next goal and a timed reward ready at return (offline income, daily gift).
- D2-7: streaks, rotating shop/quests, one update-style event per week.
- D8-28: collection depth, social (friends' aquariums), seasonal content.
- Don't trade likes/favorites for rewards (policy violation); use celebration codes not gated on likes.

## Analytics event schema (AnalyticsService)
- **Funnel**: `LogFunnelStepEvent` for FTUE steps with a stable funnelName per player session (join -> first action -> first reward -> first upgrade -> second session).
- **Economy**: `LogEconomyEvent` for every faucet/sink with `flowType` (Source/Sink), currency, amount, endingBalance, `transactionType`, item sku. Required to see inflation.
- **Progression**: `LogProgressionEvent` per level/zone/rebirth.
- **Custom**: `LogCustomEvent` for summons (rarity), clip moments, invites sent/accepted, code redeemed, update-banner seen.
- Log from the **server**. Rate-limit event spam; sample high-frequency events.

## Weekly review checklist
1. D1/D7 by acquisition source (RFY vs other).
2. FTUE funnel drop-off per step; fix the biggest drop first.
3. Median session length and sessions/day.
4. Economy: currency in vs out per day; gem/coin sink ratio.
5. Top 3 crash/error messages from Creator Hub Performance.
6. Conversion: payer %, ARPPU, top product.
Change one thing per week so effects are attributable.
