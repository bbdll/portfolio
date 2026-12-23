---
name: roblox-particle-beam-trail-recipes
description: >-
  Use when building or tuning a concrete Roblox ParticleEmitter, Beam or Trail
  effect and you need starting property values, burst/emit patterns or
  attachment setup.
---
# ParticleEmitter, Beam and Trail recipes

Starting values, not laws: tune by eye at gameplay camera distance. Layer composition: `roblox-vfx-layering`. Flipbooks: `roblox-2d-anime-vfx`.

## Shared facts
- A ParticleEmitter must be parented to a BasePart or an Attachment inside one. On a part, particles spawn inside its volume/shape; on an Attachment they spawn at its point (use Attachments for precise origins and concentric rings).
- `Emit(n)` bursts n particles instantly (default 16); `Clear()` removes live particles. `Enabled` + `Rate` is continuous emission.
- Sequences: `NumberSequence`/`ColorSequence` keys over lifetime 0..1. `NumberSequenceKeypoint.new(time, value, envelope)`.
- `TimeScale` (0..1) slows or freezes an emitter's simulation.
- `LockedToPart`: particles move with the parent. `VelocityInheritance`: share of parent velocity given to new particles.

## ParticleEmitter recipes
| Effect | Key settings |
| --- | --- |
| Hit flash | Emit 1; Lifetime 0.06–0.1; Speed 0; Size 3→5; LightEmission 1; Brightness 2–4; Transparency 0→1 |
| Sparks | Emit 8–15; Lifetime 0.2–0.45; Speed 20–40; SpreadAngle (25, 25); Drag 3–5; Acceleration (0,-40,0); Orientation VelocityParallel; Squash 1–3; Size 0.3→0; LightEmission 1 |
| Smoke / dust | Emit 3–6; Lifetime 0.6–1.2; Speed 2–5; Drag 2; Rotation (0,360); RotSpeed (-30,30); LightEmission 0; LightInfluence 0.5–1; Size 2→5; Transparency 0.3→1 |
| Ring / shockwave | Emit 1; Lifetime 0.25–0.35; Speed 0; Size 1→10; Transparency 0→1; ring texture; Orientation FacingCameraWorldUp (ground ring seen from above) |
| Rising embers | Rate 5–15; Lifetime 1–2; Speed 2–4; Acceleration (0, 3, 0); LightEmission 1; Size 0.2 |
| Streak / dash line | Orientation VelocityParallel; Squash negative for VelocityParallel streaks (positive Squash thins along the other axis) |
| Glow core under a shape | Emit 1; soft radial gradient texture; LightEmission 1; ZOffset slightly below the shape |

Burst helper using community attribute convention (`EmitCount`, `EmitDelay`, `EmitDuration`):
```luau
local function playEmitters(root: Instance)
	for _, e in root:GetDescendants() do
		if e:IsA("ParticleEmitter") then
			local delay_ = e:GetAttribute("EmitDelay") or 0
			local count = e:GetAttribute("EmitCount")
			local dur = e:GetAttribute("EmitDuration")
			task.delay(delay_, function()
				if count then e:Emit(count) end
				if dur and dur > 0 then
					e.Enabled = true
					task.delay(dur, function() e.Enabled = false end)
				end
			end)
		end
	end
end
```

## Beam recipes
Facts: a Beam draws a texture between `Attachment0` and `Attachment1` along a cubic Bézier: control points are `CurveSize0` studs along +X of Attachment0 and `CurveSize1` along −X of Attachment1. `Segments` default 10; needs at least n−1 segments for n colour/transparency keypoints. `TextureSpeed` = texture cycles per second, positive moves Attachment0 → Attachment1. `FaceCamera` keeps it visible from any angle.
| Effect | Key settings |
| --- | --- |
| Energy line / laser | Width0 = Width1 = 0.3–0.8; FaceCamera true; LightEmission 1; TextureSpeed 1–3; TextureMode Wrap |
| Crescent arc slash | Two attachments on an invisible part, rotated so the +X axes point tangentially; CurveSize0/1 ≈ arc radius; Width0/Width1 small at the thin ends (e.g. 0.1) and larger mid-arc is not possible on a single beam, so use a crescent texture; fade Transparency 0→1 over 0.2 s by tweening |
| Tether / rope | CurveSize small, sag by orienting attachments downward; LightEmission 0 |
| Scrolling aura band | TextureMode Wrap; TextureLength 2–4; TextureSpeed 0.5–1 |

Beam fade without destroying:
```luau
local function fadeBeam(beam: Beam, t: number)
	local steps = 6
	for i = 1, steps do
		beam.Transparency = NumberSequence.new(i / steps)
		task.wait(t / steps)
	end
	beam.Enabled = false
```

## Trail recipes
Facts: a Trail draws between two Attachments as they move; width = distance between the attachments. `Lifetime` 0.01–20 s (default 2): shorter = snappier. `MinLength`: attachments must move at least this far before a new segment is added. `MaxLength` 0 = no max. `WidthScale` (NumberSequence) tapers along the trail. `Clear()` wipes it. `FaceCamera` as for beams.
| Effect | Key settings |
| --- | --- |
| Sword / limb swing | Lifetime 0.12–0.25; LightEmission 1 (energy) or 0 (ink); WidthScale 1→0; Transparency 0→1 |
| Projectile trail | Lifetime 0.2–0.4; WidthScale taper; TextureMode Stretch |
| Dash afterimage streak | Lifetime 0.15; FaceCamera true |

Swing trail toggled by animation markers:
```luau
track:GetMarkerReachedSignal("TrailOn"):Connect(function() trail.Enabled = true end)
track:GetMarkerReachedSignal("TrailOff"):Connect(function() trail.Enabled = false end)
```

## Attachments
- Put VFX attachments on the HumanoidRootPart or the weapon part; name them (`VFX_Hand_R`, `VFX_Blade_Base`, `VFX_Blade_Tip`).
- Rotate the Attachment (`Orientation`/`CFrame`) to aim emission instead of rotating the character part.
- For beams/trails both attachments must exist; removing one stops rendering.

## Pitfalls
- Continuous `Enabled` emitters left on after the effect ends: always disable and clean up.
- Beam colour gradients with too few `Segments` show banding/steps.
- Large particle `Size` costs fill-rate.
- Trails on teleported parts draw a long streak across the teleport: `Clear()` after moving instantly.
- Property changes on ParticleEmitters can have a large performance impact; batch setup, don't animate emitter properties every frame.

## Checklist
- [ ] Emitters disabled by default for burst effects; burst via Emit
- [ ] Attachment names consistent; both beam/trail attachments assigned
- [ ] Trail disabled outside active frames, cleared after teleports
- [ ] Tested at lowest and highest quality level

## Sources
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/reference/engine/classes/Beam
- https://create.roblox.com/docs/effects/beams
- https://create.roblox.com/docs/reference/engine/classes/Trail
- https://create.roblox.com/docs/effects/trails
- https://create.roblox.com/docs/reference/engine/enums/ParticleOrientation
- https://devforum.roblox.com/t/emitter-easy-way-to-emit-one-or-multiple-particleemitters-easy-to-use/3410213
- https://create.roblox.com/docs/performance-optimization/improve
