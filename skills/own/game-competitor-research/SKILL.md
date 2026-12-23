---
name: game-competitor-research
description: Use when researching a game market, analysing competitors or chart leaders, choosing a concept, or deciding what to copy versus differentiate. Gives a repeatable research playbook with source-quality tagging, per-game table, and a differentiate-or-skip decision. Roblox-focused (RoMonitor, Rolimon's, DevForum) but genre-agnostic.
---

# Game competitor research playbook

## Process (budget 2-4 hours, stop when new sources repeat old facts)
1. **Define the question**: "Which concept should we build?" or "Why did game X work?" or "Is niche Y saturated?" One question per research pass.
2. **Pull the chart**: top 20 by CCU today plus top 20 rising this week (Roblox Discover, Rolimon's, RoMonitor, RBLXSTAT, Bloxbiz, Baseplate). Note date; chart data rots in days.
3. **Per-game row** (one table, one row per game): launch date, team size, peak CCU, current CCU % of peak, avg playtime, like ratio, monetization (gamepass price ladder, dev products), update cadence, one-sentence loop, clip moment, social hook.
4. **Pull the loop, not the skin**: write the loop as "verb -> reward -> reason to repeat" (e.g. "skip stone -> roll creature -> aquarium pays offline").
5. **Read the complaints**: DevForum, Reddit, YouTube comments, game's Discord. Tag complaints into: grind, pay-to-win, bugs, lag, mobile UI, content drought. The top complaint cluster is the opening for differentiation.
6. **Check decay**: CCU now divided by peak. Under 5% after 3 months = spike game; study what it lacked (usually session depth, avg playtime under 10 min).
7. **Decide**: differentiate on ONE axis (twist on the loop, social layer, quality of mobile UX, content cadence). If you cannot name the axis in one sentence, skip the concept.

## Source quality tags (always label numbers)
- `[OFFICIAL]` Roblox docs/newsroom/DevForum staff.
- `[TRACKER]` third-party stats (RoMonitor, Rolimon's); can disagree, cite the tracker.
- `[CLAIM]` developer or press-release claim (valuations, "3 days to build").
- `[EST]` your own arithmetic. `[LOW]` single weak source.
Never mix tagged and untagged numbers in a decision table.

## Output template
~~~
Question / date / sources reachable and not reachable
Top findings (5 bullets, each with tag)
Per-game table
Opening (the complaint cluster nobody fixes)
Recommendation + the one differentiator + kill criteria
Gaps (what could not be verified)
~~~

## Traps
- Cloning the current #1 ("Steal a ___" clones split a small share, typically 10-40K CCU [EST]).
- Treating bot-inflated peaks as demand (check CCU vs visits vs likes curve).
- Using a hit's peak rather than its month-3 retention.
- Copying names or IP: always run `game-name-trademark-check` before naming anything.

## Roblox sources
create.roblox.com/docs/discovery, DevForum "Recommended for You" posts, Creator Hub Analytics, Rolimon's game pages, GameDiscoverCo newsletter.
