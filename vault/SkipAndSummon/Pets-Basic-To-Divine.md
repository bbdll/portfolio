---
type: job-note
project: Skip and Summon
job: pets-basic-to-divine
date: 2026-12-17
commit: 99db9b1
status: "committed locally on main; not pushed, meshes not uploaded"
tags: [roblox, blender, pets, roblox-feel, economy]
---

# Pets: Basic to Divine

[[SkipAndSummon]] · [[Models-v7-Roblox-Feel]] · [[Night-Events]]

![[pets_basic_to_divine_sheet.jpg]]

## What shipped

Yiğit asked for pets from Basic up to Divine (t231u) and, later, for a game packed with fun things to do (t234u). The game now has 14 pets, two per tier, all in the same Roblox-feel v7 stud-brick style as the 33 creatures.

| Tier | Pet | Bonus | Follows by |
|---|---|---|---|
| Basic | Dibbit | +5% luck | paddling |
| Basic | Bobbun | +6% coins | hopping |
| Uncommon | Jarnel | +9% coins | hopping |
| Uncommon | Scullby | +3% throw power | paddling |
| Rare | Wicksy | +15% night luck | hovering |
| Rare | Tinglet | +14% luck | hovering |
| Epic | Scoopbill | +19% coins | paddling |
| Epic | Spinstride | +6% throw power | hopping |
| Legendary | Sundial Ram | +26% luck, +11% coins | hopping |
| Legendary | Velvet Diver | +28% night luck, +12% luck | paddling |
| Mythic | Ribbon Crane | +34% coins, +4% throw power | hovering |
| Mythic | Doze Bat | +35% night luck, +16% coins | hovering |
| Divine | Orrery Stag | +44% luck, +20% night luck | hopping |
| Divine | Atlas Whale | +45% coins, +21% luck | hovering |

## How players get them

Four eggs, paid in Coins only (no Robux, so the paid-random-item rules do not apply; odds are still shown on each egg button):

- Sandbar Egg: 4,000 coins, Pebble Pond. Mostly Basic, 0.5% Tinglet.
- Boathouse Egg: 25M coins, needs Lake 2. 0.5% Sundial Ram.
- Skyglass Egg: 12B coins, needs Lake 3. 0.1% Orrery Stag (the only Divine from an egg).
- Midnight Egg: 1.25B coins, needs Lake 2, sold only at night. 0.5% Doze Bat.
- Atlas Whale cannot be hatched. It is granted once when the player has owned all 12 Basic to Mythic pets (collection unlock).

Equip up to 3 pets; 60 can be stored. Bonuses add up but are capped: luck +75%, coins +75%, throw power +12%, night luck +100%. Pet luck multiplies the throw's luck before the lake luck cap, so lake caps still hold. Coin bonus multiplies tank income, offline income included.

## Code

- `common/shared/Config/Pets.luau` is generated from `art/models/pets/src/pets.json` by `pets_to_luau.py`. Edit the JSON.
- `common/server/PetRules.luau`: hatch, equip, release, equip-best, bonus sums and caps, collection unlock, sanitize.
- `common/server/Services/PetService.luau`: remotes HatchEgg and PetAction, the PetState push, and the "Pets" player attribute that lets every client draw everyone's followers.
- `common/client/Controllers/PetController.luau`: followers (hop, hover or paddle), the hatch reveal card (bigger and longer for higher tiers, pulsing border from Legendary up, a second card for the collection unlock), and a PETS panel with eggs, odds, equip and equip-best.
- Profile gets a `Pets` box (old saves fill it empty). SkipService applies pet luck and power; TankRate applies pet coins.
- Tests: `tests/data/Pets.luau` and `tests/tools/PetModels.luau`. Gates: stylua, selene, rojo build, lune 14,539 assertions, 0 failures.

## Models

Codex gpt-6.3-astra (high) wrote the roster and the Blender generator in three runs (run 1 roster and 6 pets, runs 2 and 3 in parallel for the other 8). Grok merged them, built all 14 in Blender 5.2 headless (2,795 to 4,485 triangles, 2 meshes each, scale 1, up to 6 material slots) and rendered the sheet.

