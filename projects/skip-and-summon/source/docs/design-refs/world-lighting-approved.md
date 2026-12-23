# World and lighting — approved design ref (Grok review of the dot output, 2026-12-15)
Advisory; GDD §6, §11.6, STUDIO_TODO win. Maps to S1 world build, Workspace.Map, Lighting.Presets, WorldService. Studs, W×D×H.

## Area looks
| Area | Mood / shapes | Dominant colours | Focal point |
|---|---|---|---|
| Pebble Pond hub | Sunny meadow; 8 aquarium houses in two arcs of 4, tall open-roof tanks | grass #6CCB4A / #7FD657, path #C9A06A, walls #F1E3C4, roofs #D8654A, glass #BFE9F2 (T 0.6) | Tanks (tallest on plots), shop and gates behind |
| Pebble Pond water / far shore | Broad flat lane, low banks, lily pads, reeds | water #3FB6D9 vs docks #B07A45 / posts #8A5A32 | Shore buoy and far-shore vistas of the other lakes |
| Mistwood Lake | Still dark pine corridor, lanterns, low mist | moss #3F6B4A / #35593E, path #6E6258, docks #6B5544, water #1F4A55 | Lantern shrine, return gate |
| Glacier Mirror | Cold open mirror between ice cliffs, aurora | snow #E8F1F8 / #C9D9EA, ice #9FD3EE / #7FBDE0, docks #8C7A6B, water #6FC3E6 | Aurora beams, ice cliffs |

## Set-dressing kit (STUDIO_TODO sizes)
Dock 10×14×1 + 4 posts 1×1×4, 8 per lake, pitch 14 · Tank 8×8×8 glass T 0.6, 4 panes, front Z -24, roof hole ≥ 4×4 · House walls 0.6 thick, 9 tall; roof wedges eave 8.5, peak 11; two arcs of 4 · Shop building 20×9×6, 3 bays (Stones / Launchers / Tank) at (0, -39) · Travel gates opening 8×12 depth 2, locked = barrier + chains; hub arch 6×8 · Leaderboards 14×8×1 ×4, event board 18×5×1, panel #241E33 trim #5C4E7A, Z -50 · Golden Tide gauge post 1×10×1 + Neon strip 0.3×8×0.3 #F2B33D · Fence posts every 4, 13 wide, 4-stud gate · Bench seat 4×1.5×0.4 · Lantern post 1×6×1, bulb 0.6 (hub Plastic by day; Mistwood Neon, every 20 along X ±30) · Tree trunk 2×2×8, canopy 8×8×5, ×6 far shore · Reeds 5×(0.4×0.4×3), lily pads 3×3×0.2, rocks 3×3×2 on side banks, gaps near zone lines · Pines in clumps of 3–4, logs 2×8×1.5 · Shrine 12×16×12 with 2 Neon bulbs at (-50, 40) · Ice cliffs thickness 6, height 36, segments every 40, X ±58, Z 20–650 · Snow drifts 12×8×2 · ~20 Neon crystals ≤ 1×1×1, CastShadow false · 3 aurora Beams Y 80, Z 200–500, width 8, T 0.4 · Buoy ring: 12 parts 1.2³ on radius 8 + Neon edge 1.4×0.3×0.3, 4 per lake.
Neon ≤ 0.4 thick and ≤ 2×2 face.

## Lighting (Clear baselines = existing presets)
| Property | Pebble Pond | Mistwood Lake | Glacier Mirror |
|---|---|---|---|
| ClockTime / Brightness | 14 / 2.5 | 17.2 / 1.6 | 20.5 / 1.8 |
| Ambient / OutdoorAmbient | 112,112,112 / 143,163,184 | 74,85,96 / 92,107,120 | 90,106,133 / 110,130,163 |
| ColorShift_Top | 255,244,220 | 255,255,255 | 255,255,255 |
| Atmosphere Density / Offset / Haze / Glare | 0.28 / 0.2 / 1.2 / 0.2 | 0.5 / 0.1 / 2.6 / 0 | 0.32 / 0.2 / 1.4 / 0 |
| Atmosphere Color / Decay | 205,230,245 / 143,183,214 | 169,188,196 / 94,115,128 | 185,204,232 / 76,94,134 |
| Bloom Intensity / Size / Threshold | 0.6 / 24 / 1.6 | 0.9 / 24 / 1.2 | 1.0 / 24 / 1.1 |
| ColorCorrection Sat / Contrast / Tint | 0.15 / 0.08 / 255,255,255 | -0.05 / 0.10 / 230,238,240 | 0.05 / 0.12 / 238,244,255 |
| SunRays | 0.05 | 0 | 0 |
Lighting.Technology = ShadowMap, GlobalShadows true. No PointLight.

