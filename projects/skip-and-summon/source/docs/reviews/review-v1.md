# Review v1 · 018cd84~1..018cd84

Lune: `lune run tests/run` — 3167 assertions passed. `tests/sim/Vfx.luau` covers the pure tables. It does not cover the cases below.

### P0

None. This diff is client juice. Rolls, currency, and receipts are unchanged. No new remotes.

### P1

- `common/client/Controllers/VfxController.luau:118` — `grant` keeps `result.slots` and drops `result.evicted`. A reveal (priority 5) evicts live bounce and remote slots in the ledger, then `Emit`s on top. Nothing calls `ParticleEmitter:Clear`, so those particles stay on screen. GDD §14.9 and the reveal ref cap live particles at 150 (72 on the low tier). The low tier fills on a long chain, which is the tier `qualityTier` actually selects (next finding). Fix: store the slot id on the host. When `evicted` lists that id, `:Clear()` the emitter and set `busy = false` before the new burst. Test: a full bounce ledger plus a reveal grant leaves the emitted count equal to `live`, and the evicted host is idle.

- `common/shared/Config/Vfx.luau:575` — `qualityTier` treats `Stats:GetTotalMemoryUsageMb` as device RAM. That API is the session's current usage. `VfxController.luau:104` reads it once in `init`, while usage is still low. Any reading in `(0, 2048)` forces `"low"` even at graphics level 10: 72 particles, 6 rings, light off. A mid phone never gets the full reveal. Fix: select the tier from `SavedQualityLevel` only (Automatic → full, levels 1–5 → low). Read it again when the setting changes. Delete the tests that expect 1024 MB, or level 21 with 512 MB, to be low.

- `common/client/Controllers/CameraController.luau:97` — `pushStart` is the splash, and `:282` holds the full dolly until the card closes. The ref pushes Sine InOut from rise to card and is back to neutral when actions go live (Rare 200 ms inside a 360 ms rise-to-card; Secret 420 ms inside 1020 ms). `:282` also ignores `ReducedMotionEnabled` (shake at `:287` honors it). `:260` enters the front rig only when `useSlow` is already on, and `:272` applies `hugeFrame` only inside `frame`, so a Huge Common–Epic, or any catch with Clip Camera off, stays on the dock at 1×. Fix: start the push at `riseMs`, ease it across `pushMs`, and ease it back to 0 by `actionsMs`. `skipMotion` zeroes the dolly. With reduced motion, push and huge scale stay 0 / 1. `revealFront` uses the front rig without `useSlow`. Test: Secret push is 0 at t = 0 and at `actionsMs`, and peaks at 1.2 during the rise.

- `common/client/Controllers/RevealController.luau:149` — Tap-anywhere skip is `SkipIntro` (`MeterView.intent` while the intro is playing). That branch only clears `introUntil`. `VfxController.settle` (`:478`) runs from the outside-tap branch (`:277`) and from the end clock. `settle` hides the beam and unducks, and it leaves emitters, rings, the bubble/jingle `Sound`, and the `task.delay` at `VfxController.luau:181` running. A skip during a Secret keeps the column, shake, and ducked music until 6 s. The ref says a skip clears particles and trails, stops transient sounds, and restores the camera and music. Fix: `SkipIntro` calls `settle`. `settle` bumps a token, `:Clear()`s every emitter, deactivates rings, stops non-looping cues, and the delayed host release no-ops when the token changed.

- `common/client/Controllers/VfxController.luau:474` — `setOwnMoment(true)` runs when the reveal starts. `AnnouncementService` sends the catcher's own Global/Secret banner with `FireAll` during the flight, after the name filter. `remoteMoment` (`:497`) then pings, because `ownMoment` and `revealFront` are still false. The ref's 0.05-stud ping is for other players, and it is skipped for your own catch. Fix: set the flag in `SkipController.onResult` when the catch tier is Mythic or Secret, before `StoneRenderer.play`. `ping` returns while a local throw is active. Drop it when that banner's hold ends.

- `common/client/Util/AudioPlan.luau:36` — `SoundController.cue` plays through `AudioPlan.group`. The UI bus is only click, ting, tingFifth, chaching, and buzz. `Vfx.cues` marks horn, gong, coin, claim, index, and unlock as UI, and `remoteMoment` plays horn (Legendary / kind `Rare`) and gong (Global / Secret). With the placeholder ids filled in, UI 0 still plays banners and SFX 0 mutes them. GDD §12: banners on the UI bus, separate from SFX. Fix: `AudioPlan.group` returns the UI group for those names. Test: `AudioPlan.group("horn")` and `AudioPlan.group("gong")` are UI.

### P2

- `common/client/Controllers/SkipController.luau:425` — `throwsDone <= 1` is the first-catch flag. Throw 1 is stored as 1 once `StateDelta` lands, so a late delta on throw 2 still takes the 2000 ms Uncommon hold (GDD §1). Fix: latch `throwsDone == 0` at power lock, before the replicated increment. Test: a reveal with `throwsDone == 1` uses 1200 ms.

- `common/client/Controllers/VfxController.luau:700` — The Secret edge wipe lasts a hardcoded 420 ms. The swirl ring scales and does not yaw (ref: ≤ ¼ turn over 380 ms). `SoundController.luau:136` sets music `Volume` to the duck gain or 1 immediately (ref: 60 ms attack, 220 ms release). Fix: put the wipe length on the Secret row, spin the reserved swirl ring by at most 90°, and tween the music track.

- `common/client/Controllers/VfxController.luau:878` — `RevealRim` is parented to the 0.4-stud invisible column part, so the tier outline is a speck at the splash. Fix: adornee a flat disc the size of the swirl, outline only, same show window as the column (rise through card + 100 ms).

- `tests/sim/Vfx.luau:227` — `pushDistance(..., 0, ...)` is asserted as the splash, and the 2048 MB cases lock the low tier. No test covers `SkipIntro`, emitter clear on eviction, or `AudioPlan.group("gong")`. Fix: replace those asserts with the cases in the findings above.

Verdict — changes requested. P0: 0. P1: 6. P2: 4.
