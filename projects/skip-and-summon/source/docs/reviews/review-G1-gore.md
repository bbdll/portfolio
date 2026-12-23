# Review G1 gore server · 4aea5a0..5b84d82

Diff-only against gore spec §§1, 2, 3, 6, 7. No P0. A grab, turn, or fend applies only to the player who caused it: `FendTap` is a nonce and `GoreHookDone` has no payload, so the client cannot pick a target, kind, or reward. Handler order is type, then rate (FendTap 6/s), then data ready, then state. Fend taps are scored with `os.clock` against `windowStart`. Coins go through `EconomyService.creditCoins` inside `DataService.mutate`, and the 6/hour counter is written in that same mutation (min 25, max 5,000). v1→v2 fills Gore defaults, sets `HookSeen` when throws ≥ 3 or the funnel step ≥ 13, keeps that on a second load, and rejects a bad `Gore` table or `Spooky` outside 0..1. New profiles stay `HookSeen = false`. Config numbers match the spec. The loop is 4 Hz; leave bumps `grabGen` and `windowGen` and disconnects the character listeners.

### P1

- `common/server/Services/GoreService.luau:467` — `onSplash` passes the splash into `fillQuery`, which stores it as `inSafe` (`:251`). A thrower standing on the dock, in the skip lane, the hub, or a plot is grabbed when the stone lands in murky water (0.35, or 0.60 in a Blood Moon phase). `GoreRules.hazardUser` (`GoreRules.luau:290`) uses the same rule, and `tests/sim/GoreRules.luau:81` locks it. §§2.3 and 4: those areas are safe, and the scripted beat is the only dock grab. Auto Skip already uses the feet and does block. Fix: set `inSafe` from `mem.here`, keep the splash as the zone test, and update `hazardUser` plus that test.
  Fixed in F_G1

- `common/server/Services/GoreService.luau:346` — the window delay and `onFend` (`:640`) keep grabbing and paying after a new throw token exists. The splash window starts once the previous token is cleared, and the next token can open once flight ends (`flightBaseSec` 0.6 plus 0.18s per bounce; turbo shortens it), which is inside the 1.8s window. §2.1. Fix: on token issue, abort a normal window to idle with no grab and no pay; hold a scripted window until the token closes, the same way `tryScripted` already waits.
  Fixed in F_G1

- `common/server/Services/GoreService.luau:264` — the 1500ms respawn is one `PivotTo` to `PlotLayout.spawn`. Velocity is left as-is, the root is never re-read against `dockRadius`, and a missing plot or character skips the move with no `CharacterAdded` retry. The timer itself does run when the client never ragdolls. §§3 and 6. Fix: zero linear and angular velocity, `PivotTo` the pad, and if the root is outside the pad or the character was missing, `PivotTo` again for this `grabGen`.
  Fixed in F_G1

### P2

- `common/server/Services/GoreService.luau:682` — the 6s idle delay stays armed after dismiss or place schedules the 2s delay, so a dismiss at 4.5s fires the beat at 6s. §4. Fix: bump a hook generation in `armDismiss` and `armPlace`, and ignore a stale idle callback.
  Fixed in F_G1

- `common/server/Services/GoreService.luau:388` — `HookSeen` is saved before `openWindow`, and `openWindow` returns immediately when `phase` is no longer idle. A yield on the profile lock lets a hazard window start, and the dock beat is then used up. Fix: set `HookSeen` only after the window actually opens; otherwise leave it false and retry.
  Fixed in F_G1

- `common/server/Pipeline/CatchToAquarium.luau:617` — the catch roll follows `flags.turns` only, while `GoreService.luau:668` also requires `flags.enabled`. With the master flag off, the payload still says `turned` and the reveal disagrees with `GoreEvent`. Fix: roll with `flags.enabled and flags.turns`.
  Fixed in F_G1

- `common/server/Services/GoreService.luau:276` — `phase` is cleared and `Fended` is sent even when `mutate` returns nil, so a failed save spends the reward. Fix: broadcast and leave the window only after the mutation returns; on nil, put `phase` back to `window` and retry.
  Fixed in F_G1

- `common/server/Services/GoreService.luau:717` — both collision-group calls swallow errors. A failed setup leaves Players colliding, so a ragdoll can fling someone else. §§3 and 6. Fix: warn and retry `CollisionGroupSetCollidable("Players", "Players", false)` until it sticks.
  Fixed in F_G1

P0: 0. P1: 3. P2: 5.
