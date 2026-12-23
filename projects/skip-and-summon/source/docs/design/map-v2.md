# Map v2 — locked layout spec (Skip and Summon)

Status: locked by Grok for the world-zones build (15 Dec 2026). Draft brief: docs/design/map-v2-brief.md. Dot critique: see "Design review" at the end.
All map props later become 3D kit models (art/models/env). Until then every prop is a clean part-based placeholder spawned by ONE placement layer (tools/world/props.luau) from anchor data. Swapping a kit model in by prop id must not touch layout code.

## 1. Goals
Bigger pond as the centrepiece; distinct zones (hub, Pebble Pond, Mistwood, Glacier); spacious, open map; much bigger aquarium tanks. Gameplay numbers (lake lengths 150/350/650, zone studs, economy) do not change: the world grows to fit them.

## 2. Key facts that drive the layout
- Travel between lakes never moves the character. Throws always start at the player's hub DockSpawn and fly along +Z for the lake length. So the hub pond must hold a 650-stud Glacier throw.
- Names read by code stay: Workspace.Plots/PlotN/DockSpawn, Map.Hub.Plots/PlotN/{TankOrigin, VisitPoint, DecorSpot1-6, PlotSign, IncomeBadge, UpgradeSign, AquariumHouse}, Travel_* gates, Board_*, EventBoard, HubLandmark, SpotBird, SpotOwl, ZoneBuoy_*.

## 3. Dimensions (studs)
| Item | Before | After |
|---|---|---|
| Pond water | 140 x 150 = 21,000 sq | 320 wide (X -160..160) x 700 long (Z 0..700) = 224,000 sq (~10.7x); rounded shore corners optional |
| Plot pitch | 14 | 28 (dock X = (i-4.5)*28: -98..98) |
| Dock | 10 x 14 | 16 wide x 20 long (Z -20..0) |
| Tank glass house | 8 x 8 footprint, 8 tall, roof peak 11 | 16 x 16 footprint, walls 14 tall, roof peak ~20 |
| TankOrigin | (x, 0.5, -28) | (x, 0.5, -38) |
| VisitPoint | (x, 1.1, -20) | (x, 1.1, -26) |
| DockSpawn | (x, 1.1, -6) | unchanged |
| Promenade | path 150 x 16 at Z -46 | 300 x 24 at Z -64..-88 |
| Hub plaza | packed strip | open plaza Z -88..-160, X -160..160 |
| Far shore | Z 150..190 | Z 700..780 with the landmark at (0, 0, 740) |
| Mistwood / Glacier | strips at X 2500 / 5000 | west shore region / east shore region beside the pond |
| Map bounds | X ±92, Z -72..192 | about X ±720, Z -170..790 |

## 4. Top-down (schematic; +Z up = throw direction)
~~~
Z 780  ┌──────────────── far shore: [HubLandmark] centre ────────────────┐
Z 700  │ MISTWOOD (west)   ≈≈≈ SHORE zone ≈≈≈   GLACIER (east)          │
       │ pines, lanterns,  ≈≈  FAR zone   ≈≈   ice cliffs, crystals    │
       │ shrine, fog       ≈≈  MID zone   ≈≈   snow, aurora            │
       │ [entrance+sign]   ≈≈  NEAR zone  ≈≈   [entrance+sign]         │
Z 0    ├── boardwalk ══ P1 P2 P3 P4 docks ══ boardwalk ───────────────┤
Z -20  │   big tanks (16x16) behind each dock, pitch 64                 │
Z -64  │══════════════ promenade 24 wide ══════════════════════════════ │
Z -90  │  plaza: Mistwood gate · boards · event board · Glacier gate    │
       │         shop + stalls, benches, open lawn                      │
Z -160 └────────────────────────────────────────────────────────────────┘
~~~

