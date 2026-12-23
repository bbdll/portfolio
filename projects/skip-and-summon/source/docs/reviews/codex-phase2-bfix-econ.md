# Economy review of `12c9ee2`

**P1** `common/shared/Util/Roll.luau:173` — Passing the configured Blood Moon event ID (1) to `outcomeOdds` produced 95% total probability and zero Crimson Koi rows. Frostival (3) also produced 95%. The tests pass mutation IDs 8 and 9 instead. Any non-nil ID reserves 5%, but only 8 and 9 add the matching outcomes. Resolve the active event to its optional mutation once for both draw and quote. Test the configured event IDs, including Golden Tide with no event mutation, and require 100% mass and the expected species.

**P2** `tests/econ/lib/Simulate.luau:1310` — The Day 4 fixture duplicates the deadline predicate. Restoring the old predicate in the report raised Day 3 ownership from 64.5% to 96% while the fixture and all day-model checks still passed. The committed report also labels Glacier p90 “Day 3” although only 64.5% owned it by logout. Feed the two boundary rows through the report’s actual aggregation. Preserve day/session when labeling percentiles, or print active minutes alone.

**P2** `tests/sim/SkipSim.luau:138` — Every scripted trace disables jitter, including the Plunk trace that claims to test stopping before jitter. A misplaced jitter draw can shift the reward RNG without failing these fixtures. Enable jitter, check each requested RNG range and bounce distance, and assert exhaustion at Shore and Plunk.

**P2** `common/shared/Util/Meter.luau:82` — The exported angle classifiers disagree. At 24.5°, `angleZone` returned Good and `zoneOf(24.5, Meter.angleZones)` returned Perfect. Make both use the continuous boundaries and test both public paths at 24° and 24.01°.

**P2** `common/shared/Util/Roll.luau:308` — The old numeric-buffer diagnostics are resolved, but the new empty-pattern insertion fails strict analysis. Initialize `patterns` as `local patterns: {{number}} = { {} }` and rerun the analyzer. The workspace lacks the Roblox definitions needed for a full typecheck.

**P2** `docs/reviews/econ-tuning.md:83` — The 20% floor is justified, but the claim that it detects longer absences is incorrect. At 350M, restoring the Night Light cap as elapsed time produced **34.13%**, still passing. Credit the direct 3,240-coin claim fixture with detecting that regression.

**P2** `docs/GDD.md:562` — Two days at 20,000/s earn 349.2M. Adding the documented Day 1 carry gives 386,666,389, enough for Glacier alone. Qualify the 800,000 shortfall as earnings from a zero balance.

**Verified.** All 614 Lune assertions passed. StyLua and Selene passed on the changed files. The remaining prior findings have coverage for per-credit buying, protected and displaced catches, mixed seeds, distinct species, balance versus earnings, and farming dispositions and shards. Paid potion and Server Luck require an explicit true with no false override. Free players can unlock both lakes and draw from the same creature pools. With matched gear, the frozen-stack paid/free ratio was **2.060×** against the **6×** limit. This diff exercises the odds calculator only. Pre-purchase display and stale-quote enforcement remain unverified.

The five revised targets reproduce the greedy medians within the original ±25% bands. Changing only Glacier back to 750M reproduced 6.5% ownership by Day 3, versus 64.5% at 350M. Mistwood’s median was **24.67 minutes** and Glacier’s was **116.25 minutes**, the Day 3 mid-claim. The three-hour offline return reward remains at 30%. At a flat rate, online share is 25.77% before quests and 21.37% with all three. The tuned median seed reached 34.24%.

**Verdict — Request changes before using the event odds for paid quotes. The progression tune meets its stated gates.**
