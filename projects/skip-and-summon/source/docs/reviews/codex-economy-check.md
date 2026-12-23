# Lantern Wardens economy check

Both [DIRECTION updates](../DIRECTION.md) give [economy §2](../economy.md) priority. The proposed rates balance and the 69-pull estimate holds. Budget **6,653 gems on average** for whole ten-pulls and **13,500 gems to guarantee a Mythic**. The seven-day guarantee applies to singles at the stated income.

## Corrected summon numbers

Fresh counters, no boosts, 100 gems per single or 900 per ten. Each batch resolves in order and the player buys the entire batch containing the first hit. Pull counts stop at the hit. Days measure spending divided by 2,250 gems/day.

| Target | Mean pulls | Mean gems, singles | Mean gems, batches | Mean days, singles / batches | Hard cap in gems, singles / batches |
|---|---:|---:|---:|---:|---:|
| Legendary exactly | 9.62 | 962 | 1,326 | 0.43 / 0.59 | 3,000 / 2,700 |
| Mythic | 69.27 | 6,927 | 6,653 | 3.08 / 2.96 | 15,000 / 13,500 |

- Summons sum to 100% (62 + 27 + 9.95 + 1 + 0.05). Traits also sum to 100% (55 + 28 + 12 + 4.5 + 0.5).
- Assume pull 30 forces an exact Legendary after 29 misses. Higher rarities leave that counter intact. Preserve Mythic odds on Legendary pity by awarding the Legendary as a bonus if a higher tier rolls. If any Legendary or better instead satisfies pity, the 11% pool averages 8.82 pulls, 882 gems in singles or 1,268 in batches. That rule gives no 30-pull guarantee for the exact tier. Specify collision handling before implementation.
- Mythic chance is 1% through pull 109, then rises by **2 percentage points** per pull (3% at 110, 81% at 149, 100% at 150). Hard pity alone averages 77.85 pulls. The ramp saves 8.58 pulls, contradicting the claim that it leaves the mean unchanged.
- Exact calculation used in the check script: `S(0) = 1`, `S(i) = S(i−1) × (1−p(i))`. Sum survival before each pull for the mean. Sum survival before pulls 1, 11, 21, … and multiply by 900 for batch spending. The quoted ~6,200 prorates 69.27 pulls at 90 each (6,234), ignoring the remaining paid pulls.
- From zero with 2,250 credited daily and leftovers carried forward, average first-hit **calendar day** is 3.64 for singles or 3.35 for batches. By day 3, 67 singles give 49.0% and six batches give 45.3%. Hard pity takes 6.67 or 6.00 income days, respectively (day 7 or 6). Actual login timing matters.

## Coins to level 40

Round each step to the nearest coin **after** multiplying by rarity. Sum 39 steps from L = 1 through 39. The unrounded total is `1,000 × (1.10^39 − 1) × multiplier`.

| Step or total | Rare ×1 | Epic ×1.5 | Legendary ×2 | Mythic ×3 |
|---|---:|---:|---:|---:|
| 1→2 | 100 | 150 | 200 | 300 |
| 5→6 | 146 | 220 | 293 | 439 |
| 10→11 | 236 | 354 | 472 | 707 |
| 20→21 | 612 | 917 | 1,223 | 1,835 |
| 30→31 | 1,586 | 2,379 | 3,173 | 4,759 |
| 39→40 | 3,740 | 5,611 | 7,481 | 11,221 |
| Total before rounding steps | 40,144.78 | 60,217.17 | 80,289.56 | 120,434.33 |
| **Total charged** | **40,141** | **60,218** | **80,291** | **120,431** |
| Days at 5,350 coins | 7.50 | 11.26 | 15.01 | 22.51 |

The published 120,423 triples the rounded Rare total. A Mythic takes 23 full daily payouts. Secret has no multiplier. At 20 coins per wave times difficulty, Easy/Hard/Nightmare pay 300/600/1,250. The match table needs clear bonuses of 100/200/500 to reach 400/800/1,750. Without them the routine pays 3,950 coins/day and a Mythic takes 30.49 income days.

