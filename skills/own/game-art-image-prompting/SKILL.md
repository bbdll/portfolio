---
name: game-art-image-prompting
description: Use when writing prompts for AI image generators (Midjourney, DALL-E/ChatGPT images, Stable Diffusion, Grok Imagine) to produce game art: icons, thumbnails, concept art, pixel-art references, UI mockups, creature design sheets. Provides prompt templates, consistency tactics and clean-up steps.
---

# Prompting image generators for game art

## Prompt anatomy
`[subject + action] + [style/medium] + [palette/lighting] + [camera/framing] + [constraints] + [negative]`

Be concrete: "chibi koi-fish spirit leaping from a lake, hand-drawn thick outline, flat cel shading, teal and gold palette, centred, plain dark background, 1:1 icon". Name the **use** ("game icon, readable at 64 px").

## Templates
- **Icon**: "<subject>, centred, bold silhouette, thick dark outline, 3 colour palette <hex>, glowing rarity rays, solid flat background, no text, 1:1".
- **Thumbnail**: "wide 16:9 hero shot of <moment>, dramatic rim light, subject fills 60% frame, empty space left for title text".
- **Creature sheet**: "character design sheet, <creature>, front/side/back, 5 expressions, consistent proportions, flat colours, white background".
- **Pixel reference**: "pixel art <subject>, 32x32 sprite, limited 16 color palette, 1px dark outline, top-left lighting, no anti-aliasing, flat background". Generators rarely give true pixel grids: downscale with nearest-neighbour then hand-clean in Aseprite.
- **Environment**: "isometric/top-down <biome> tileset, modular, muted colours so characters pop".
- **UI mockup**: use only for mood; rebuild UI in Roblox with real layout.

## Consistency
Fix a **style block** reused verbatim in every prompt (palette hex codes, outline, light, line weight). Use reference images/seed/style-reference features; keep a `docs/style-bible.md` with approved samples. Generate in batches of 4-8, pick, then vary.

## Negative prompt / constraints
No text, no watermark, no extra limbs, no gradients (for pixel), no photorealism, no copyrighted characters or logos.

## Clean-up pipeline
1. Pick best; 2. remove background (rembg or generator tool); 3. downscale to target grid (nearest-neighbour, Aseprite); 4. reduce to project palette (`--palette`); 5. hand-fix outline and eyes; 6. animate frames manually.

## Legal/safety
Avoid prompts naming living artists or trademarked characters; generated art can resemble IP. Roblox requires you to own/have rights to uploads; keep prompts and outputs archived.

## Token/cost rule
Use the image generator with big limits; do not use paid-chat model tokens to iterate on prompts. Generate prompts here, run them in bulk, review results.