## 5. Zones
Each zone: own ground palette, props, water tint (shore water tint part or Terrain colour), client lighting/atmosphere blend by player position, ambient sound hook (attribute AmbientCue on the zone volume), clear entrance with sign.
| Zone | Bounds (X, Z) | Look | Entrance |
|---|---|---|---|
| Hub | X -160..160, Z -160..-20 | sunny meadow, cream/red houses, plaza | spawn on own dock |
| Pebble Pond | X -160..160, Z 0..700 (+ banks) | sunny, pebbles, lilies, reeds, bright cyan water #3FB6D9 | dock line |
| Mistwood | X -700..-170, Z -40..760 | fog, dark wood, moss #3F6B4A, lanterns, dark water #1F4A55 | west boardwalk from the promenade end, sign "Mistwood Lake" |
| Glacier | X 170..700, Z -40..760 | ice, snow #E8F1F8, ice cliffs, crystals, water #6FC3E6 | east ice bridge from the promenade end, sign "Glacier Mirror" |
Zone detection (client): pure function zoneAt(x, z) in common/shared/Util/ZoneMap.luau, returns zone id + blend weights for smooth lighting transitions. Lighting blend only changes local atmosphere/colour; it never changes the lake used for throws.

## 6. Gameplay code to keep in sync
- common/shared/Config/Plots.luau: 4 plots, pitch 64, center 2.5. PlotLayout re-exports it.
- tools/world/build.luau: Workspace.Plots DockSpawn X uses that pitch.
- common/client/Util/StonePath.luau hubWaterEdge/nearestHubPlot: read Presentation dock pitch.
- Presentation dockPitch is 64 and dockCenterIndex is 2.5.
- Zone buoys: Pebble rings at 60/105/142.5 stay meaningful only for lake 1. Because throws of lakes 2/3 fly 350/650, buoys must match the current lake: client shows the buoy set for the current lake (or three sets swapped by visibility). Decide in build; must not mislead.
- AquariumLod display grid: scale x/z spread and roof values to the 16-stud tank so creatures fill it but stay inside the glass; Huge rise clears the new roof peak.
- Camera: follow camera must still frame long throws; check far clip.
- Edge walls move to new bounds.

## 7. Performance
- Water: one big smooth part (or Terrain water later). Ground: few big slabs per zone.
- Hub (incl. pond, plots, plaza) budget: target <= 1,100 parts; report exact counts per zone. Map < 15,000.
- Mistwood and Glacier region models: ModelStreamingMode Atomic (or per-chunk models) so they stream out when far.
- Prop anchors are Attachments (not parts) so the placement layer adds no anchor parts.

## 8. Prop placement layer
- tools/world/props.luau: PropId -> placeholder builder (part-based) + nominal size. Layout files only list placements {id, zone, x, y, z, yaw, scale}.
- Each placed prop is a Model named Prop_<PropId>_<n> under Map.<Zone>.Props, with attributes PropId, Zone, and an Attachment "Anchor" at its base pivot. A later kit swap replaces the model's children by PropId and keeps the pivot.
- Placeholder models are kept simple (<= 6 parts each) to hold the budget.

