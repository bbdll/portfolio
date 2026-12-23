---
type: job-note
project: Skip and Summon
job: night-species-v1
date: 2026-12-17
commit: d149a4b
status: committed on local main, not pushed, nothing uploaded to Roblox
tags: [roblox, night, species, models, economy]
---

# Night-only species v1

[[SkipAndSummon]] · [[Night-Events]] · [[Models-v7-Roblox-Feel]]

## Owner ask

"sadece gece çıkan türler de ekle oyuna sonra" (also add species that only come out at night).
"bol bol şey olsun eğlenceli yap oyunu" (pack the game with fun things).

## Roster

Night odds apply at luck 1 inside the listed lake. By day, each species has a 0% chance.

| Name | ID | Lake | Rarity | Night odds | Income/s | Look |
|---|---|---|---|---|---:|---|
| Chimsy | 151 | Pebble Pond (lake 1) | Uncommon | 1 in 12 (8.33%) | 3/s | low snail with a mossy bell and eyes on short stalks. |
| Mittmoth | 152 | Pebble Pond (lake 1) | Epic | 1 in 50 (2%) | 18/s | fuzzy moth with mint mitten wings and violet eyespots. |
| Gulp Gap | 153 | Pebble Pond (lake 1) | Mythic | 1 in 2,222 (0.045%) | 225/s | stone ring on four stubby feet, two eyes over the inner edge, teal rim. |
| Tippy Tuft | 251 | Plinkwillow Lake (lake 2) | Rare | 1 in 30 (3.33%) | 90/s | round owl on one twig leg with willow ear tufts. |
| Swaykin | 252 | Plinkwillow Lake (lake 2) | Legendary | 1 in 222 (0.45%) | 720/s | three arched roots over a swinging seed lamp with corner eyes. |
| Yawn Ferry | 253 | Plinkwillow Lake (lake 2) | Secret | 1 in 20,000 (0.005%) | 13,500/s | curled wooden skiff with an eye at each end and willow-leaf oars. |
| Skidbit | 351 | Blinkfrost Lake (lake 3) | Rare | 1 in 30 (3.33%) | 1,080/s | plump scallop on one ice blade, four eyes on its seam. |
| Nodloo | 352 | Blinkfrost Lake (lake 3) | Mythic | 1 in 2,222 (0.045%) | 32,400/s | squat snowshoe hare with ears joined in a frosty arch. |

Index blurb and hook, in display order

- **Chimsy** · “It keeps a tiny stone under its chin for ringing its shell.”
  - Hook · “Skip a stone three times and it rings four times. It likes to win.”
- **Mittmoth** · “It sleeps flat between two stones with its wings tucked in.”
  - Hook · “The big eyes on its wings go cross-eyed when a fly lands on its nose.”
- **Gulp Gap** · “A stone dropped through its middle lands in the sky.”
  - Hook · “Watch above your head. The last stone you skipped falls back wearing a moss hat.”
- **Tippy Tuft** · “It stands on one long leg and lets its reflection use the other.”
  - Hook · “Its reflection hops away first. Tippy Tuft has to chase it on one foot.”
- **Swaykin** · “Three bent roots carry a little lamp through the lake mist.”
  - Hook · “Cover its lamp and the giant on the mist keeps dancing for one more beat.”
- **Yawn Ferry** · “It rows lost dreams back to the pillows they fell out of.”
  - Hook · “One passenger looks like you. Wave and it pulls a blanket over its head.”
- **Skidbit** · “It carves little loops in the ice on a single skate.”
  - Hook · “Every loop it skates grows teeth and takes a bite out of the next loop.”
- **Nodloo** · “Its ears freeze together into a doorway across the lake.”
  - Hook · “Look between its ears. A tiny dot hops closer until a huge nose bumps the glass.”

## How night spawning and odds work

