---
type: job-note
project: Skip and Summon
job: map-v7-roblox-feel
date: 2026-12-17
commit: d233744
status: committed on main, not pushed, nothing uploaded
tags: [roblox, map, lighting, outer-zones, decision, lesson]
---

# Map v7: Roblox-feel stud-brick map and outer zones

Back to [[SkipAndSummon]].

The map now matches the v7 creatures: chunky stud-brick masses with stepped edges, candy pastels with ink and gold trim, and faces on the big props. Three new zones sit north of the wall where the later lakes' throws would land. Commit `d233744` on main. Not pushed, not uploaded.

## Before and after
![[img/map_v7_before_after.jpg]]
![[img/map_v7_core.jpg]]
![[img/map_v7_outer_zones.jpg]]

## What was made
- `tools/world/v7/brick.luau` and `palette.luau`: shared kit (block, trim, sign, pillar, cluster, lantern, crystal, arch, dock, pennant) with base/body/cap/shine/glow swatches. `v7/outer_kit.luau` adds the outer-zone pieces.
- Hub and docks: plot tanks with creature faces, pennants, path inlays, a wider-reading plaza. Hub 1,097 parts (test cap 1,100).
- Lake: four shore districts (ButtonOrchard, MintCaps, HoneySpools, IceChimes) plus NorthBank, a buttressed Lullwall with spires, a rebuilt rabbit carousel at (-82, 0, 757), night set restyled. Perimeter 1,331, Night 487.
- Outer zones (`tools/world/outer.luau`, config `common/shared/Config/OuterZones.luau`, test `tests/tools/OuterZones.luau`), all `Locked=true`, no collision:
  - Ember Caldera (lake 4): toffee caldera, bear kettle forge, wafer mill, sugar springs. Orange and gold, no red.
  - Coral Lagoon (lake 5): raised terrace with stepped falls, pearl clam court, jelly grove, conch cove.
  - Starfall Abyss (lake 6): floating islands over an obsidian abyss, stitched fallen star, prism spires, orbit garden, star watch.
- `tools/world/horizon.luau`: horizon sea at y -6 under the whole map, and an abyss floor under Starfall.
- Lighting: warmer 14:00 day, obsidian/teal/violet night, violet Blood Moon tint.
- Preview renderer: named cameras (`tools/world/preview/cams.json`, `--cams`) and stud texture on MaterialVariant parts.
- Map total 14,499 parts (test cap 15,000).

## Decisions
- Four Codex runs (gpt-6.3-astra, high): A1 kit + hub, then A2 lake and B outer zones in parallel, then one B revision because the zones floated as plates. About 16.6M input tokens (16.1M cached), 86k output.
- Outer zones are scenery and config only. Lakes 4-6 have no creatures, economy hooks or walkable ground yet, so they stay locked.
- Grok fixed `Letters.word` for `toward = -1`: those signs ("DONT SWIM", "SMILE") were mirrored from the dock side since v4.
- Spacing follows the owner's note: open and easy to read, not empty.

## Lessons
- Codex's sandbox still crashes Blender at startup. Grok renders outside the sandbox.
- Running two Codex jobs in parallel works when each owns separate files; merge by copying the new files and patching the shared ones.
- The part budget is close to the 15,000 test cap. The next map job needs to trim parts first.

## Open
- Not checked in Studio: real lighting, mobile frame rate, streaming with about 14.5k parts.
- Lakes 4-6 gameplay (creatures, unlock flow, walkable ground) is not built.
- Roblox text filter not tested for the new sign words.


---

# Map v7.1: 4 pavilions, themed lakes, scarier night

Commit `4091829` on main, on top of the 4-plot wiring (`ce8b40f`) and Night Events v1 (`8256ce1`). Not pushed, not uploaded.

![[img/map_v7_1_hub_4plots.jpg]]
![[img/map_v7_1_lakes_themed.jpg]]
![[img/map_v7_1_night_compare.jpg]]

## What changed
- Server size is 4 players with 4 plots, docks at x -96, -32, 32, 96. Day lasts 25 minutes, night 5.
- Hub (`tools/world/v7/hub_plots.luau`, edits in pebble/props/kits): four 46 x 44 decks, 18 studs apart. Each glass tank has stepped roof wings with gold trim, banners, lanterns and flower boxes. The roof stays open over the middle so Huge creatures fit. Plot colours left to right: mint, butter yellow, lilac, blush. Promenade widened from 24 to 30 studs, with three mint paths down to the water.
- Lakes (`tools/world/v7/lakes.luau`, edits in polish and mapv3/apply): three districts with numbered bank markers, and the water colour changes at z 150 and 350.
  - Pebble Pond (z 0-150): Mud Crown Fountain, a crowned toad spraying into a lily bowl, reeds, toadlets, lotus.
  - Plinkwillow (z 150-350): Fog Lantern lighthouse with a crescent top, willows with paper lanterns, rafts, mist.
  - Blinkfrost (z 350-700): Prism Narwhal with a striped horn, aurora arches, crystal pillars, seals in igloos.
