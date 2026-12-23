# platform-market-research: Roblox

## Sources
| Tag | Sources |
|---|---|
| [OFFICIAL] | Creator Hub docs (create.roblox.com/docs), DevForum staff posts/announcements, our own Creator Hub analytics |
| [TRACKER] | RoMonitor Stats, Rolimons game stats, Roblox charts and sorts (Top Trending, Up-and-Coming, etc.) |
| [CLAIM] | DevForum community posts, YouTube devlogs |
Tracker numbers are estimates; CCU and visits can be bot-inflated. Prefer retention and playtime over peak CCU.

## Metrics
D1/D7/D30 retention, average session length, playtime per DAU, payer conversion, ARPDAU, CCU curve, thumbnail/icon CTR, qualified play-through rate. Own analytics are the only [OFFICIAL] source for our game.

Discovery:
- Roblox describes discovery publicly as driven by engagement and monetization signals. Cite the CURRENT Creator Hub discovery page; don't repeat folklore or old ranking lists.
- Built-in thumbnail and icon experiments (Creator Hub) are free: run them as a standing weekly lever.
- AnalyticsService custom events, funnels and economy events from the first test place feed these metrics (`prototype-fun-gate`).
- Keep an update and event cadence plan; joining platform events is a lever to track per competitor.

Revenue:
Robux-to-USD band using the current DevEx rate (fetch live), tagged [EST], method written next to it: e.g. earnings Robux x DevEx rate, low/mid/high. Never one number.

Competitors:
```
name | genre | visits | CCU band | update cadence | monetization (passes/products/subscriptions/UGC) | events joined | negative-feedback themes | source ids
```
Negative-feedback mine: competitor comments, reviews/ratings and DevForum threads; group complaints into themes with counts.

## Localization
Research platform language share (Creator Hub / Roblox published data). Baseline: Roblox localization tables and auto-translation. Cost/benefit per language; native review needs for top languages: `project-risk-and-money` needs table, row 9.

## QA thresholds
- Verifier checks: number, unit, date, scope match the source.
- Tracker estimate stated as fact -> DOWNGRADE to [EST].
- Source older than 12 months -> DOWNGRADE / [STALE?].

## Compliance
Research and record: maturity and content labels (affect who can find the game), paid random items (odds disclosure and regional limits), age-based chat/feature limits, advertising and sponsorship rules, uploaded image/audio moderation and audio privacy/permissions, young audience implications. Fetch each live.

## Money asks
Robux ads / sponsored experiences, UGC upload or publish fees, paid plugins. Log in `~/.ai-usage/money-asks.md`.
