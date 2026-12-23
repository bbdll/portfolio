# Icon and thumbnail shot list

Internal staging brief for a Studio agent, 15 Dec 2026. Concepts are GDD §9.2 (I1–I3, T1–T3). World coordinates and lighting names are `docs/STUDIO_TODO.md`. Do not upload, and do not spend Robux.

The map batches in STUDIO_TODO are not signed off. If `Workspace.Map` or `Lighting.Presets` is missing a part named below, stop that shot. Do not insert a free model. Do not use `HugeClearance` as a creature. Do not leave any preset except **Pebble Pond Clear** applied when you save.

## Rules for every shot

- Real in-game places and the real creature ids. Original meshes only.
- `Lighting.Technology = ShadowMap`. Apply the named preset, shoot, then apply **Pebble Pond Clear** again (`docs/STUDIO_TODO.md` Batch F).
- Hide CoreGui, the player list, the HUD and the Studio chrome. Crop to the viewport.
- No slot machine, roulette, coin rain, crate, egg, or the text "1 in".
- No key subject in the bottom 15% (the Home tile covers it). 1920×1080: keep subjects and text at y ≤ 918. 512×512: keep them at y ≤ 435.
- One idea, one text block. Font: Press Start 2P. Fill white. Stroke `#1A1423`, 8 px at 512 and 14 px at 1920.
- Text sits in the upper third, inset 32 px (512) or 72 px (1920) from the top and at least 48 px from the left and right.
- PNG, sRGB. Thumbnail file under 3 MB. File names go in `docs/growth/captures/` (create that folder when you shoot; it is not needed before).
- Each concept exports **both** sizes. Icons: the 512 square is the file we upload; the 1920×1080 is the master. Thumbnails: the 1920×1080 is the file we upload; the 512 square is a readability check (does the idea survive at icon size?). Do not upload the check file as the icon.
- Square crop is the center of the frame. Set `Camera.FieldOfView` as listed. `Camera.CFrame = CFrame.lookAt(position, target)`.
- Delete every `Thumb_*` part after the exports. Prefix staged parts `Thumb_` so they are easy to find.

Creature colors when the mesh has no mutation shader yet: Rainbow = a saturated cycling hue if the shader exists, otherwise stop and report the shot blocked. Shadow = black body, purple rim `(164, 93, 224)`. Do not fake Rainbow with a flat red.

## I1 — stone, four rings, an eye, ×12

Promise: a chain is happening. Icon. GDD text is the only overlay: `×12`.

| | |
|---|---|
| Where | `Workspace.Map.Hub`, Pebble Pond. Water top Y = 0. Throw is +Z |
| Light | `Lighting.Presets.PebblePond.Clear` (ClockTime 14, Brightness 2.5) |
| Stone | `Thumb_Stone` at `(0, 2.4, 54)`, size `(3, 1.2, 2)`, RGB 125, 132, 148, material variant `Stud_Studs` |
| Rings | `Thumb_Ring1..4`, white flat rings on the water, Y = 0.25, diameter 6, at Z = 36, 54, 72, 90, X = 0 |
| Eye | `Thumb_Eye` at `(0, 0.2, 90)`, sphere diameter 6 so the lower half is under the water, one gold iris RGB 242, 179, 61, dark pupil. Not a roster creature |
| Camera | `(14, 3, 20)` lookAt `(0, 2, 78)`. FOV 48 for the square, FOV 58 for the 16:9 master. The camera sits beside the near dock and looks down the skip, so the four rings stack into an arc and the eye sits at the far ring. If the eye falls in the bottom 15%, raise the lookAt Y to 4 and shoot again |
| Overlay | `×12` only, top-left |
| Check | At 64 px the eye, the stone and the ×12 still separate. Bottom band is water |
| Files | `icon-I1.png` 512×512, `icon-I1-1920.png` 1920×1080 |

## I2 — silhouette throw, Borealis Wyrm

Promise: a throw with something huge behind it. Icon. No text.

| | |
|---|---|
| Where | `Workspace.Map.GlacierMirror` (pivot +5000). Dock 5, local X = 7. `DockSpawn` at `(5007, 1.1, -6)`, facing +Z |
| Light | `Lighting.Presets.GlacierMirror.Clear` (ClockTime 20.5, Brightness 1.8). Aurora beams stay on (Y = 80, local Z 200–500) |
| Avatar | One default R15, no extra items, on that DockSpawn, right arm forward in a throw. Dark against the aurora. If the face is brightly lit, report it; do not invent a new preset |
| Creature | Borealis Wyrm, id 309, normal scale (not Huge), at `(5007, 14, 70)`, facing the camera. Body colors only from the aurora set: 94, 242, 176 / 138, 124, 255 / 79, 209, 197 |
| Camera | `(4984, 4.5, -12)` lookAt `(5007, 16, 72)`. FOV 30 square, FOV 42 master. The wyrm fills the center. The avatar is the left-edge silhouette and stays smaller than the wyrm. If the avatar blocks the wyrm, slide the camera to X = 4976 and shoot again |
| Overlay | None |
| Check | The wyrm is the subject and fills the center. The avatar reads as a thrower, not a second hero. Bottom 15% is ice or water |
| Files | `icon-I2.png`, `icon-I2-1920.png` |