## 9. Prop list for the env kit (art/models/env) — nominal size X x Y x Z in studs, pivot at bottom centre
| PropId | Size | Zones | Notes |
|---|---|---|---|
| tank_glass_large | 16 x 20 x 16 | Hub | big aquarium house, glass walls, open roof centre for Huge rise, trim |
| dock_large | 16 x 4 x 20 | Hub | plank dock with posts |
| dock_mistwood | 14 x 4 x 18 | Mistwood | dark wood |
| dock_glacier | 14 x 4 x 18 | Glacier | frosted wood |
| rock_pebble_s / _m / _l | 2x1x2 / 3x2x3 / 5x3x4 | Pebble, Hub | rounded studded stones |
| rock_moss | 4 x 2.5 x 3 | Mistwood | mossy |
| rock_ice | 4 x 3 x 4 | Glacier | ice chunk |
| tree_round_m / _l | 8x12x8 / 11x16x11 | Pebble, Hub | sunny leafy tree |
| pine_mistwood_m / _l | 7x16x7 / 9x22x9 | Mistwood | dark pine |
| tree_snow_pine | 8 x 18 x 8 | Glacier | snow-covered pine |
| reed_cluster | 3 x 4 x 3 | Pebble | sway tag |
| lily_pad | 3 x 0.2 x 3 | Pebble | with flower, sway tag |
| lantern_post_hub | 1 x 7 x 1 | Hub | unlit day bulb |
| lantern_mistwood | 1.2 x 8 x 1.2 | Mistwood | warm glow |
| crystal_small / _large | 1.5x4x1.5 / 4x12x4 | Glacier | neon tip allowed thin |
| ice_cliff_segment | 12 x 36 x 24 | Glacier | cliff wall piece |
| snow_drift | 12 x 2 x 8 | Glacier | |
| log_mossy | 2 x 1.5 x 8 | Mistwood | |
| stump | 2 x 1.5 x 2 | Mistwood | |
| shrine_mistwood | 16 x 17 x 16 | Mistwood | landmark |
| bridge_boardwalk | 10 x 2 x 24 | Mistwood entrance | |
| bridge_ice | 10 x 2 x 24 | Glacier entrance | |
| sign_zone | 10 x 9 x 1 | all entrances | big letters + dark outline |
| gate_travel | 12 x 14 x 2 | Hub, regions | portal frame, barrier optional |
| bench | 4 x 2 x 1.5 | Hub | |
| fence_segment_14 | 14 x 3.2 x 1 | Hub plots | kit piece fence_segment_14 (fence_segment is the 8-stud variant) |
| flower_bed | 4 x 1 x 2 | Hub | |
| buoy_ring | 18 dia x 2 | Pond | zone marker ring |
| leaderboard | 10 x 8 x 1 | Hub, regions | |
| hub_landmark | 39.6 x 50.55 x 27.96 | Far shore | existing FBX |

## 10. Design review
The ChatGPT dot critique was queued on the box at /workspace/dot-queue/M1-map-v2/ (prompt.md + map-v2-brief.md), but no dot output arrived before the build was locked, so the lock is a Grok review of the brief.

Grok review decisions: keep the long rectangular pond (it must hold the 650-stud Glacier throw); keep Mistwood west and Glacier east as walkable shore regions with entrances from the promenade ends; pitch 28 and 16 x 16 tanks (4x tank floor area); open plaza behind a 24-wide promenade.

## 12. Theme data (for later variants)
common/shared/Config/Zones.luau holds one theme row per zone: ground, groundAlt, path and water colours, ambientCue, the lighting look (atmosphere, ambient, tint, saturation) and the zone prop id list. The world build (tools/world/pebble.luau, wild.luau, build.luau) and the client blend (ZoneController) read it. A darker or creepier variant is a new theme table swapped in there; layout and anchors stay unchanged. Prop anchors carry PropId, so kit pieces can also be swapped per theme by id.

## 11. Built
Built 15 Dec 2026 on branch world-zones. Pond water is one part, 320 x 4 x 700, centred at (0, -2, 350), so the surface is Z 0..700 and X -160..160. Area 224,000 sq (was 21,000). Plot pitch 28. Docks 16 x 20 on Z -20..0. Tank glass is 16 x 16, walls 14, roof peak 20, open centre 8. VisitPoint (x, 1.1, -26), TankOrigin (x, 0.5, -38), DockSpawn unchanged. Promenade 300 x 24 at Z -76. Plaza X -160..160, Z -88..-160. HubLandmark at (0, 0, 740), facing the docks. Edge walls at X ±720 and Z -170 / 790. Mistwood pivot (-435, 0, 360), Glacier pivot (435, 0, 360).

