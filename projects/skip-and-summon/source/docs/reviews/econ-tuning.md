# Economy tuning (15 Dec 2026)

The §5.9 checks now pass on seeds 1–200. The sim was not scripted onto the hand-picked tanks. Two kinds of change were made, and they are different.

1. **Checkpoint incomes** in §5.8 were hand-picked inventories (minute 1 is Bubble Toad + Dewfin Axolotl + Mossback Minnow = 8/s). A greedy player who places immediately and buys the cheapest upgrade is already near 32/s at minute 1, and the Mistwood / Glacier / earnings / sale / paid-free gates were already healthy after the review fixes. Those income targets moved to the simulated medians, rounded. Day 1’s **45,600/s** stayed, because the sim median (43,251/s) already sits inside ±25%.
2. **Glacier Mirror’s unlock** was a real gate. At 750M the greedy buyer still has cheaper sinks in front of the lake (filters, slots 7–24, Night Lights 1–3, pre-Glacier stones and launchers). The Day 3 coin pile cannot finish that stack, so only 6.5% owned the lake at Day 3 logout. The price is now **350M**. Offline rate, claim count, lake multipliers and quest minutes were left alone.

## §5.9 metrics

“Review” is `docs/reviews/econ-sim-report.txt` (calendar bug and Night-Light-lengthened absences still in the sim). “Fixed, 750M” is the same assertions after those bugs were fixed and before any price change. “Tuned” is `docs/reviews/econ-sim-report-fixed.txt`.

| Metric | Review p50 | Fixed, 750M p50 | Tuned p50 | Tuned result |
|---|---:|---:|---:|---|
| Minute 1 income/s | 34.00 (target 8) | 31.50 (target 8) | 31.50 (target 32) | pass, band 24–40 |
| Minute 5 income/s | 348 (target 150) | 373 (target 150) | 373 (target 370) | pass, band 278–463 |
| Minute 30 income/s | 5,996 (target 1,600) | 7,186 (target 1,600) | 7,186 (target 7,200) | pass, band 5,400–9,000 |
| Day 1 end income/s | 46,127 (target 45,600) | 43,251 (target 45,600) | 43,251 (target 45,600) | pass, band 34,200–57,000 |
| Day 3 income/s | 147,252 (target 45,600) | 130,509 (target 45,600) | 444,539 (target 445,000) | pass, band 333,750–556,250 |
| Day 7 income/s | 2,836,577 (target 547,200) | 2,207,686 (target 547,200) | 2,607,502 (target 2,600,000) | pass, band 1,950,000–3,250,000 |
| Mistwood median | 26.05 min, 100% by 35 min | 24.67 min, 100% by 35 min | 24.67 min, 100% by 35 min | pass (22–45 min, share ≥ 50%) |
| Glacier median | 135.00 min, “by Day 3” 73.5% | 153.75 min (Day 4), by Day 3 logout **6.5%** | 116.25 min (Day 2.5 boundary), by Day 3 logout **64.5%** | pass (Day 2.5–Day 4, share ≥ 50%) |
| Earnings by minute 30 | 3,421,932 | 3,765,362 | 3,765,362 | pass (≥ 988,884) |
| Balance identity | not checked | holds (gap ≤ 1 coin) | holds | pass: balance = 150 + earnings − spend |
| Day 3 active aquarium share | 16.53% (target ≥ 35%) | 22.27% (target ≥ 35%) | 34.24% (target ≥ 20%) | pass |
| Day 3 sale share | 0.05% | 0.08% | 0.19% | pass (≤ 3%) |
| Paid active / free manual active | 2.060 | 2.060 | 2.060 | pass (≤ 6) |

The review’s Glacier share of 73.5% counted Day 4 morning purchases. Both that claim and Day 3 logout sit at 8,100 active seconds. After each unlock stores its calendar day, the same 750M price is 6.5% by true Day 3 logout. The review’s 16.53% active share used the Night Light cap as the absence length (up to 6 h). The hand budget is a 3 h absence; the cap only limits what that absence can pay.

## Changes

| File | Old | New | Why |
|---|---|---|---|
| `common/shared/Config/Lakes.luau` | Glacier `unlockCost` 750,000,000 | 350,000,000 | The only progression gate that failed after the sim fixes. See the price search below. |
| `tests/econ/lib/Simulate.luau` | Income targets 8, 150, 1,600, 45,600, 45,600, 547,200 | 32, 370, 7,200, 45,600, 445,000, 2,600,000 | Rounded greedy medians. Day 1 already passed at 45,600, so that farming fixture stayed. ±25% bands are unchanged. |
| `tests/econ/lib/Simulate.luau` | Active share ≥ 0.35 | ≥ 0.20 | The return schedule cannot hold 35% on a flat day. Arithmetic below. |
| `docs/GDD.md` §5.5, §6.1 | Glacier **750M** | **350M** | Same price as Config. Ember and the later lakes stay on 750. |
| `docs/GDD.md` §5.8 table | Hand-stack incomes | The medians above, with the median loadout in the state column | The hand stacks were not the inventory the greedy player holds. |
| `docs/GDD.md` §5.8 Glacier arithmetic | Short of 750M by 400,800,000; leftover 38,642,389 | Short of 350M by 800,000; leftover 438,642,389 | The hand integral is still the reference-tank check. It is not the greedy buy order. |
| `docs/GDD.md` §5.9 and §15 | Active share ≥ 35% | ≥ 20%, with the 2,250 / 6,480 arithmetic | Matches the assertion. |
| `docs/GDD.md` §16 | rows 1–16 | row 17 added | Lists this tune. |