### State overrides (proposals, relative to that lake's Clear)
| State | Change |
|---|---|
| Rain | Brightness ×0.84, Haze +0.15, Saturation -0.06, SunRays 0; no rain emitters |
| Wind | Haze -0.15 (min 0), Glare 0; optional lean on edge foliage only; buoys still |
| Fog | Haze 1.6 / 3.0 / 1.8 (P/M/G); FogStart/FogEnd 110/200, 250/390, 460/700; Near and Mid rings stay clear, FogEnd past Shore buoy. Keep Atmosphere; verify on device how FogStart/FogEnd combine with it |
| Sunshower | Brightness ×1.07, Haze +0.08, Saturation +0.025; SunRays 0.08 / 0.035 / 0.02 |
| Golden Tide | GDD §12: water tints gold, sky shimmer; Bloom +0.08 (cap 1.05); tint stays light enough that white splash rings and buoys read |
| Blood Moon | Preset: Brightness 1.6, ColorShift_Top 255,180,170, CC Tint 255,196,196, Saturation 0.2, SunRays 0, water 120,48,64. Meadow parts unchanged. Proposal: remote lakes ×0.85 Brightness |
| Overlap | Blood Moon owns sky and water; Golden Tide gauge and HUD stay live |
Transitions (proposal): weather 2 s, Fog 3 s, Golden Tide 1 s in / 1.5 s out, Blood Moon 3 s; no flash.

## Water (SmoothPlastic part, not Terrain)
| Lake | Colour / Transparency / Reflectance | WaveSize / WaveSpeed | Edge |
|---|---|---|---|
| Pebble Pond | #3FB6D9 / 0.35 / 0.10 | 0.10 / 8 | Low grass lip, sparse reeds |
| Mistwood Lake | #1F4A55 / 0.25 / 0.20 | 0.05 / 8 | Moss ledge, dark bare water near throws |
| Glacier Mirror | #6FC3E6 / 0.15 / 0.45 | 0.02 / 8 | Ice lip 100×4×0.4 at Z 2, #BFE6F5, Reflectance 0.3 |
Splash rings #E9F8FF with thin #7FE3FF trim must contrast on every water state, including Blood Moon and Golden Tide.

## Landing path readability
- Zone thresholds (studs): Pebble 60 / 105 / 142.5; Mistwood 140 / 245 / 332.5; Glacier 260 / 455 / 617.5. Buoy Z: Pebble 60 / 105 / 142.5 / 148; Mistwood 140 / 245 / 332.5 / 340; Glacier 260 / 455 / 617.5 / 630.
- Buoys: Near white, Mid blue, Far gold #F2B33D (small marker allowed), Shore rainbow beads. On light water add a darker body; on Mistwood dark water use lighter bodies.
- Depth cues along the lane: Pebble low far bank and vistas; Mistwood lantern pitch and staggered pines; Glacier cliff segments every 40.
- Check from each dock on a 844×390 phone: all four rings visible in Clear; Near and Mid visible in Fog; stone and splash rings visible on water.

## Mobile budgets (proposals)
| Area | Parts | Triangles |
|---|---|---|
| Hub incl. plots | ≤ 1,000 | ≤ 170k |
| Pebble water + shore | ≤ 350 | ≤ 45k |
| Mistwood | ≤ 650 | ≤ 95k |
| Glacier | ≤ 700 | ≤ 115k |
Active view ≤ 2,000 parts / ≤ 450k tris; hard cap < 15,000 visible parts. Triangle figures are upper proposals. Creatures ≤ 240 live, ≤ 1,500 tris each. ≤ 3 stud MaterialVariants, one ≤ 512² stud tile + ≤ 2 ≤ 512² FX textures. Mistwood mist is the only environment emitter (rate 4, near docks, none past Z 140). Gameplay ≤ 12 splash rings, ≤ 150 particles. Trim < 1 stud and letters CastShadow false; no stacked transparency. Low-end: reduce Bloom and aurora first. StreamingEnabled; profile the first Atomic load of a remote lake.