Part counts from `lune run tools/world/build`: hub 725 (cap 1,100), Pebble Pond 160 (cap 350), Mistwood 88 (cap 650), Glacier 85 (cap 700), map 902 (cap 15,000). The four zone volumes sit in Map.Zones and are included in the map total.

Deviations:
- The shore is one rectangular water part. Rounded corners were skipped so the pond stays a single part.
- The far-shore slab runs Z 700..790, past the spec's 780, so the north wall has a floor. The Pebble Pond zone rect includes Z 0..780 so the landmark is not an unzoned gap.
- The tank placeholder is 6 parts (four panes and two roof wedges) and has no floor. The glass is the collider.
- AquariumHouse, the plot Dock, Shrine, ZoneBuoy_*, and HubLandmark keep those contract names. They carry PropId and an Anchor, and they are not duplicated as Prop_* models. HubLandmark is still the FBX import, not the 6-part kit stand. Plaza and return gates stay Kits.gate so the unlock text and row labels stay; gate_travel is in the kit and is not placed on top of them. Leaderboards stay Kits.leaderboard for the same reason.
- The 3D "Golden Tide" word is gone. EventBoard and the tide readout still say Golden Tide and 0/300. The gauge sits off the lanes at (168, 5, -60).
- Mistwood and Glacier dock rows are gone. Nothing in gameplay read them; throws stay on the hub pond. Each shore keeps its markers, chain board, shrine or cliffs, aurora, mist emitter, and a return gate.
- Lake 2 and 3 buoy rings are authored transparent. EventController shows the set for the current lake. Ring Z matches the existing zone studs (lake 1: 60 / 105 / 142.5 / 148, lake 2: 140 / 245 / 332.5 / 340, lake 3: 260 / 455 / 617.5 / 630).
- sign_zone placements may set `text`. The letters are a SurfaceGui with an ink stroke, not block glyphs.
- Side-zone ground is 0.02 studs under the hub banks where they overlap, so the persistent grass wins the seam.
- StreamingTargetRadius is unchanged (place default). The map corner is about 1,100 studs from the hub, close to a 1,024 target radius.

Follow-up (Grok, after the build job):
- Zone theming moved into common/shared/Config/Zones.luau (see section 12).
- Fence prop id renamed to fence_segment_14 to match the env kit file.
- Mistwood back treeline and Glacier snow-pine clusters added so both regions read from the docks.
- Tests: every zone has a theme row; placed PropIds match art/models/env when that folder exists.

## Pond regions
Six visual bands inside the hub pond, data in `common/shared/Config/PondRegions.luau`. Catch, roll, economy, and throw code do not read them. The mechanics hook is `PondRegions.at(x, z)`: it returns the region row (or nil outside the lake). Shared edges are half-open, the outer edges X = ±160 and Z = 700 are included, and X = 0 in the last band is Frostwater. Each row's `mechanicsHook` is `"visual"` until a later pass adds a catch or roll modifier. Swapping the theme table recolours water, bed, and boundary markers without moving layout.

| Id | Name | Z | Water |
|---|---|---|---|
| shallows | Pebble Shallows | 0..140 | #53DCD5 |
| reeds | Lily Reeds | 140..280 | #24B89D |
| rapids | Rocky Rapids | 280..420 | #309FE6 |
| trench | Deep Trench | 420..560 | #205384 |
| mist | Mistwater (X -160..0) | 560..700 | #589FA0 |
| frost | Frostwater (X 0..160) | 560..700 | #ABE6FB |

## Map v3
Integrated 15 Dec 2026 on branch pond-regions from the Astra one-shot in `.pondjobs/astra-map/` (layout now at `tools/world/mapv3/layout.json`). The v2 contracts stay: DockSpawn (x, 1.1, -6) facing +Z, VisitPoint (x, 1.1, -26), TankOrigin (x, 0.5, -38), plot signs with SurfaceGui labels, AquariumHouse, docks, Travel_* gates, Board_*, shops, EventBoard, HubLandmark, ZoneBuoy_* rings, zone volumes, and lighting.

