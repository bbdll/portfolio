---
name: roblox-vfx-scripting-replication
description: >-
  Use when wiring Roblox visual effects to gameplay (server signals, client-side
  spawning, pooling, cleanup, performance budgets and mobile quality tiers) or
  reviewing VFX code.
---
# VFX scripting, replication and performance

Code review rules for remotes and authority: `roblox-code-review-checklist`.

## Authority model
1. The **server** decides gameplay (hit confirmed, skill cast, ultimate started) and broadcasts a small message: effect id + CFrame/target + a few parameters.
2. Every **client** spawns and animates the effect locally. Server-spawned effects replicate every instance/property change and cost server time and bandwidth.
3. The local player may show its own cast VFX immediately (prediction) and correct if the server rejects it; damage never depends on VFX.
4. Validate any client → server request (types, cooldowns, state, distance). Never let a client choose arbitrary effect ids for others without checks.

```luau
-- Server
VFXEvent:FireAllClients("HitLight", hitCFrame, { crit = isCrit })

-- Client
local Handlers = require(ReplicatedStorage.VFX.Handlers) -- id -> function
VFXEvent.OnClientEvent:Connect(function(id, cf, params)
	local fn = Handlers[id]
	if fn then fn(cf, params) end
end)
```
- Use `RemoteEvent` for gameplay-relevant cues; `UnreliableRemoteEvent` only for frequent, loss-tolerant cosmetic updates.
- For cosmetic hits on the local client only, `FireClient`; to skip the caster who already predicted, check the player.

## Effect preset layout
- Presets live in `ReplicatedStorage/VFX/<id>`: an invisible anchored Part (or Attachment holder) with emitters, beams, trails, attachments.
- Per-emitter attributes `EmitCount`, `EmitDelay`, `EmitDuration` (community convention) describe bursts.
- Preset module data: `{ lifetime = 1.5, tier = "combat", attach = "VFX_Hand_R" }`.

## Spawning and cleanup
```luau
local function spawnEffect(preset: Instance, cf: CFrame): Instance
	local fx = preset:Clone()
	fx.CFrame = cf
	fx.Parent = workspace:FindFirstChild("ClientVFX") or workspace
	playEmitters(fx) -- see roblox-particle-beam-trail-recipes
	task.delay(fx:GetAttribute("Lifetime") or 2, function() fx:Destroy() end)
	return fx
end
```
- Prefer `task.delay(t, fx.Destroy, fx)` over `Debris:AddItem` when the script may be disabled (Debris guarantees destruction independently).
- Effects attached to characters: parent the holder to the character part / weld it, and destroy on character removal (`AncestryChanged`).
- Disable `CanCollide`, `CanQuery`, `CanTouch`; set `CastShadow = false`, `Anchored = true` on effect parts.

## Pooling
Pool only effects that spawn often (basic hits, footsteps). Simple pool:
```luau
local Pool = {}
Pool.__index = Pool
function Pool.new(preset: Instance, size: number)
	local self = setmetatable({ preset = preset, free = {} }, Pool)
	for _ = 1, size do table.insert(self.free, preset:Clone()) end
	return self
end
function Pool:acquire(): Instance
	return table.remove(self.free) or self.preset:Clone()
end
function Pool:release(fx: Instance)
	fx.Parent = nil
	for _, e in fx:GetDescendants() do
		if e:IsA("ParticleEmitter") then e:Clear(); e.Enabled = false end
		if e:IsA("Trail") then e:Clear(); e.Enabled = false end
	end
	table.insert(self.free, fx)
end
```
Reset every mutable property on release (colour tints, sizes) or skip pooling for tinted variants.

## Preloading
`ContentProvider:PreloadAsync({...})` loads textures/sounds before first use so the first hit doesn't show a blank frame. `Preload` is deprecated. AnimatedImage clips are not preloaded by PreloadAsync (beta limitation).

## Performance budgets (starting points; profile on the reference phone)
- Count **particles on screen**, not emitters: live ≈ Rate × Lifetime per enabled emitter, plus bursts.
- Overdraw: big, semi-transparent, overlapping particles are the GPU cost. Shrink, shorten, reduce count.
- Particles, decals and textures don't batch well and add draw calls; property changes to emitters are costly.
- Flipbooks and custom textures cost memory; low-memory mobile clients deactivate flipbooks. Reuse textures, smaller resolutions.
- Highlights: max 255 displayed per client.
- Profile with MicroProfiler (particle update scope) and the Developer Console memory view.

## Quality tiers
```luau
local UserGameSettings = UserSettings():GetService("UserGameSettings")
-- SavedQualityLevel is an enum; treat Automatic separately
```
Simple tiering: detect touch-only device (`UserInputService.TouchEnabled and not KeyboardEnabled`) as "low", or read the graphics quality level; expose a manual "Effects: Low/High" setting.
| Tier | Rule |
| --- | --- |
| High | All layers |
| Medium | Drop smoke/debris and distortion layers; halve spark counts |
| Low | Core + shape only; no flipbooks larger than 512; no screen post effects; fewer concurrent effects |
Scale counts with a multiplier in the handler: `e:Emit(math.ceil(count * tierScale))`.

## Pitfalls
- Effects created on the server: lag spikes and late visuals.
- Unbounded spawns in combos: cap concurrent instances per effect id.
- Leaked connections on markers/effects: disconnect when the effect ends.
- Trusting client-sent positions for effects that reveal hidden information.

## Checklist
- [ ] Server broadcasts ids/params only; clients spawn VFX
- [ ] Client requests validated on server
- [ ] Every spawned effect has a cleanup path; pools reset state
- [ ] Textures preloaded
- [ ] Concurrent effect cap and quality tiers in place
- [ ] Profiled on a low-end phone at lowest quality

## Sources
- https://devforum.roblox.com/t/client-replication-101-the-guide-to-replicating-effects-to-clients/1789487
- https://create.roblox.com/docs/scripting/events/remote
- https://create.roblox.com/docs/scripting/security/client-server-boundary
- https://create.roblox.com/docs/reference/engine/classes/ContentProvider
- https://create.roblox.com/docs/reference/engine/classes/Debris
- https://create.roblox.com/docs/performance-optimization/improve
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/reference/engine/classes/Highlight
- https://create.roblox.com/docs/reference/engine/classes/UserGameSettings