- Night (`tools/world/v7/night_horror.luau`, edits in eerie/lighting, look table in Night.luau): new Map.NightHorror, 750 parts, all hidden by day and faded in by NightController. It adds a slit-eye eclipse, a giant silhouette with claws over the north shore, watchers along the walls and trees, eye pairs under the piers and on the lake, tendrils and rift jaws, teeth on the carousel and a void with teeth at Starfall. 236 pulsing eye parts. Fog is darker and closer (16-390 studs). Colours stay purple, teal and obsidian. No red and no blood.

## Numbers
- Map 14,505 / 15,000 parts: Hub 955 / 1,100, Pebble 226, Perimeter 1,331 / 1,400, Night 290, NightHorror 750.
- Gates: Lune 14,148 assertions passed, stylua clean, selene 0 warnings, rojo build OK.
- Codex: three parallel jobs (gpt-6.3-astra, high), about 9.7M input tokens (most of it cached) and 51k output.

## Decisions and lessons
- Each Codex job owned its own files, so the three diffs from the shared base patched onto HEAD with no conflicts. They also applied cleanly on top of the Night Events commit.
- The old spawn_night camera now sits inside a horror piece because of the 4-plot dock positions. The sheet uses a dock 2 view instead. It's not a gameplay camera.
- The first rev1 attempt failed at 21:56 on a used-up account. Morphy does not auto-switch accounts for CLI `codex exec` runs, so switch in the Morphy UI first.

## Open
- Not checked in Studio: night readability on phones, frame rate with 236 pulsing eyes, streaming at about 14.5k parts.
- Only 495 parts are left under the cap. The next map job has to trim first.

## Map v7.2: water and emergent props

Three lake surfaces now have depth tint, stepped shallows, broken foam lines and reflected light.
Foam marks the lake changes at z 150 and 350. Blinkfrost fades to the horizon sea color over its last 36 studs.

| Lake | Day | Night |
| --- | --- | --- |
| Pebble Pond | Aqua water, lotus pads, mossy steps, painted buoys and cattails | Lotus eyes and curling kelp |
| Plinkwillow | Jade water, lantern rafts and willow roots | Spirit lanterns in mist and void kelp |
| Blinkfrost | Cerulean water and six crystal floes | Four obsidian bells with teal and violet rings |

![[img/map_v7_2_water_day_night.jpg]]

Skip and Summon · local commit `6fc5e8b` on `main`

`Map.WaterSurface` stores day and night colors across 220 parts in four layers (`Under`, `Main`, `Sheen`, `Foam`).

| Prop group | Models | Parts |
| --- | ---: | ---: |
| `Map.WaterProps.Day` | 19 | 149 |
| `Map.WaterProps.Night` | 17 | 145 |

All props sit on the outer flanks, 114.98–147.65 studs from center. The throw lane (`|x| < 110`) stays clear.

`common/client/Util/WaterPlan.luau` and `common/client/Controllers/NightController.luau` control the dusk transition.

- Day props sit at the surface by day and sink by `SinkDepth` as the blend rises from 0.10 to 0.55.
- Night props start hidden. From 0.45 to 0.90, they rise and fade in using `NightTransparency`, with a gentle bob and shimmer.
- Reduced Flashes and Reduced Motion keep transparency steady and disable bobbing.

**Part budget.** Trimming 627 parts from the Polish, Backdrop, and Outer clusters brought the map to 14,392 / 14,400 parts. Including 32 runtime Fun Pack parts, the total is 14,424 / 15,000.

**Checks.** `stylua --check`, `selene` (0 errors, 0 warnings), and `rojo build` passed. Lune passed 20,160 assertions, including `tests/sim/WaterProps.luau`. The Roblox Moderate check found zero red colors.

## Map v7.3: water and night polish

![[img/map_v7_3_water_polish.jpg]]

Lighter fog and softer contrast make the far shore easier to see. `Night.look` now uses Ambient (58,54,72), Outdoor (98,115,148), gradeBrightness -0.045, gradeContrast 0.09, gradeSaturation -0.14, fog density 0.40 and haze 2.50.

**Lake colors.** The new `NightColor.Main` values are teal for Pebble Pond (`#278E99`), violet for Plinkwillow (`#8156B6`) and indigo for Blinkfrost (`#486CBE`).

By day, stronger contrast in Sheen, Caustic, Spark and Foam makes pools look deeper from shore to center. At night, brighter Neon accents light up teal lantern cores and violet hood rims. Moonlight catches the lotus eyes, bell cords and opposite sides of each ripple ring.

**Part budget.** The map uses 14,399 / 14,400 parts. The 32 runtime Fun Pack parts bring the total to 14,431 / 15,000.

**Checks.** All 4 gates passed. Lune passed 20,204 assertions. Roblox Moderate found zero red colors.

Local commits on `main` include `1c9da76` and the `Lighting.rbxm` rebuild.
