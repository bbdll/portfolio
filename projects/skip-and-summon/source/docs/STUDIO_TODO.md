# Studio TODO (world build)

Studio state (15 Dec 2026, 00:26 UTC+3): Studio is open through the launcher `~/Applications/Roblox Studio (SpoofDPI).app` (HTTPS_PROXY 127.0.0.1:18080). Never launch Studio directly.
Studio MCP works. Open place: "Untitled Experience", **PlaceId 109101017289047**, **UniverseId 10787681047**, already set in `places/main/default.project.json` `servePlaceIds`.
`rojo serve places/main/default.project.json --port 34872` logs to `.orchestra/logs/rojo_serve.log`. Connect the Rojo plugin to localhost:34872.

## Rule every task follows

Adopted style rule (Yiğit, 15 Dec 2026). Apply it to every part in this list.

Build originals in the stud style used by the Steal-a games. Use their **surfaces** and their **modeling style**. Never copy their assets, meshes, textures, logos, sign words or exact layouts.

**Surfaces, on every face of every prop, structure and sign:**

- `Material = Plastic` with a stud `MaterialVariant` (all faces). Do not use `SurfaceType` studs. Those only cover the top and bottom.
- Weld and trim: `Stud_Weld` on posts, rails, frames, fences and trim, plus real trim bands, corner posts and X-braces.
- Neon only on thin trims (no part thicker than 0.4 studs, and no Neon face larger than 2×2 studs): buoy edges, lantern bulbs, the Golden Tide strip, event lights. Never a wall, roof, ground or water surface.

**Modeling style, on all props, structures and signage, not only buildings:**

- Chunky simple blocks on a 1-stud grid. Wedges are allowed for roofs.
- Oversized props (trees, signs, the tank, the Huge stand-in).
- Many small trim details.
- Big 3D letters with a dark outline part behind them, color `Color3.fromRGB(26, 20, 35)`.

Later Blender hero models (creatures, stones, launchers) must match this style. This pass uses a block stand-in only. Pixel art stays on the UI, creature cards, icons, reveal art and thumbnails. Do not put pixel textures on 3D parts.

Water is the smooth exception: `SmoothPlastic`, no studs. Tank panes are the glass exception: `Material = Glass`. No Wood, Brick, Concrete, Grass, Sand, or other built-in materials. Do not mix `SmoothPlastic` into structures.

Full statement: `docs/map-design-research.md` section "Adopted style rule". Colors and lighting: that file §5.2, copied below as RGB.

## What the code reads

Grep of `common/` and `places/` (15 Dec 2026): no script reads `Workspace` map paths, `CollectionService` tags, or attributes on map parts. `DockSpawn`, `Plot1`, `LakeStart` and `Travel_` do not appear in code yet.

The code does have these names. Use them on signs and preset folders. Do not invent others.

| Source | Names the code already stores |
|---|---|
| `common/shared/Config/Lakes.luau` | Display names `Pebble Pond`, `Mistwood Lake`, `Glacier Mirror`. Internal keys `Pebble`, `Mistwood`, `Glacier` (not for signs). Lengths 150, 350, 650. Zone studs 60 / 105 / 142.5, 140 / 245 / 332.5, 260 / 455 / 617.5. |
| `common/shared/Config/World.luau` | Weather names `Clear`, `Rain`, `Wind`, `Fog`, `Sunshower`. |
| `common/shared/Config/Leaderboards.luau` | `Longest Chain`, `Aquarium Value`, `Rarest Catch`, `Top Aquariums`. |
| `common/shared/Config/Aquarium.luau` | 4 plots, 6 decor spots, 6 start slots, pass cap 30. |

