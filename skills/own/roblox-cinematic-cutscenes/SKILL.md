---
name: roblox-cinematic-cutscenes
description: >-
  Use when building or reviewing in-engine cinematic cutscenes in Roblox
  (ultimate intros, finishers, boss reveals): data-driven timelines, camera
  control, letterbox, skip, syncing VFX/SFX/animation, and multiplayer
  behaviour.
---
# Roblox cinematic cutscenes

Not for opening/marketing videos. Camera feel during gameplay: `roblox-fighting-game-feel`.

## Architecture
- Cutscenes run **on each client** (camera is local). The server decides *when* a cutscene starts (e.g. ultimate confirmed) and broadcasts `{ cutsceneId, actorIds, targetIds, seed }`.
- A cutscene is **data**: a timeline of tracks. One player module interprets any cutscene.
- Gameplay stays server-authoritative: the server applies damage/state at its own timeline times; the client only presents.

## Timeline data format
```luau
return {
	id = "Finisher_A",
	duration = 4.2,
	skippable = true,
	letterbox = true,
	tracks = {
		camera = {
			{ t = 0.0, shot = "closeUp", target = "actor", offset = CFrame.new(2, 1.5, -5), look = "actor", fov = 50 },
			{ t = 1.2, shot = "orbit", target = "actor", radius = 7, degrees = 120, dur = 1.5, ease = "Sine" },
			{ t = 2.7, shot = "impact", target = "target", offset = CFrame.new(-3, 0.5, -4), fov = 40, dur = 0.3 },
		},
		anim = { { t = 0.0, who = "actor", clip = "FinisherActor" }, { t = 1.8, who = "target", clip = "FinisherVictim" } },
		vfx = { { t = 1.9, id = "SlashBig", at = "target" }, { t = 2.7, id = "ImpactFrame", at = "target" } },
		sfx = { { t = 0.0, id = "Whoosh" }, { t = 2.7, id = "ImpactHeavy" } },
		screen = { { t = 2.7, kind = "flash", dur = 0.08 }, { t = 3.6, kind = "fadeOut", dur = 0.4 } },
	},
}
```
Shots are expressed **relative to actors** (offsets in actor space) so the cutscene works anywhere in the map: `camera.CFrame = actorRoot.CFrame * offset`. Capture offsets in Studio by positioning the edit camera and computing `root.CFrame:ToObjectSpace(camera.CFrame)`.

## Camera control
- Save `CameraType`, `CameraSubject`, FOV. Set `camera.CameraType = Enum.CameraType.Scriptable`.
- Update camera in a binding after the default camera: `RunService:BindToRenderStep("Cutscene", Enum.RenderPriority.Camera.Value + 1, fn)` (Camera = 200), and update `Camera.Focus` each frame.
- Moves: tween `CFrame`/`FieldOfView` between shots, or interpolate manually each frame for custom curves/handheld noise. Cuts = set instantly.
- Default FOV is 70 (range 1–120). Narrow FOV (35–50) for dramatic close-ups.
- Orthographic projection is a Studio beta; published games can't use it yet.
- Restore everything on end **and** on skip, death, respawn, or error (use a cleanup list).

## Player loop (sketch)
```luau
local function play(data, ctx)
	local t0 = os.clock()
	local fired = {}
	local conn
	conn = RunService.PreRender:Connect(function()
		local t = os.clock() - t0
		for _, track in data.tracks do
			for i, cue in track do
				if not fired[cue] and t >= cue.t then fired[cue] = true; dispatch(cue, ctx) end
			end
		end
		updateCamera(data, t, ctx)
		if t >= data.duration or ctx.skipped then conn:Disconnect(); cleanup(ctx) end
	end)
end
```
Use a single clock for all tracks; don't chain `task.wait` per cue (drift).

## Letterbox, UI, skip
- Letterbox: two black Frames (top/bottom, ~10–12 % height) tweened in over 0.2–0.3 s in a ScreenGui with `IgnoreGuiInset` considered.
- Hide HUD during the cutscene; restore after.
- Skip: show "Hold to skip" after ~0.5 s; skip jumps to the end state. In multiplayer, either allow local skip (only hides own presentation) or require all participants; never let skip change gameplay outcome.
- Input: lock combat inputs during the cutscene on the client; the server also ignores them.

## Sync with VFX, SFX, animation
- Animations on a player's own character started on that client replicate; animations on non-player rigs must be started on the server to replicate. For purely presentational staging, clone actors locally into a client-only cutscene stage and hide the real ones.
- Alternative: play animations normally and fire timeline cues from animation markers (`GetMarkerReachedSignal`) for tight sync.
- Preload animation, textures and sounds (`ContentProvider:PreloadAsync`) before starting.

## Multiplayer considerations
- Participants (actor/target): full cinematic camera.
- Bystanders: keep gameplay camera, or show a shorter world-space version; never hijack everyone's camera without design intent.
- Other players must not see broken states: hide or freeze participants consistently on the server (e.g. anchored/invulnerable flag) for the duration.
- Late joiners skip running cutscenes.
- Streaming: ensure the cutscene area is loaded (`Player:RequestStreamAroundAsync` if streaming is on).

## Accessibility
- Respect `GuiService.ReducedMotionEnabled`: reduce camera moves/shake, use cuts or fades.
- Limit flashes (`roblox-vfx-animation-qa-checklist`).

## Pitfalls
- Camera not restored after an error → player stuck in Scriptable camera.
- Timeline drift from chained waits.
- Cutscene plays differently per client because actor positions differ: use actor-relative offsets and replicate start positions.
- Letting the client decide damage timing.

## Checklist
- [ ] Data-driven timeline, single clock
- [ ] Camera saved and restored on every exit path
- [ ] Letterbox/HUD/input handled and restored
- [ ] Skip works and cannot change outcomes
- [ ] Bystander behaviour defined
- [ ] Assets preloaded; reduced motion respected

## Sources
- https://create.roblox.com/docs/workspace/camera
- https://create.roblox.com/docs/reference/engine/classes/Camera
- https://create.roblox.com/docs/reference/engine/classes/RunService
- https://create.roblox.com/docs/reference/engine/enums/RenderPriority
- https://devforum.roblox.com/t/how-to-create-camera-cutscenes/1629318
- https://create.roblox.com/docs/reference/engine/classes/ContentProvider
- https://create.roblox.com/docs/reference/engine/classes/Animator
- https://create.roblox.com/docs/production/publishing/accessibility
