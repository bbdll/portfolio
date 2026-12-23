---
name: roblox-vfx-texture-pipeline
description: >-
  Use when creating, packing, exporting, uploading or wiring VFX textures and
  flipbook sheets (particles, beams, trails, sprite sheets) for a Roblox game.
---
# VFX texture pipeline

Third-party textures only through the intake gate and registry (`asset-intake-and-registry`). Style rules: `audio-vfx-direction`.

## Source rules
- PNG with transparency. White/grayscale shapes tint best through `Color`. Grayscale without alpha: `LightEmission = 1` hides dark regions.
- Draw shapes centred with padding; soft glows need a smooth alpha falloff to avoid hard edges.
- Keep a master file (layered source) and export PNGs; never re-edit the uploaded copy.

## Sizes
- Roblox supports textures up to 4096x4096 in general, but **flipbook textures must be square, power of two, 8x8–1024x1024**.
- Practical defaults: single particle 128–256 px; 2x2 sheet 256–512; 4x4 sheet 512–1024; 8x8 sheet 1024.
- Smaller is better on mobile memory; reuse one sheet across effects where possible.

## Flipbook grids
| Layout | Frames | Frame size at 1024 sheet |
| --- | --- | --- |
| Grid2x2 | 4 | 512 |
| Grid4x4 | 16 | 256 |
| Grid8x8 | 64 | 128 |
| Custom (`FlipbookSizeX/Y`) | X × Y | sheet / X, sheet / Y |
- Texture size must be an exact multiple of the layout grid (`FlipbookIncompatible` shows the error otherwise).
- Leave transparent spacing (padding) around each frame; mip filtering may need more. Frames are read left→right, top→bottom.
- Non-square sheets or arbitrary frame sizes: use ImageLabel `ImageRectOffset`/`ImageRectSize` in a BillboardGui instead.

Packing script (Pillow):
```python
# python3 pack_flipbook.py frames_dir out.png 4   -> 4x4 grid, 1024 px, 8 px padding
import sys, os
from PIL import Image
src, out, grid = sys.argv[1], sys.argv[2], int(sys.argv[3])
size, pad = 1024, 8
cell = size // grid
files = sorted(f for f in os.listdir(src) if f.endswith(".png"))
sheet = Image.new("RGBA", (size, size), (0, 0, 0, 0))
for i, f in enumerate(files[: grid * grid]):
    im = Image.open(os.path.join(src, f)).convert("RGBA")
    im.thumbnail((cell - 2 * pad, cell - 2 * pad), Image.LANCZOS)
    x = (i % grid) * cell + (cell - im.width) // 2
    y = (i // grid) * cell + (cell - im.height) // 2
    sheet.paste(im, (x, y))
sheet.save(out)
```
Check the packed sheet: frames ordered correctly, no clipped strokes, padding visible.

## Upload
- Studio: Asset Manager import, or the Import queue.
- Open Cloud Assets API: `POST https://apis.roblox.com/assets/v1/assets` with `x-api-key`, assetType **Image** (png/jpeg/bmp/tga, < 8000x8000, ≤ 20 MB). Upload as **Image**, not Decal: a Decal upload creates a separate image asset and texture properties need that image's id. Image uploads can't be updated in place; a change means a new asset id.
- Keep API keys in environment secrets; never print or commit them.
- Record ids in a manifest (`vfx_textures.json`: name → file → assetId → status) and wire them into configs by script, not by hand.

## Moderation
Imported assets must pass moderation before players can see them (generally within a few hours). An asset still in the queue is invisible in the published game; rejected assets send a notification. Test with placeholders until approved, and avoid copyrighted characters/logos in textures.

## Naming
`vfx_<family>_<element>_<variant>_<grid>.png`, e.g. `vfx_slash_ink_a_4x4.png`, `vfx_ring_shock_256.png`, `vfx_beam_energy_scroll.png`. Same name in the manifest and in config keys.

## Wiring
```luau
emitter.Texture = "rbxassetid://" .. ids.vfx_slash_ink_a_4x4
emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
```

## Pitfalls
- Black backgrounds instead of alpha: shows as dark squares with normal blending.
- Frames touching cell borders: bleeding/clipping on mips.
- Uploading as Decal and using the Decal id.
- Many unique 1024 sheets: memory pressure; flipbooks disabled on low-memory devices.
- Re-uploading tweaks creates orphan ids; update the manifest and remove old references.

## Checklist
- [ ] PNG with alpha, padding in sheets, correct grid
- [ ] Square power-of-two for flipbooks, ≤ 1024
- [ ] Uploaded as Image; id recorded in manifest with moderation status
- [ ] Licence/provenance recorded for any third-party texture
- [ ] In-game check at lowest quality level

## Sources
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://devforum.roblox.com/t/particles%E2%80%99-flipbook-release/2029388
- https://create.roblox.com/docs/cloud/guides/usage-assets
- https://create.roblox.com/docs/projects/assets
- https://create.roblox.com/docs/art/modeling/texture-specifications
- https://create.roblox.com/docs/reference/engine/classes/ImageLabel
