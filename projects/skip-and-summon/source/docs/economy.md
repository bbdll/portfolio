# Anime Tower/Unit Defense Roblox: Economy Research and a Balanced Design
Prepared Dec 14, 2026 for Künefe.

**Legend:** ✅ = read on a community wiki or tracker page this session (link given). ⚠️ = secondary source or search snippet only. 🔶 = my own estimate or design number, not sourced.
**Caveats:**
- These are community wikis and price trackers, not roblox.com listings I opened myself. Prices can change.
- Reddit pages timed out on fetch. The sentiment section rests on thread titles, search snippets and one news article.

## 1. Research findings

### Summon costs, rates and pity
| Game | Cost | Rates | Pity | Src |
|---|---|---|---|---|
| Anime Vanguards (Special banner) | 50 gems per pull (40 with VIP) | Rare 75.496 / Epic 20 / Legendary 4 / Mythic 0.5 %. Vanguard/Secret ~0.004–0.0075 %. Shiny 1.5 % (3 % with the pass). | Legendary 50 pulls, **Mythic 400 pulls (20,000 gems, 16,000 with VIP)**. Event unit: one-time pity at 20,000 summons. | ✅ [wiki.vanguards.gg/Summon](https://wiki.vanguards.gg/Summon) |
| Anime Vanguards luck | Super Lucky 99 R, Ultra Lucky 199 R (1 hour each) | Raises Legendary/Mythic only. Does not raise Secret or Vanguard, and does not reduce pity. | n/a | ✅ same page |
| Anime Defenders | 50 gems per pull, 500 per 10 (VIP 40/400) | Rates not confirmed | A 2024 guide reports Legendary 50 and Mythical 400, not re-checked for 2026. | ✅ ⚠️ [animedefenders-wiki.wiki](https://animedefenders-wiki.wiki/guides/summoning/) |
| Anime Pixel Defense (Standard) | **100 gems**; 1,000 per 10; 5,000 per 50 (no discount) | Common 69.9 / Epic 20 / Legendary 8 / **Mythic 2** / Secret 0.10 %. A selectable "Your Pick" Mythic takes 70 % of Mythic results (1.4 %). | Standard: Secret pity target 1,000. Winter banner: Mythic pity 150, Secret pity 2,000. | ✅ [animepixeldefensewiki.wiki/summon-banners](https://animepixeldefensewiki.wiki/summon-banners/) |
| Anime Pixel Legends | Normal 100 blue gems; Gold 2,000; Diamond 20,000 | Normal: Rare 79.978 / Epic 15 / Legendary 5 / Mythic 0.02 / Secret 0.002 / Divine 0.0001 %. Diamond tier: Mythic 0.5 %. | Shared Mythic pity of 5,000 points. Normal adds 1 per pull, Gold 5, Diamond 15. | ⚠️ search snippet of [animepixel.wiki/heroes/rarity](https://animepixel.wiki/heroes/rarity) |
| Anime Last Stand (Banner 1) | 10-pull 500 emeralds (400 with both VIP passes) | Rare 70 / Epic 27.5 / Legendary 2 / Mythic 0.5 % | Legendary 60, Mythic 250 | ⚠️ snippet of [alsroblox.fandom.com](https://alsroblox.fandom.com/wiki/Summoning_Banners) |
| All Star TD | Banner X/Y 50 gems (450 per 10); Banner Z 100 gems | 5-star 2 %; Banner Z 6-star 1 % | 5-star at 80 pulls (Z: 140) | ⚠️ snippet of [allstartd.fandom.com/Hero_Summon](https://allstartd.fandom.com/wiki/Hero_Summon) |

Takeaways:
- Mythic hard pity runs from 150 to 400 pulls. That is 15,000–20,000 gems in the top games.
- Few games discount bulk pulls. All Star TD gives 10 % off a 10-pull (450 vs 500). Vanguards, Anime Defenders and Anime Pixel Defense charge the same per pull at any batch size (Anime Defenders and Vanguards VIP give a flat discount instead).

### Currency earn rates
| Game | Source | Amount | Src |
|---|---|---|---|
| Anime Vanguards | Story | 80 gems per stage (260 on first Nightmare clear) | ✅ [vanguards.run/farming](https://vanguards.run/guides/farming/) |
| | Infinite | 1,700–2,100 gems per hour | ✅ same |
| | Rift 750; Elemental Tower 3,000 per floor; Boss Bounty 500 (10 per day) | | ✅ same |
| | Daily login (weekly cycle) | 1000/500+5 rerolls/1000/500+5/1000/2500, then 25 rerolls = **6,500 gems + 35 rerolls per week** | ✅ [wiki.vanguards.gg/Daily_Rewards](https://wiki.vanguards.gg/Daily_Rewards) |
| Anime Defenders | Story repeat 30 gems + 80 first clear. Infinite 1–5 gems per wave (242 total to wave 31). Daily quests about 915–1,250. | | ⚠️ snippet of [fandom Gems](https://animedefenders.fandom.com/wiki/Gems) |
| Anime Pixel Defense | Story Normal 300 per clear; Hard 600; Raid Hard 2,000; Dungeon Insane 6,000; one-time Index milestones (3 Mythic = 5,000; 10 = 20,000) | | ✅ [animepixeldefensewiki.wiki/gems](https://animepixeldefensewiki.wiki/gems/) |

Trait and upgrade systems:
- **Vanguards traits.** 1 reroll per roll. Monarch 0.1 % with a 1,500-reroll pity (⚠️ snippet of [wiki.vanguards.gg/Traits](https://wiki.vanguards.gg/Traits)).
- **Pixel Defense traits.** Mythic traits per roll: Pixelated 0.5 %, Farm 0.25 %, The One 0.15 %, Omnipotent 0.1 %. 1 reroll per roll, with a 5 % chance of a second trait (⚠️ snippet of [animepixeldefensewiki.wiki/traits](https://animepixeldefensewiki.wiki/traits/)).
- **Unit upgrades.** In-match upgrades use Yen, earned from enemies and wave rewards (⚠️ fandom snippet). I found no sourced upgrade-cost curve. The curve in section 2 is 🔶.

### Gamepass and dev product prices (Robux)
| Item | Price | Src |
|---|---|---|
| Vanguards VIP (-20 % summon cost, 2x Time Chamber, +10 % XP) | 299 | ✅ [wiki.vanguards.gg/Store](https://wiki.vanguards.gg/Store) |
| Vanguards Shiny Hunter | 1,299 | ✅ same |
| Vanguards Extra Unit Storage (+50 slots, up to 3 times) | 149 | ✅ same |
| Vanguards Premium Pass | 799 | ✅ same |
| Vanguards Pass Bundle / Skip 10 levels | 4,999 / 999 | ✅ same |
| Vanguards 30-Day Login Pass | 499 | ✅ same |
| Anime Defenders VIP / Shiny Hunter / 3x Speed / +100 unit space | 299 / 1,299 / 799 (2x is free) / 99 | ⚠️ [fandom In-Game Store](https://animedefenders.fandom.com/wiki/In-Game_Store) |
| Anime Defenders paid Wish (special-summon currency) | **249 per Wish** | ✅ [progameguides](https://progameguides.com/roblox/after-negative-fan-reactions-roblox-developer-promises-improved-f2p-experience/) |
| Anime Pixel Defense 2x Clear Rewards | 500 R, or 1,000,000 gems | ✅ [shop guide](https://animepixeldefensewiki.wiki/shop/) |
| Anime Pixel Defense Beginner bundle | 99 | ✅ same |
| Anime Pixel Defense bundles (Limited / Hero / Reroll) | 350 / 400 / 400 | ✅ same |
| Anime Pixel Defense Gem bucket (50,000 gems) | 299 | ✅ same |
| Anime Pixel Defense reroll bucket (500 rerolls) | 299 | ✅ same |
| Anime Pixel Defense direct Mythic trait | 29–49 | ✅ same |
| Anime Pixel Legends VIP / 2x Speed / Skip Animation / 2x Drops | 199 / 149 / 99 / 399 | ✅ [animepixel.wiki/game-passes](https://animepixel.wiki/game-passes) |
| Anime Pixel Legends VIP gives 1,000 gems per day and +25 % gems | | ✅ same |
| Pixel Zombie Arena Starter / 2x XP / 2x Money / VIP | 49 / 299 / 299 / 399 | ✅ [bloxnew](https://bloxnew.com/pixel-zombie-arena/gamepasses/) |
| Toilet TD 2x Match Speed / Lucky (permanent 2x on units under 10 %) | 299 / 149 | ⚠️ [bloxnew](https://bloxnew.com/toilet-tower-defense/gamepasses/) |
| All Star TD VIP / 3x Speed / Shiny Hunter | 300 / 799 / 1,200 | ⚠️ [fandom](https://allstartd.fandom.com/wiki/Game_Passes) |
| Anime Last Stand VIP1 / Starter / 3 team slots / 3x Speed / VIP2 | 498 / 499 / 599 / 799 / 999 | ⚠️ snippet |

Vanguards gem packs (⚠️ reseller listings on [gameboost](https://gameboost.com/anime-vanguards/items/anime-vanguards-6000-gems-1499-robux), not the game itself):

| Gems | Robux | Robux per gem (my arithmetic) |
|---|---|---|
| 500 | 249 | 0.50 |
| 1,250 | 449 | 0.36 |
| 2,500 | 799 | 0.32 |
| 6,000 | 1,499 | 0.25 |
| 25,000 | 4,499 | 0.18 |

At the best rate, a 20,000-gem Mythic pity costs roughly 3,600–5,000 R. That is about $45–62 at 80 R per $1 (🔶 my conversion).

### Fair vs predatory (community sentiment)
**Seen as fair:**
- Cheap quality-of-life passes: speed 149–299 R, VIP 199–299 R, unit slots 99–149 R.
- Passes that do not change summon rates. The Anime Pixel Legends wiki says so explicitly.
- Free 2x speed. Anime Defenders and Anime Pixel Legends both keep it free.
- A visible pity counter.
- Generous weekly login rewards. Vanguards gives about a third of a Mythic pity per week.

**Seen as predatory:**
- Anime Defenders' Hall of Mirrors update (✅ [progameguides](https://progameguides.com/roblox/after-negative-fan-reactions-roblox-developer-promises-improved-f2p-experience/)):
  - 30-minute hardest-difficulty runs just to earn Wishes.
  - Wish odds of 0.1 % (Shadow Dragon) and 0.7 % (Legion Commander).
  - 249 R per Wish.
  - The developer publicly apologised and promised more F2P-friendly products.
- Trait rerolls with 0.1 % top odds sold in 500-packs. Vanguards players ("Monarch is rigged", "They just want your money": ⚠️ titles only) complain about reroll demands and power creep.
- Stacked luck potions, limited-time FOMO banners, and prices that scale to 1,299 R for a 1.5 % shiny bump.
- Gem or Robux price tags on the strongest content. Anime Pixel Defense's 2x pass can be bought with 1,000,000 gems, and Vanguards sells a 4,999 R "all rewards" bundle.

## 2. Proposed economy for the new game (all 🔶 design numbers)
Targets:
- A free player reaches Mythic pity in about 7 days of a 30–45 min/day routine.
- Expected first Mythic is around day 3 (simulated below).
- A paying player skips time. They never unlock exclusive power or content.

### Currencies
| Currency | Role | Source | Sink |
|---|---|---|---|
| Coins (soft) | Out-of-match unit levels | Every wave and match | Unit levels |
| Gems (premium, earnable) | Summons | Matches, quests, login, AFK, Robux | Summons, rerolls (50 gems each, 100 per week max) |
| Trait Rerolls | Traits | Quests, login, raids | Rerolls |
| Star Shards | Dupes | Duplicate pulls (Rare 1 / Epic 3 / Legendary 10 / Mythic 40) | Star-ups |
| Gold (in-match only) | Placing and upgrading units during a match | Kills | Resets each match |

### Earn rates
| Mode | Waves | Gems per wave | Clear bonus | Gems per match | Coins per match | Time at 2x |
|---|---|---|---|---|---|---|
| Easy | 15 | 4 | 40 | **100** | 400 | ~3 min |
| Hard | 20 | 7 | 60 | **200** | 800 | ~5 min |
| Nightmare | 25 | 10 | 150 | **400** | 1,750 | ~7 min |
| Infinite | no cap | 3 (waves 1–25), 5 (26–50), 8 (51+) | none | about 1,800 per hour | | |
| Weekly Raid (3 per week) | | | | 1,000 | | |

- AFK chamber: 30 gems per hour, up to 4 hours, doubled for VIP. This gives the AFK chamber about 120 gems.
- Coins per wave are 20 × difficulty multiplier (1 / 1.5 / 2.5).
- Typical F2P day: 3 Easy + 3 Hard + 1 Nightmare (~31 min).
  - Matches 1,300 gems.
  - Quests 400.
  - Login average 430 (3,000 per week).
  - AFK about 120.
  - **Total about 2,250 gems per day, which is 15,000 in about 6.7 days.**

### Summon, rates and pity
| | Value |
|---|---|
| Cost | 100 gems per pull. **10-pull 900** (10 % off). |
| Rates | Rare 62 / Epic 27 / Legendary 9.95 / **Mythic 1.0** / Secret 0.05 % |
| Legendary pity | Hard at 30 pulls |
| Mythic pity | Soft pity from pull 110 (+2 % per pull). **Hard at 150 (15,000 gems).** Expected pulls: **69** (simulated, about 6,200 gems with 10-pulls). |
| Secret pity | Hard at 1,000 pulls, and also craftable from fragments |
| Carry-over | Pity carries across banners of the same currency and never resets with time |
| Banner transparency | Rates shown in-UI. Luck effects never touch pity. |

### Upgrade curve
Coins to go from level L to L+1: `cost = 100 × 1.10^(L-1) × rarityMult`, level cap 40.
Rarity multiplier: Rare ×1, Epic ×1.5, Legendary ×2, Mythic ×3.

| Level step | Rare coins | Mythic coins |
|---|---|---|
| 1→2 | 100 | 300 |
| 5→6 | 146 | 439 |
| 10→11 | 236 | 708 |
| 20→21 | 612 | 1,836 |
| 30→31 | 1,586 | 4,758 |
| 39→40 | 3,740 | 11,220 |
| **Total 1→40** | **40,141** | **120,423** |

A Mythic costs about 22 F2P days of coins (5,350 per day). Star-up costs: 2★ needs 20 Star Shards, 3★ needs 60, 4★ needs 150, 5★ needs 400.

### Traits
- Rates per reroll: Common 55 / Rare 28 / Epic 12 / Legendary 4.5 / Mythic 0.5 %.
- Mythic trait hard pity at 500 rerolls (Vanguards' Monarch pity is 1,500).
- Free sources about 35 rerolls per week (login 30 plus quests).
- A reroll costs 50 gems, capped at 100 bought per week.

### Daily, weekly and passes
| Item | Reward |
|---|---|
| Daily quests (5) | 80 gems each, plus 2 rerolls and 1 Lucky Potion for finishing all five. About 400 gems. |
| Weekly quests (5) | 1,500 gems total, 15 rerolls, 1 Mythic selector shard (10 shards = a chosen Mythic) |
| Login (7-day loop) | 300 / 300 / 500 / 300 / 500 / 600 gems, then 500 gems + 25 rerolls on day 7 (3,000 gems per week) |
| Battle Pass (30 days) | Free track has 4,000 gems. Premium has 4,000 more gems and cosmetics. |

### Gamepasses and dev products (Robux)
| Product | Price | Effect |
|---|---|---|
| Starter Pack | 49 | 3,000 gems, a Legendary pick, 3 days of 2x Coins. One per player. |
| 3x Speed | 149 | 2x is free for everyone |
| VIP | 199 | +20 % gems, 1,000 gems per week, -10 % summon cost, 2x AFK |
| +50 unit slots | 99 | Stackable up to 3 times |
| Skip Summon Animation | 79 | |
| 2x Coins | 249 | |
| Battle Pass Premium | 499 | |
| Lucky Potion (1 hour, ×1.25 Legendary/Mythic) | 49 | Also craftable from quests. Never affects pity. |
| Gem packs | 1,000 = 299; 3,000 = 799; 8,000 = 1,899; 20,000 = 4,299 | 0.30 down to 0.215 R per gem |

- A full Mythic pity costs about 3,200–4,500 R in gems, 10 % cheaper than the Vanguards benchmark. A paying player saves time but gets no exclusive power.
- Rate-affecting passes are excluded. There is no permanent luck pass.

### Fairness principles
1. A F2P player reaches Mythic pity in about 7 days. Expected first Mythic is around day 3.
2. Every banner shows exact rates and a visible pity counter.
3. Pity carries over, and luck never reduces or bypasses it.
4. Robux buys time and convenience, never exclusive power or content gates.
5. No Wish-style secondary currency behind long hardcore grinds.
6. Event units are earnable free through the event pass track.
7. Paid unit sales are capped to one per player.

### Rationale
- **Benchmarks.** My Mythic pity (15,000 gems) is a bit under Vanguards (20,000). The 1 % rate sits between Vanguards (0.5 %) and Anime Pixel Defense (2 %).
- **Why 7 days.** The Vanguards login rewards already hand out about a third of pity per week. A new game needs fast early progress to retain players.
- **Why soft pity.** A hard pity alone feels punishing right before it triggers. Soft pity rewards the unlucky without making the average pull easier.
- **Price anchors.** VIP, speed and slot prices follow the 99–299 R consensus. I avoided 799 R, 1,299 R and 4,999 R items, which drew the strongest complaints.
- **Tuning knobs.** If retention at day 7 is too high or Robux revenue too low, lower the gem multiplier first. Raise hard pity to 200 only after testing.
