---
type: job-note
project: Skip and Summon
job: night-events-v1
date: 2026-12-17
commit: 8256ce1
status: committed on main, not pushed, nothing uploaded
tags: [roblox, night, events, mutation, economy, decision]
---

# Night Events v1 and the Tidebell mutation

Owner asks: "gece olduğunda belli eventler oluşsun" (night should bring its own events) and "ekstra bir gece mutasyonu ekle" (add one night-only mutation). Built on top of the 25 min cycle from [[Map-v7-Roblox-Feel]] v7.1 (commit ce8b40f: 20 min day, 5 min night).

## How a night runs
- Every 1,500 s from the unix epoch: 1,200 s day, then 300 s night. Every server and client computes the same plan from the clock (Util/NightSchedule), so there's no new remote.
- Each night picks 1 or 2 different happenings from a weighted pool of 10 (every 3rd night by hash gets 1). Night Howl always closes the night.
- Timeline from dusk: banner at 0 s, first happening 20 s to about 110 s, a 20 s gap that carries the next banner, second happening up to 225 s at most, Night Howl 245 to 290 s, 10 s dawn pad.
- Longest pair: 20 + 95 + 20 + 90 = 225 s, so the Howl banner at 225 s never covers a running happening (tested over 800 nights).

## New happenings (ids 7 to 11)
| Event | Weight | Length | What changes in play | World cue |
|---|---|---|---|---|
| Moonwind | 3 | 90 s | Stones fly x1.2 as far (stacks on day Wind) | Teal grade, thin fog |
| Watcher Bloom | 2 | 85 s | x2 slot-1 mutation chance (cap rises from 35% to at most 70%) | Shore Watchers turn from 170 studs, faster |
| Giants in the Mist | 2 | 85 s | x2.5 Huge chance (stacks on Fog and Shore) | Far-shore silhouettes stand darker, thicker fog |
| Moon Mirror | 2 | 85 s | x2.5 Shiny chance (stacks on Sunshower) | Pale violet grade |
| Lantern Trail | 2 | 90 s | Hold to light up to 5 wall lanterns, each pays 160 x your best lake income multiplier | Lanterns stay dark until you light them; your lit ones glow teal and their prompt hides for you |

Banner and HUD lines (HUD shows "Name · line · 42s" after the opening banner):
- Moonwind: "A teal wind skims the lake… your stones fly x1.2 as far!" / "x1.2 throw distance"
- Watcher Bloom: "The shore flowers turn to watch you… x2 mutation chance!" / "x2 mutation chance"
- Giants in the Mist: "Tall shapes stand still on the far shore… x2.5 Huge chance!" / "x2.5 Huge chance"
- Moon Mirror: "The lake turns to violet glass… x2.5 Shiny chance!" / "x2.5 Shiny chance"
- Lantern Trail: "The shore lanterns went dark… light 5 of them for coins!" / "Light up to 5 lanterns"

Existing happenings stay, retuned for 5 min: Ash Storm 100 to 90 s, Drowned Bells 100 to 95 s (it now also doubles the Tidebell chance), and each one got a HUD line. Caps: wind at most 1.2, roll multipliers at most 3 (Night.caps).

## Tidebell (night-only mutation, id 10)
- Income x6. Event-slot mutation like Blood and Festive, not part of the ordinary walk.
- Rolls on every catch during the whole night: 2.5% occupancy, 5% while Drowned Bells runs (hard cap 10%). Slot split is the same as the event mutations: 10/11 slot 1, 1/11 slot 2.
- A weekend event mutation (Blood Moon, Frostival) wins over it. It never rolls by day.
- Look: teal #2FD6C3 rim on the card and in the reveal outline, plus two flat teal rings that spread from the waterline 260 ms apart on reveal. Design idea from the paid run (the tide rising halfway up the body) is not built yet; it needs a CreatureStage body pass.

## Server wiring
- NightSchedule.mods(now) gives windMult, mutationMult, hugeMult, shinyMult and nightMutationChance; WorldClock.nightMods wraps it.
- SkipService multiplies them onto the weather for every throw. LuckRoll and Roll take the mutation boost and Tidebell chance.
- QuoteService uses the same values, so the disclosed odds include Tidebell at night and still sum to 1. The quote fingerprint now carries WorldClock.nightSignature ("d:0" or "n:<id>"), so a quote goes stale when a happening starts or ends.
- NightService puts hold prompts (reach 30, the bulbs sit about 25 studs up the wall) on Map.Night.Lanterns bulbs during Lantern Trail, pays through NightRewards.lanternCoins, and clears every Lit attribute when the event ends.

## Checks
- stylua, selene (0 errors, 0 warnings), rojo build: all pass.
- Lune: 13,918 assertions, 0 failures (13,658 before, +260 in tests/sim/NightEvents.luau). The tests cover the roster and caps, alignment with the 25/5 cycle, a happening opening every night, mods turning off when an event ends, Tidebell rate (about 2.5% over 40,000 rolls), weekend precedence, no Tidebell by day, an unchanged RNG stream for old callers, odds summing to 1 by day and at night, x6 income, lantern coins and the 5-claim limit, and the fingerprint change.

## Design source
- Codex gpt-6.3-astra, two one-shot runs: ~/ai-jobs/night-events-v1 (roster and timing, high) and ~/ai-jobs/night-mutation-v1 (Tidebell, medium). Grok fixed the key casing and tightened the copy.

## Still open
- Studio playtest: the lantern prompt reach on the real wall, the Watcher turn feel, and silhouette readability in the new night fog.
- Tidebell body tide shader/mesh pass, Tidebell reveal sound cue.
- Not pushed, nothing uploaded.
