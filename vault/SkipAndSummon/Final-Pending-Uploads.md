# Skip and Summon upload queue

## Three requested sound replacements

| Config key | What to listen for | Status |
|---|---|---|
| `whoosh` | Short, soft stone pass. Check the menu transition too. | Pending Studio or upload · ID 0, silent |
| `bedMistwood` | Dark water and air under Plinkwillow Lake. Loop without a seam. | Pending Studio or upload · ID 0, silent |
| `bedGlacier` | Quiet cliff wind under Blinkfrost Lake. Check the loop against the music. | Pending Studio or upload · ID 0, silent |

All three sections in `repo/docs/audio-candidates.md` say “needs listening”. Neither the notes nor the repo establish a verified match. Audition and clear the license, confirm the experience can play the asset, then set the ID in `common/shared/Config/Audio.luau`. Check Music, SFX and UI sliders and a lake change with Studio Output open.

The current table has 38 cues, 16 populated. The separate sound backlog also leaves these 19 keys silent — `ting`, `tingFifth`, `horn`, `gong`, `buzz`, `drum`, `spotBird`, `spotOwl`, `spotCliff`, `stemDrum`, `stemOffbeat`, `harmonyTide`, `washWind`, `GoreChomp`, `GoreSquelch`, `GoreBubbles`, `RippleTelegraph`, `RippleSplash`, `TurnSting`. The 79-cue Sound Bible is a production plan. Existing IDs still need playback checks. `common/client/Controllers/SoundController.luau` skips unavailable IDs before playback. `tests/sim/Release.luau` checks the three requested keys.

## 51 world models

Every file below exists under `repo/art/models/world/`. All 51 keys occur in `places/main/world/Map.rbxm`. Each uses its built-in geometry until a verified Model with a MeshPart arrives. The 53 inscriptions include reused designs. Keep interactive surfaces and check both sides of each sign.

