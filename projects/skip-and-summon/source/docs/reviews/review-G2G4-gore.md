# Review G2+G4 gore client · 0a6607b..HEAD

Diff-only against gore spec §§1, 3, 5, 5.1 (commits 0985c6c, e433029). Verdict: CHANGES REQUESTED.

Ichor stays `#B44CFF` / `#E9A6FF` / `#3FE6D6`, Mild is teal, Blood Moon magenta is the spec `#FF4FC8`, rings are gold, eyes are `#FFE066`. None of those are red-dominant. Emitters, toys, rings, and the three gore lights are created once in `warm` and reused; the render step does not call `Instance.new`. `AssemblyLinearVelocity` and the BallSocket swap run only for `localGrab`. Clash lines hide when Flashes is off. `gorePunch` stays inside 0.35 studs and 4° for 150 ms, and both it and `beginTilt` return while `meterOn` is already set. Pieces are neon parts; emitters leave Texture unset.

### P0

- `common/client/Controllers/GoreController.luau:204` — `ragdoll` sets every Motor6D `Enabled = false`, including Neck, and never touches `RequiresNeck` (default true) or `BreakJointsOnDeath`. A default avatar dies, the engine breaks the joints, and the 1500 ms restore cannot put them back. §§1.3 and 3. Fix: set both flags false before the swap; on restore re-enable the motors, then destroy the sockets, then write the saved flags back.

  Fixed in F_G2: `common/client/Util/GorePlan.luau:584` (`ragdoll` keeps Root/RootJoint, writes both flags false, `restoreFlags` returns the saved values, `restoreOrder` is motors then sockets then flags). `GoreController.luau:293` writes the flags before `socketFor`; `clearSession` at `166` restores in that order.

### P1

- `common/client/Controllers/GoreController.luau:154` — `clearSession` writes `Enabled`, `LocalTransparencyModifier`, and `PlatformStand` with no `Parent` check, and only the local `CharacterRemoving` is connected (`:494`). A remote reset mid-pop errors the loop and skips the rest. The same path forces `GettingUp` and `PlatformStand = false`, so the pre-grab state is dropped. Fix: snapshot Motor6D.Enabled, PlatformStand, and Humanoid state; skip instances with `Parent == nil`; restore when that character is removed.

  Fixed in F_G2: `GoreController.luau:166` skips `Parent == nil` and writes the snapshotted motor, PlatformStand, and humanoid state. `GoreController.luau:613` restores when that character is removed for every player.
- `common/client/Controllers/GoreController.luau:262` — any Grab, including another player's, calls `restore` on the current session, and `:428` clears `windowOn`. A remote grab cancels the local ragdoll and hides the local fend button. §5.1 gives the local player priority. Fix: ignore a remote Grab while `session.localGrab` is on, and close the fend window only when `event.userId == localUser`.

  Fixed in F_G2: `GorePlan.luau:680` (`acceptGrab`). `GoreController.luau:542` ignores a remote Grab during a local session and closes the fend window only for the local user. `restore` clears `windowOn` only when the session was local.
- `common/client/Controllers/GoreController.luau:326` — motors snap off, `blendMs` and `settleMs` are never read, the root joint is loosened, and only the root gets `tossDir * 36`. The body can separate and is still moving at 1.2 s. §5. Fix: leave the root motor enabled, blend the limb motors across `blendMs`, and damp velocity to rest by `settleMs`.

  Fixed in F_G2: `GorePlan.luau:584` leaves the root motor on, holds limb motors across `blendMs`, and `settleScale` is 0 at `settleMs`. `GoreController.luau:314` (`stepRagdoll`) applies that velocity each frame.
- `common/client/Controllers/GoreVfx.luau:1295` — the true-form and prey bursts omit `own`, so `audienceScale` stays 1 and the 120-stud cull never runs for another plot. Fix: store local-vs-other on the form slot and pass it into both `burst` calls.

  Fixed in F_G2: `GoreVfx.luau:877` stores `slot.own`. Both bursts pass it (`1299`, `1308`). `AquariumController.luau:133` passes own-plot vs other.
