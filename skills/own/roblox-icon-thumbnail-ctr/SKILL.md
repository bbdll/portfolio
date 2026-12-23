---
name: roblox-icon-thumbnail-ctr
description: Use when creating or testing a Roblox game icon, thumbnails, trailer or title to raise play-through rate (click-through); covers composition rules, A/B testing in Creator Hub, text, colour, and pitfalls such as misleading art.
---

# Icon and thumbnail CTR

**Play-through rate** is the top ranking signal [OFFICIAL]. Icon + thumbnails + title are the product page for the algorithm.

## Icon (512x512, shown ~100-150 px)
- One subject, centred, exaggerated expression, 2-3 colours max with a high-contrast background (dark vs bright or complementary).
- Readable at 64 px. No text or max 1 short word ("LUCK"). No tiny details.
- Show the **hook** (the reward moment: rare creature bursting from water), not a logo.
- Rarity glow or rays raise perceived value; clean outline separates from the tile.
- Faces/eyes pointing toward the viewer or the object of interest.
- Avoid mimicking other games' marks; no misleading elements (policy, trademark).

## Thumbnails (1920x1080, up to 10 + video)
1. Hero action shot (the clip moment).
2. Reward/rarity reveal.
3. Social shot (friends, visits, announcements).
4. Progression/world map.
5. Cosmetic/customisation.
Each shows ONE idea, with a 3-5 word headline in a thick outlined font, subject filling 60% of frame, and a consistent colour grade. Order matters: first two decide clicks.

## Composition checks (vault, 2026-12-16)
- Eye order at tile size: brightest/most contrasted shape -> its emotion/action -> genre guess. If the eye lands on a background prop, the tile fails.
- One focal subject, roughly 30-45% of frame area on a thirds point (below ~20% it reads as a detail); subject looks/moves into the frame. (Existing note says up to 60%; treat 30-60% as the working band and judge at phone size.)
- Face/creature emotion at least ~8-10% of frame height; emotion matches the promise (shock/awe for rare reveals).
- Scale contrast sells spectacle: small avatar next to a big creature, height ratio at least ~1:4.
- Greyscale test: subject separates from surroundings by ~30-40 lightness points; saturated subject, calmer background; complementary pair (e.g. gold on violet).
- Genre dialect: study ~20 top tiles of the genre at phone size; keep 2-3 recognition cues, change one difference cue; do not copy the leader's tile. Never show stats/creatures players cannot reach.
- Image-generation prompts: always attach real reference images with a role each (style, identity, palette); thick black outlines on subjects and text; exact text.
- Sources: Roblox Dev Vault (~/Documents/Roblox-dev-Academy: Roblox dev Academy + Millionaires Club + AI Maxing archives) and LihFolk Vault V2 (~/ai-skills/v2-vault/LihFolk Vault V2, CC BY 4.0, credit "LihFolk Vault V2"), read 2026-12-16. Rules paraphrased.

## Test (Creator Hub Thumbnail A/B)
- Run the built-in tester on icon and first thumbnail separately, >= 1 week or several thousand impressions; one variable per test.
- Log winners in `docs/store-tests.md` (variant, impressions, CTR, result). Re-test after major updates or seasonal themes.

## Variant ideas
Rarity colour of subject; close-up face vs full creature; action vs reveal; text vs none; background hue (cyan vs warm gold).

## Titles/descriptions
Accurate, searchable keywords, no emojis wall; first line of description states the hook; add update log and codes.

## Pitfalls
Over-busy art, AI artefacts (extra fingers, garbled text), clickbait that causes first-play bounce (negative ranking), unlicensed IP, UI screenshots too small to read.
