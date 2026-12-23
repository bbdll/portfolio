# Server throw review · c11a3d3

All 749 Lune assertions passed. StyLua and Selene passed on the changed files. Service timing and policy findings below come from the committed call paths.

### P0

- `common/server/Services/SkipService.luau:329` — AFK resolution uses cached paid-luck eligibility. A previously eligible player can keep receiving paid potion odds after a restriction. Concurrent lookups can also overwrite a newer restriction with an older success at `common/server/Services/PolicyGate.luau:42`. Use one policy refresh per player at a time, fail closed while pending or failed, and require its decision on every throw path.
- `common/server/Services/DataService.luau:349` — A callback error releases the lock but preserves partial writes. With auto-place enabled, an unknown mutation on a placed creature can throw during income comparison after the new uid and index are written. Throw counters stay unchanged and the token stays resolving. Stage the catch and placement before committing, and release the claimed token on every failure. Test that a failed placement leaves the entire profile unchanged.

### P1

- `common/server/Pipeline/CatchToAquarium.luau:488` — Token issue checks capacity but reserves no slot. Removing a tank creature before resolution can fill the bucket, and the catch then becomes the 51st unplaced creature. Reserve one slot for the live token under the profile lock and release it on commit, expiry or cancellation.
- `common/server/Services/SkipService.luau:565` — Even a stale token starts a yielding policy lookup before token validation. A valid tap can lose to the AFK timer while waiting, or commit with `nextRewardAt` already in the past. Claim the token under lock at tap arrival, refresh policy outside the lock, then revalidate the claim and start the flight clock at commit. Stamp token issue under lock as well.
- `common/server/Pipeline/CatchToAquarium.luau:273` — A stale but schema-valid `NextUid` overwrites an owned creature. Allocate an unused uid within the u32 wire range under lock, or reject the catch before changing the profile.
- `common/server/Pipeline/CatchToAquarium.luau:380` — A full-bucket tank swap can sell an unrelated Common even when the displaced creature is locked. The swap itself frees the incoming creature’s bucket slot. Apply any replacement-sale rule only to the eligible displaced uid and test that other inventory survives.
- `common/server/Services/SkipService.luau:145` — Live rolls omit Golden Tide, Server Luck, friend, group and event multipliers. Even an active Blood Moon passed to the roll changes its pool without applying its ×1.5 luck. Supply the authoritative boost inputs to `Luck.finalLuck` and gate Server Luck per thrower.
- `common/server/Pipeline/CatchToAquarium.luau:448` — The rarity calculation drops event context. An event-only species or Blood mutation has zero probability in the ordinary pool, so its reveal and leaderboard score become zero. Price those outcomes against their originating event pool at base luck and add an event-catch fixture.
- `common/server/Services/SkipService.luau:639` — First placement moves the creature but leaves onboarding at step 4 and awards no 150-coin Welcome Splash. Commit the placement, first-placement milestone and one-time grant together. Verify a repeated placement cannot pay twice.
- `common/server/Services/SkipService.luau:182` — The reward clock ignores the saved Skip Speed selection. A Turbo owner selecting 1× still receives a 2.5× clock. Resolve speed from the setting, throw-count unlock and current entitlement for both manual and automatic throws.
- `common/server/Services/SkipService.luau:660` — Equip and TravelLake do nothing for valid requests. Their guard also ends when the token clears, before the flight ends. Put ownership and flight checks in the handlers that perform the changes, including the interval before `nextRewardAt`.

### P2

- `common/server/Services/SkipService.luau:251` — Throw 3 computes forced slow motion, then drops the flag from the owner result. A nine-bounce Rare can miss every normal camera trigger. Carry the authoritative trigger to the owner and assert it on the delivered result.
- `common/server/Pipeline/Runner.luau:63` — The runner checks stage names but always calls the same four modules. Resolve each stage from its configured name and test that replacing a stage changes which implementation runs.
- `common/server/Services/RemoteIngress.luau:54` — Each rejected request can generate a warning, and departed players retain rate-limit buckets. Aggregate repeated warnings and connect `RateLimiter.clear` to player removal.
- `common/server/Services/RemoteIngress.luau:405` — A failed trade-policy refresh drops declines as well as accepts, leaving the sender’s creature reserved until timeout. Dispatch declines to the reservation-release handler and gate acceptance on policy.
- `tests/sim/Pipeline.luau:78` — Comparing the same implementation twice cannot detect reordered RNG draws. Pin an expected draw sequence and mutation IDs. At `tests/data/CatchFlow.luau:139`, exercise save, unload and reload before asserting ownership of the revealed uid.

**Verdict — changes requested.**