| # | WorldModel key | FBX | Status |
|---:|---|---|---|
| 1 | `border_trim` | `border_trim.fbx` | Pending Studio or upload · ID 0 |
| 2 | `lantern` | `lantern.fbx` | Pending Studio or upload · ID 0 |
| 3 | `marker_1` | `marker_1.fbx` | Pending Studio or upload · ID 0 |
| 4 | `marker_2` | `marker_2.fbx` | Pending Studio or upload · ID 0 |
| 5 | `marker_3` | `marker_3.fbx` | Pending Studio or upload · ID 0 |
| 6 | `mushrooms` | `mushrooms.fbx` | Pending Studio or upload · ID 0 |
| 7 | `pavilion` | `pavilion.fbx` | Pending Studio or upload · ID 0 |
| 8 | `pier_gate` | `pier_gate.fbx` | Pending Studio or upload · ID 0 |
| 9 | `pier_post` | `pier_post.fbx` | Pending Studio or upload · ID 0 |
| 10 | `plaza_tile` | `plaza_tile.fbx` | Pending Studio or upload · ID 0 |
| 11 | `sign_1` | `sign_1.fbx` | Pending Studio or upload · ID 0 |
| 12 | `sign_2` | `sign_2.fbx` | Pending Studio or upload · ID 0 |
| 13 | `sign_3` | `sign_3.fbx` | Pending Studio or upload · ID 0 |
| 14 | `sign_350m_6_10_plinkwillow` | `sign_350m_6_10_plinkwillow.fbx` | Pending Studio or upload · ID 0 |
| 15 | `sign_4` | `sign_4.fbx` | Pending Studio or upload · ID 0 |
| 16 | `sign_600k_6_10_pebble` | `sign_600k_6_10_pebble.fbx` | Pending Studio or upload · ID 0 |
| 17 | `sign_add_slot_500` | `sign_add_slot_500.fbx` | Pending Studio or upload · ID 0 |
| 18 | `sign_aquarium` | `sign_aquarium.fbx` | Pending Studio or upload · ID 0 |
| 19 | `sign_aquarium_value` | `sign_aquarium_value.fbx` | Pending Studio or upload · ID 0 |
| 20 | `sign_at_night` | `sign_at_night.fbx` | Pending Studio or upload · ID 0 |
| 21 | `sign_blinkfrost_lake` | `sign_blinkfrost_lake.fbx` | Pending Studio or upload · ID 0 |
| 22 | `sign_blood_moon_weekend` | `sign_blood_moon_weekend.fbx` | Pending Studio or upload · ID 0 |
| 23 | `sign_coral_lagoon` | `sign_coral_lagoon.fbx` | Pending Studio or upload · ID 0 |
| 24 | `sign_dont_swim` | `sign_dont_swim.fbx` | Pending Studio or upload · ID 0 |
| 25 | `sign_ember_caldera` | `sign_ember_caldera.fbx` | Pending Studio or upload · ID 0 |
| 26 | `sign_filter_1_000` | `sign_filter_1_000.fbx` | Pending Studio or upload · ID 0 |
| 27 | `sign_global` | `sign_global.fbx` | Pending Studio or upload · ID 0 |
| 28 | `sign_golden_tide` | `sign_golden_tide.fbx` | Pending Studio or upload · ID 0 |
| 29 | `sign_hub` | `sign_hub.fbx` | Pending Studio or upload · ID 0 |
| 30 | `sign_it_is_watching` | `sign_it_is_watching.fbx` | Pending Studio or upload · ID 0 |
| 31 | `sign_launchers` | `sign_launchers.fbx` | Pending Studio or upload · ID 0 |
| 32 | `sign_longest_chain` | `sign_longest_chain.fbx` | Pending Studio or upload · ID 0 |
| 33 | `sign_pebble_pond` | `sign_pebble_pond.fbx` | Pending Studio or upload · ID 0 |
| 34 | `sign_plinkwillow_lake` | `sign_plinkwillow_lake.fbx` | Pending Studio or upload · ID 0 |
| 35 | `sign_rarest_catch` | `sign_rarest_catch.fbx` | Pending Studio or upload · ID 0 |
| 36 | `sign_saturday_15_00_utc` | `sign_saturday_15_00_utc.fbx` | Pending Studio or upload · ID 0 |
| 37 | `sign_smile` | `sign_smile.fbx` | Pending Studio or upload · ID 0 |
| 38 | `sign_starfall_abyss` | `sign_starfall_abyss.fbx` | Pending Studio or upload · ID 0 |
| 39 | `sign_stones` | `sign_stones.fbx` | Pending Studio or upload · ID 0 |
| 40 | `sign_tank` | `sign_tank.fbx` | Pending Studio or upload · ID 0 |
| 41 | `sign_this_server` | `sign_this_server.fbx` | Pending Studio or upload · ID 0 |
| 42 | `sign_top_aquariums` | `sign_top_aquariums.fbx` | Pending Studio or upload · ID 0 |
| 43 | `sign_weekly` | `sign_weekly.fbx` | Pending Studio or upload · ID 0 |
| 44 | `sign_welcome_friend` | `sign_welcome_friend.fbx` | Pending Studio or upload · ID 0 |
| 45 | `sign_you_are_here` | `sign_you_are_here.fbx` | Pending Studio or upload · ID 0 |
| 46 | `sign_you_can_never_leave` | `sign_you_can_never_leave.fbx` | Pending Studio or upload · ID 0 |
| 47 | `signpost` | `signpost.fbx` | Pending Studio or upload · ID 0 |
| 48 | `stall_launchers` | `stall_launchers.fbx` | Pending Studio or upload · ID 0 |
| 49 | `stall_stones` | `stall_stones.fbx` | Pending Studio or upload · ID 0 |
| 50 | `stall_tank` | `stall_tank.fbx` | Pending Studio or upload · ID 0 |
| 51 | `tank` | `tank.fbx` | Pending Studio or upload · ID 0 |

Import with the experience owner, keep mesh names and pivots, and check moderation and permissions. Enter each approved **Model** ID in `common/shared/Config/WorldModels.luau`. Check `common/server/Services/ModelLibrary.luau` and `common/client/Util/WorldAssets.luau` with a late load, a failed load and a return through streaming. Confirm scale, facing, lettering, collision, 59% glass and no duplicate surfaces. Leave the separate 55 v7 creature and pet IDs intact.

No Roblox uploads or publishing took place.
