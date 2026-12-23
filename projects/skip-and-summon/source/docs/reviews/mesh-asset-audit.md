# Skip and Summon — Mesh and Asset ID Audit (main)

The v7 upload manifest and `assets/uploaded_assets.json` agree on all 55 Approved models. Studio verification is pending.

## Summary

| Category | Count | Referenced in main | Classification | Local v7 FBX on disk | Rendering |
|---|---:|---|---|---|---|
| Base creatures (cute + true in 1 FBX) | 33 | `modelAssetId` set | `v7-uploaded` (Approved) | Yes | `ReplicatedStorage.CreatureModels` |
| Night-only creatures (cute + true in 1 FBX) | 8 | `modelAssetId` set | `v7-uploaded` (Approved) | Yes | `ReplicatedStorage.CreatureModels` |
| Pets (Basic to Divine) | 14 | `modelAssetId` set | `v7-uploaded` (Approved) | Yes | `ReplicatedStorage.PetModels` |
| Hub landmark | 1 | `HUB_LANDMARK_ASSET_ID = 0` in `CreatureModels.luau` | `0` | None uploaded | Procedural map parts |
| Map geometry (`Map.rbxm`) | 1 | 0 `rbxassetid://` mesh refs | procedural Parts | Procedural Lune build (`tools/world/build.luau`) | Procedural stud-brick Parts |
| Map stud & ground textures | 18 | `lighting.luau` (2) + `PondRegions.luau` (16) | `v5-uploaded` (Approved Image IDs) | N/A (textures) | Live Approved Image IDs |

## 1. Creatures (41 species — cute and true forms share one FBX per species)

`CreatureLook.luau` clones the species model and hides/shows the true-form subparts on the client. All 41 entries have `meshAssetId = 0`.

