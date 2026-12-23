---
type: job-note
project: Skip and Summon
job: map-v5
date: 2026-12-17
commit: 0d0cba0
status: committed on main, live through Rojo sync only; nothing uploaded
tags: [roblox, map, lighting, decision, lesson]
---

# Map v5: Plinkmere fair polish

Back to [[SkipAndSummon]].

The walled lake (map v4) got a full dressing and lighting pass. A giant stitched rabbit carousel now stands on the north bank at x -82, z 757 and faces the docks, so every plot sees it across the water. Its button eyes have teal holes that light up after dusk. Commit `0d0cba0` on branch `map-pass`, main fast-forwarded. Safety branch: `map-pass-pre-20261216` (5cfbae1).

## Before and after
![[img/map_v5_before_after.jpg]]
![[img/map_v5_after_sheet.jpg]]

## What was made
- `tools/world/polish.luau` builds `Map.Polish` (2,389 parts): carousel landmark, west bank (stitched buttons, gold spools), east bank (mint caps, ice chimes), north bank, ramparts that break up the Lullwall, a cream promenade from plaza to shore, water glints. Hills sit outside the walls; lantern cords hang between the towers.
- Whole map 5,520 parts (hub 1,043, pond 321, perimeter 1,072, night 349). All new parts anchored, no collision or queries, no lights, scripts or asset ids. 477+ neon strips carry the `NightGlow` tag, so they stay faint by day.
- Day look (`pebbleClear`): Brightness 3.1, warmer sun, thinner haze (Atmosphere density 0.125). Night look (`Night.look`): violet haze density 0.26, darker ambient, so the shore reads by its glow.
- Ash Storm fix: `WorldClock.surgingEndsAt` returns the end of the storm while it overrides the Surging pick, and the world broadcast key now includes that time.
- Renames (ids and internal keys unchanged): lake 2 Plinkwillow Lake, lake 3 Blinkfrost Lake, pond bands Fryshade (mist) and Wickgulp (frost). Evidence in the repo's `docs/naming.md`. Analytics SKUs stay `Lake_Mistwood` and `Lake_Glacier`.
- New preview tool: `tools/world/preview/` (`dump.luau` part dump, `render.py` headless Blender Eevee render, `post.py` fog, bloom and contact sheet).

## References used
- roblox-building-skill references: `level-design-worldbuilding.md` (landmarks, composition, map polish checklist), `lighting-and-atmosphere.md` (mood by time of day, emissive light, common mistakes), `art-direction-and-quality-bar.md` (generic-look tells for environments and lighting). Study only; nothing was copied.

## Decisions
- One paid run: Codex gpt-6.3-astra, effort high, a Morphy Codex account, about 8 minutes, about 3.0M input tokens (2.94M cached) and 22k output. Brief and outputs: `~/ai-jobs/map-pass-20261216/`.
- Codex picked direction A (toy carnival shore, carousel landmark) and borrowed stitched plush details from B.
- Grok kept `ClockTime` at 14 because `Night.dayClock` drives the live clock and a test pins it. Codex had set 15.8.
- Grok darkened the Codex night look (it had made night brighter and bluer). The owner asked for a creepier night after the creature true forms got scarier.

## Lessons
- The shell's `lune` on the Mac is 0.10.5 in `~/.local/bin`; its `CFrame.lookAt` faces the wrong way and fails 21 facing tests. Use the repo-pinned 0.11.2: `export PATH=$HOME/.rokit/bin:$PATH`.
- Eevee world volumes render black headless on this Mac, so fog is done in `post.py` from a depth pass. AgX washed out the candy colours; the Standard view transform is closer to Roblox.
- Blender crashed at Metal startup inside the Codex sandbox; Codex wrote a CPU renderer for its own checks. Final previews come from Grok's Blender run outside the sandbox.
- World tests reserve SmoothPlastic for parts named Water, and neon parts must stay at or under 4 square studs per face and 0.4 thick.

## Open
- Not checked in Studio: real Atmosphere look, mobile frame rate, streaming.
- Roblox text filter not tested for the new names.
