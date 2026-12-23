# Anime Pixel TD — Technical Architecture Spec & Review Checklist

Audience: code-writing AIs and PR reviewers. Normative words: **MUST** / **SHOULD** / **MAY**. All code is strict Luau (`--!strict`).

## 0. Core principles
1. **Server owns truth** (enemies, towers, damage, money, RNG, inventory). **Client owns presentation** (models, animations, VFX, UI, sound).
2. **Enemies are data, not instances, on the server.** Position is a pure function of `(pathId, spawnTime, speedHistory)`.
3. **Every remote is hostile input.** Validate, rate-limit, and never accept a value the server can compute itself.
4. **Persistence is session-locked, idempotent and saved before rewards are acknowledged.**

## 1. Server-authoritative gameplay
- **Pathing:** Each map has immutable waypoint arrays (`shared/Paths/<MapId>.luau`), precomputed into cumulative segment lengths. Enemy state: `{id, typeId, pathId, spawnT, progress, speed, hp, shield, statuses, alive}`. Advance with `progress += speed * dt`; no Humanoids, PathfindingService, physics or Touched.
- **Simulation loop:** One fixed-step loop per match (e.g. 20 Hz, `RunService.Heartbeat` accumulator), using struct-of-arrays / flat tables, no per-enemy `task.spawn`, no per-enemy connections. Use `os.clock()` for match time; never `tick()`.
- **Targeting:** Per tower per attack tick, scan enemies in range (squared distance, optionally spatial grid by path segment). Modes: `First` (max progress), `Last` (min progress), `Strongest` (max hp, tie→progress), `Closest` (min distance, tie→progress). Mode is an enum validated server-side. Respect camo/flying/range flags. Resolve ties deterministically (lowest id).
- **Damage:** Server computes hit, crit (server RNG), armor, status effects, kills, bounties, leaks. Projectiles are **visual only** unless a skill needs travel time (then model as server timers: `impactT = now + dist/projSpeed`).
- **Towers/units:** Server stores `{id, ownerUserId, defId, level, cellId, targetMode, cooldownT, spentCost}`. Placement uses a **grid/cell ID** (not client CFrame): server checks cell validity, occupancy, tower cap, unlock/ownership, cost, wave state.
- **Economy/waves:** Wave tables are data modules. Server alone spawns, grants income, charges upgrades/sells (sell refund formula server-side). All money mutations go through one `Economy.trySpend/grant` function (atomic check+mutate, no yields between).
- **Match lifecycle:** `Lobby → Loading → Running → Win/Lose → Rewards → Teleport back`; state machine on server; clients receive state via remotes/attributes on a single `MatchState` object.
- **Late joins / reconnects:** Client requests a full snapshot (towers, enemies' spawn data, statuses, wave). Never rely on having seen every past event.

## 2. Performance with hundreds of enemies
- **No server Parts/Humanoids per enemy.** If a collider is unavoidable, use a minimal anchored part, `CanCollide=false`, `CanTouch=false`, `CanQuery=false`. Humanoids are the main cost in most TD post-mortems.
- **Deterministic client rendering** (the standard DevForum approach): server sends *spawn events* `(enemyId, typeId, pathId, spawnTime(serverClock), speedMul)` and *change events* (slow/stun/speed change with timestamp, death, leak). Client derives position: `pos = path:at(distanceTravelled(spawnT, speedChanges, now))`. No per-frame position replication.
- **Clock sync:** Use `workspace:GetServerTimeNow()` for all timestamps. Speed changes are piecewise-linear segments so the client integrates exactly. Server periodically (1–2 s) broadcasts a compact **correction** `(id, progress)` for drift/anything non-deterministic.
- **Replication format:** Use the `buffer` library (or a codegen lib, §7). Typical sizes: u16 id, u8 type, u8 path, f32/u32 time, u8 flags. Batch events per frame into one buffer. Keep each unreliable payload **under ~900 bytes** (Roblox docs; larger payloads are dropped). Buffers are compressed in transit, so judge by content, not `buffer.len`.
- **Reliable vs unreliable:** `RemoteEvent` (reliable, ordered) for anything that must arrive: spawn, death, speed change, placement results, wave state, currency. `UnreliableRemoteEvent` only for loss-tolerant, superseded data: periodic progress corrections, cosmetic hit effects, projectile visuals. Never put state transitions on unreliable remotes.
- **Tick rates:** Simulation 20 Hz (30 max); correction broadcasts 0.5–1 Hz; cosmetic batches at ≤20 Hz. Client renders at frame rate via `RunService.RenderStepped`/`PreRender` from the derived function.
- **Client rendering:** One pooled model per live enemy, **object pooling** per `typeId` (reuse, don't `Destroy`). Pixel-art sprites: prefer `BillboardGui`/`SurfaceGui` or a single textured part with `ImageLabel` spritesheet frames flipped on a timer, not rigs. Bulk-move with `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)` (or `FireCFrameChanged` off where possible). Cull/skip animation for off-screen or far enemies (LOD: frame-rate-limited sprite animation at distance, no VFX), cap particle counts, cap damage-number spawns.
- **Visual-only hits:** Server sends aggregated hit events (tower, target, damage tier); client spawns effects locally and may drop them under load.
- **StreamingEnabled:** MAY be `false` for the small match place (map is bounded; simplifies rendering). In lobby (large hub) use `true` with `ModelStreamingMode.Persistent` for the TD board. Enemy state is not instance-based, so streaming never hides enemies.
- **Budget targets:** 300+ enemies at 60 FPS mid-tier mobile; server heartbeat <4 ms at 400 enemies/12 towers-per-player; outbound <10 KB/s per client steady-state. Profile with MicroProfiler and the Developer Console (Network/Memory tabs).

## 3. Anti-exploit
- **Remote contract (every handler):** (1) `typeof`/`type` checks incl. `NaN`/`inf` via `n ~= n`/`math.huge`; reject unexpected tables/extra fields; strings length-bounded; enums whitelisted. (2) Rate limit per player per remote (token bucket). (3) Player state check (in a match, profile loaded, not mid-teleport). (4) Ownership (the tower is theirs) / cost / unlock / cooldown / placement checks. (5) Sanity bounds (level ≤ max, count ≤ cap). (6) Act on server-computed values only. A codegen lib's built-in validation (Zap/Blink) covers (1) but **not** (2)–(6).
- **Never trust the client for:** damage, position, money, cooldowns, target selection results, drop rolls, timestamps, or "I won". Clients send *intents* (`PlaceTower(defId, cellId)`, `Upgrade(towerId)`, `SetTargetMode(towerId, mode)`).
- **`RemoteFunction`:** Avoid client→server `InvokeServer`; never `InvokeClient` (a malicious client can yield forever). Use events + acks.
- **Gacha:** Roll on server only, using `Random.new()` seeded per roll (or a per-server `Random` created once; never `math.randomseed(os.time())`). Rates are server data; show odds in UI (platform policy requires odds disclosure for paid random items). **Pity counters live in the profile**, incremented and reset in the same synchronous block as the currency deduction and item grant. Outcome is logged, then replicated; the client animation is cosmetic and receives the result **before** the animation.
- **Atomicity:** Deduct → roll → grant → update pity inside a single non-yielding function; abort without side effects if profile inactive. Per-player `busy` lock to prevent double-fire.
- **Inventory:** Item instances have server-generated unique IDs; caps on inventory size; trades (if any) via server-side escrow, not client-passed items.
- **Telemetry:** Log suspicious deviations (rate-limit hits, impossible placements) with userId; auto-kick on repeated violations. Never expose secrets/ModuleScripts with logic in `ReplicatedStorage` that must stay secret (anything in `ReplicatedStorage` is client-readable).

## 4. Data: ProfileStore (loleris / MadStudio)
- Use **ProfileStore** (the successor to ProfileService): `ProfileStore.New(name, template)` → `store:StartSessionAsync(key, {Cancel = function() return player.Parent ~= Players end})`. It session-locks a key: another server asking for it triggers a final save and handoff by the current owner. Key: `"Player_"..UserId`.
- **Load flow:** `StartSessionAsync` → if nil, kick with a retry message → `profile:AddUserId(userId)` (GDPR) → `profile:Reconcile()` → run migrations → if `player.Parent == nil` then `profile:EndSession()` → store in `Profiles[player]` → connect `profile.OnSessionEnd` (kick player: session was stolen/ended) → mark player "data ready" → only then allow gameplay remotes.
- **Release:** `PlayerRemoving` → `profile:EndSession()` (final save; ProfileStore also handles shutdown saves internally, still handle players present at `game:BindToClose`, i.e. ensure no custom logic mutates data after the final save). Never use `{Steal = true}` outside debugging.
- **Auto-save:** Built in (~every 5 min); do not add manual save loops. Use `profile.OnAfterSave` only for metrics. Save explicitly-critical moments (purchase, big gacha) by keeping data consistent and letting autosave/EndSession run; for receipts see §5.
- **Template & versioning:** `Data = {Version = 1, Currency = {...}, Inventory = {...}, Pity = {...}, Purchases = {...}, Settings = {...}}`. Reconcile adds missing keys only; **renames/restructures need a `Version`-based migration chain** (`migrations[n]: (data)->()`) run immediately after load, idempotent, tested with fixtures. Never delete/rename fields without a migration.
- **Data shape:** Store IDs and counts, not instances; serializable only (no mixed tables/ NaN / Vector3). Keep under the 4 MB key limit (practically <100 KB); cap inventory growth.
- **Dupe prevention:** One active session per key; do **not** carry items in `TeleportData`; match place reads from profile, writes results to profile, and the lobby re-reads after returning (session handoff does this). Rewards are granted **once** per match using a `matchId` stored in the profile (`Profile.Data.RewardedMatches[matchId]`, pruned to last N).
- **Budgets:** DataStore request limits scale with player count (60 + 10×players/min per type). ProfileStore uses ~1 UpdateAsync per session start/save; avoid extra `GetAsync` calls, never poll other players' profiles in loops, use `ProfileStore:MessageAsync` for cross-server grants (gifts, admin) and `Profile:MessageHandler()`, and `ProfileStore.OnCriticalToggle` to show an outage notice. Use `store.Mock` in Studio without API access.
- **Rule:** Only one module (`DataService`) touches `Profile.Data`; others call typed functions. Never hand the raw table to the client; send projections.

## 5. MarketplaceService.ProcessReceipt
- Set `MarketplaceService.ProcessReceipt` **once**, in one server script, at startup (setting twice overrides silently).
- Handler: look up player by `receiptInfo.PlayerId` → if absent or profile not loaded/active → `return NotProcessedYet` (Roblox redelivers on rejoin/next purchase) → if `profile.Data.Purchases[tostring(receiptInfo.PurchaseId)]` exists → `return PurchaseGranted` (idempotent) → look up product handler by `ProductId`; unknown → `NotProcessedYet` + log → `pcall` grant (mutate currency/items **and** record PurchaseId in the same synchronous block) → if error/rollback → `NotProcessedYet` → **only then ensure persistence** (rely on session save; for premium-currency products prefer waiting for `OnAfterSave` or a forced save before returning `PurchaseGranted`) → `return PurchaseGranted`.
- Purchase history capped (e.g. last 200–500 IDs, ordered ring) to bound profile size; the ProfileStore session lock prevents cross-server double-grants.
- **Developer products** = consumables (gems, summon tickets, boosts). **Gamepasses** = permanent entitlements (2x speed, extra slots); check via `MarketplaceService:UserOwnsGamePassAsync` on join (pcall, cache in profile/server session) and handle `PromptGamePassPurchaseFinished` to grant live. Never trust a client "I bought it" remote.
- Prices/product IDs in a shared config table; no purchase prompts spamming; show a pending state while server confirms.

## 6. Matchmaking & teleports
- **Places:** `Lobby` (hub, queue, shop, gacha, inventory) and `Match` (single map TD session, 1–4 players). Both use the same ProfileStore name/key schema (shared module).
- **Queue:** Lobby servers add players/parties to a `MemoryStoreService` queue or sorted map (`AddAsync(item, ttl, priority)`); a worker loop `ReadAsync(count, allOrNothing, waitTimeout)` → build match → `RemoveAsync(readId)` **only after** teleport was issued/accepted (items otherwise reappear after the invisibility timeout). TTL on all items; handle cancel (player leaves).
- **Teleport:** `TeleportService:TeleportAsync(matchPlaceId, players, options)`, `options.ReservedServerId` = server-generated GUID (or `ReserveServer`), wrapped in `pcall` with exponential backoff. Listen to `TeleportService.TeleportInitFailed` and the `TeleportAsync` result; on failure, re-queue the party / return to lobby with a message. Guard double-teleports with a per-player `teleporting` flag.
- **Party/match data:** `TeleportData` is client-visible/spoofable → use only for non-sensitive hints (e.g. `matchId`, UI preference). The authoritative match config (mapId, difficulty, party member userIds, loadout snapshot) is written server-side to MemoryStore (key `match:<matchId>`, TTL ~1 h) before teleport; the match server reads it and **verifies each joining player's userId is on the roster**.
- **Session-lock handoff:** Lobby calls `profile:EndSession()` when the teleport is initiated successfully (or on PlayerRemoving); match place `StartSessionAsync` waits for the handoff (the request triggers a save from the previous owner). Do not mutate data between teleport request and departure; block data-changing remotes while `teleporting`.
- **Match end:** Match server writes rewards (once, matchId-guarded), ends sessions, teleports players back to the lobby (retry/backoff; fallback: kick with message; data is already saved). Reserved servers shut down when empty.

## 7. Rojo layout, tooling, libraries
```
repo/
  rokit.toml            # rojo, wally, selene, stylua, luau-lsp (Rokit toolchain)
  wally.toml            # [dependencies] / [server-dependencies]
  selene.toml  stylua.toml  .luaurc  (strict mode, aliases)
  Packages/ ServerPackages/   # wally install output (git-ignored)
  common/
    shared/   # Config, Types, Paths, Defs (towers/enemies/waves), Net schema, math
    server/   # services shared by both places: DataService, Economy, Receipts
    client/   # shared UI kit, input
  places/
    lobby/
      default.project.json
      server/  client/  shared/    # Matchmaking, Gacha UI, Shop
    match/
      default.project.json
      server/  client/  shared/    # Simulation, Targeting, EnemyRenderer, Waves
```
```jsonc
// places/match/default.project.json  (lobby is the same with its own name/port/placeId)
{
  "name": "AnimePixelTD-Match",
  "servePort": 34873,
  "servePlaceIds": [0],            // replace with match placeId
  "globIgnorePaths": ["**/*.spec.luau"],
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": { "Shared": { "$path": "../../common/shared" }, "MatchShared": { "$path": "shared" }, "Packages": { "$path": "../../Packages" } },
    "ServerScriptService": { "Common": { "$path": "../../common/server" }, "Server": { "$path": "server" }, "ServerPackages": { "$path": "../../ServerPackages" } },
    "StarterPlayer": { "StarterPlayerScripts": { "Client": { "$path": "client" } } },
    "Workspace": { "$className": "Workspace", "$properties": { "StreamingEnabled": false } }
  }
}
```
- Each place has its own project file with distinct `servePort`/`servePlaceIds`; shared code is mapped from `common/` (pull in once per project; never copy). Build both: `rojo build places/lobby -o build/lobby.rbxl`. Publish with Open Cloud / CI. Keep map art in the place file (Rojo-managed scripts, Studio-managed art) or in `.rbxm` models.
- **Libraries (via Wally):** ProfileStore (single ModuleScript, vendor or Wally); a **codegen/buffer networking lib**: Zap (red-blox) or Blink (1Axen) preferred — schema IDL → typed, validated, bit-packed buffer code; ByteNet is a runtime alternative. Cleanup: Janitor or Trove. Optional: Signal lib, Promise (evaera), Fusion/React-Lua for UI, TestEZ/Jest-Lua for tests. Don't mix two networking libs.
- **Luau rules:** `--!strict` everywhere; exported `type`s in `shared/Types.luau`; no `any` without a comment; `--!native` / `@native` only on proven hot loops (targeting, path sampling) after profiling; no `wait()`/`spawn()`/`delay()` (use `task`); no global state; services are modules with `init/start` order; selene + stylua + `luau-lsp analyze` in CI.

## Sources
- ProfileStore docs/API: https://madstudioroblox.github.io/ProfileStore/ · https://github.com/MadStudioRoblox/ProfileStore/blob/main/docs/api.md · https://madstudioroblox.github.io/ProfileStore/datause/
- UnreliableRemoteEvent: https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent · announcement https://devforum.roblox.com/t/introducing-unreliableremoteevents/2724155 · remotes guide https://create.roblox.com/docs/scripting/events/remote
- ProcessReceipt: https://create.roblox.com/docs/reference/engine/classes/MarketplaceService/ProcessReceipt · https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing · https://create.roblox.com/docs/production/monetization/developer-products
- Teleporting: https://create.roblox.com/docs/projects/teleport · https://create.roblox.com/docs/projects/teleport-private-servers · https://create.roblox.com/docs/reference/engine/classes/TeleportOptions
- MemoryStore queue: https://create.roblox.com/docs/cloud-services/memory-stores/queue · https://devforum.roblox.com/t/matchmaking-how-to-use-memorystorequeue/1515961
- TD client rendering (DevForum): https://devforum.roblox.com/t/how-to-start-on-client-rendering-for-a-tower-defense/3008166 · https://devforum.roblox.com/t/what-would-be-the-best-way-to-handle-enemies-in-a-tower-defense-game/1517403 · https://devforum.roblox.com/t/tower-defense-game-has-high-recv-network-traffic-performance-issue/2517970 · https://devforum.roblox.com/t/how-do-i-replicate-enemy-movement-on-client-tower-defense/3806096
- Networking libs: https://github.com/red-blox/zap · https://github.com/1Axen/blink · https://github.com/ffrostfall/ByteNet
- Rojo: https://rojo.space/docs/v7/project-format/ · https://devforum.roblox.com/t/best-rojo-use-for-multi-placed-game/684187 · https://kalo.gg/courses/rojo/mastery/several-places

---

# Code Review Checklist (apply to every PR)

### Authority & gameplay
- [ ] No gameplay-relevant value (damage, money, position, cooldown, hit result) is read from a client message.
- [ ] Enemies have no server Instances/Humanoids; state lives in plain tables; no per-enemy threads/connections.
- [ ] Movement is `progress = f(time, speed segments)` on a precomputed path; targeting modes First/Last/Strongest/Closest deterministic with tie-breaks.
- [ ] Placement validated by cell ID, occupancy, ownership, cap, cost, game state; costs deducted in the same non-yielding block as the effect.
- [ ] Late-join snapshot path exists and was tested.

### Networking & performance
- [ ] Remotes defined in one schema (Zap/Blink/ByteNet); no ad-hoc `RemoteEvent` creation.
- [ ] State transitions use reliable events; `UnreliableRemoteEvent` only for droppable/superseded data; payloads <~900 B.
- [ ] Events batched per tick; no per-enemy per-frame replication; timestamps use `GetServerTimeNow()`.
- [ ] Client uses pooled models, no `Destroy` churn, LOD/culling for animation and VFX, particle/damage-number caps.
- [ ] No `wait`/`spawn`/`delay`, no unbounded tables/connection leaks (Janitor/Trove used); heartbeat cost measured (MicroProfiler) for large-wave changes.

### Anti-exploit
- [ ] Each remote handler: type/NaN/range checks, enum whitelist, length-bounded strings, rate limit, state check, ownership check.
- [ ] No `InvokeClient`; no client→server `RemoteFunction` that can yield indefinitely.
- [ ] Gacha rolls server-side with proper RNG; pity in profile and updated atomically with cost and grant; odds displayed; per-player busy lock.
- [ ] No secrets or authoritative logic in `ReplicatedStorage`.
- [ ] Suspicious behavior logged with userId.

### Data (ProfileStore)
- [ ] `StartSessionAsync` used with `Cancel`; nil result handled (kick); `Steal` not used.
- [ ] `EndSession` on PlayerRemoving; `OnSessionEnd` kicks the player; no data access when profile inactive.
- [ ] Template updated and `Reconcile` called; schema change ⇒ `Version` bump + idempotent migration + test.
- [ ] Only DataService mutates `Profile.Data`; only serializable values saved; size growth bounded.
- [ ] No extra DataStore reads/writes in loops; `AddUserId` called; Mock store in Studio.
- [ ] Rewards idempotent via `matchId`; nothing of value passes through TeleportData.

### Monetization
- [ ] `ProcessReceipt` assigned exactly once; returns `NotProcessedYet` on missing player/profile, unknown product, or any error.
- [ ] PurchaseId recorded with the grant in the same synchronous block; duplicate IDs return `PurchaseGranted` without re-granting; history capped.
- [ ] Gamepass ownership verified server-side (pcall, cached); products vs passes used correctly.

### Teleport & matchmaking
- [ ] TeleportAsync in pcall with backoff; `TeleportInitFailed` handled (requeue/return to lobby); double-teleport guard.
- [ ] Match config stored server-side (MemoryStore, TTL); match server verifies roster; TeleportData treated as untrusted hints.
- [ ] MemoryStore queue items removed after successful handling; TTLs set; cancellation handled; request budgets considered.
- [ ] Data-changing remotes blocked during teleport; session handoff verified in two-place test.

### Project & code quality
- [ ] `--!strict`, no unexplained `any`, types exported from shared; stylua, selene, luau-lsp analyze pass.
- [ ] Shared code only in `common/`; each place project builds with `rojo build`; no copied modules; Wally lockfile updated.
- [ ] Unit tests for pure logic (path sampling, targeting, economy, migrations, receipt handler with fake profiles).
- [ ] No new `@native`/micro-optimizations without a profile; public functions documented with one-line contracts.