| ID | Species | `modelAssetId` | `meshAssetId` | Classification | Moderation | Local v7 FBX |
|---:|---|---:|---:|---|---|---|
| 101 | Mossback Minnow | `72942471351168` | `0` | `v7-uploaded` | Approved | `art/models/creatures/101_mossback_minnow.fbx` |
| 102 | Puddle Newt | `137743714914109` | `0` | `v7-uploaded` | Approved | `art/models/creatures/102_puddle_newt.fbx` |
| 103 | Bubble Toad | `130742296022528` | `0` | `v7-uploaded` | Approved | `art/models/creatures/103_bubble_toad.fbx` |
| 104 | Reedsnap Pike | `85091669098284` | `0` | `v7-uploaded` | Approved | `art/models/creatures/104_reedsnap_pike.fbx` |
| 105 | Dewfin Axolotl | `98232562939722` | `0` | `v7-uploaded` | Approved | `art/models/creatures/105_dewfin_axolotl.fbx` |
| 106 | Lilyshell Turtle | `89996400382999` | `0` | `v7-uploaded` | Approved | `art/models/creatures/106_lilyshell_turtle.fbx` |
| 107 | Pondlight Koi | `84153044251585` | `0` | `v7-uploaded` | Approved | `art/models/creatures/107_pondlight_koi.fbx` |
| 108 | Thunderbelly Toad | `119470411080930` | `0` | `v7-uploaded` | Approved | `art/models/creatures/108_thunderbelly_toad.fbx` |
| 109 | Willowisp Serpent | `110352144318659` | `0` | `v7-uploaded` | Approved | `art/models/creatures/109_willowisp_serpent.fbx` |
| 110 | Mudcrown | `136428706509864` | `0` | `v7-uploaded` | Approved | `art/models/creatures/110_mudcrown.fbx` |
| 151 | Chimsy | `83417339963329` | `0` | `v7-uploaded` | Approved | `art/models/creatures/151_chimsy.fbx` |
| 152 | Mittmoth | `117224225592503` | `0` | `v7-uploaded` | Approved | `art/models/creatures/152_mittmoth.fbx` |
| 153 | Gulp Gap | `119170619044524` | `0` | `v7-uploaded` | Approved | `art/models/creatures/153_gulp_gap.fbx` |
| 201 | Fogfin Perch | `107287691412953` | `0` | `v7-uploaded` | Approved | `art/models/creatures/201_fogfin_perch.fbx` |
| 202 | Lantern Tadpole | `103761388432072` | `0` | `v7-uploaded` | Approved | `art/models/creatures/202_lantern_tadpole.fbx` |
| 203 | Mistray | `86303827652908` | `0` | `v7-uploaded` | Approved | `art/models/creatures/203_mistray.fbx` |
| 204 | Hollow Eel | `94345147053395` | `0` | `v7-uploaded` | Approved | `art/models/creatures/204_hollow_eel.fbx` |
| 205 | Barkclaw Crab | `123628379238652` | `0` | `v7-uploaded` | Approved | `art/models/creatures/205_barkclaw_crab.fbx` |
| 206 | Glimmer Gar | `107562860856014` | `0` | `v7-uploaded` | Approved | `art/models/creatures/206_glimmer_gar.fbx` |
| 207 | Hush Jelly | `78160491694305` | `0` | `v7-uploaded` | Approved | `art/models/creatures/207_hush_jelly.fbx` |
| 208 | Stagfin Sturgeon | `130941274241466` | `0` | `v7-uploaded` | Approved | `art/models/creatures/208_stagfin_sturgeon.fbx` |
| 209 | Moonveil Manta | `80233493394574` | `0` | `v7-uploaded` | Approved | `art/models/creatures/209_moonveil_manta.fbx` |
| 210 | The Fogwarden | `75894690442742` | `0` | `v7-uploaded` | Approved | `art/models/creatures/210_fogwarden.fbx` |
| 251 | Tippy Tuft | `113482935344679` | `0` | `v7-uploaded` | Approved | `art/models/creatures/251_tippy_tuft.fbx` |
| 252 | Swaykin | `96919562520745` | `0` | `v7-uploaded` | Approved | `art/models/creatures/252_swaykin.fbx` |
| 253 | Yawn Ferry | `104149257465310` | `0` | `v7-uploaded` | Approved | `art/models/creatures/253_yawn_ferry.fbx` |
| 301 | Icicle Smelt | `86835539915726` | `0` | `v7-uploaded` | Approved | `art/models/creatures/301_icicle_smelt.fbx` |
| 302 | Snowball Puffer | `115580771266357` | `0` | `v7-uploaded` | Approved | `art/models/creatures/302_snowball_puffer.fbx` |
| 303 | Rime Seal | `136112860530406` | `0` | `v7-uploaded` | Approved | `art/models/creatures/303_rime_seal.fbx` |
| 304 | Glint Char | `98378093459164` | `0` | `v7-uploaded` | Approved | `art/models/creatures/304_glint_char.fbx` |
| 305 | Aurora Squid | `129254792710494` | `0` | `v7-uploaded` | Approved | `art/models/creatures/305_aurora_squid.fbx` |
| 306 | Shardshell Turtle | `108980158737818` | `0` | `v7-uploaded` | Approved | `art/models/creatures/306_shardshell_turtle.fbx` |
| 307 | Prism Narwhal | `96737544530822` | `0` | `v7-uploaded` | Approved | `art/models/creatures/307_prism_narwhal.fbx` |
| 308 | Bergback Orca | `130986800255814` | `0` | `v7-uploaded` | Approved | `art/models/creatures/308_bergback_orca.fbx` |
| 309 | Borealis Wyrm | `139874758359124` | `0` | `v7-uploaded` | Approved | `art/models/creatures/309_borealis_wyrm.fbx` |
| 310 | Hoarfrost Titan | `138493221568943` | `0` | `v7-uploaded` | Approved | `art/models/creatures/310_hoarfrost_titan.fbx` |
| 351 | Skidbit | `124636806093860` | `0` | `v7-uploaded` | Approved | `art/models/creatures/351_skidbit.fbx` |
| 352 | Nodloo | `98344496968494` | `0` | `v7-uploaded` | Approved | `art/models/creatures/352_nodloo.fbx` |
| 901 | Crimson Koi | `79362389070142` | `0` | `v7-uploaded` | Approved | `art/models/creatures/901_crimson_koi.fbx` |
| 902 | Bloodfin Shark | `72474093441227` | `0` | `v7-uploaded` | Approved | `art/models/creatures/902_bloodfin_shark.fbx` |
| 903 | Eclipse Serpent | `114924069378173` | `0` | `v7-uploaded` | Approved | `art/models/creatures/903_eclipse_serpent.fbx` |

## 2. Pets (14 species — Basic to Divine)

`ModelLibrary` publishes validated templates under `ReplicatedStorage.PetModels` by pet key. Missing or empty templates use the tier-colored stud brick.