Bases: eight private yards, pitch 28, footprint 26 wide on Z -64..-20. Walls and posts are collidable, about 7.5 studs tall. The promenade side (Z -64) has an 8-stud entrance. The pond side is open onto the dock. Floors are the tan base colour (#F3CB88) with an accent border.

Relief: Mistwood and Glacier hills are 1-stud cylinder terraces, tallest 6. Plaza platforms (Market, Events, Ranks) rise 1.2 in two 0.6 steps. The beacon platform under the landmark rises 2 in four 0.5 steps. Glacier ice cliffs and the ice_cliff_segment placeholder are decorative and finish at or under 10 studs.

Ground: studded plastic. Tiles live in `art/textures/stud_v3/` (regenerate with `tools/world/mapv3/tex_gen.py`). `Lighting.materials` creates `Stud_v3_<tile>` MaterialVariants. Until an rbxassetid is set on `PondRegions.textures`, those variants reuse the existing stud ColorMap/NormalMap and the part colour is the design tint. When both ids are set, the part colour is white so the albedo is not tinted twice, and StudsPerTile becomes 8.

Part counts from `lune run tools/world/build` after this pass: hub 1068 (cap 1,100), Pebble Pond 342 (cap 350), Mistwood 561 (cap 650), Glacier 560 (cap 700), map 2193 (cap 15,000).

Pending texture uploads (no pending field in `assets/uploaded_assets.json`; ids stay empty in config):

| Tile | Files |
|---|---|
| grass | art/textures/stud_v3/grass_albedo.png, grass_normal.png |
| base_floor | base_floor_albedo.png, base_floor_normal.png |
| walkway | walkway_albedo.png, walkway_normal.png |
| pebble_shore | pebble_shore_albedo.png, pebble_shore_normal.png |
| moss | moss_albedo.png, moss_normal.png |
| snow | snow_albedo.png, snow_normal.png |
| bed_shallows | bed_shallows_albedo.png, bed_shallows_normal.png |
| bed_deep | bed_deep_albedo.png, bed_deep_normal.png |

Deviations from the Astra layout:
- Water top stays at Y = 0. Skip visuals add hop height to DockSpawn Y (1.1) and never sample a water plane; a surface at -0.65 would sit inside the existing water part and drop the dock lip. Region colour sheets sit just above Y = 0, non-colliding, so the bands read from the dock.
- Beds are drawn at the bottom of the visible water (about Y -3.7) instead of Y -5.5, and they do not collide. WaterBed remains the safety floor.
- The sloped 0.65 bank is omitted. It only fits a sunken water plane.
- The generator's clipped ground slabs are not spawned. The v2 zone slabs already cover the walk; stacking them would z-fight and spend the hub budget. Those slabs are recolored and assigned the Stud_v3 variants. Plot floors, the plaza court, and the platforms carry the new base and walkway colours.
- Signs, docks, tanks, gates, boards, shops, the landmark, and buoy rings stay the v2 placeholders. Astra's boxes for those names were not built, so SurfaceGui text and PropId anchors keep working.
- Pond edge props keep every third designed placement on each bank (kit parts would put the hub over 1,100 if all 112 were expanded). Shore dressing from the list is placed through props.luau. Extra plaza props are not added; the v2 plaza dressing remains.
- Trench bubbles are flat cylinders (a Roblox ball uses its shortest axis) and there are 8 per bank instead of 12.
- Ice-cliff placeholder height is 8.4 studs so the two segments placed at Y = 1 still finish under 10. The old 36-stud Glacier walls are 8 studs plus a cap.
- crystal and mist-lantern scales above 1 are capped at 1 so the neon bulbs stay inside the 0.4-stud neon rule.
- `lily_pad_cluster` had an env mesh and no placeholder builder; a 3-part pad was added.
