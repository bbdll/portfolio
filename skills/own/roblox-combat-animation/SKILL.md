---
name: roblox-combat-animation
description: >-
  Use when planning, timing, playing or reviewing combat animations in Roblox
  (attacks, skills, hits, blocks, ultimates): frame phases, hit-stop,
  priorities, animation markers, blending and root-motion handling.
---
# Roblox combat animation

Authoring clips from code: `roblox-code-authored-animation`. Impact feel (shake, knockback): `roblox-fighting-game-feel`.

## Phases and frame timing
Think in frames at 60 fps (1 frame ≈ 16.7 ms), store seconds in data.
| Phase | Purpose | Typical (light / heavy) |
| --- | --- | --- |
| Anticipation (startup) | Telegraph; readable wind-up | 4–8 f / 12–20 f |
| Active | Hitbox live | 2–4 f / 3–6 f |
| Recovery | Return to neutral; punish window | 8–14 f / 18–30 f |
Rules: anticipation pose is the most extreme readable silhouette; active frames have the limb/weapon at full extension; recovery eases out. Heavier moves = longer startup and recovery.

## Loading and playing
- Always use the **Animator**: `humanoid:WaitForChild("Animator")` then `animator:LoadAnimation(anim)`. `Humanoid:LoadAnimation` / `AnimationController:LoadAnimation` are deprecated and can create a client-only Animator that breaks replication.
- The Animator must be created on the server.
- Replication: animations started on a player's client on their own character replicate to the server and others; for rigs that are not a player character (NPCs, props), load and start on the server.
- Non-humanoid rigs need an `AnimationController` with a child `Animator`.
```luau
local animator = humanoid:WaitForChild("Animator")
local anim = Instance.new("Animation")
anim.AnimationId = "rbxassetid://ID"
local track = animator:LoadAnimation(anim)
track.Priority = Enum.AnimationPriority.Action2
track:Play(0.05)
```

## Priorities
Order high → low: `Action4 > Action3 > Action2 > Action > Movement > Idle > Core` (Core = Roblox defaults). Higher priority overrides lower per joint once weights reach 1.
Suggested combat mapping: locomotion Movement, idle Idle, light/heavy attacks Action, skills Action2, hit reactions Action3, knockdown/ultimate/fatality Action4. Upper-body-only attacks can blend over locomotion if lower-body joints are not keyed.

## Markers (animation events)
- Put markers on the timeline (Animation Editor: Show Animation Events) and listen with `track:GetMarkerReachedSignal("Hit")`. Markers can carry a string parameter.
- `AnimationTrack.KeyframeReached` is **deprecated**; use markers.
- Standard marker names: `HitStart`, `HitEnd`, `VFX`, `SFX`, `TrailOn`, `TrailOff`, `Cancel` (combo window opens), `Footstep`.
```luau
track:GetMarkerReachedSignal("HitStart"):Connect(function() hitbox:enable() end)
track:GetMarkerReachedSignal("HitEnd"):Connect(function() hitbox:disable() end)
track:GetMarkerReachedSignal("VFX"):Connect(function(param) vfx.play(param) end)
```
- Markers fire on the machine that plays the animation; drive cosmetic VFX/SFX locally, and keep damage server-authoritative (server hitbox windows timed from move data, not from client markers).
- `track:GetTimeOfKeyframe(name)` gets a named keyframe time for scheduling.

## Hit-stop
Freeze both fighters briefly at contact:
```luau
local function hitStop(tracks: { AnimationTrack }, seconds: number)
	for _, t in tracks do t:AdjustSpeed(0) end
	task.delay(seconds, function()
		for _, t in tracks do if t.IsPlaying then t:AdjustSpeed(1) end end
	end)
end
```
Starting points: light 0.04–0.06 s, heavy 0.08–0.12 s, ultimate finisher 0.15–0.25 s. Pause attached trails/VFX too (`TimeScale` on emitters) for cohesion. Restore speed even if the character dies or the track stops.

## Blending and cancels
- `Play(fadeTime, weight, speed)`: short fade (0.03–0.08 s) for attacks to keep snappiness; longer (0.15–0.25 s) into idle.
- `AdjustSpeed` for speed ramps; `AdjustWeight` for blending.
- Combo cancel: after `Cancel` marker, a buffered input may start the next attack with a short fade; otherwise wait for `Stopped`. `Stopped` fires when playback finishes but fade-out may continue; `Ended` fires when fully done.
- `Length` is 0 until the clip has loaded; wait for non-zero before timing logic.

## Root motion caveats
- Roblox animations move the rig relative to its root; the HumanoidRootPart does not move with authored root motion, so a clip that travels ends by snapping back visually. `Animator.RootMotion` was confirmed unreleased by Roblox staff (Jan 2026).
- Preferred for combat: author attacks **in place** and move the character with code (server-validated impulse/velocity or tween), see `roblox-fighting-game-feel`.
- Custom root-motion modules exist (community), but they bypass physics/collision unless handled and need replication care. Treat as optional.

## Joints
R15 player characters use `AnimationConstraint` instead of `Motor6D` when AvatarJointUpgrade is on (default for new experiences). Don't look up joints with `IsA("Motor6D")` only; procedural layers multiply into `Transform` during `RunService.PreSimulation`.

## Pitfalls
- Client-created Animator → animation not visible to others.
- Hit timing from client markers trusted by the server.
- Long fades on attacks feel sluggish.
- Hit-stop that never restores speed (track ended during freeze).
- Default Animate script locomotion overriding attacks: give attacks higher priority.

## Checklist
- [ ] Startup/active/recovery defined per move in data (frames)
- [ ] Animator loaded via WaitForChild; created on server
- [ ] Priorities mapped; attacks override locomotion
- [ ] Markers for hitbox, VFX, SFX, trail, cancel
- [ ] Hit-stop restores speed reliably
- [ ] Attacks authored in place; movement by code

## Sources
- https://create.roblox.com/docs/reference/engine/classes/AnimationTrack
- https://create.roblox.com/docs/reference/engine/enums/AnimationPriority
- https://create.roblox.com/docs/animation/events
- https://create.roblox.com/docs/animation/using
- https://devforum.roblox.com/t/deprecating-loadanimation-on-humanoid-and-animationcontroller/857129
- https://devforum.roblox.com/t/feedback-on-animatorrootmotion/4258252
- https://devforum.roblox.com/t/rootmotion-module-animate-the-humanoidrootpart-with-ease-simple-no-conversion-needed/3843087
- https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint
- https://create.roblox.com/docs/reference/engine/classes/AnimationClip