The GDD line says "sunset". Use Glacier Clear, not a Pebble afternoon. The silhouette comes from the bright beams behind a darker body. That is the in-game night lake, and it matches the wyrm's home.

## I3 — tank, Rainbow Koi, Shadow Manta

Promise: the aquarium is the reward. Icon. No text.

| | |
|---|---|
| Where | Plot 5. Dock X = 7. Tank center `(7, 4.5, -28)`. Glass front Z = −24. `TankOrigin` `(7, 0.5, -28)` |
| Light | Pebble Pond Clear, Bloom Intensity 0.6 (already in that preset) |
| Creatures | Pondlight Koi id 107, Rainbow, at `(7, 3.5, -28)`. Moonveil Manta id 209, Shadow, at `(7, 6, -28)`. Both inside the 8-stud glass. Not Huge |
| Glint | `Thumb_Stone` at `(7, 10.5, -26)`, the same small stone mesh, plus a 0.4-stud white neon cube `Thumb_Glint` on it |
| Camera | `(7, 6.2, -13)` lookAt `(7, 6, -28)`. FOV 42 square, FOV 50 master. Frame includes the glass and the stone above it |
| Overlay | None |
| Check | Two creatures and the glass read at 64 px. Meadow behind stays quiet so the tank is the bright mass. This shot has more colors than I1; that is acceptable because the GDD asks for both creatures, and it is why I3 may lose |
| Files | `icon-I3.png`, `icon-I3-1920.png` |

## T1 — Chain 14 on Mistwood

Promise: the skill. Thumbnail. Overlay: `CHAIN 14!`

| | |
|---|---|
| Where | `Workspace.Map.MistwoodLake` (pivot +2500). Local axes match the hub |
| Light | `Lighting.Presets.MistwoodLake.Clear` (ClockTime 17.2, Brightness 1.6). Not the Fog preset. Fog would eat the far rings |
| Rings | 14 white Perfect rings, local X = 0, Y = 0.3, diameter 5. Local Z = `36 + (n - 1) * 10` for n = 1..14 (Z = 36 through 166) |
| Stone | `Thumb_Stone` at local `(0, 3, 96)`, world `(2500, 3, 96)` |
| Camera | `(2400, 24, 101)` lookAt `(2500, 4, 101)`. FOV 50. That is 100 studs off the lake on local −X, aimed at the middle ring. The rings span 130 studs along Z; at this distance and FOV they fit a 16:9 frame |
| Overlay | `CHAIN 14!` centered in the upper third |
| Check | All 14 rings visible. None in y > 918. The counter is readable on a phone thumbnail |
| Files | `thumb-T1.png` 1920×1080, `thumb-T1-512.png` center square |

## T2 — Mythic Willowisp, three docks

Promise: the clip moment. Thumbnail. Overlay: `MYTHIC!` and nothing else. No player name, no odds.

| | |
|---|---|
| Where | Pebble Pond shore. `ZoneBuoy_Shore` is at Z = 148 |
| Light | Pebble Pond Clear |
| Creature | Willowisp Serpent id 109, Mythic, normal scale, at `(0, 14, 148)`, rising out of a splash |
| Splash | One white ring `Thumb_Ring` at `(0, 0.3, 148)`, diameter 10 |
| Avatars | Three default R15s on Plot 3, 4 and 5 `DockSpawn` parts: X = −21, −7, 7, Y = 1.1, Z = −6, facing +Z, arms up. Do not move them off the docks |
| Camera | `(26, 11, 176)` lookAt `(0, 8, 40)`, FOV 40. This is past the far shore, looking back, so the serpent (Z = 148) is large and the three docks (Z = −6) are in the background. If an avatar is under about 40 px, set FOV to 48 and lookAt `(0, 6, 20)`. If an avatar falls in the bottom 15%, raise the camera to Y = 16. Do not move the avatars |
| Overlay | `MYTHIC!` upper third, like the server banner and without the "1 in …" tail |
| Files | `thumb-T2.png`, `thumb-T2-512.png` |

## T3 — friends at the tanks

Promise: collection and visits. Thumbnail. Overlay: `VISIT A GLOWING TANK`