- `common/client/Controllers/VfxController.luau:167` — `grant` measures only its own slots against 150. Gore `alive` and the summon/spark water count are invisible, so a reveal plus a gore burst goes past `liveCap`. Fix: subtract gore-alive and water-alive from the cap passed to `allocate`.

  Fixed in F_G2: `Vfx.luau:802` (`sharedCap`). `VfxController.luau:168` passes `liveCap` minus `GoreVfx.particleAlive()` and `waterAlive()`.
- `common/client/Controllers/GoreVfx.luau:1010` — eye lamps call `lightCount` with reduced motion only, so Flashes off still turns on two PointLights. §8. Fix: pass `flashesReduced()` as well, the way `burst` already does.

  Fixed in F_G2: `GorePlan.luau:688` (`eyeLights`). `GoreVfx.luau:982` passes reduced motion and `flashesReduced()`.
- `common/client/Controllers/GoreVfx.luau:1113` — in the hold, the murk disc stays at transparency 0.55 until respawn, past 2 s from the telegraph. §5. Fix: fade the disc and the ripple rings out by `Vfx.gore.decalFadeSec`.

  Fixed in F_G2: `GorePlan.markTransparency` reaches 1 at `decalFadeSec`. `GoreVfx.luau:1034` fades the disc and the ripple rings from the telegraph start, including the hold at `1099`.
- `common/client/Controllers/GoreVfx.luau:1311` — the true-form punch is planned with shake 60, so a slider under 50 is not halved. §5. Fix: pass `ClientStore.get().shake` into `GorePlan.punch`.

  Fixed in F_G2: `GoreVfx.luau:1315` passes `ClientStore.get().shake` into `GorePlan.punch`.

### P2

- `common/client/Controllers/GoreController.luau:241` — a hat pop hides the Handle only, so any other BasePart on the accessory stays visible. Fix: set `LocalTransparencyModifier` on every BasePart under the accessory and restore that same list.

  Fixed in F_G2: `GoreController.luau:348` hides every BasePart under the accessory. `clearSession` restores that same list.
- `common/client/Controllers/GoreVfx.luau:733` — `popToy` has no distance test, and jaws that already started (`:773`) stay up after the camera passes 120 studs. Fix: skip a remote pop past `cullStuds`, and hide jaws in `stepJaws` when the target is not local and the camera is past that distance.

  Fixed in F_G2: `GorePlan.remoteCulled`. `GoreVfx.luau:737` skips a remote pop past 120 studs. `GoreVfx.luau:1042` hides jaws that are already up once the camera passes that distance.
- `common/client/Controllers/SkipController.luau:487` — `setMetering` is true only in Power and Angle, so Flight still accepts gore camera, and turning the flag on leaves `goreAmp`, `goreFovAmp`, and `tiltPeak` running. §2.1 runs until the throw result is shown. Fix: hold the flag from the token through the result, and zero those three when it turns on.

  Fixed in F_G2: `MeterView.luau:198` (`goreBlocked`) is on from Power through Flight and off on Reveal. `SkipController.luau:487` holds that flag. `CameraPlan.luau:61` (`onMeter`) zeros `goreAmp`, `goreFovAmp`, and `tiltPeak` when the flag turns on. `CameraController.luau:170`.
- `common/client/Controllers/GoreVfx.luau:982` — the immunity highlight keeps its Adornee after the character is gone, and `stepForm` keeps stepping a destroyed model. Fix: clear the highlight when the adornee leaves, and release the form slot when the model is no longer in the world.

  Fixed in F_G2: `GoreVfx.luau:1327` clears the immunity highlight when its Adornee has no parent. `GoreVfx.luau:1220` releases the form slot when the model is no longer in the world.

P0: 1. P1: 8. P2: 4.