- `Config/Creatures.luau` marks each entry in the new `night` list with `night = true`. Day creatures carry `night = false`.
- `nightPoolByLakeTier` groups night species by lake and tier. `nightLore` holds each blurb and hook.
- The 30 day creatures and 3 Blood Moon creatures keep their IDs. Only day species count toward lake unlocks and Index milestones.
- `NightSchedule.mods` sets `night` for the whole 5 min night. `SkipService` passes it through `Runner` to `LuckRoll`.
- Luck sets the tier odds as usual. At night, `Roll.pickCreature` and `creatureWeights` add the lake's night species at weight 1 inside the rolled tier.
- `QuoteService` passes the same flag to `QuoteOdds.rows` and `Roll.outcomeOdds`. Each lake's disclosed odds sum to 1 in both phases.
- The quote fingerprint uses `WorldClock.nightSignature`, with `d:0` by day and `n:<id>` at night. Quotes expire at dusk and dawn.
- `MenuController` reads `NightSchedule.phase(GetServerTimeNow)` and includes night in the odds menu cache key.
- `Util/Income` uses tier rate × lake multiplier × `nightIncomeMult` (1.5). Aquarium placement and sell value use that income. Tidebell stacks at x6.

## Index and reveal

Each lake lists “Night-only x/y · out after dusk” below its day cards.
Caught cards show “<tier> · Night · <blurb>”. Hidden cards show “Lake · Tier · Only at night”.
The reveal card starts with “Night-only”. The new-find toast shows the night-only count (n/m).

## Models

![[img/creatures_night_v1.jpg]]

The Roblox-feel v7 pipeline used Blender 5.2.2 headless. Meshes range from 4,404 to 5,687 triangles.
The limits are 5,000 triangles for Uncommon and 6,000 for other tiers. Models use at most 6 slots at scale 1.
Grok added a dark `FOOT_CAP` to Tippy Tuft's leg (+12 tris) to close an 8 px crack.
The final check found 0 reveal-leak pixels from 4 sides. Hashes confirmed the 33 existing v7 meshes stayed byte-identical.

True forms

- **Chimsy** · The bell tips forward, a black jaw swings out and the clapper dings its own forehead.
- **Mittmoth** · The wings clap into one staring face; the curled straw unrolls like a party horn.
- **Gulp Gap** · The hole widens into a toothed pit that spits up a pebble.
- **Tippy Tuft** · A tall dark reflection-owl rises and bumps bills with it.
- **Swaykin** · A giant silhouette in the mist; the lamp drops its jaw and the giant hiccups.
- **Yawn Ferry** · The keel yawns open and a row of black sleepers sits up, then flops back down snoring.
- **Skidbit** · The shell claps shut and a toothy groove chases it.
- **Nodloo** · A dark giant bounds through the arch and sneezes snow.

`CreatureModels` has slot colors for all 8 species. Each uses `modelAssetId 0` and shows a block until upload.

- Meshes and textures: `art/models/creatures/<id>_<slug>.fbx/.png`. Reveal previews: `trueform_previews/<id>_<slug>_true.png`.
- Generator: `src/creature_gen.py` (copy: `creature_gen.astra_night_v1.py`). Roster: `src/creatures.json`.
- Manifest: “Night-only species v1” in `MANIFEST.md`. Source sheet: `art/models/sheets/creatures_night_v1.jpg`.

## Checks

- `stylua --check` passed. Selene reported 0 errors and 0 warnings. The Rojo build passed.
- Lune passed 14,926 assertions, including 275 added in `tests/sim/NightSpecies.luau`.
- The tests cover roster flags, existing day IDs and the old RNG stream. Day draws produced 0 night picks over 6,000 draws each.
- Night share landed within 3% of expected. Tier mass held steady, and odds summed to 1 in all 3 lakes by day and at night.
- Tests also cover signature changes at dusk and dawn, 1.5x income, Tidebell x6 stacking and model entries.
- Dingrit became Chimsy after a Factorio mod creature matched. Flapuff became Mittmoth after a fan Pokémon fusion matched. The other names had no game or creature hits.

## Design source

- Roster: `~/ai-jobs/night-species-v1`, gpt-6.3-astra medium.
- Models: `~/ai-jobs/night-species-v1-b1` and `~/ai-jobs/night-species-v1-b2`, 2 gpt-6.3-astra high batches of 4 creatures each.
- Codex switched to another Morphy account after a revoked token.

## Still open

- Playtest night card readability in Studio and check the Index layout on a phone.
- The 8 true forms share a dark, toothy mouth. A later model pass could vary them.
- Roblox upload of the 8 meshes needs approval. Reveal sound cues are still open.