## Decisions and lessons

- Name check: Nibbun (an existing pet app), Corkle (a creature in another game) and Chimekit (an existing character species) were renamed to Bobbun, Jarnel and Tinglet. Codex had already renamed Pinwheel to Spinstride and Orrery Hare to Orrery Stag.
- Running two Codex jobs in parallel on copies of one generator worked because the brief said to append only and to prefix new helpers. The merge was a mechanical splice.
- Review: Ribbon Crane looks too thin for a Mythic pet, and Atlas Whale does not yet look clearly above the Mythic pets. A revision brief with a critique is ready in `~/ai-jobs/pets-r4`. It stopped on the Codex usage limit and needs relaunching after the reset.

## Next

- Yiğit's approval to upload the 14 meshes, then place them in `ReplicatedStorage.PetModels` (followers switch from the stand-in automatically).
- Relaunch the pets-r4 revision (now Ribbon Crane, Atlas Whale and Orrery Stag) on a working Morphy Codex account.
- Studio playtest of hatch, follow and panel on phone.



## Divine prestige effects (2026-12-17, commit 102cd5e)

Yiğit asked for Divine pets to feel rarer and to have their own effects (t236u). Built in Luau, no paid model.

- Config: `common/shared/Config/DivineVfx.luau`. Builder: `common/client/Util/DivineFx.luau`. Test: `tests/sim/DivinePetVfx.luau` (97 assertions).
- Orrery Stag: three brass, starlight and teal astrolabe rings tilted at different angles and precessing against each other, with gold, teal and white planets riding the bands, six starlight motes, a gold sparkle aura, a gold-to-teal trail and a pulsing gold light.
- Atlas Whale: two wide teal and gold bands turning in opposite directions, five orbs, twelve teal and white droplets circling it (its twelve route lights), a teal aura, a teal-to-violet trail and a pulsing teal light.
- Both carry a "✦ DIVINE ✦" crest above them with a moving gold sheen. Every player in the server sees them, since each client draws all followers.
- Rings, orbs and motes are handle adornments on the pet root, so they add no parts. A client gives full effects to the first 6 Divine pets (its own first), rings and crest only after that, and hides everything past 260 studs. Low graphics quality halves the sparkle rate.
- Hatch and collection reveal: the server sets a `DivineMoment` player attribute. Every client then raises a 140-stud starlight pillar over that player, with three gold, teal and white shockwave rings, a gold flash light and a 70-spark burst (26 on low quality). The collection reward waits 2.5 s, matching its card. The card is wider, holds 6 s, has a rotating gold-starlight-teal-violet border and a sheen sweeping across it, and is titled "DIVINE HATCH" or "DIVINE COLLECTION REWARD".
- Server banner: new `Divine` announce kind in `net/net.zap` (Net regenerated), sent to this server only, with the name filtered like the other banners. Text: "✦ Mika hatched a DIVINE Orrery Stag! ✦" or "✦ Mika finished the collection: DIVINE Atlas Whale! ✦". It plays the same camera ping and gong as Mythic globals, and turning Announcements off hides it.
- Reduced Flashes (or the OS reduced-motion setting) keeps the pillar and one ring, and drops the flash light, the border strobe, the light pulse and the sheen motion.
- Cleanup: unequipping, leaving or changing loadout destroys every tracked effect instance. The pillar removes itself through Debris. The attribute is cleared on leave.
- Palette is Moderate only (gold, starlight, teal #2FD6C3, violet #B44CFF). The test fails if any colour is red-dominant.
- Gates on main: lune 14,636 assertions, 0 failures; stylua clean; selene 0 errors, 0 warnings; rojo build clean.

### pets-r4 model polish

The brief now also covers Orrery Stag: 115% of its current mass, a bolder astrolabe between the antlers, starlight antler studs, and no floor discs because code already draws rings. Launched 22:54 UTC+3, it failed straight away: the Morphy account in `~/.codex/auth.json` has a revoked refresh token. It can run again once Morphy switches to a working account.

