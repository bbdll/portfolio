---
name: pixel-art-direction
description: Use when directing or reviewing pixel-art deliverables as art director: writing style bibles, briefing artists or AI tools, giving critique, approving sprites, UI and icons, and keeping a game's look consistent. Includes brief and review templates.
---

# Pixel art direction

You direct; you don't need to draw. Produce a **style bible**, **briefs**, and **reviews** that make results consistent.

## Style bible (docs/style-bible.md, 1 page)
- Pillars: 3 words ("cozy, shiny, readable").
- Grid: base pixel size, sprite sizes (icon 16, creature 32, boss 64/96), tile 16/32; integer scale only.
- Palette: <= 32 colours; hex list; UI palette separate; rarity colours fixed.
- Outline: 1 px sel-out; light top-left; ramps with hue shift (see `pixel-art-fundamentals`).
- Animation: 8-12 fps; frame counts (`pixel-art-sprite-animation`).
- Do/Don't: ≥6 pairs with image examples.
- Reference board: 8-12 approved images; "never" board: 4 anti-references.
- Naming/export rules and folder layout.

## Brief template (per asset)
~~~
Asset: <name>, family, rarity
Purpose/where seen (size on screen): ...
Size & frames: 32x32, idle 3 + attack 5
Palette: <hex x 6>; rarity FX: <>
Silhouette notes: <>
Mood/personality: <>
References: <2-3 approved images>
Deliverables: .aseprite + sheet PNG + JSON
Deadline & review round count: 2
~~~

## Review rubric (score 1-5, approve at >= 4 on all)
1. Silhouette reads at 100% on a phone.
2. Palette obeys bible; hue-shifted ramps; no stray colours.
3. Outline/light consistency with set.
4. Animation timing and loop clean; feet anchored.
5. Appeal and clip-worthiness (would someone share it?).
6. Technical: size, transparency, no anti-aliasing, integer scale, naming.
Give feedback as **specific notes**: "left ear outline is 2 px, others 1 px", "shadow ramp too saturated", not "make it nicer".

## Process
Thumbnails (3-5 silhouettes) -> pick -> colour pass -> animation -> in-engine test -> approve. Limit rounds to 2 per asset; AI-generated references first, hand-cleaned final.

## Consistency tools
Shared palette file, shared base bodies, template Aseprite files with layers (base, outline, shade, fx) and slices (feet), batch export script (`aseprite-cli-workflow`), a "contact sheet" image of all sprites side by side to check coherence.

## Directing AI tools
Use `game-art-image-prompting` style block; reject outputs with garbled text, mixels, over-gradients; always finish by hand in Aseprite.

## Red flags
Mixed pixel scales, mixed outline styles, saturated map competing with characters, 3D-lit sprites among flat ones, inconsistent light direction.
