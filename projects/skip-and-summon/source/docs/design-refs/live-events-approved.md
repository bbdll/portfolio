# Live event visuals (Blood Moon, Golden Tide) — approved design ref (advisory; GDD §6.3, §7.6, §12 and world-lighting-approved.md win; Grok review of the dot output, 2026-12-15)
Advisory. Maps to tools/world/lighting.luau (Lighting.Presets), WorldService, AnnouncementController, HUD. A = approved D4, C = current code, P = proposal.

## Identity
- Blood Moon phase (first 20 min of every even UTC hour during Blood Moon Weekend): a soft rose moon over plum-red water, a special evening, never scary. Meadow, docks and white splash rings keep their normal look.
- Golden Tide: pale straw reflection and a low sky shimmer; the throw lane stays quiet. Banner, dock gauge and swell + bells mark the start.

## Golden Tide multiplier (GDD wins)
- Live admin Golden Tide event (GDD §6.3): ×3 server luck for 30 min.
- Server Golden Tide meter (GDD §7.6): at 300 points, ×2 luck for 3 min. The HUD text "GOLDEN TIDE! ×2 Luck 2:41" belongs to the meter.
- Show the multiplier of whichever state is active; if both run, use the server's resolved value. Do not relabel the admin event as ×2.

## Presets (inherit unlisted values from each lake's Clear preset)
| Event | Lighting | Bloom / Atmosphere | ColorCorrection | Sky / water |
|---|---|---|---|---|
| Blood Moon (all lakes) | A Brightness 1.6; ColorShift_Top #FFB4AA; SunRays 0 | Inherit lake Clear (P) | A Tint #FFC4C4; Saturation 0.20 | A red sky; water #783040 |
| Golden Tide (per lake) | C ColorShift_Top #FFE2AA; inherit Brightness and SunRays | A Bloom +0.08, cap 1.05; inherit Atmosphere | Inherit | A sky shimmer; C water #E8D08C |
Blood Moon: meadow parts unchanged; remote lakes ×0.85 Brightness stays a D4 proposal to test. Golden Tide water must keep #E9F8FF rings with #7FE3FF trim readable on every lake, including dark Mistwood water.

## Event VFX (P)
- Blood Moon: matte #F4C6CC moon disc, about 5° wide, 18° above the far horizon, off the throw axis. No particles or lights.
- Golden Tide: #FFF2C6 sky band (about 12° × 2°, ≤ 18% opacity); up to 4 glints (0.8 × 0.12 studs, ≤ 20% opacity) at least 8 studs beyond the last buoy, drift ≤ 0.8 studs/s, built as parts or Beams, no emitters. Freeze with Reduced Flashes; omit on low-end.
- If gold water washes out rings, test a thin dark #46394C ring keyline before changing water.

## UI
- Banner (D1): top third below status chips, min(520, 72% W) × 44, 3 s, queued one at a time, never over SKIP or the reveal card; defer during reveals. Panel #241E33, 2 px #5C4E7A. P: 16 px text, event name with a 16 px icon (rose disc #F4C6CC or straw wave #E8D08C).
- Active event chip (P): 28 high, 14 px text, event name + time left; icon + label. Reduced Flashes: static; otherwise 150 ms fade.
- Dock gauge: keep the existing post 1 × 10 × 1 at (0, 5, 6) with Neon strip #F2B33D. Before: "Golden Tide 214/300". Active: mirrors the HUD. Cleared at end.
- Event board lists the next Saturday update, Blood Moon Weekend and Golden Tide with scheduled time or active/ended; no countdown for unannounced events.

## Creatures
901 Crimson Koi: Body #E8D9B8, Belly #F7F1E3, Fin #4A2F45, #9E3B4A plate edges only. 902 Bloodfin Shark: Body #4A4458, Belly #B9B3C4, Fin #343041, dull red dorsal edge only. 903 Eclipse Serpent: Body #343041, collar #E3BDC8 intact. Blood mutation: dull red #9E3B4A thin trim (P ≤ 0.1 stud wide, ≤ 5% of visible body). ≤ 1 emissive signature and 1 burst/trail per catch. Golden Tide adds no creature coating; Golden mutation keeps the Belly value split. No teeth or gore.

## Transitions
Blood Moon 3,000 ms in/out; Golden Tide 1,000 ms in / 1,500 ms out (D4); no flash. Water and sky tint together (smoothstep); disc or shimmer fades in over the second half on entry and out first on exit (P). Late joiners load the current state without replaying the start. Overlap: Blood Moon owns sky and water; Golden Tide HUD and gauge stay live; hold the Golden Tide shimmer and Bloom boost until Blood Moon ends (P). Weather blends 2 s, Fog 3 s. Music per D11.

## Mobile limits and checks
ShadowMap; no extra lights; ≤ 6 event surfaces; no extra post effects. Mistwood mist stays the only environment emitter. Gameplay ≤ 12 rings, ≤ 150 particles. Low-end: reduce Bloom and aurora first, then glints. Props are not recoloured (D8).
Check each lake on a mid phone and a low-end phone: SKIP, reveal card, rings and buoys readable through both events, fog overlap, late join, Reduced Flashes; 60 / ≥ 30 FPS, ≤ 900 MB.

## Avoid
Flashes, shake, blocked lanes, horror, large rarity red/gold surfaces, gambling cues, fake urgency, borrowed looks.