## Robux value

| Gems | Robux | Gems per Robux | Robux per gem |
|---:|---:|---:|---:|
| 1,000 | 299 | 3.344 | 0.29900 |
| 3,000 | 799 | 3.755 | 0.26633 |
| 8,000 | 1,899 | 4.213 | 0.23738 |
| 20,000 | 4,299 | 4.652 | 0.21495 |

Larger packs consistently improve value. The quoted 3,200–4,500 Robux range prorates 15,000 gems at the endpoint rates. Enumerating whole packs from zero gives these minimums without VIP or bundles.

| Pity route | Packs in gems | Robux | Leftover gems |
|---|---|---:|---:|
| 15,000 singles budget | 8,000 + 2 × 3,000 + 1,000 | 3,796 | 0 |
| 13,500 batch budget | 8,000 + 2 × 3,000 | 3,497 | 500 |

The ~10% saving holds at prorated best rates (3,224 vs 3,599 Robux for 20,000 benchmark gems). Against the listed 4,499 Robux benchmark pack, the whole-pack savings are 15.6% and 22.3%. The one-time starter gives 61.22 gems/Robux and premium pass progression gives 8.02, both above the shop ladder. Keep their purchase and claim limits explicit.

## Income and repeatable rewards

- **Baseline.** Three Easy, three Hard and one Nightmare take 31 minutes and yield 1,300 gems. Add 400 quests, 3,000/7 login and four hours of AFK for 2,248.57/day. Weekly quests, three raids and a completed free pass add 1,500/7 + 3,000/7 + 4,000/30, bringing the average to 3,024.76/day if all are available. Raids are later in DIRECTION. These extras shorten batch pity to 4.46 income days before reroll spending.
- **Farming.** Repeat clears at 2× yield 2,000/2,400/3,429 gems/hour before downtime, all above Infinite’s stated 1,800. Infinite needs wave timings to verify. At 3× with VIP, Nightmare could reach ~6,171 gems/hour if time scales directly. With multiplicative discounts (810 per ten), that buys ~76 pulls/hour. Measure sustained clears and early restarts before setting repeat rewards. Define whether AFK stacks with active play and whether VIP’s +20% also boosts doubled AFK.
- **Rerolls.** The reward schedule gives 25 login + 14 daily + 15 weekly = 54/week before raids. The traits section says 35 and assumes 30 from login. Spending the full weekly gem allowance on 100 rolls removes 5,000 gems, about 2.22 baseline days of summons.
- **Luck.** Multiplying Legendary and Mythic by 1.25 adds 2.7375 percentage points. Taking that from Rare gives 59.2625% Rare, 12.4375% Legendary and 1.25% Mythic with Epic and Secret unchanged. Specify a nonstacking rule and apply luck only to base odds. Show adjusted rates and preserve pity thresholds.
- **Reward duplication.** No documented conversion returns shards, units or match currency to gems, so there is no demonstrated self-funding loop. Grant each completion once, enforce starter eligibility per account and keep match refunds in match currency. If Star Shards are universal, 630 duplicate Rares can fully star a Mythic (20 + 60 + 150 + 400). Confirm whether that shortcut is intended.

## Direction conflicts to resolve

Use 100/900 summons, 30/150/1,000 hard pity and 199 Robux VIP. Retire the older 50/450, 50/300/3,000 and 299 VIP figures. Keep the director’s Rift Chamber, Infinite Rift and Rift Shards names. Map trait rerolls to Rift Shards so both labels draw from one balance. Count the daily quest payout once.

The old level-60 Celestial evolution gate is unreachable at cap 40. Move it to 40 or specify a new progression path. Choose one star-up rule and clarify whether the older Epic+ batch guarantee remains. If retained, upgrade only a failed all-Rare batch to protect higher-tier odds. Keep the starter Legendary and potion earnable through play to satisfy the no-exclusive-power rule.
