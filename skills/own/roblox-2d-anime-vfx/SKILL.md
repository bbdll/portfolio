---
name: roblox-2d-anime-vfx
description: >-
  Use when making stylised 2D or anime-style effects in Roblox (flipbook
  slashes, impact frames, smear frames, brush-stroke or ink textures, speed
  lines) for combat, skills or cutscenes.
---
# Roblox 2D / anime-style VFX

Keep the target platform's look: reference high-fidelity anime art for motion and shape language only, then rebuild it with flat shapes, clean outlines and the engine's own particles. Layer stack: `roblox-vfx-layering`. Textures: `roblox-vfx-texture-pipeline`.

## Tools available
- **Flipbook particles**: `ParticleEmitter.FlipbookLayout` = `None | Grid2x2 | Grid4x4 | Grid8x8 | Custom` (`Custom` uses `FlipbookSizeX/Y`). Old names `TwoByTwo/FourByFour/EightByEight` were renamed at release.
- `FlipbookMode`: `OneShot` (plays once across the particle Lifetime; framerate is derived from Lifetime, `FlipbookFramerate` ignored), `Loop`, `PingPong`, `Random`.
- `FlipbookFramerate` (NumberRange, max 30 fps), `FlipbookBlendFrames` (crossfade vs hard swap: use **false** for snappy hand-drawn frames), `FlipbookStartRandom`.
- Flipbook texture must be square, power of two, 8x8 to 1024x1024.
- **Beams** (`FaceCamera = true`, curved via `CurveSize0/1`) for arcs, crescents, energy lines.
- **Trails** between two Attachments for weapon/limb motion streaks.
- **BillboardGui / SurfaceGui** with an `ImageLabel` + `ImageRectOffset/ImageRectSize` sprite sheet when you need exact frame control or non-square sheets (flipbooks require a square texture).
- **ParticleEmitter2D** (parented to a GuiObject) for UI/screen-space particles; it supports the same flipbook properties.
- `AnimatedImage` + `AnimationPlayer` (Studio beta at time of writing; docs say experiences using it can't be published until release): do not rely on it for shipping yet.

## Slash arc (one-shot flipbook)
1. Draw 8–16 frames: thin start, full crescent at 30–50 %, break-up and fade at the end. Brush-stroke edges, flat fill, optional darker outline.
2. Pack into 4x4 (16 frames) with transparent padding between frames.
3. Emitter setup:
```luau
local slash = Instance.new("ParticleEmitter")
slash.Texture = "rbxassetid://SLASH_SHEET"
slash.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
slash.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
slash.FlipbookBlendFrames = false
slash.Lifetime = NumberRange.new(0.22, 0.28)
slash.Speed = NumberRange.new(0)
slash.Rate = 0
slash.LightEmission = 0          -- flat anime shape; use 1 for glowing energy slash
slash.LightInfluence = 0
slash.Rotation = NumberRange.new(-10, 10)
slash.Size = NumberSequence.new(6)
slash:SetAttribute("EmitCount", 1)
```
4. Place it in front of the attacker on an Attachment; rotate the Attachment (not the part) to match the swing direction. Mirror by flipping rotation ~180 degrees.
5. Add a blade `Trail` for the swing path and a small impact layer at contact.

## Impact frame (anime "hit frame")
A 1–3 frame stylised flash at contact: speed lines radiating from the hit, high-contrast shapes, optionally a black/white inversion look.
- Speed lines: 1 particle, radial speed-line texture, `Emit(1)`, Lifetime 0.05–0.1 s, `LockedToPart` if attached to a moving part.
- Contrast pop: `ColorCorrectionEffect` parented to `CurrentCamera`, short tween of `Contrast`/`Saturation`, restore within ~0.1 s. Post effects also affect particles and highlights; test that the hit VFX still shows.
- White silhouette: `Highlight` with white fill for 1–2 frames on the victim. Limit: only 255 Highlight instances display at once per client, and disabled ones still count, so reuse a pooled Highlight or destroy it.
- Never full-screen pure white for more than a frame or twice in a second; offer a reduce-flashing option (`roblox-vfx-animation-qa-checklist`).

## Smear frames
Stretch the moving limb/weapon's motion into one elongated shape for 1–2 frames: a stretched billboard/beam between the previous and current weapon position, or a particle with negative `Squash` (wider) aligned with `Orientation = VelocityParallel`. Keep it shorter than the anticipation.

## Brush-stroke / ink textures
- Paint strokes as white shapes on transparent PNG; tint with `Color`. Grayscale without alpha: set `LightEmission = 1` to hide dark areas.
- Flat ink look: `LightEmission = 0`, `LightInfluence = 0`. Energy look: `LightEmission = 1`.
- Hand-drawn "boiling": `FlipbookMode = Loop` at low framerate (6–12 fps) over 2–4 slightly different stroke frames.

## Camera-facing tricks
- Particles face the camera by default (`FacingCamera`). For side-view fighters this is fine; for top-down use `FacingCameraWorldUp` or a flat Beam/part.
- A Beam is a flat ribbon; set `FaceCamera = true` so it stays visible from every angle.
- Side-scrolling 2D fighters: keep effects in the fight plane (small depth), and use `ZOffset` for ordering instead of moving in depth.

## Pitfalls
- `OneShot` ignores `FlipbookFramerate`: control speed with `Lifetime` (frames / desired fps).
- Crossfaded frames (`FlipbookBlendFrames = true`) blur drawn frames; turn off for anime.
- Flipbooks disabled on low-memory devices: make the first frame readable as a static image.
- Sprite sheets that are not square cannot be flipbooks; use ImageLabel rects instead.

## Checklist
- [ ] Flipbook layout matches the sheet grid; sheet square power-of-two
- [ ] OneShot + Lifetime gives the intended fps
- [ ] BlendFrames off for drawn animation
- [ ] Slash direction matches swing direction and facing
- [ ] Impact frame ≤ 3 frames, flashing limits respected
- [ ] Effect still reads with flipbooks disabled

## Sources
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://create.roblox.com/docs/reference/engine/enums/ParticleFlipbookLayout
- https://create.roblox.com/docs/reference/engine/enums/ParticleFlipbookMode
- https://create.roblox.com/docs/reference/engine/enums/ParticleOrientation
- https://devforum.roblox.com/t/particles%E2%80%99-flipbook-release/2029388
- https://devforum.roblox.com/t/how-to-make-animated-slashes-20/1880010
- https://devforum.roblox.com/t/advanced-impact-frames/2468478
- https://create.roblox.com/docs/reference/engine/classes/Highlight
- https://create.roblox.com/docs/reference/engine/classes/ImageLabel
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter2D
- https://create.roblox.com/docs/ui/animated-images
