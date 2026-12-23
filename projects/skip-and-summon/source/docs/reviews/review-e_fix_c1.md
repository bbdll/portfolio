# Review e_fix_c1 · 2905ebd

Lune: `lune run tests/run` — 1040 assertions passed.

### P0

None.

### P1

- `common/server/Pipeline/TokenRules.luau:127`, `common/server/Services/SkipService.luau:294`, `common/server/Services/SkipService.luau:689`, `common/server/Services/SkipService.luau:315` — A claimed token is not safe across the policy yield. `onLockAngle` and AFK (`SkipService.luau:411`) call `PolicyGate.recheck`, which yields inside `GetPolicyInfoForPlayerAsync`, after `resolving` is set and before `commitClaim`. `dropExpired` clears any token older than 20s, including a resolving one, so `blockIssue` will then issue a new token and `holdBucket` replaces the reservation. `commitClaim` calls `releaseBucket` on every revalidate miss, including when the live token id is a newer one. That token stays in the air with no reserved slot, `unplace` can fill the bucket, and the catch is the 51st unplaced creature. The same miss returns `Expired`. `onLockAngle` passes that outcome to `deliver`, which maps `Expired` to `AntiCheat.flag` (`SkipService.luau:37`). Five flags in 10 minutes kick (`common/server/Config/AntiCheat.luau:11`). A late legal tap plus a slow policy call is enough; GDD §10.4 caches the policy result until a lookup fails and refreshes it on join and before a paid prompt. Fix: leave a `resolving` token in place until `revalidateClaim` or an explicit cancel. Store the hold under that token id and release it only when the id still matches. Read the last finished decision for the roll (pending and failed stay ineligible) instead of awaiting PolicyService between claim and commit. Do not flag an expiry that happens after a tap that was inside the TTL. Test: claim, advance past 20s, `issueToken`, then `commitClaim` the old id — the new hold is still 1 and `unplace` still refuses. Five of those expirations do not call `flag`.

- `common/server/Pipeline/ThrowDelivery.luau:30`, `common/server/Services/SkipService.luau:325` — Forced slow-mo never reaches the owner. `ThrowDelivery.owner` stores `slowMo` beside `wire`. `deliver` fires `outcome.wire` only, and `outcome.slowMo` has no reader. `Wire.throwResult` and `net/net.zap` `ThrowResultPayload` have no slow-mo field. Throw 3 is a Rare with 9 bounces, under the normal camera rules (chain ≥ 8, bounces ≥ 15, Legendary+), so the client cannot infer the assist flag (GDD §2.9). `tests/sim/Pipeline.luau:195` asserts `ThrowDelivery.owner`, which is not the payload `Net.ThrowResult.Fire` sends. Fix: add `slowMo: boolean` to the ThrowResult struct in `net/net.zap`, set it in `Wire.throwResult`, and assert that field on the table passed to `Fire`.

- `common/server/Pipeline/LiveLuck.luau:43` — Admin Golden Tide is stacked as a separate event multiplier. Event id 2 is `Events.byId[2]` (`luckMult` 3, `common/shared/Config/Events.luau:53`). `eventMultiplier` returns that 3 as `eventMult`. `Luck.boostMult` multiplies `eventMult` with `math.max(goldenTide, serverLuck)`. GDD §6.3 defines this event as ×3 server luck, and §5.6 keeps Golden Tide and Server Luck in one slot where the higher multiplier applies. Server Luck or the meter during the event becomes ×6 before potions. Blood Moon (id 1, ×1.5) is the §5.6 event row and stays on `eventMult`. Fix: pass the admin ×3 into that server/tide slot (`math.max` with the meter and Server Luck). Test event id 2 with `serverLuck` and `goldenTide` both set: boost is 3.

### P2

- `tests/data/CatchFlow.luau:145` — The save/unload/reload test does not unload anything. It nils a local and asserts nil, then calls `ProfileSchema.migrate` on the same table twice. The uid assert never sees a payload that left the live profile. Fix: encode the profile, drop every reference to the pre-save table, migrate a fresh table, and assert the uid there. Remove the `live = nil` assertion.

- `common/server/Pipeline/CatchToAquarium.luau:256` — `prepareForToken` sells, then returns `false, nil` when `held` still occupies the slot just freed. Callers ignore `_sale` and treat `false` as `BucketFull`, and `DataService.mutate` still commits the sale, so a refused token deletes a creature and pays coins. Fix: stage the sell and keep it only when `freeSlots(..., held) > 0` afterwards. Test a full bucket with `held = 1`: creature count and coins stay put, result is false.

- `common/server/Services/PolicyGate.luau:122` — `clear` nils the cache and leaves `running` and `waiters`. `running[player] = false` keeps the Player instance in the table. A lookup still inside `GetPolicyInfoForPlayerAsync` then wakes those waiters, which call policy again for a player who has left. Fix: on clear, fail the cache, `Fire` every waiter, and set `running[player] = nil` so a finished lookup cannot resume work for that player.

Verdict — changes requested. P0: 0. P1: 3. P2: 3.
