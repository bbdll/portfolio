---
name: original-creature-character-design
description: Use when inventing creatures, characters, units or mascots for a game: archetype-based originality (avoiding IP), silhouette and shape language, rarity tiers, naming conventions, mutation variants, and design-sheet templates.
---

# Original creature and character design

## Originality rules
- Start from **archetypes and animals**, not from existing characters: koi, ray, crab, pufferfish, eel, otter, lantern fish, jelly, kappa, selkie.
- Combine 2 real things + 1 twist (rarity "feature"): "pufferfish + paper lantern + tiny crown".
- Avoid recognisable signature features of famous IP (specific hair silhouettes + colours + outfit combos, catchphrases, logos). If a friend names the source in 2 seconds, change it.
- Names: coined words or simple compounds; check with `game-name-trademark-check`.

## Silhouette and shape language
- Circle = friendly, square = sturdy, triangle = dangerous/fast. Rarity increases silhouette complexity (crowns, fins, halos, tails) while Common stays simple.
- Test: fill black, shrink to 32 px; must be identifiable among 10 others.
- Distinct colour per family; rarity expressed by outline/glow/aura, not only colour.

## Rarity design ladder
| Tier | Features | FX |
|---|---|---|
| Common | 1 simple shape, 2-3 colours | none |
| Rare | + 1 accent feature | thin blue glow |
| Epic | + pattern, 2 accents | purple sparkle |
| Legendary | unique silhouette element | gold rays |
| Mythic | animated part, unique idle | red flame/beams, announcement |
| Secret | dark with cyan edge, odd behaviour | rare glitch FX |

## Mutations
Palette/overlay rules: Golden (gold tint + shine), Rainbow (hue cycle), Glitch (offset jitter), Giant (scale 1.3 + shadow), Shadow (silhouette dark). Each has a income multiplier and an odds entry in the odds UI.

## Design sheet template
Name / family / rarity / silhouette thumbnail / palette (hex) / 3 pose sketches / idle behaviour / sound / short lore line / income stat / mutation preview. Keep in `docs/creatures/<id>.md` and in a spreadsheet for tuning.

## Production
Concept (image generator + prompt style block) -> pick -> redraw in Aseprite -> animation set -> sheet export -> test in aquarium. Batch 5-10 creatures per week; reuse base bodies with palette and accessory swaps.

## Content planning
Launch: 40-60 creatures (50% Common/Rare); each Saturday +5-10; seasonal sets; never remove old ones; rotating banners/lakes for pool (with visible odds).