| ID | Pet | Tier | Referenced Asset ID | Classification | Local v7 FBX |
|---:|---|---|---|---|---|
| 1101 | Dibbit | Basic | `134807300610570` | `v7-uploaded` (Approved) | `art/models/pets/1101_dibbit.fbx` |
| 1102 | Bobbun | Basic | `74158086384373` | `v7-uploaded` (Approved) | `art/models/pets/1102_bobbun.fbx` |
| 1201 | Jarnel | Uncommon | `93021947498333` | `v7-uploaded` (Approved) | `art/models/pets/1201_jarnel.fbx` |
| 1202 | Scullby | Uncommon | `116358255086682` | `v7-uploaded` (Approved) | `art/models/pets/1202_scullby.fbx` |
| 1301 | Wicksy | Rare | `111168991180032` | `v7-uploaded` (Approved) | `art/models/pets/1301_wicksy.fbx` |
| 1302 | Tinglet | Rare | `74615764253269` | `v7-uploaded` (Approved) | `art/models/pets/1302_tinglet.fbx` |
| 1401 | Scoopbill | Epic | `106265503454908` | `v7-uploaded` (Approved) | `art/models/pets/1401_scoopbill.fbx` |
| 1402 | Spinstride | Epic | `72836230315388` | `v7-uploaded` (Approved) | `art/models/pets/1402_spinstride.fbx` |
| 1501 | Sundial Ram | Legendary | `131488876580537` | `v7-uploaded` (Approved) | `art/models/pets/1501_sundial_ram.fbx` |
| 1502 | Velvet Diver | Legendary | `136457241913178` | `v7-uploaded` (Approved) | `art/models/pets/1502_velvet_diver.fbx` |
| 1601 | Ribbon Crane | Mythic | `127514220988974` | `v7-uploaded` (Approved) | `art/models/pets/1601_ribbon_crane.fbx` |
| 1602 | Doze Bat | Mythic | `111898237468002` | `v7-uploaded` (Approved) | `art/models/pets/1602_doze_bat.fbx` |
| 1701 | Orrery Stag | Divine | `116857811760178` | `v7-uploaded` (Approved) | `art/models/pets/1701_orrery_stag.fbx` |
| 1702 | Atlas Whale | Divine | `80801189449728` | `v7-uploaded` (Approved) | `art/models/pets/1702_atlas_whale.fbx` |

## 3. Map and World Assets

| Target | Source | Referenced Asset ID(s) | Classification |
|---|---|---|---|
| Hub landmark | `common/shared/Config/CreatureModels.luau` | `HUB_LANDMARK_ASSET_ID = 0` | `0` |
| World geometry | `places/main/world/Map.rbxm` | none (procedural Parts) | procedural |
| Stud albedo / normal | `tools/world/lighting.luau`, `Materials.rbxm` | `72288327659071` / `74790352212995` | `v5-uploaded` (Approved) |
| Ground `grass` albedo / normal | `common/shared/Config/PondRegions.luau` | `85386251445109` / `87586865716476` | `v5-uploaded` (Approved) |
| Ground `base_floor` albedo / normal | `common/shared/Config/PondRegions.luau` | `74681686962803` / `124354186268118` | `v5-uploaded` (Approved) |
| Ground `walkway` albedo / normal | `common/shared/Config/PondRegions.luau` | `133006812223877` / `137292446060997` | `v5-uploaded` (Approved) |
| Ground `pebble_shore` albedo / normal | `common/shared/Config/PondRegions.luau` | `136874073140748` / `98023418410464` | `v5-uploaded` (Approved) |
| Ground `moss` albedo / normal | `common/shared/Config/PondRegions.luau` | `113061133992817` / `81084769613194` | `v5-uploaded` (Approved) |
| Ground `snow` albedo / normal | `common/shared/Config/PondRegions.luau` | `140686260644597` / `79439649135529` | `v5-uploaded` (Approved) |
| Ground `bed_shallows` albedo / normal | `common/shared/Config/PondRegions.luau` | `117295087984424` / `116415257242414` | `v5-uploaded` (Approved) |
| Ground `bed_deep` albedo / normal | `common/shared/Config/PondRegions.luau` | `81179351671742` / `104716271790248` | `v5-uploaded` (Approved) |
| Env FBX props (`art/models/env/*.fbx`) | Local disk only | none referenced | unuploaded / unused |

## Studio verification

Check creature form swaps, pet scale and pivots, and the stud-brick fallback after a failed load. The hub landmark remains procedural.