| | |
|---|---|
| Where | Hub plots 3–6. Visit points are `(dockX, 1.1, -20)` |
| Light | Pebble Pond Clear |
| Friends | Three default avatars at VisitPoint on plots 4, 5 and 6 (dock X = −7, 7, 21) |
| Tanks | Plot 4: Huge Pondlight Koi (id 107, scale 2) so the body clears the roof hole (roof opens above Y = 8.5). Plot 5: Rainbow Pondlight Koi and Shadow Moonveil Manta (id 209). Plot 6: Golden Willowisp Serpent (id 109, gold material). Stop if any mesh is missing |
| Shells | Three original stud shells, `Thumb_Shell1..3`, on plot 5's front rim at about `(5.5, 8.2, -24.6)`, `(7, 8.2, -24.6)`, `(8.5, 8.2, -24.6)`. These are shot props. The Week 6 Shell trophy feature is not in the game yet. Delete them after export |
| Camera | `(0, 10, 12)` lookAt `(0, 6.5, -26)`, FOV 46. Shot from over the pond looking back at the houses, so plots 4–6 and the friends fill the frame and the bottom band is water |
| Overlay | `VISIT A GLOWING TANK` |
| Check | Friends and the Huge body sit above the bottom 15%. Signs may say "Aquarium"; do not add a fake player name |
| Files | `thumb-T3.png`, `thumb-T3-512.png` |

## A/B plan

Beta opens **Tue 29 Dec 2026** with title **Skip and Summon**, icon **I1**, and thumbnails **T1, T2, T3** together.

Thumbnail personalization is the built-in test (Creator Hub → the experience → Thumbnails → personalize). It needs 2–5 images at 1920×1080. Three is the set. Roblox splits impressions and shows per-image play-through on that page. That test is free.

Icons are one live file. There is no personalization slot to assume. Swap the icon only, on the schedule below. If the publish screen that week shows an icon experiment control, use that instead of a manual swap, and write down which control you used.

One variable per week. Title, icon and the thumbnail set never change in the same week.

| Order | Window | Change | Hold still | Read |
|---|---|---|---|---|
| 0 | Tue 29 Dec, before any swap | Record the baseline | Title, I1, T1–T3 | Play-through and <60 s bounce that day |
| 1 | 29 Dec → 5 Jan | Personalization across T1–T3 | Title and I1 | Per-thumbnail play-through |
| 2 | Next 7 days, only after I1 has 7 days and at least a few thousand Home impressions | Icon I2 replaces I1 | Title and the three thumbnails | I2 vs the I1 baseline |
| 3 | The next 7 days | Icon I3 replaces the winner of I1/I2 | Title and thumbnails | Same gate |
| 4 | After the icon winner has been live for 7 days | One title from the candidate list | Winning icon and thumbnails | Recheck `docs/naming.md` that morning |

Title order, if the pixel-card gate is met: C, then A, then B, then D. E (Skip a Pixel Stone) only if the other four are already live somewhere or have lost. If the pixel cards are not in the build, skip the title test and keep Skip and Summon.

Do not run an Ads Manager creative test from this plan. Credits cost Robux. See `docs/growth/launch-plan.md`.

### Pass or fail

From GDD §9.1. The first creative is the baseline recorded on 29 Dec.

| Metric | Pass | Fail |
|---|---|---|
| Play-through rate | Challenger is at least **+20%** versus that baseline | Below +20% after the sample |
| First-play bounce under 60 s | Stays **≤ 15%** (stretch ≤ 10%) | Play-through is up and bounce is over 15%. The creative loses even if more people click |
| Bounce 61–180 s | Stays **≤ 12%** | Over 12% on the new installs from that creative |

Sample: **7 days**, or several thousand impressions if that arrives sooner, whichever is later for an icon swap. Do not call a thumbnail winner on day one. One variable.

### Where to read it

| Number | Page |
|---|---|
| Play-through, impressions, Home / Recommended for You | Creator Analytics → **Home Recommendations** |
| Per-thumbnail split | Experience → **Thumbnails**, while personalization is on |
| Session length, under-60 s and 61–180 s buckets | Creator Analytics → **Engagement** |
| Onboarding drop before the first throw | Funnels, steps Spawned → PowerLocked → FirstThrow (GDD §9.3 steps 1–3), once those events are live |
| D1 of the people who entered on that creative | **Retention**, filter Home Recommendations, same dates |

Log every decision in the table below. Blank until the beta is open.

| Date | Asset | Impressions | Play-through | <60 s bounce | Decision |
|---|---|---|---|---|---|
| 29 Dec 2026 | I1 + T1–T3 baseline | | | | hold |
| | | | | | |

Later refreshes (not these six files): Blood Moon thumbnail on Sat 23 Jan 2027, then a new thumbnail whenever a lake ships (GDD §8.6). New brief each time. Shoot Blood Moon from the T2 camera with preset `Lighting.Presets.BloodMoon`, overlay `BLOOD MOON`, no gore, and restore Pebble Pond Clear before save.
