---
name: roblox-pixel-sprite-rendering
description: Use when rendering 2D pixel-art sprites, sprite sheets, animated billboards, or pixel UI icons inside Roblox 3D: BillboardGui ImageLabel with ImageRectOffset, ResampleMode Pixelated, pooling, performance, and camera setup.
---

# Pixel sprites in Roblox

## Technique
- Sprite = `BillboardGui` on an anchored invisible Part, with an `ImageLabel` whose `ResampleMode = Enum.ResamplerMode.Pixelated` (nearest-neighbour). Set `BackgroundTransparency = 1` and `ScaleType = Stretch`.
- Sheet frames via `ImageRectSize` and `ImageRectOffset` (Vector2, in source pixels). Sheet side <= 1024 px.
- BillboardGui: `AlwaysOnTop = false`, `LightInfluence = 0` (unlit, consistent colors), `Size = UDim2.fromOffset(w*scale, h*scale)` or studs with `Adornee`; `MaxDistance` to cull; `ResetOnSpawn=false` for UI in StarterGui.
- Anchor at feet: Part at ground, BillboardGui `StudsOffsetWorldSpace = Vector3.new(0, h/2, 0)`.
- Use **integer scale**: choose studs-per-pixel so each source pixel maps to whole screen pixels at the standard camera distance; otherwise shimmer.

## Animator (Luau sketch)
~~~lua
--!strict
local RunService = game:GetService("RunService")
export type Clip = { frames: { { off: Vector2 } }, fps: number, loop: boolean }
local Sprite = {}
Sprite.__index = Sprite
function Sprite.new(label: ImageLabel, size: Vector2) 
  return setmetatable({ label = label, size = size, t = 0, clip = nil :: Clip? }, Sprite)
end
function Sprite:play(clip: Clip) self.clip = clip; self.t = 0 end
function Sprite:step(dt: number)
  local c = self.clip; if not c then return end
  self.t += dt
  local i = math.floor(self.t * c.fps)
  if c.loop then i %= #c.frames elseif i >= #c.frames then i = #c.frames - 1 end
  self.label.ImageRectOffset = c.frames[i + 1].off
end
return Sprite
~~~
- Drive **all sprites from one `RunService.RenderStepped` loop** (client), never one connection per sprite.
- Animation frames are **client-side cosmetics**; server holds state only.

## Performance (mobile)
- Pool BillboardGui parts; reuse with `:SetAttribute` instead of Destroy/Create.
- Hard cap on visible sprites (~100-150 in view), cull off-camera, stop animating beyond ~80 studs.
- One shared sheet per entity family to cut texture memory; compress via PNG indexed color.
- Avoid per-frame `Instance.new`; avoid tweening hundreds of ImageLabels (use step loop).

## Camera
Fixed or limited-orbit camera tilted ~50-60 degrees so sprites keep readable silhouettes; billboard faces camera (default). Decals/Textures only for ground, paths, range rings.

## Don't
- Voxel/MeshPart characters in a pixel style (mobile triangle cost, style clash) unless chosen as the style.
- Bilinear scaling (blurry): always Pixelated.
