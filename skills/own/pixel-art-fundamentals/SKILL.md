---
name: pixel-art-fundamentals
description: Use when creating, reviewing or directing pixel art: choosing palettes and ramps, outlines (sel-out), shading, dithering, anti-aliasing rules, readability at small sizes, and avoiding common pixel-art mistakes. Engine-agnostic with Roblox notes.
---

# Pixel art fundamentals

## Canvas and scale
- Draw at native size, display at **integer scale only** (2x, 3x, 4x). Never rotate or scale by fractions; no mixels (mixed pixel sizes).
- Typical sizes: icons 16x16, units/creatures 32x32, small enemies 24x24, bosses 64x64 or 96x96, tiles 16x16 or 32x32. Pick one pixel grid for the whole game.

## Palette
- Limit to 16-32 colors total for the game; 3-5 colors per material.
- Build **ramps** of 3-5 tones with **hue shift**: shadows shift toward blue/purple and lower value; highlights toward yellow/warm. Never just darken with black or lighten with white.
- Reserve one **UI palette** (outline, panel dark/mid/light, accent, danger, valid) separate from world palette.
- Example scheme: outline #1A1423, panels #241E33/#3A3150/#5C4E7A, gold #F2B33D, ember #E8643A, cyan #4FD1C5, danger #E23B4E, valid #6EE07A.
- **Rarity colors** (consistent everywhere): Common #B9AFC9, Rare #3E7BD6, Epic #A45DE0, Legendary #F2B33D, Mythic #E23B4E; add icon/shape cues so colour-blind players can tell.
- Map muted, characters saturated: the playable thing pops.
- Check **value structure**: convert to grayscale; silhouette must read.

## Outlines
- 1 px outline. **Sel-out** (selective outline): outline tinted darker than adjacent fill instead of pure black for inner edges; keep darkest outline on outside edge for readability on varied backgrounds.
- Outline thickness never changes between frames.

## Light and shading
- One light source, top-left. 3-4 tones per material: base, shadow, highlight, optional rim.
- Shade by form (cylinder, sphere), not by noise. Cluster pixels; avoid single stray pixels ("noise") and "jaggies" (lines whose stair-steps are uneven).
- Line steps: use consistent runs (1-1-1, 2-2-2, or 1-2-1-2); avoid doubles ("pixel doubles") on diagonals.

## Dithering
- Use sparingly: ordered/Bayer for gradients across large areas (sky, water), checker for 50% blends. Avoid dither on small sprites (turns to noise) and in animation (shimmer).
- Use 2-3 step transitions, not full gradients; dither pattern must align to a world grid so it does not swim when moving.

## Anti-aliasing
Manual AA only on large curves with in-between tones from the ramp; none on sprites that must work on any background. Export with no filtering.

## Readability
- Large head, strong silhouette, 1-2 signature features (hair, hat, tail) readable at 16-32 px.
- Eyes 1-2 px, high contrast. Big hands/feet exaggerated. Test at 100% on a phone screen.

## Review checklist
Palette within limit, hue-shifted ramps, consistent outline, light top-left, no mixels, no orphan pixels, silhouette reads in black, rarity color correct, export = integer-scale-ready PNG with transparent background.
