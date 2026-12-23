---
name: pixel-art-sprite-animation
description: Use when planning sprite sizes, animation frame counts, frame timing, sprite sheets, character/creature/enemy animation sets, or exporting animation data. Gives frame budgets for idle, walk, attack, death, and ultimate, plus naming and sheet layout.
---

# Sprite and animation specs

## Sizes (frame, px)
| Asset | Size | Notes |
|---|---|---|
| Item/icon | 16x16 | UI scaled 3-4x |
| Creature/unit | 32x32 | feet anchored at bottom-center |
| Small enemy | 24x24 | |
| Elite | 32x32 | |
| Boss | 64x64 or 96x96 | |
| Tile | 16x16 or 32x32 | seamless |

## Frame budgets (8-12 fps)
| Animation | Frames | Notes |
|---|---|---|
| Idle | 2-4 | 1-2 px bob; breathe on a long hold |
| Walk | 4 (or 6) | contact, down, pass, up |
| Attack | ~5 | anticipation 1, strike 1-2, follow-through 2 |
| Hit flash | 1 | white frame, 1 tick |
| Death | 3-5 | stagger, fall, puff |
| Ultimate/special | 6-10 | key frame held 2 ticks, effects separate layer |
| Reveal (summon) | 8-12 | silhouette -> glow -> flip |
12 fps = 83 ms per frame; hold frames by duration in the tag, not by duplicating.

## Principles
Anticipation, squash/stretch by 1 px, follow-through, arcs, **smear frames** for fast motion, line weight constant, don't change palette between frames. Loop must return to frame 0 exactly. Animate effects on their own layer so recolouring by rarity is easy.

## Sheet layout
- One PNG per entity: rows = animations, columns = frames; **max 1024 px per side** (Roblox image upload resize limit). Example: 32 px frames -> up to 32 columns x 32 rows.
- Power-of-two not required; pad frames with 1 px transparent only if bilinear used. For Roblox use `ResamplerMode.Pixelated` so padding is unnecessary.
- Naming: `creature_<id>_<anim>_<frame>.png` when exporting frames; sheet `creature_<id>.png` plus `creature_<id>.json` (tags, frame rects, durations).
- Group tiny frames into atlases to keep texture count low (mobile memory).

## Rarity variants
Palette-swap or aura layer instead of redrawing: Common no aura; Rare thin blue glow; Epic purple sparkles; Legendary gold rays; Mythic red flame; Secret dark with cyan edge. Mutations = palette swap + overlay (e.g. Golden, Rainbow, Glitch).

## QA
Play every animation looped at 1x on a device; jitter in the feet means anchor drift; check all frames same canvas size; verify flip (mirror) is not required (light direction!).