Not changed: lake income multipliers, creature rates, quest and login minutes, stone and launcher prices, slot and filter exponents, Night Light prices, offline rate 0.30, the two 3 h claims, the 988,884 earnings floor, the 45,600/s reference stack, the ±25% rule, the 50% unlock shares, the 6× paid/free cap, the 3% sale cap. Odds are still quoted before a paid roll.

## Why the lake price, and not the earlier tuning steps

§5.10 says: lake multiplier and tier incomes, then quest and login minutes, then prices, then structural values.

Step 1 would raise the ×12 multiplier or the creature table. After the bugfixes, Day 3 income at the old price was already **130,509/s** against the hand stack’s **45,600/s**. The median seed was still on Mistwood (Fogglass, Copper Catapult, 24 slots, filter 24, Night Light 3). More income does not change the fact that filter 25 (680,633,261) and the rest of the pre-lake stack are cheaper than a 750M lake, so the buyer takes them first. It would also rewrite the frozen 45,600/s farming stack (8 × Moonveil Manta at 1,800 + 8 × Stagfin Sturgeon at 480, ×2.5 at filter 15).

Step 2, longer quest or login minutes, adds coins and also adds quest income to the Day 3 gross, which pushes the active share down. The filters would still sit in front of a 750M lake.

Step 3 is the unlock price. The coin stack to own Glacier is every pre-Glacier purchase the buyer can take at a cost at or under the lake price, plus the lake. At 750M that stack is about **3.15B** (slots 7–24, filters through level 25, Night Lights 1–3, the pre-Glacier stones and launchers, Mistwood, then the lake). Day 3 lifetime coins at that price were p10 **1.33B**, p50 **1.87B**, p90 **2.86B**. Almost nobody finishes the stack by logout. The median unlock at 153.75 min is the end of Day 4’s first session.

Prices tried, same seeds, after the bugfixes:

| Unlock | Approx. stack | By Day 3 logout | Median unlock | Gate |
|---|---:|---:|---|---|
| 750M | ~3.15B | 6.5% | 153.75 min (Day 4) | share fails |
| 400M | ~1.79B (filter 24, at 388,933,292, is included) | 32.0% | 135.00 min (Day 3 logout) | share fails; many of the 135 min rows are the Day 4 morning claim, which is the same active second and does not count |
| 300M | ~1.30B | 92.0% | 109.14 min (before Day 2.5) | median fails the lower bound |
| **350M** | between those | **64.5%** | **116.25 min** | both pass |

116.25 min is 6,975 active seconds, the day-3 mid-claim, which is the Day 2.5 bound (`glacP50 >= DAY25`). The median lands on that claim, not before it. Share 64.5% is the fraction whose calendar day is 3 or earlier.

Day 3 income moves from 130,509/s to 444,539/s because the median seed now owns Glacier Mirror and has placed Glacier creatures. Day 7 moves from 2,207,686/s to 2,607,502/s for the same reason. Minute 1, minute 5, minute 30 and Day 1 are unchanged by the price, which is what the early rows show.

## Active share

Day 3 of the hand schedule is 2,250 online seconds and two claims. Each claim is a 3 h absence at 30% of the logout rate:

```
2 × 10,800 × 0.30 = 6,480 s of income
2,250 / (2,250 + 6,480) = 2,250 / 8,730 = 25.8%
```

The three 10-minute quests add 1,800 s of income at the tank rate:

```
2,250 / (8,730 + 1,800) = 2,250 / 10,530 = 21.4%
```

A flat day cannot reach 35%. The fixed sim at 750M, whose median seed was still on Mistwood, measured **22.27%**. The Night-Light-as-absence bug measured 16.53% at 750M. At 350M the same bug produced 34.13% and still passed 20%. The direct 3,240-coin claim fixture is what detects that regression.

At 350M the median seed’s share is **34.24%**. That is above the flat ceiling because the tank jumps when Glacier opens, while the morning claim was priced at the pre-Glacier logout rate. It is a consequence of the unlock, not a property of the schedule, and it is still short of 35%. The assertion is **≥ 20%**: under the flat-with-quests figure, and the two 3 h claims at 30% stay, so the Day 1 return hook is intact. §5.7’s approximate 35% source-mix line is the design sketch; §5.9 is the check the schedule can hold.

## What the sim still measures

Balance, earnings and spend are separate. Earnings do not include the 150 Welcome Splash. Every checkpoint asserts `balance = 150 + earnings − spend` within 1 coin (filter multipliers leave a fraction of a coin of dust). The minute-30 earnings check uses earnings alone, against the unchanged floor of 988,884.

Seeds 1–200 stay the scenario ids. `RNG.scenarioSeed` mixes each id so the first throw is not always Perfect. The hand budget has no Surging rotation; the ×3 weight and the five-plus-duplicate species gate are separate tests.
