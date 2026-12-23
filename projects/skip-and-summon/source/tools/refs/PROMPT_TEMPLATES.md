# Reference-grid prompt templates (Skip and Summon)

Goal: one generated image = 9-16 reference panels. Always ask for a clean grid with
thin uniform gutters, then slice with `slice_sheet.py`. Write prompts in English.
Keep prompts short: list panels row by row, one line per row.

Cost rule: use a free image generator for most sheets (the built-in generator
returns 1024x1024). Kling is optional; if used, only for 1-2 hero sheets at 2k, and the prompt must still demand the Roblox style below
(kling-image-v4_0 image-to-image, 2 credits per 2k image), passing the best free Roblox-style
sheet as the style reference.

Batch 1 (2026-12-15): 15 free sheets + 2 Kling 2k hero sheets = 17 sheets, 272 panels, 4 Kling credits.

## STYLE RULE (owner direction, 2026-12-15): keep the Roblox feel

References must keep the Roblox feel. Anime or Kling-level fidelity is too high
quality. Every sheet prompt must ask for stylized Roblox-game 3D: chunky, simple
low-poly or rounded shapes, bright saturated plastic colours, clean readable
silhouettes, like a polished top Roblox game. The references are for design
ideas, not a rendering target. Do not use the anime battle frames as a style
reference for new sheets; use them only to read motion timing.

Style line to paste into every prompt:

```
Art style: stylized Roblox-game 3D, chunky simple rounded low-poly shapes, bright saturated plastic colours, clean readable silhouettes, like a polished top Roblox game. NOT anime, NOT painterly, NOT realistic.
```

Batch 1 status: creature and map sheets already follow this look. vfx/sheet_01,
vfx/sheet_02 and vfx/sheet_03_kling2k were made in the anime battle style before
this direction; they are kept only as motion-timing references.
vfx/sheet_04_roblox and vfx/sheet_05_roblox are the Roblox-style VFX sheets.

## Shared grid header (paste at the top of every prompt)

Square sheet, 4x4 = 16 panels. For 3x3 say "3x3 = 9 panels".

```
A clean square 4x4 reference grid sheet with exactly 16 equally sized panels separated by thin uniform light-grey gutters, each panel on a plain flat very light grey background. No text, no labels, no numbers, no borders, no watermark anywhere.
```

For VFX panels add: "read left to right, top to bottom, as sequential animation keyframes".

## 1. Creatures: cute form vs true form

Row layout: panel 1 cute front 3/4, panel 2 cute side, panel 3 true form front 3/4, panel 4 true form side. One creature per row, 4 creatures per sheet.
Take names, silhouettes, eyes and hidden true-form features from docs/design/gore-v1.md section 12 (creature design language v3).

```
<grid header>
Layout: each ROW shows one creature: panel 1 = its CUTE form, panel 2 = its CUTE form from a side view, panel 3 = its TRUE FORM, panel 4 = its TRUE FORM from a side view.
Art style: stylized 3D cartoon game render, smooth glossy toy-like plastic, bright cheerful saturated colors, soft studio lighting, like a polished Roblox game. Full body visible, centered, front three-quarter view, one creature per panel.
Every creature has a clearly different body silhouette and a clearly different eye type.
Spooky true forms stay cute-creepy and cartoonish: white or pale candy-coloured teeth, glossy violet (#B44CFF) inner mouths, no red, no blood, no wounds, no organs.
Row 1: <Name>, <cute silhouette>, <unique eye type>, <cute mouth>. True form: <hidden true-form feature>.
Row 2: ...
Row 3: ...
Row 4: ...
```

Known weakness: column 2 often repeats column 1 instead of a real side view. If side views matter, ask for "strict profile view, facing left" or use columns 2 and 4 for other content.

## 2. VFX keyframe sequences (Roblox style)

One effect per row, 4 keyframes left to right, 4 effects per sheet. Use a flat light background so the effect shapes read clearly. Do not attach the anime frames as a style reference.

```
<grid header>
Art style: stylized Roblox-game 3D VFX, chunky simple rounded shapes, bright saturated plastic colours, simple bold readable effects, like a polished top Roblox game. NOT anime, NOT painterly, NOT realistic. Family-friendly: glossy violet goo only, no red blood.
Row 1, <EFFECT NAME>: panel 1 <start>; panel 2 <build-up>; panel 3 <peak>; panel 4 <fade>.
Row 2, <EFFECT NAME>: ...
Row 3, <EFFECT NAME>: ...
Row 4, <EFFECT NAME>: ...
```

Effects used: stone-skip golden shockwave, summon circle and pillar, creature water-column burst, impact flash, purple goo burst, true-form turn, grab splash, catch reveal.

## 3. Map props and decor

One isolated prop per panel, 4 props per region row.

```
<grid header> One isolated game prop per panel, centered, three-quarter view.
Art style: stylized 3D cartoon game props, smooth glossy toy-like plastic, bright saturated clean colors, soft studio lighting, like a polished Roblox tycoon game with studded surfaces.
Row 1, <REGION>: 1 <prop>; 2 <prop>; 3 <prop>; 4 <prop>.
Row 2, <REGION>: ...
```

Regions: Pebble Shallows, Lily Reeds, Rocky Rapids, Deep Trench, Mistwater, Frostwater, walled player bases and base decor.

## Kling hero sheet (image-to-image)

Start the prompt with: "Use the attached grid only as the art-style and layout reference: ..." then the normal template.
Settings: model kling-image-v4_0, img_resolution 2k, aspect_ratio 1:1, imageCount 1 (imageCount > 1 bills per image and gives separate sheets, so a grid is still cheaper per reference).

## After generation

```
python3 tools/refs/slice_sheet.py art/refs/<category>/sheet_XX.png --rows 4 --cols 4 --out art/refs/<category> --prefix <category>_sheet_XX
```

Then check the sliced panels on a contact sheet before adding them to index.json.
