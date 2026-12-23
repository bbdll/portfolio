---
type: job-note
project: Skip and Summon
job: KUN-36
date: 2026-12-18
commit: "dc3ad6e"
status: not pushed, nothing uploaded to Roblox
tags: [roblox, targets, secrets, challenges, titles]
---

# Fun & Replayable Activities Pack v1

[SkipAndSummon](SkipAndSummon.md) · [Night-Events](Night-Events.md) · [Night-Only-Species](Night-Only-Species.md) · [Pets-Basic-To-Divine](Pets-Basic-To-Divine.md)

## Owner ask

“bol bol şey olsun eğlenceli yap oyunu” (pack the game with fun things).
The pack builds on main `d149a4b`, with night events, Map v7.1 and its 4 plots, Basic to Divine pets, and night-only species.

## Lake targets and streaks

Each player’s throw lane holds up to 2 targets. The server picks each kind by weight and waits 5 to 12 seconds between spawns.
Targets drift back and forth within their reach band and fade over their last 3 seconds. Night-only targets vanish at dawn.

| Name | Shape | Reward | Radius (studs) | Reach band (fraction of lake length) | Night only |
|---|---|---|---:|---|---|
| Gilt Ripple | ring | 1 minute of aquarium income | 12 | 0.15 to 0.55 | No |
| Copper Clapper | buoy | 1 extra streak step | 9 | 0.32 to 0.76 | No |
| Button Pad | lily | 1 Lucky Bait | 10 | 0.24 to 0.66 | No |
| Spool Float | float | 2 lucky throws | 7 | 0.55 to 0.92 | Yes |

At throw time, the server compares each simulated bounce distance with the target’s position. A bounce within its radius scores a hit.
One throw can claim both targets. A throw with any hit adds 1 streak step before bonuses.
Missing an available target breaks the streak if the throw hits nothing. An empty lane preserves it.
Auto Skip cannot hit targets or change the streak. From 2 steps, the chip below the top bar shows the count and label. Breaking that streak shows a toast.

| Streak steps | Label | Target coin multiplier |
|---:|---|---:|
| 2 | Double Tap | 1.15× |
| 4 | Quick Hands | 1.35× |
| 7 | Steady Beat | 1.6× |
| 10 | Full Chorus | 2× |

Target coins pay at least 20 after the streak multiplier. Lucky throws use 1 charge for 1.5× luck. Up to 10 charges stack.
Players keep one best bounce count and a landing distance record for each lake. Beating a record pays 0.5 minutes of income.
The first record is silent. Returning players start from their saved bounce record.

## Shore secrets

Each spot has a body and a glowing cap. A ground ray places them along hub walkways or lake shores.
The cap of 40 spots adds at most 80 parts to a map of about 14,500 parts, within the 15,000-part budget.

| Name | Area | Prop | Spots | Respawn (s) | Reward | Night only |
|---|---|---|---:|---:|---|---|
| Pocket Wisher | Hub | bell | 2 | 180 | 2 minutes of income | No |
| Ticket Box | Hub | crate | 2 | 240 | 1 Lucky Bait | No |
| Driftwood Bottle | Pebble Pond | bottle | 2 | 150 | 2 lucky throws | No |
| Silt Strongbox | Pebble Pond | chest | 2 | 420 | 5 minutes of income | No |
| Reed Thimble | Plinkwillow Lake | nest | 2 | 210 | 2 Lucky Bait | No |
| Wick Jar | Plinkwillow Lake | lantern | 2 | 360 | 1 earned Luck Potion | Yes |
| Ice Biscuit | Blinkfrost Lake | stone | 2 | 195 | 2 minutes of income | No |
| Snow Scallop | Blinkfrost Lake | shell | 2 | 300 | 3 lucky throws | No |

Hold the spot’s prompt within 16 studs to claim it. The server checks the night rule and requires 0.4 seconds between claims.
Each pickup has a 5% chance to pay double. During respawn, only the claimant sees the glow dim and the prompt disappear.
Each player’s timer survives rejoining. An early claim shows the time left.

## Challenges

The board draws 3 distinct rows by weight from 24 challenges every 900 seconds. Night-only rows appear and advance only at night.
At dawn, a day row replaces each unfinished night-only row. A finished row pays immediately and stays done until the board rerolls.
After 24 paid challenges in a UTC day, further rows pay half their coin minutes and the full item reward.

- **Dock Dozen** · Throw 12 stones for 3 minutes of income.
- **Dimple Count** · Make 32 bounces across any number of throws for 3 minutes of income and 1 Lucky Bait.
- **Four Flat** · Make a chain of at least 4 on 8 throws for 3 minutes of income and 1 Lucky Bait.
- **Steady Wrist** · Reach a 5-step target streak while the row is open for 3 minutes of income and 1 Lucky Bait.
- **Full Pockets** · Collect 5 shore finds for 3 minutes of income and 1 Luck Potion.
- **Midnight Roll** · Make 12 catches during a night happening for 5 minutes of income and 1 Luck Potion.

## Titles

Wear one earned title or take it off in the panel. Other players can read it above your head within 70 studs.

| Name | How earned |
|---|---|
| Ring Tapper | Hit 10 targets. |
| Buoy Regular | Hit 100 targets. |
| Clapper Keeper | Reach a 5-step streak. |
| Sure Wrist | Reach a 10-step streak. |
| Pocket Picker | Collect 12 shore finds. |
| Cabinet Keeper | Find 8 different kinds of shore secret. |
| Night Angler | Make 20 night catches. |
| Six Skipper | Make 6 bounces on one throw. |
| Dock Hand | Finish 5 challenges. |
| Shift Captain | Finish 40 challenges. |

## UI

“Dock Jobs” sits above PETS at bottom left. The panel scales on phones, with 44 px touch targets and a maximum size of 560 × 520.
Challenges shows progress, rewards and “New set in m:ss”. Titles shows progress or Wear.
Finds shows the count and lore for each kind collected. Hidden kinds read “Not found yet”.
Up to 3 toasts stack at top centre. A hit sends out a ring in the target’s glow colour and a burst of sparks.
Reduced Flashes or OS reduced motion dims the ring and removes sparks, bobbing and spinning. Sounds reuse chaching, bubble, plink and fanfare.

## Save data

`data.Fun` stores the current and best streaks, counters, best distances per lake and luck charges.
It also stores spot claim times, kinds found, earned and worn titles, board rows, roll time and the daily pay counter.
Old saves receive the box from the template without a version bump. `ProfileSchema` rejects malformed boxes.
`FunRules.sanitize` drops IDs removed from the design file.

## Checks

stylua --check, selene 0 errors 0 warnings, rojo build, lune tests/run.luau: 16117 assertions pass

`tests/sim/FunPack.luau` covers schema, target motion, streak payouts, duplicate and rejoin claims, one payout per challenge counter, titles and old saves.

## Design source

`refs/fun_pack.json` supplies names, copy and tuning. `tools/funpack/gen.luau` generates `FunPackData.luau` from it.
`FunPack.luau` provides lookups, spots and limits. `FunTargets.hitBy` checks the bounce distances supplied by `SkipService`.

## Still open

- Check ground-ray placement on the hub walkways and each lake’s shore in Studio.
- Check target visibility on each lake and time the hit ring against the stone’s flight.
- Check toast and streak chip positions on a phone.
- No push, Roblox upload or Robux spend.
