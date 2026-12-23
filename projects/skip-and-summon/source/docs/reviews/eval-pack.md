# Eval pack — Skip and Summon (playable client-polish milestone)
Date: 15 Dec 2026 · Branch HEAD: see git log · Tests: lune run tests/run (4224 assertions, all green)

## Screens and systems (what exists)
- Client (common/client/Controllers): HUD, Skip (throw meter/chain), StoneRenderer, Camera, Vfx (splash/rings/chain pop, cap 150), Reveal (per-rarity summon reveal, Skip Intro), Aquarium (display poses, Huge, signs, floats, inspect), Event (Blood Moon/Golden Tide looks), Fog, Sound (music crossfade, reveal duck, ambient beds/spots), Onboarding, Menu (Index, Shop, Settings, Leaderboards, Gifts/Visits sheets), Quote (odds before buy), Announcement, WorldBoard (in-world leaderboards), TextScale, Input (touch/KBM/gamepad).
- Server (common/server/Services): Skip, Economy, Aquarium, Shop, Quote, Lake, Quest, Login, Boost, World (live events), Gift, Visit, Leaderboard, Codes, Receipt, Gamepass, PolicyGate, AntiCheat, RemoteIngress, Metrics (AnalyticsService funnels/economy), Data (ProfileStore), PlayerSync, Plot, Settings, Onboarding, Announcement.
- World: generated stud-style hub + Mistwood + Glacier (map ~2,950 parts; hub 1,800, above the 1,000 target).

## What to evaluate (three-bot team: advocate / adversary / judge)
1. First 60 s (bounce risk): spawn on own dock, first throw within 10 s, onboarding cues (pointer/arrow/pulse/highlight, no dim overlay, hints <= 8 words). GDD §8, docs/design-refs/onboarding-approved.md.
2. Core loop feel: power+angle meter (perfect band 16–24°), skip chain, splashes/rings/chain pop, camera shake + hit-pause. GDD §4, game-feel-approved.md.
3. Summon reveal per rarity (Common..Secret), Skip Intro, Shiny/Golden/Crystal looks, particle cap 150. summon-reveal-vfx-approved.md.
4. Aquarium: display poses, staggered rows, Huge through the roof, tank sign + income badge, income floats, inspect. aquarium-approved.md, creature-motion-approved.md.
5. Economy pacing & retention: offline income, quests, login streak, Golden Tide (meter ×2/3 min vs admin ×3/30 min), Blood Moon, lake unlocks (Glacier 350M). GDD §5, §6.3, §7.6, docs/reviews/econ-tuning.md.
6. Menus/shop: Index, Shop (odds + exact price before any prompt, PolicyService fail-closed), Settings (Quality, Reduced Flashes, text scale 150%), leaderboards (screen + world boards). menus-approved.md, shop-cards-approved.md.
7. World look: stud style, per-lake palettes/lighting, hub set dressing, landmark on far shore (0,174). map-design-research.md, set-dressing-approved.md, world-lighting-approved.md.
8. Roblox policy & discovery fit: no rewards for likes/favorites, odds shown, group perks only, D1/D7 hooks.

## How to run
- Code review only (no Studio): read docs/GDD.md sections above + common/ (client: common/client, server: common/server, shared config: common/shared/Config). Run: export PATH=$HOME/.rokit/bin:$PATH; lune run tests/run; lune run tests/econ (sim report docs/reviews/econ-sim-report-fixed.txt).
- Build a place file: rojo build places/main/default.project.json -o build/eval.rbxl, open in Roblox Studio (use ~/Applications/Roblox Studio (SpoofDPI).app), Play Solo. Or rojo serve + Rojo plugin into place 109101017289047.
- World geometry is generated: lune run tools/world/build (writes places/main/world/*.rbxm).

## Known issues / placeholders (do not score as bugs; score impact on first impression)
- Creature meshes not imported yet (asset ids 0): tanks/reveals use block placeholders. 33 FBX + hub landmark are in art/models/, import needs Yiğit in Studio (free upload).
- Stud textures (art/textures/stud_*.png) not uploaded: stud MaterialVariant ColorMap empty, surfaces look like plain plastic.
- Audio: 12/32 cues have licensed ids; 20 cues silent until listened/picked (docs/audio-candidates.md).
- Icons render as Frame pixel grids until PNGs in art/icons/ are uploaded (perf cost in menus; see review-w1w3).
- Reveal creature does not rise out of the splash in the world (card shows held pose). No per-creature shiny hex sheet.
- No Huge picker UI (setHugeSlot API only). Private-server Buy disabled.
- Device perf (low-end phone, console) not measured on hardware.
- Review w1w3 (1 P0, 8 P1) fixed in F5 (f9ce3a8). The small F5 server change (OneTime/pass ownership + per-tank incomePerSec in the snapshot) was not re-reviewed: adversary should check it.
- Icons: uploaded id > EditableImage raster > frame-grid fallback (EditableImage needs the experience Mesh/Image API setting).
- Sound: the 5-voice steady cap can reach 7 (chain 10 + rain + Golden Tide); mute order still in the P2 backlog.
- Remaining P2s: docs/reviews/p2-backlog.md.

## Screenshots
None yet: Studio is not synced to Rojo on the Mac (plugin click needed). Evaluators should build the .rbxl above or capture in Studio.

## Morning items for Yiğit (free, no money/Robux)
Click Rojo connect in Studio; upload stud textures + art/icons PNGs; 3D-import creature FBX + landmark; listen to 20 audio candidates; launch the two queued Astra jobs (~/AI-Jobs/astra-*) after Codex reset.
