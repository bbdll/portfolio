---
name: roblox-fighting-game-feel
description: >-
  Use when tuning how combat feels in a Roblox game (screen shake, camera punch,
  hit flash, knockback, hit-stop pairing, slow motion, input buffering and
  latency) or reviewing combat feedback.
---
# Roblox fighting-game feel

Animation timing and hit-stop implementation: `roblox-combat-animation`. Playtest/fun evaluation: `prototype-fun-gate`.

## Feedback stack per hit
Contact = hit-stop + hit flash + impact VFX + SFX + camera shake/punch + knockback. Scale every element with hit strength; light hits stay subtle so heavy hits feel heavy.

| Element | Light | Heavy | Finisher |
| --- | --- | --- | --- |
| Hit-stop | 0.04–0.06 s | 0.08–0.12 s | 0.15–0.25 s |
| Shake amplitude | small | medium | large, short |
| Knockback | small push | slide back | launch / wall bounce |
| Hit flash | 1–2 frames | 2–3 frames | impact frame |

## Screen shake
- Apply shake **after** the camera updates: `RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, fn)`, then `camera.CFrame = camera.CFrame * shakeCFrame`.
- Use decaying noise or a damped spring, not random jitter per frame (jitter looks harsh and is frame-rate dependent). Use noise sampled by time.
- Community option: the open-source CameraShaker port (EZ Camera Shake), licence permitted by its original author; vet before adding (third-party code).
```luau
local shake = { amp = 0, t = 0, decay = 8 }
local function addShake(a) shake.amp = math.max(shake.amp, a) end
RunService:BindToRenderStep("Shake", Enum.RenderPriority.Camera.Value + 2, function(dt)
	shake.t += dt
	shake.amp *= math.exp(-shake.decay * dt)
	if shake.amp < 0.001 then return end
	local x = math.noise(shake.t * 25, 0) * shake.amp
	local y = math.noise(0, shake.t * 25) * shake.amp
	local cam = workspace.CurrentCamera
	cam.CFrame *= CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.rad(x * 2))
end)
```
- Distance falloff for shakes caused far from the camera.
- Respect `GuiService.ReducedMotionEnabled` and add a "Screen shake" setting: scale amplitude down or to 0.

## Camera punch / FOV kick
Short FOV change or a small positional push in the hit direction, returning with an ease-out over 0.1–0.2 s. Keep within a few degrees of FOV.

## Hit flash
- `Highlight` on the victim: white fill, `FillTransparency` ~0.2, for 1–2 frames; reuse one pooled Highlight per character (max 255 Highlights per client).
- Or tint the character briefly. 2D sprites: swap to a white silhouette frame.

## Knockback
- Server applies knockback (authority). Use velocity rather than teleporting so collisions still work: set `AssemblyLinearVelocity` on the root, or a short-lived `LinearVelocity` constraint.
- Horizontal push away from attacker + small upward component for heavy hits; friction/decay returns control.
- Respect walls: raycast or let physics stop the victim; avoid pushing through geometry.
- Stun/hitstun during knockback: victim can't act for N frames; define in move data.
- Client shows immediate predicted reaction for responsiveness; server result corrects it.

## Slow motion
- No global time scale exists for the world. Fake it locally: `AnimationTrack:AdjustSpeed(s)` on involved tracks, `ParticleEmitter.TimeScale`, slower tweens, slight FOV change. Keep it short (< 0.5 s) and only for big moments.
- Never slow server gameplay for one player's cinematic unless the game is designed around it.

## Input buffering and latency
- Record inputs with timestamps/frames in a buffer; when the character becomes actionable (recovery ends, hitstun ends), consume the newest valid buffered input. Buffer window ~6–12 frames (0.1–0.2 s) as a starting point.
- Combo sequences: match input sequences within a time window; higher-priority moves win.
- Responsiveness: play the local attack animation and startup VFX immediately on input; the server validates and confirms hits. Never delay the first visual response for a server round trip.
- Server hit detection uses its own timing with latency tolerance; don't trust client hit claims.

## Pitfalls
- Shake applied before the default camera update gets overwritten.
- Random per-frame shake that changes with frame rate.
- Knockback via CFrame sets: clipping through walls.
- No reduced-motion option.
- Too much hit-stop makes combos feel laggy.

## Checklist
- [ ] Feedback scales with hit strength
- [ ] Shake bound after camera, time-based, decaying
- [ ] Hit flash pooled and short
- [ ] Knockback server-side, collision-safe, with hitstun
- [ ] Input buffer implemented; local response immediate
- [ ] Reduced motion / shake setting honoured

## Sources
- https://create.roblox.com/docs/reference/engine/classes/RunService
- https://create.roblox.com/docs/reference/engine/enums/RenderPriority
- https://devforum.roblox.com/t/ez-camera-shake-ported-to-roblox/98482
- https://create.roblox.com/docs/reference/engine/classes/AnimationTrack
- https://create.roblox.com/docs/reference/engine/classes/Highlight
- https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter
- https://devforum.roblox.com/t/2d-fighting-game-input-buffer/2541365
- https://create.roblox.com/docs/reference/engine/classes/GuiService
- https://create.roblox.com/docs/workspace/camera
