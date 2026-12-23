---
name: roblox-networking-performance
description: Use when optimising Roblox networking and performance: RemoteEvent traffic, Zap/Blink/ByteNet buffers, replication, MicroProfiler, Heartbeat budgets, entity simulation, memory, mobile frame rate, and diagnosing lag. Contains budgets and profiling steps.
---

# Roblox networking and performance

## Network
- **Batch** state updates: one buffered snapshot per 0.1-0.2 s instead of many remotes. Send deltas, not full state.
- Use a schema library (**Zap** or **Blink**; ByteNet runtime) to bit-pack and validate: typed payloads, `unreliable` events for cosmetic updates, ordered/reliable for state.
- `UnreliableRemoteEvent` for high-frequency cosmetic data (positions of effects); never for purchases or rolls.
- Payload < 900 bytes per event; avoid strings (use enums/ids), avoid tables of Instances.
- Cap remote fire rate per client; avoid client->server per-frame.
- Replicate only what the client needs; keep server-only state in ServerStorage/modules (also anti-exploit).
- Use `:SetAttribute` sparingly; every change replicates.

## Server budgets
- Heartbeat budget: **<= 4 ms** gameplay per frame at target players (60 Hz = 16.6 ms). Spread work (`task.defer`, timeslicing, tick wheels) instead of per-entity `Heartbeat` connections.
- One central update loop over arrays (data-oriented), not one script per entity.
- Avoid `GetDescendants` / `FindFirstChild` chains in hot paths; cache references; use `CollectionService` tags once.
- Physics: `Anchored` + CFrame/tween movement for non-physical entities; `SetNetworkOwner` only when needed; `CanCollide/CanTouch/CanQuery=false` for decoration.
- Raycasts: `RaycastParams` reused; `workspace:Raycast` budget per frame; spatial hash for proximity queries.

## Client budgets
- 30 FPS on low-end phone; 60 on mid. < 1500 draw-affecting instances in view.
- UI: pooled elements, avoid per-frame `Size` tweens on many labels.
- Sprites/particles: pool, cap, cull (see `roblox-pixel-sprite-rendering`, `game-juice-feedback`).
- Memory: Creator Hub Performance shows memory; target < 1 GB on 3-4 GB phones (mobile memory kills = crashes). Texture sizes <= 1024; atlas.
- `StreamingEnabled` for large maps.

## Profiling workflow
1. Open MicroProfiler (Ctrl+F6) in Studio/client; pause with Ctrl+P; look for tallest bars in `Heartbeat`, `RenderStepped`, `Replication`.
2. Use `debug.profilebegin/profileend` labels around your systems.
3. Developer Console (F9): Network, Memory, Script Performance, Server Stats.
4. Test with `Studio -> Test -> Clients and servers` and network emulation.
5. Check Creator Hub Performance: crash rate, memory, FPS, load time by device.

## Heuristics
- Move work from Heartbeat to events; lower tick rates for far entities.
- Replace `Tween` per entity with a single batched update.
- Avoid `wait()` (deprecated): use `task.wait`, `task.spawn`, `task.defer`.
- Debounce UI rebuilds; update labels only when values change.

## Perf budget table
| Item | Budget |
|---|---|
| Server frame gameplay | 4 ms |
| Remotes/s per player (in) | 20 |
| Snapshot size | < 1 KB |
| Active particles | 150 |
| Visible sprites | 100-150 |
| Join-to-playable (mid phone) | < 10 s |