`docs/GDD.md` §14.2 names the services that will bind this map later: `PlotService` (spawn at the player's dock), `LakeService`, `VisitService`, `AquariumService`, `WorldService`, and client `AquariumController`. The tree below is the contract for that code. Do not rename a part after you create it.

No tag is required. Do not add tags.

## Other rules

- Scripts are Rojo-managed. Do not create or edit scripts, `ModuleScript`s, `LocalScript`s or `RemoteEvent`s in Studio.
- Map art lives in the place file under `Workspace.Map`.
- `Workspace.StreamingEnabled = true`. `Workspace.Map.Hub` `ModelStreamingMode = Persistent`. `Workspace.Map.MistwoodLake` and `Workspace.Map.GlacierMirror` `ModelStreamingMode = Atomic`.
- If a `Baseplate` or default `SpawnLocation` is in Workspace, delete it. Do not add a `SpawnLocation`. Spawns are the invisible `DockSpawn` parts.
- Colors below are 0–255. Set them with `Color3.fromRGB`. Do not pass 0–255 to `Color3.new`.
- Every part: `Anchored = true`. Floors, docks, walls, fences, gates and the shore rail `CanCollide = true`. Decor, signs, letters, buoys, water, the Huge stand-in and the thumbnail stone `CanCollide = false`, `CanQuery = false`, `CanTouch = false`. Trim thinner than 1 stud and all letters: `CastShadow = false`.
- Player-facing words are only the strings in the sign table. Instance names (`Shop_Stones`, `PlotSign1`) are not printed on the parts.
- Save the place (File → Save to Roblox) after each batch. Screenshot after each batch.
- Budget: GDD §14.9, 60 FPS on a mid phone. Keep the visible part count under 15,000. No `PointLight` (Neon plus Bloom is the glow). No `ParticleEmitter` except the Mistwood mist, rate 4.

## Folder tree

```
Workspace.Map                          (Folder)
  Hub                                  (Model, Persistent)
    PebblePond                         (Model)
      Water, LakeStart_PebblePond, LakeDir_PebblePond
      ZoneBuoy_Near, ZoneBuoy_Mid, ZoneBuoy_Far, ZoneBuoy_Shore
      Vista_Mistwood, Vista_Glacier, Props
    Plots                              (Model)
      Plot1 .. Plot8                   (Model)
        Dock, DockSpawn, ShoreRail
        AquariumHouse, TankOrigin, HugeClearance
        PlotSign1 .. PlotSign8         (the sign whose index matches the plot)
        IncomeBadge1 .. IncomeBadge8
        UpgradeSign1 .. UpgradeSign8
        VisitPoint, DecorSpot1 .. DecorSpot6, Fence
    Walkway                            (Model)
    Shops                              (Model)
      Shop_Stones, Shop_Launchers, Shop_TankDecor
    Boards                             (Model)
      Board_LongestChain, Board_AquariumValue, Board_RarestCatch, Board_TopAquariums
      EventBoard
    Gates                              (Model)
      Travel_PebblePond, Travel_MistwoodLake, Travel_GlacierMirror
    TideGauge                          (Model)
    ThumbnailCamera, SkipDisplay       (Parts)
  MistwoodLake                         (Model, Atomic)   world pivot (2500, 0, 0)
    Water, LakeStart_MistwoodLake, LakeDir_MistwoodLake
    ZoneBuoy_Near, ZoneBuoy_Mid, ZoneBuoy_Far, ZoneBuoy_Shore
    Docks/Dock1 .. Dock8               each with DockSpawn and ShoreRail
    Travel_PebblePond, ChainBoard, Shrine, Props
  GlacierMirror                        (Model, Atomic)   world pivot (5000, 0, 0)
    same dock and buoy set, names with GlacierMirror on the LakeStart/LakeDir parts
    Travel_PebblePond, ChainBoard, IceCliffs, Aurora, Props

Lighting.Presets                       (Folder)
  PebblePond / MistwoodLake / GlacierMirror     (Folder)
    Clear, Rain, Wind, Fog, Sunshower           (Configuration)
  BloodMoon                                      (Configuration)
```

`LakeDir_*` is the same marker `LakeStart_PebblePond` already needed, repeated per lake. Code does not read it yet.

## Frame and sizes

Origin: middle of the Pebble Pond water edge. +Z is the throw, toward the far shore. Y = 0 is the water surface. 1 stud grid.

Dock index `i` from 1 to 8. Dock X = `(i - 4.5) * 14`, so X = -49, -35, -21, -7, 7, 21, 35, 49.

| Piece | Size (X, Y, Z) | Position |
|---|---|---|
| Dock | 10, 1, 14 | center `(X, 0.5, -7)`. Land edge Z = -14, water edge Z = 0, top Y = 1 |
| DockSpawn | 2, 0.2, 2 | `(X, 1.1, -6)`, `CFrame.lookAt` toward +Z, Transparency 1 |
| Tank glass | outer 8, 8, 8 | pond face Z = -24 on every plot (10 studs behind the dock). Center Z = -28, X = dock X. Floor Y = 0.5, top Y = 8.5 |
| House back | — | Plots 2, 3, 6, 7: back wall at Z = -33. Plots 1, 4, 5, 8: back wall at Z = -36. Glass fronts stay on one line. That step is the two arcs of 4 |
| Fence | X from `X-6.5` to `X+6.5` | Z from -14.5 to the house back |

Measured from `DockSpawn` (not a new rule, so the build is not "fixed" by moving spawn): shop center `(0, -39)` is 59 studs from plot 1 and plot 8, and 34 studs from plot 4. The near shop face is about 49 studs from an end dock. The near lake gate is about 43 studs from the docks on its side. The opposite gate is about 79 studs because the dock line is 98 studs end to end. Do not move spawn off the dock to shorten that.

Mistwood world position = local position + `(2500, 0, 0)`. Glacier = local + `(5000, 0, 0)`. Local axes match the hub (+Z throw).

## Recipes

**MaterialVariants** (create under `MaterialService` before any painted part):

| Name | Use |
|---|---|
| `Stud_Universal` | Ground slabs, wall panels, roofs, large props |
| `Stud_NoGrid` | Dock planks, walkway, tank floor, floors |
| `Stud_Weld` | Posts, rails, fences, frames, trim bands, X-braces |
| `Stud_Studs` | Letters, rocks, reeds, small accents |

All four: `BaseMaterial = Plastic`, `MaterialPattern = Regular`, `StudsPerTile = 1`, `ColorMap = rbxassetid://10509831729`, `NormalMap = rbxassetid://10509831753`. Those maps are the public pair cited in `docs/map-design-research.md` §1.2. The four names are the roles. Weld parts also get real geometry: corner posts `1×1` and X-braces `0.3` studs thick.

**Trim.** Every house, stall, gate and board: a base band and an eave band, 0.8 studs tall and 0.4 thick, `Stud_Weld`, color `Color3.fromRGB(138, 90, 50)` on wood and `Color3.fromRGB(196, 168, 130)` on cream walls. Corner posts run the full height.

**3D letters.** Face part: height 3, depth 1, `Stud_Studs`, `Color3.fromRGB(244, 237, 228)`. Outline part: 0.4 studs larger in X and Y, 0.3 studs behind, `Color3.fromRGB(26, 20, 35)`. `CastShadow = false`. Changing text is not 3D letters. It is a `SurfaceGui` on a studded board (face `Color3.fromRGB(36, 30, 51)`, trim `Color3.fromRGB(92, 78, 122)`), `TextLabel` with `UIStroke` 2 px `Color3.fromRGB(26, 20, 35)`. Words: Builder Sans. The income line and prices: Press Start 2P.

**Sign text** (copy exactly):

| Instance | 3D letters | SurfaceGui |
|---|---|---|
| `Shop_Stones` | Stones | — |
| `Shop_Launchers` | Launchers | — |
| `Shop_TankDecor` | Tank | — |
| `PlotSign1..4` | — | `Aquarium` |
| `IncomeBadge1..4` | — | line 1 `Aquarium`, line 2 `+0/s` in `Color3.fromRGB(110, 224, 122)` |
| `UpgradeSign1..4` | — | `Add Slot — 500` / `Filter — 1,000` |
| `Travel_MistwoodLake` | Mistwood Lake | `Unlock: 600K 🪙 + 6/10 Pebble Pond creatures (0/10)` |
| `Travel_GlacierMirror` | Glacier Mirror | `Unlock: 350M 🪙 + 6/10 Mistwood Lake creatures (0/10)` |
| Hub `Travel_PebblePond` | Pebble Pond | `You are here` |
| Later-lake `Travel_PebblePond` | Pebble Pond | `Travel` |
| `Board_LongestChain` | Longest Chain | 10 empty rows |
| `Board_AquariumValue` | Aquarium Value | 10 empty rows |
| `Board_RarestCatch` | Rarest Catch | 10 empty rows |
| `Board_TopAquariums` | Top Aquariums | 10 empty rows |
| each board `ScopeToggle` | — | `Global` / `This Server` |
| `EventBoard` | — | `Saturday 15:00 UTC` / `Blood Moon Weekend` / `Golden Tide` / a `TextLabel` named `Countdown` reading `—` |
| `TideGauge` | Golden Tide | `0/300` |
| later-lake `ChainBoard` | Longest Chain | 10 empty rows |

Live copy, when code exists: plot and badge line 1 become `{DisplayName}'s Aquarium` (GDD §11.3, the "Mika's Aquarium" line). Do not model the example name Mika on the parts.

**Palette (RGB).** Pebble Pond unless a task says otherwise.

| Use | RGB |
|---|---|
| Meadow grass | 108, 203, 74 |
| Grass light patch | 127, 214, 87 |
| Dirt path | 201, 160, 106 |
| Dock planks | 176, 122, 69 |
| Posts, trim, reeds' dark wood | 138, 90, 50 |
| House walls, letter cream | 241, 227, 196 |
| Roof and awning stripe | 216, 101, 74 |
| Tank glass | 191, 233, 242, Transparency 0.6 |
| Fence | 168, 110, 60 |
| Water | 63, 182, 217, Transparency 0.35, Reflectance 0.1 |
| Reeds | 78, 154, 58 |
| Lily pads | 95, 179, 74 |
| Lily flowers | 244, 167, 200 |
| Buoy Near | 244, 244, 244 |
| Buoy Mid | 62, 123, 214 |
| Buoy Far | 242, 179, 61 |
| Stone, rocks, Huge stand-in | 125, 132, 148 |
| Panel / stroke | 36, 30, 51 and 26, 20, 35 |

Mistwood: moss 63, 107, 74 and 53, 89, 62; path 110, 98, 88; pine 47, 90, 69 and 39, 76, 59; trunks 90, 64, 48; docks 107, 85, 68; lantern Neon 255, 196, 107; water 31, 74, 85, Transparency 0.25, Reflectance 0.2.

Glacier: snow 232, 241, 248 and shade 201, 217, 234; ice 159, 211, 238 and 127, 189, 224; ice edge 191, 230, 245, Reflectance 0.3; docks 140, 122, 107; water 111, 195, 230, Transparency 0.15, Reflectance 0.45; aurora 94, 242, 176 and 138, 124, 255 and 79, 209, 197; crystal Neon 159, 243, 255.

Shore buoy beads, 1 stud each, in order: 244,244,244; 62,123,214; 242,179,61; 110,224,122; 164,93,224; 79,209,197; 241,227,196; 226,59,78. Small beads only. Do not use 226, 59, 78 or 242, 179, 61 on any large surface. Rarity beams are not part of this pass.

## Batch A — materials, light, folders

- [ ] Create the four `MaterialVariant`s with the recipe above.
- [ ] Set `Lighting.Technology = ShadowMap` and `Lighting.GlobalShadows = true`. Add one `Atmosphere`, one `BloomEffect`, one `ColorCorrectionEffect`, one `SunRaysEffect` if missing.
- [ ] Set the live `Lighting` properties to the Pebble Pond Clear column in Batch D. Create `Lighting.Presets` and the Configuration children now; fill their attributes in Batch D.
- [ ] Create the folder tree. Empty models are fine. Set streaming modes. Delete `Baseplate` and any default `SpawnLocation`.

## Batch B — Pebble Pond land, water, docks

- [ ] Grass slab under the hub: size `(180, 2, 80)`, center `(0, -1, -30)`, top Y = 0, `Stud_Universal`, grass RGB. Four light-patch slabs `(8, 0.2, 8)` on top, light grass RGB, Y = 0.1, not on the docks.
- [ ] Far shore grass: size `(180, 2, 40)`, center `(0, -1, 170)`, Z = 150 to 190.
- [ ] Dirt walkway: size `(150, 0.3, 16)`, center `(0, 0.15, -46)`, `Stud_NoGrid`, dirt RGB. This is `Workspace.Map.Hub.Walkway`.
- [ ] Water part `Water`: size `(140, 4, 150)`, center `(0, -2, 75)`, top Y = 0, `SmoothPlastic`, water RGB, Transparency 0.35, Reflectance 0.1. `CanCollide = false`. Do not use Terrain water. One `Terrain.WaterColor` would paint every lake the same color. `WaveSize` 0.1 and `WaveSpeed` 8 are stored on the lighting preset only (those fields exist on Terrain, not on a part).
- [ ] Eight docks on the X list. Planks `Stud_NoGrid`, dock RGB. Four corner posts per dock, size `(1, 4, 1)`, post RGB, `Stud_Weld`, from the dock top to Y = 4. Water-edge `ShoreRail` size `(10, 2, 0.4)`, center Y = 2, at Z = 0, same wood, `CanCollide = true`.
- [ ] Invisible colliders in the gaps between docks and for 8 studs past plot 1 and plot 8, size covering X only, Z = -1 to 1, Y = 0 to 4, Transparency 1, `CanCollide = true`, parent `PebblePond`. Name them `GapRail`.
- [ ] `DockSpawn` on each dock as in the size table.
- [ ] `LakeStart_PebblePond`: size `(120, 0.2, 0.4)`, center `(0, 1, 0)`, Transparency 1, `CanCollide = false`, LookVector +Z.
- [ ] `LakeDir_PebblePond`: size `(1, 1, 1)`, position `(0, 1, 8)`, Transparency 1, `CanCollide = false`. Throw direction is `LakeDir.Position - LakeStart.Position`.

## Batch C — eight houses, two arcs

Parent everything in this batch under `Plot1` .. `Plot8`.

- [ ] Tank floor: size `(8, 0.4, 8)`, top Y = 0.5, center Z = -28, `Stud_NoGrid`, cream RGB.
- [ ] Four glass panes, `Material = Glass`, glass RGB, Transparency 0.6. Front and back panes `(8, 8, 0.4)`, side panes `(0.4, 8, 8)`. Outer volume Z = -32 to -24, X = dockX ± 4, Y = 0.5 to 8.5. No top pane.
- [ ] `AquariumHouse`: side walls and a back wall, 0.6 thick, 9 studs tall, cream, `Stud_Universal`, trim recipe. The pond side (front) stays open so the glass reads from the docks. Back wall Z = -33 on plots 2, 3, 6, 7 and Z = -36 on plots 1, 4, 5, 8.
- [ ] Roof: two wedge slabs, eave Y = 8.5, peak Y = 11, roof RGB, `Stud_Universal`, trim band. Leave a hole over the tank center at least 4×4 studs so nothing solid sits above Y = 8.5 in that column.
- [ ] `HugeClearance` on every plot: three stacked blocks, each `(4, 4, 4)`, stone RGB, `Stud_Universal`, standing on the tank floor so the stack runs Y = 0.5 to 12.5. Dark outline plate `(4.4, 4.4, 0.3)` on the pond face of each block, ink RGB. A 0.4-stud trim band, grass RGB, `Stud_Weld`, around the middle block. `CanCollide = false`. The top block (Y = 8.5 to 12.5) must clear the roof. This is a scale stand-in for a Huge creature at 2× a 6-stud body (GDD §3.5). It is not a roster creature. Do not give it a name, face or copied silhouette.
- [ ] `TankOrigin`: size `(1, 0.2, 1)`, center `(dockX, 0.5, -28)`, Transparency 1, `CanCollide = false`.
- [ ] `VisitPoint`: size `(2, 0.2, 2)`, position `(dockX, 1.1, -20)`, Transparency 1. This is 4 studs in front of the glass, 8 studs from `TankOrigin` (the 30-stud Shell check is GDD §4.6).
- [ ] `DecorSpot1..6`, each `(2, 0.2, 2)`, Transparency 1, `CanCollide = false`, centers relative to `(dockX, 0.6, -28)`: `(-5.5, 0, 2)`, `(5.5, 0, 2)`, `(-5.5, 0, -2)`, `(5.5, 0, -2)`, `(0, 0, -5.5)`, `(0, 0, 6)`.
- [ ] `Fence`: posts every 4 studs, `(1, 4, 1)`, fence RGB, `Stud_Weld`. Two rails, `(span, 0.4, 0.4)`, at Y = 2 and Y = 3.4. One X-brace of 0.3-stud parts on each bay. Rectangle from X = dockX ± 6.5 and from Z = -14.5 to the house back. Leave a 4-stud gate on the pond side.
- [ ] `PlotSign{i}`: board `(8, 2.5, 0.6)` at `(dockX, 11, -23.2)`, studded cream face, dark trim, SurfaceGui text `Aquarium`.
- [ ] `IncomeBadge{i}`: board `(6, 2.4, 0.4)` at `(dockX, 15, -28)`, same board style. Line 1 `Aquarium`. Line 2 `+0/s`, green RGB 110, 224, 122, Press Start 2P.
- [ ] `UpgradeSign{i}`: board `(5, 3, 0.5)` at `(dockX + 5, 2.5, -20)`, text `Add Slot — 500` and `Filter — 1,000`.

## Batch D — hub services, buoys, props

- [ ] Shop building under `Shops`: size `(20, 9, 6)`, center `(0, 4.5, -39)`, cream walls, roof RGB, open front toward +Z, trim and posts. Split the interior into three bays with two `Stud_Weld` posts. Name the bays `Shop_Stones` (local X center -6.5), `Shop_Launchers` (0), `Shop_TankDecor` (6.5). Each bay gets its 3D word and a striped awning (alternating parts of roof RGB and cream, each stripe 1 stud). A floor pad in front of each bay, size `(6, 0.2, 3)`, dirt RGB, at Z = -33, is the place a player stands. No click detector and no script.
- [ ] `Travel_MistwoodLake`: frame center `(-22, 8, -39)`, opening 8 wide and 12 tall, depth 2, dim color `Color3.fromRGB(88, 78, 70)`, `Stud_Universal`, trim. A `Barrier` part fills the opening, `CanCollide = true`, Transparency 0.15, same dim color. Hang three 1-stud chain blocks across the opening, `Color3.fromRGB(70, 70, 78)`. 3D letters `Mistwood Lake` on a header board 22 studs wide. SurfaceGui with the Mistwood unlock line.
- [ ] `Travel_GlacierMirror`: same frame at `(22, 8, -39)`, dim ice `Color3.fromRGB(140, 160, 170)`, same barrier and chains. Letters `Glacier Mirror`. SurfaceGui with the Glacier unlock line.
- [ ] Hub `Travel_PebblePond`: open arch center `(0, 5, -46)`, size opening 6 wide and 8 tall, no barrier, no chains, cream and roof colors. Letters `Pebble Pond`. SurfaceGui `You are here`.
- [ ] Four boards, size `(14, 8, 1)`, center Y = 4, Z = -50, X = -36, -12, 12, 36. Studded frame, panel face RGB 36, 30, 51, trim RGB 92, 78, 122. 3D titles and a `ScopeToggle` part `(4, 1.5, 0.4)` on the frame. Empty 10-row SurfaceGui.
- [ ] `EventBoard`: size `(18, 5, 1)`, center `(0, 12, -50)`, same panel style, four text lines from the sign table.
- [ ] `TideGauge`: post `(1, 10, 1)` at `(0, 5, 6)`, dock wood, `Stud_Weld`, `CanCollide = false`. Neon strip `(0.3, 8, 0.3)`, RGB 242, 179, 61. Header letters `Golden Tide`. SurfaceGui `0/300`. It sits in the center gap in front of the docks.
- [ ] Buoy rings. Each is a Model of 12 parts, size `(1.2, 1.2, 1.2)`, in a circle of radius 8, `Stud_Studs`, plus a Neon edge part `(1.4, 0.3, 0.3)` on each. `CanCollide = false`. `ZoneBuoy_Near` at Z = 60, near RGB. `ZoneBuoy_Mid` at Z = 105, mid RGB. `ZoneBuoy_Far` at Z = 142.5, far RGB. `ZoneBuoy_Shore` at Z = 148 (Shore is ≥ 142.5), one bead of each shore color.
- [ ] Props under `PebblePond.Props`, all Plastic plus the stud variant for that shape, `CanCollide = false` except benches: 6 trees on the far shore at Z = 168, X = -50, -30, -10, 10, 30, 50. Trunk `(2, 8, 2)` wood RGB `Stud_Weld`. Canopy `(8, 5, 8)` one green per tree, either reed RGB or light grass, `Stud_Universal`. 4 rocks `(3, 2, 3)`, stone RGB, `Stud_Studs`, at the side banks. 6 lily pads `(3, 0.2, 3)` at Y = 0.15 with a flower `(0.8, 0.4, 0.8)`. Reed clusters (5 parts of `(0.4, 3, 0.4)`) at the near shore, not on docks. 2 benches at `(±48, 1, -46)`: seat `(4, 0.4, 1.5)`, `Stud_Weld`, dock RGB, `CanCollide = true`. 4 lantern posts `(1, 6, 1)` along Z = -46. Bulb `(0.6, 0.6, 0.6)` is Plastic, lantern RGB, not Neon (day, unlit).
- [ ] `Vista_Mistwood` at `(-40, 0, 165)`: three pines using the Mistwood pine and trunk RGB, tallest trunk 14 studs. No sign text.
- [ ] `Vista_Glacier` at `(40, 0, 165)`: an ice spire `(6, 24, 6)`, ice RGB, `Stud_Universal`, with a 0.4 Neon crystal near the tip, crystal RGB.
- [ ] `ThumbnailCamera`: part `(1, 1, 1)` at `(0, 18, -62)`, Transparency 1, LookVector +Z, `CanCollide = false`.
- [ ] `SkipDisplay`: stone `(3, 1.2, 2)` at `(0, 7, 75)`, stone RGB, `Stud_Studs`, `CanCollide = false`. A Neon beam `(0.4, 24, 0.4)` at `(0, 14, 110)`, RGB 62, 123, 214, `CanCollide = false`. Static landmark for the thumbnail frame. No label.

## Batch E — Mistwood Lake and Glacier Mirror

Local coordinates, then add the world pivot. Same dock X list, dock size, `DockSpawn`, `ShoreRail` and gap rails as the hub. No houses, no tanks, no plot signs.

- [ ] Mistwood ground: size `(160, 2, 80)`, center `(0, -1, -30)`, moss RGB 63, 107, 74, `Stud_Universal`. A second slab `(160, 2, 80)` at local Z center 390 (far bank), moss RGB 53, 89, 62. Dirt path `(80, 0.3, 12)` at local `(0, 0.15, -24)`, path RGB.
- [ ] Mistwood `Water`: size `(80, 4, 350)`, center `(0, -2, 175)`, `SmoothPlastic`, water RGB 31, 74, 85, Transparency 0.25, Reflectance 0.2.
- [ ] `LakeStart_MistwoodLake` at local Z = 0, size `(80, 0.2, 0.4)`. `LakeDir_MistwoodLake` at local `(0, 1, 8)`.
- [ ] Buoys: Near Z = 140, Mid Z = 245, Far Z = 332.5, Shore Z = 340. Same ring construction. Near white, Mid blue, Far gold, Shore the same eight bead colors.
- [ ] Eight docks, wood RGB 107, 85, 68, `Stud_Weld` planks (forest docks use the weld variant, per §5.2).
- [ ] `Travel_PebblePond`: open arch at local `(0, 6, -28)`, no barrier. Letters `Pebble Pond`, SurfaceGui `Travel`.
- [ ] `ChainBoard` at local `(0, 5, -22)`, same board construction as the hub, title `Longest Chain`.
- [ ] `Shrine` at local `(-50, 0, 40)`: a chunky frame 12×16×12 of stone RGB and trunk RGB, `Stud_Universal` walls, `Stud_Weld` posts, two Neon lantern bulbs RGB 255, 196, 107, size 0.6. No sign text.
- [ ] Props: pine clusters (trunks `Stud_Weld` RGB 90, 64, 48; foliage one of the two pine greens per tree, `Stud_Universal`), fallen logs `(2, 1.5, 8)`, rocks. Lantern posts every 20 studs along local X = ±30 from Z = 0 to Z = 80. Bulbs Neon, 0.6 studs, lantern RGB.
- [ ] Mist: one `ParticleEmitter` on a part at local `(0, 2, 20)` only. Rate 4, Lifetime 3, Speed 0.5, size about 8, Transparency 0.6, color RGB 169, 188, 196. Do not put emitters near Z = 140 or beyond.
- [ ] Glacier ground: snow slab `(180, 2, 80)` at local Z center -30, snow RGB, plus a shade slab stripe `(180, 0.2, 8)` in RGB 201, 217, 234. Far bank slab at local Z center 690.
- [ ] Glacier `Water`: size `(100, 4, 650)`, center `(0, -2, 325)`, RGB 111, 195, 230, Transparency 0.15, Reflectance 0.45. Ice-edge lip `(100, 0.4, 4)` at local Z = 2, Y = 0.2, RGB 191, 230, 245, Reflectance 0.3, `Stud_NoGrid`.
- [ ] `LakeStart_GlacierMirror` and `LakeDir_GlacierMirror` at the same local offsets as Mistwood.
- [ ] Buoys at Z = 260, 455, 617.5, and Shore at Z = 630.
- [ ] Eight docks, frosted wood RGB 140, 122, 107, `Stud_Weld`.
- [ ] `Travel_PebblePond` and `ChainBoard` at the same local spots as Mistwood, same text.
- [ ] `IceCliffs`: both sides, X = ±58, from local Z = 20 to 650, height 36, thickness 6, segmented every 40 studs. Alternate RGB 159, 211, 238 and 127, 189, 224, `Stud_Universal`, trim posts. Do not cover the docks (docks stay at Z ≤ 0).
- [ ] Snow drifts: low slabs `(12, 2, 8)`, snow RGB, along the cliff base. Frosted pines, smaller than Mistwood, foliage RGB 201, 217, 234.
- [ ] Crystals: Neon parts no bigger than `(1, 1, 1)`, RGB 159, 243, 255, about 20 of them, `CastShadow = false`.
- [ ] `Aurora`: three `Beam` instances between attachments at Y = 80, spanning local Z = 200 to 500. Colors 94, 242, 176; 138, 124, 255; 79, 209, 197. Width 8, Transparency 0.4. Not Neon parts.

## Batch F — lighting presets

Create each preset as a `Configuration`. Attribute names are exact. Color attributes are `Color3`. Numbers are the values below. After filling them, apply **PebblePond / Clear** onto the live `Lighting`, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect` and `SunRaysEffect`, then save. Do not leave Blood Moon or another lake applied.

Fields §5.2 does not list: `ColorShift_Top` neutral white; `Bloom_Size` 24; `SunRays_Intensity` 0; Glacier `Atmosphere_Offset` 0.2 (Pebble's value); Glacier `Atmosphere_Glare` 0; `Water_WaveSpeed` 8. Rain, Wind and Sunshower copy that lake's Clear preset, including `FogEnd = 100000`.

**Pebble Pond Clear.** ClockTime 14. Brightness 2.5. Ambient 112, 112, 112. OutdoorAmbient 143, 163, 184. ColorShift_Top 255, 244, 220. FogStart 0. FogEnd 100000. Atmosphere Density 0.28, Offset 0.2, Haze 1.2, Color 205, 230, 245, Decay 143, 183, 214, Glare 0.2. Bloom Intensity 0.6, Size 24, Threshold 1.6. ColorCorrection Saturation 0.15, Contrast 0.08, Tint 255, 255, 255. SunRays Intensity 0.05. Water color 63, 182, 217, Transparency 0.35, Reflectance 0.1, WaveSize 0.1, WaveSpeed 8.

**Pebble Fog** (only these differ from Clear): Haze 1.6, FogStart 110, FogEnd 200. Mid ends at 105, so Near and Mid stay clear of the fog start. The Far buoy at 142.5 is inside FogEnd.

**Mistwood Clear.** ClockTime 17.2. Brightness 1.6. Ambient 74, 85, 96. OutdoorAmbient 92, 107, 120. ColorShift_Top 255, 255, 255. FogStart 0. FogEnd 100000. Atmosphere Density 0.5, Offset 0.1, Haze 2.6, Color 169, 188, 196, Decay 94, 115, 128, Glare 0. Bloom Intensity 0.9, Size 24, Threshold 1.2. ColorCorrection Saturation -0.05, Contrast 0.1, Tint 230, 238, 240. SunRays 0. Water 31, 74, 85, Transparency 0.25, Reflectance 0.2, WaveSize 0.05, WaveSpeed 8.

**Mistwood Fog:** Haze 3.0, FogStart 250, FogEnd 390. Mid ends at 245. Far buoy at 332.5 stays inside FogEnd.

**Glacier Clear.** ClockTime 20.5. Brightness 1.8. Ambient 90, 106, 133. OutdoorAmbient 110, 130, 163. ColorShift_Top 255, 255, 255. FogStart 0. FogEnd 100000. Atmosphere Density 0.32, Offset 0.2, Haze 1.4, Color 185, 204, 232, Decay 76, 94, 134, Glare 0. Bloom Intensity 1.0, Size 24, Threshold 1.1. ColorCorrection Saturation 0.05, Contrast 0.12, Tint 238, 244, 255. SunRays 0. Water 111, 195, 230, Transparency 0.15, Reflectance 0.45, WaveSize 0.02, WaveSpeed 8.

**Glacier Fog:** Haze 1.8, FogStart 460, FogEnd 700. Mid ends at 455. Far buoy at 617.5 stays inside FogEnd.

**BloodMoon** (starting look for GDD §6.3 "red sky and water", not a measured color): copy Pebble Clear, then Brightness 1.6, ColorShift_Top 255, 180, 170, ColorCorrection Tint 255, 196, 196, Saturation 0.2, SunRays 0, Water color 120, 48, 64. Do not recolor meadow parts. Do not apply it to the live lighting.

- [ ] Fill every Configuration in `Lighting.Presets` from the lists above.
- [ ] Apply Pebble Pond Clear to the live lighting services and restore it if you changed lighting for a screenshot.

## Batch G — checks, then save

- [ ] From `Plot1.DockSpawn`, looking +Z: the pond, all four buoy rings, and at least three other tanks with the Huge stand-in above the roof are in frame. Turn around: `Travel_MistwoodLake`, `Travel_GlacierMirror` and `EventBoard` are visible over or beside the houses.
- [ ] Confirm a 12-stud stand-in sticks out above every roof, the water has no studs, and no structure uses `SmoothPlastic`.
- [ ] Screenshot the hub from `ThumbnailCamera`, one dock view, Mistwood (apply Mistwood Clear only for the shot), and Glacier (apply Glacier Clear only for the shot). Restore Pebble Pond Clear.
- [ ] Save the place to Roblox.

## Later, not this art pass

- [ ] Play-tests (GDD pipeline): connect Rojo, press Play, read the output, confirm a player ends on their own `DockSpawn`. Repeat after plot and visit code exists, including a 2-player check. Phone emulator for 60 FPS and UI. `PlotService` does not spawn anyone yet, so an empty Play will not land on a dock.

## Needs Yiğit

- Keep Studio open and the Rojo plugin connected.
- Publish or save the place before any beta. Experience Betas need the published universe 10787681047.

- Pets (Basic to Divine): upload the 14 meshes in art/models/pets/*.fbx (after Yigit approves), then put them as Models named by pet key (e.g. 1701_orrery_stag) in ReplicatedStorage.PetModels; PetController uses them instead of the stand-in automatically.
