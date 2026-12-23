# Skip and Summon release checklist

The brief identifies the supplied snapshot as `8c3e700`. Local Git contains only `7ad32fc base`, so the original commit could not be independently verified. This pass used the supplied files in place. The brief takes precedence, followed by the latest owner notes, the locked gore decisions and the GDD. The reviews in `docs/design-refs/` are advisory. Older proposals and research are not new release requirements.

**Done** means present in source, assets or tests. **Fixed in this pass** identifies changes to the build. **Pending Studio or upload** identifies checks that require Roblox, devices, approved assets or owner action. No Studio playtest was run. No asset was published.

Paths below start at `out/repo/`. For compact file references, add `.luau` to module and test names. Use these prefixes.

| Prefix | Directory |
|---|---|
| CFG | common/shared/Config |
| SH | common/shared/Util |
| SV | common/server/Services |
| S | common/server |
| C | common/client/Controllers |
| U | common/client/Util |
| UI | common/client/UI |
| SIM | tests/sim |
| DATA | tests/data |
| ECON | tests/econ |
| MAP | tools/world |
| TEST | tests/tools |

## First throw through the endgame

| Decision | Status | File and test evidence |
|---|---|---|
| One place. Spawn at a personal dock, 150 starting coins, hints on the green power window and angle. No opening movie. | Done | `places/main/default.project.json`, SV/PlotService, CFG/Onboarding, C/OnboardingController, U/OnboardingPlan, SIM/ClientUi, `docs/design/gore-v1.md` §4.1 |
| First three trials have floors of 6, 6 and 9 skips. Throws 1 and 3 get 103 Uncommon and 105 Rare, a turn on both and slow motion on 3. Widen timing ×2 through 3 and ×1.5 through 10. Protect boards from assisted catches. | Done | CFG/Onboarding, S/Pipeline/Assist, S/GoreRules, S/BoardScores, SIM/Pipeline, SIM/GoreRules |
| First place, income, Flat Slate nudge, later Auto and auto-placement rules. No paid purchase required to catch a species. | Done | S/FirstIncome, SV/OnboardingService, S/Pipeline/CatchToAquarium, U/OnboardingPlan, U/HudModel, DATA/CatchFlow |
| SKIP, tap, keyboard and controller. Server issues and checks single-use throw tokens, locks power and angle, validates timing, reserves bucket space and resolves the catch. | Done | C/InputController, C/SkipController, U/InputMap, SV/SkipService, S/Pipeline/TokenRules, SIM/TokenRules, SIM/Meter, SIM/Pipeline |
| Power, perfect, good, overcharge, plunk, launch speed, drag and wind. Near, mid, far and Shore feed bounce count, chains and luck. | Done | CFG/Pipeline, SH/Meter, SH/SkipSim, SH/Luck, S/Pipeline/BounceChain, SIM/SkipSim, SIM/Meter |
| Start the visual path at the pond surface for real and fallback docks. Preserve avatar spawn height. | Fixed in this pass | C/StoneRenderer.lane, U/StonePath.hubWaterEdge, U/Presentation, CFG/PondRegions, SIM/ClientView and SIM/Release |
| Squash, droplets, ascending bounce pitch, expanding gold rings, Perfect echo, chain count and gold at 10. Camera punch, FOV change and ordinary 60 ms hit pause respect user settings. | Done | C/VfxController, C/CameraController, C/SoundController, U/Presentation, U/CameraPlan, U/AudioPlan, SIM/Vfx, SIM/KlingVfx, SIM/ClientView |
| Clip camera, letterbox, slow tail, skip slow motion and replay for chain 12+. Offer for 10 s, play 8 s from three angles. | Done | U/Presentation, U/StonePath, C/StoneRenderer, C/CameraController, C/RevealController, SIM/ClientView |
| Lake-colored rune circle, spiral rise, rarity timing, camera tilt, variant accents, reveal odds, NEW and rising income. | Done | C/VfxController, C/GoreVfx, UI/CreatureStage, UI/RevealScreen, U/RevealView, SIM/RevealRise, SIM/KlingVfx |
| Keep, place, swap weakest, lock, sell with confirmation, bulk sale and Mythic opt-in. Read current inventory after deltas and let the server swap in one operation. Preserve discovery state during flight. | Fixed in this pass | C/SkipController.showCatch, C/RevealController.swap, C/MenuController, U/AquariumModel, S/Pipeline/CatchToAquarium, DATA/CatchFlow, DATA/Aquarium |
| Seven catch tiers from Common through Secret, seven regular mutations plus event variants, two mutation slots, Shiny and Huge. Only one visible Huge selection at a time. | Done | CFG/Rarities, CFG/Mutations, CFG/Variants, SH/Roll, U/AquariumLod, ECON/Odds, SIM/HugePicker |
| Eight stones, five launchers, ownership, equip, gates, next goal and immediate gear refresh. | Fixed in this pass | CFG/Stones, CFG/Launchers, S/Pipeline/Loadout, SV/ShopService, SV/PlayerSync, U/ShopModel, DATA/ShopLake, SIM/ShopCards |
| Pebble Pond 150 studs. Plinkwillow 350 at 600k and 6 prior species. Blinkfrost 650 at 350M and 6 prior species. Lake caps 50, 500, 5,000. Income ×1, ×12, ×144. | Done | CFG/Lakes, S/LakeRules, SV/LakeService, U/LakeModel, DATA/ShopLake, ECON/DayModel |
| Six initial tank spaces, 24 earned plus six pass slots. Three columns 4.45 apart, five levels 2.55 apart, depths ±3.8. Fit footprints at every yaw. Normal 3 × 1.65, Huge 3.5 × 1.85. Swim 0.22, bob 0.12, tilt 4°. | Done | CFG/Aquarium, CFG/ModelSpacing, U/AquariumLod, C/AquariumController, SIM/ModelSpacing, SIM/Motion |
| 50 Filter levels and four Night Lights. Cap offline time, preserve pass eligibility and prevent repeat grants. Clear the return card when claimed. | Fixed in this pass | CFG/Aquarium, S/Offline, S/TankRate, SV/AquariumService, SV/PlayerSync, SIM/Offline, DATA/Aquarium |
| Twelve decor purchases, six actual spots, Style on visits and Shell board tie-break. Zero is an empty spot. Find the first gap and show compact ornaments without changing earnings. | Fixed in this pass | U/AquariumModel.decorStatus, C/MenuController.decorRows, C/AquariumController.dressTank, S/UpgradeRules, S/BoardScores, SIM/Release |
| Pool tank models, update at distance bands, keep floating income, inspection and owner badges. Weak references release discarded form records. Missing templates fall back to local art. | Fixed in this pass | C/AquariumController, U/TrueFormParts, U/CreatureLook, U/FloatPlan, U/InspectModel, SIM/AssetIds, SIM/ClientView |

## Collection and pets

| Decision | Status | File and test evidence |
|---|---|---|
| Keep the approved v7 batch over v4–6 placeholders. 30 regular + 3 event + 8 night species and 14 pets. Cute silhouettes, toy proportions, separate hidden true forms. | Done | `assets/uploaded_assets.json`, CFG/CreatureModels, CFG/Pets, CFG/Creatures, U/TrueFormParts, SIM/AssetIds, TEST/PetModels. `V7-Model-Upload.md` supersedes the old re-upload task. |
| Publish templates without holding up other services. Validate classes, anchor parts and preserve fallbacks. | Fixed in this pass | SV/ModelLibrary.start and load, U/WorldAssets, U/CreatureLook, C/PetController, SIM/AssetIds |
| Index by lake, silhouettes, caught previews, progress, milestones and night lore. Carry all 41 discoveries. | Fixed in this pass | S/OwnerSnapshot, `net/net.zap`, U/IndexModel, UI/Sheet, UI/CreatureStage, SIM/ClientUi, SIM/NightSpecies, DATA/WireSize |
| Chimsy, Mittmoth, Gulp Gap, Tippy Tuft, Swaykin, Yawn Ferry, Skidbit and Nodloo. Night-only became daytime weight 0.25 vs night 1. Base within-tier odds improve 2.5× or 3.0× per pool. Income ×1.5. | Done | CFG/Creatures.night and nightLore, CFG/Night, SH/Roll, U/IndexModel, SIM/NightSpecies. `Hardening-Round-1.md` replaces the earlier day lock. |
| After 30 Lake 2 night misses, Yawn Ferry weight goes from 1 to 1.25 inside Secret. Session pity affects quotes and rolls. The Index shows base odds. | Done | CFG/Night.secretMisses and secretWeight, SV/SkipService, SV/QuoteService, S/QuoteOdds, SIM/NightSpecies, ECON/Odds |
| Basic Dibbit and Bobbun, Uncommon Jarnel and Scullby, Rare Wicksy and Tinglet, Epic Scoopbill and Spinstride, Legendary Sundial Ram and Velvet Diver, Mythic Ribbon Crane and Doze Bat, Divine Orrery Stag and Atlas Whale. | Done | CFG/Pets and `art/models/pets/src/pets.json`, DATA/Pets |
| Sandbar 4k, Boathouse 25M, Skyglass 12B, Midnight 1.25B. Coin-only hatches with displayed weights, lake and night gates. 60 stored, three equipped. | Fixed in this pass | C/PetController, S/PetRules, SV/PetService, CFG/Pets, DATA/Pets, SIM/Release |
| Equip best, unequip, confirm releases, protect Atlas and recheck deferred collection unlock after freeing space. Refresh owner earnings. | Fixed in this pass | C/PetController, SV/PetService, S/PetRules, S/TankRate, DATA/Pets |
| Individual coin perks 1–2%, total 2%. Supersedes Round 2's 3% cap, prior 5% and launch proposal. Diminishing luck approaches 35%, knee 0.54. Power cap 12%, night 27% and utility perks retained. | Fixed in this pass | CFG/Pets, S/PetRules.sum, `art/models/pets/src/pets.json`, DATA/Pets, ECON/stacked_report |
| Followers rotate with the player at 5.25 studs, 55° steps. Hover, paddle, hop and equip jump. Divine hatch and collection effects with reduced versions. | Done | CFG/ModelSpacing, CFG/DivineVfx, C/PetController, U/DivineFx, SIM/DivinePetVfx, SIM/ModelSpacing |

## Clock, weather, Dock Jobs and progression

| Decision | Status | File and test evidence |
|---|---|---|
| Round 2 supersedes 20+5. UTC cycle 1,500 s, 17 min day and 8 min night. 30 s transitions from 14:00 light to midnight. Shared Tide, Weather and Night countdown. | Done | CFG/Night, SH/NightSchedule, C/NightController, U/HudModel, UI/HudScreen, SIM/Night, SIM/ClientUi |
| One or two distinct happenings, single every third by hash. 20 s lead and gap, Night Howl finale and dawn buffer. | Done | SH/NightSchedule, CFG/Night, SIM/NightEvents |
| Purple Eclipse, Ash Storm, Drowned Bells, Eyes in the Treeline and Lake Rift. Banners, event modifiers, bait and eye interactions. | Done | CFG/Night.byKey, SV/NightService, C/NightController, S/NightRewards, SIM/NightEvents |
| Moonwind, Watcher Bloom, Giants in the Mist, Moon Mirror and Lantern Trail. Wind, mutations, Huge, Shiny and lantern claims. Apply caps to stacked weather. | Done | CFG/Night, SH/NightSchedule, SV/SkipService, SV/QuoteService, SIM/NightEvents |
| Tidebell id 10, ×6, 2.5% at night, 5% under Bells, cap 10%. Event priority and two teal echo rings. | Done | CFG/Mutations, SH/Roll, S/Pipeline/LuckRoll, C/VfxController, SIM/NightEvents |
| Weather changes every 20 min. Clear, Rain, Wind, Fog, Sunshower. Two-hour non-Secret Surging roster. | Done | CFG/World, SH/Surging, S/WorldClock, SV/WorldService, SIM/Surging, DATA/LiveOps |
| Golden Tide meter 300 points. Friends add two per throw instead of one. ×2 for three minutes. Admin ×3 uses the stronger boost. Friends +10% each up to 30%. | Done | CFG/Boosts, CFG/Events, S/BoostMath, SV/BoostService, SV/WorldService, DATA/LiveOps |
| Blood Moon 52 h every 14 days from 22 Jan 2027 18:00 UTC. First 20 min of even UTC hours are phases. Exclusive species, mutation and event lighting. | Done | CFG/Events, S/WorldClock, SV/WorldService, C/EventController, DATA/LiveOps |
| Weekend Moon shop. One shard per throw, one per five bounces, five for Blood. Track 200/600/1,500 independently of spending. Ichor Trail, Crimson Tank trim, bait and Eclipse Splash. After seven days convert 50 per bait. | Fixed in this pass | SV/SkipService, S/ShopRules.earnMoon and syncMoon, SV/ShopService, U/ShopModel, C/VfxController, C/AquariumController, SIM/Release. Milestones track progress only. No extra prizes specified in CFG/Events. |
| Dock Jobs live callbacks. Gilt Ripple pays three seconds of income, Copper Clapper adds a step, Button Pad grants bait and Spool Float adds lucky throws. Empty lanes and Auto preserve streaks. | Fixed in this pass | CFG/FunPackData, SH/FunTargets, S/FunRules, SV/FunService, C/FunController, SIM/FunPack, SIM/Release |
| Round 2 replaced doubled streak payouts and old 1.5× luck with short 1.2× bursts. Bank up to ten throws. Eight secret types across 16 spots, individual resets, distance and night checks. | Done | `tools/funpack/fun_pack.json`, CFG/FunPackData, SV/FunService, S/FunRules, SIM/FunPack |
| Three rotating challenges out of 24 every 15 min, ten earnable titles, wear and clear, find counts and lore. Read-only rows no longer act like buttons. | Fixed in this pass | C/FunController, CFG/FunPackData, S/FunRules, SIM/FunPack |
| Three of nine dailies, five weeklies, all-clear bonuses and Saturday 15:00 UTC weekly reset. Keep the rolled 6/9/12 chain target through lake changes. Refresh on join and reset. | Fixed in this pass | CFG/Quests, S/QuestBoard, SV/QuestService, SV/PlayerSync, U/QuestModel, DATA/LiveOps, SIM/Release |
| Seven-day login, one grace day, repeat rewards. Preview and grant use one UTC calculation. Suppress duplicate claim after success. | Fixed in this pass | S/LoginStreak.available and claim, SV/LoginService, U/SocialModel, U/QuestModel, SIM/Release |
| Story in Quests, four original pages gated by first throw, lakes and collection. Night cards use local lore. Shorten quest, gift, claim, gate and failure text. Code entry connects to server validation and notices. | Fixed in this pass | CFG/Strings.quests, CFG/Creatures.nightLore, U/QuestModel, U/SocialModel, U/IndexModel, UI/Sheet, C/MenuController, SV/CodesService, DATA/Codes, SIM/Release |

## World, atmosphere and model delivery

| Decision | Status | File and test evidence |
|---|---|---|
| V7 stud-brick rebuild over earlier v2–5 studies. Four independent docks at X −96, −32, 32, 96, one central throw lane, pastel mint, butter, lilac and blush pavilions. Preserve spawn and visit lookup parts. | Done | CFG/Plots, S/PlotLayout, SV/PlotService, MAP/v7/hub_plots, MAP/v7/palette, TEST/WorldBuild, TEST/HubBudget |
| Pebble, Plinkwillow and Blinkfrost bands, buoys and gates. Keep readable fog past aim markers. Button Orchard, Mint Caps, Honey Spools, Ice Chimes, North Bank, Lullwall and carousel silhouettes. | Done | CFG/PondRegions, CFG/Zones, MAP/v7/lakes, MAP/polish, MAP/horizon, CFG/Perimeter, C/FogController, TEST/MapV3, TEST/Perimeter, DATA/PlotFog |
| Locked Ember Caldera, Coral Lagoon and Starfall Abyss remain scenery. Stream outer zones as units. Project uses 128 minimum and 1,024 target over the earlier 512 target. | Done | CFG/OuterZones, CFG/Lakes, MAP/outer, MAP/v7/outer_kit, `places/main/default.project.json`, TEST/OuterZones |
| Pond surface −0.88. Separate underlayers, sheen, foam, glints, sparks, shallow edges, sink and emerge transitions. Ice-teal Glass at 59% transparency. | Done | CFG/PondRegions.waterTop, MAP/v7/water, MAP/v7/clearance, U/WaterPlan, SIM/WaterProps, SIM/Release reads the pond and all 104 glass parts |
| Blue-green daytime, violet midnight, defined shadow silhouettes, moon and watchers. Wind, swaying plants, reeds, lanterns, fireflies, lily pads and idle motion share clocks. Calm and low-end paths. | Done | MAP/lighting, MAP/v7/night_horror, C/NightController, C/EventController, C/AquariumController, SIM/Night, SIM/Motion, TEST/WorldBuild |
| Raised lettering replaces early block type. Preserve curved bowls, slanted strokes, dark backing and paired moons. 53 inscriptions, all 51 local FBX keys placed. | Done | MAP/letters, `places/main/world/Map.rbxm`, CFG/WorldModels, `art/models/world/`, SIM/Release |
| Server loads nonzero world IDs. Client mounts, scales and faces verified templates, restores glass and gleam materials and hides only replaced surfaces. Retry late mesh replication. | Fixed in this pass | SV/ModelLibrary, U/WorldAssets, C/NightController.start, SIM/AssetIds, SIM/Release |
| Upload 51 models, verify streaming, collisions and signs. Check the sky, seams, reflections, z-fighting, no overlapping letters and no duplicate proxy geometry at moving camera angles. | Pending Studio or upload | `PENDING-UPLOADS.md`, MAP/v7/clearance, TEST/HubBudget, TEST/WorldBuild. Static checks cannot establish flicker-free rendering. |
| Verify all 55 approved models under experience permissions, both forms, reveal, tank, Huge, pet pivots, failed load and late load. | Pending Studio or upload | `V7-Model-Upload.md`, SV/ModelLibrary, UI/CreatureStage, C/PetController, SIM/ModelSpacing |

## Purple effects and player comfort

| Decision | Status | File and test evidence |
|---|---|---|
| Latest §4.1 parks the forced dock cutscene. Natural encounters, turns on throws 1 and 3, no Jawbeads economy. Common 0%, Uncommon 25%, Rare+ 60%, Blood Moon 100% outside forced overrides. | Done | `docs/design/gore-v1.md`, CFG/Gore.flags and turn, S/GoreRules, SIM/GoreRules, DATA/GoreData |
| Strict effect palette #5B2A86, #B44CFF, teal #2FD6C3 and black. Zero red ichor, exposed anatomy, damage to owned pets or suffering loops. Wild Spinefry is the prey. No blood overlay, menu effect or stained avatars. | Done | CFG/Gore.ichor, CFG/Vfx.gore, U/GorePlan, C/GoreVfx, U/TrueFormParts, SIM/GoreVfx, SIM/KlingVfx |
| One monochrome impact with shared 500 ms pulse guard, 95 ms pause, 0.55 s slow motion and short punch. Purple spray, teal accents, mist, 12 abstract chunks, 60-particle budget and low tier reductions. Three world discs hold 4.5 s and fade for 1 s. | Done | CFG/Gore.timeline, CFG/Vfx, C/GoreVfx.impact and stain, C/CameraController, SIM/GoreVfx, SIM/KlingVfx |
| Local-only turn, ambient Rare+ tank predation and grab. Validate owner, safe docks, hub, plots and lanes. No PvP. Murky Water or splash trigger, 20 s join grace, 40/25 s cooldown and six grabs per ten minutes. | Done | SV/GoreService, S/GoreRules, CFG/Gore.safe and ripplejaw, C/GoreController, C/AquariumController, SIM/GoreRules |
| Dark disc, teal eyes and 0.8 s warning. Fend with two of three taps over 1.8 s. Server limits rewards to six per hour, 30 s income bounded to 25–5,000. Intact local toss, return by 1.5 s and 5 s immunity. | Done | CFG/Gore.fend and timeline, SV/GoreService.onFend, C/GoreController, U/GorePlan, SIM/GoreRules |
| Mild keeps teeth and intact toss. Reduced Motion or Reduced Flashes keeps still cues and teal bubbles, skips toss, pool, chunks, kick, flash and slow motion. Suppress gore voices and visible prey in calm paths. | Fixed in this pass | C/GoreController.play and stepGrab, C/GoreVfx.playVoices and impact, U/GorePlan.gentle, SIM/GoreVfx, SIM/KlingVfx |
| Inspect simultaneous impacts, place transitions, death, respawn, repeated fends, motion toggle mid-effect and a second client's view. Inspect public images independently. | Pending Studio or upload | `docs/design/gore-v1.md` sections 1, 5, 8–9, `docs/growth/store-page.md`. Keep public art and HUD free of gore. |

## HUD, interaction and sound

| Decision | Status | File and test evidence |
|---|---|---|
| Latest owner-approved CashGrabGUI visual import supersedes hand-built splits. Preserve studs, highlights, 305 image objects and template. Strip six scripts and imported remote and bindable logic. | Done | `places/main/MainHUD.rbxm`, UI/HudArt, UI/HudScreen, SIM/Release reads the binary. `HUD-RBXM-Intake-Scan.md` and `Hardening-HUD-RBXM-Recolor.md` |
| Gold #FFCE45 Shop and SKIP, teal #2FD6C3 Tank and Auto, purple and indigo replace rainbow accents. Moonlight #D5F6FF and dark #141024. Montserrat Heavy 900 normal replaces the LuckiestGuy/Fredoka proposal. Black rounded outlines, one shadow, thicker SKIP lip. | Done | UI/Theme, UI/UIKit, UI/HudArt, UI/SkipHud, `places/main/MainHUD.rbxm`, SIM/Release checks the stored SKIP font |
| Shop, Aquarium, Quests, Lakes, Jobs, Index, Pets, Invite, Visit, Settings and Auto, plus the reparented SKIP. Replaced three invalid listener registrations. Prevent throw inputs while a modal owns focus and allow gamepad dismissal. | Fixed in this pass | UI/HudScreen.bindings, UI/SkipHud.mount, C/HUDController, C/PetController, C/FunController, C/InputController, C/SkipController, `common/shared/Net/Client.luau`, SIM/Release |
| Three physical shop pads open Stones, Launchers and Tank. Detail selection precedes spending. Inventory boosts, Moon offers, Odds, restricted visibility and unpublished products use server rules. | Fixed in this pass | C/HUDController.bindPad, C/MenuController.activate, U/ShopFlow, U/ShopModel, SV/BoostService, SV/ShopService, SIM/ShopCards, SIM/Release |
| Shared sheet handles Shop, Tank, Decor, Inspect, Index, Quests, Story, Codes, Login, Lakes, Welcome, Visit, Gift, Boards, Settings and Odds. Reset scroll on page change, cap grid text, isolate detail art and suppress repaint during close. | Fixed in this pass | C/MenuController, UI/Sheet, U/RowReuse, U/FocusPlan, SIM/MenusAudio, SIM/ClientUi, SIM/ReviewF8 |
| Desktop, phone landscape and portrait layout rules. Clear casting lane, safe jump area, 44 px minimum targets, condensed chips, text scaling, keyboard, mouse, touch and gamepad. Volume, shake, reduced flashes, Mild, numbers, clip camera, speed and automation settings. | Done | U/LayoutPlan, U/TextScale, U/InputMap, U/SettingsModel, C/TextScaleController, C/InputController, SV/SettingsService, SIM/ClientUi, SIM/MenusAudio, DATA/Settings |
| Play through every control on a fresh and returning save. Check small phones in both orientations, tablet, desktop and console, safe areas, tap conflict, gift hold, gamepad focus, controller text entry, all modals, disabled states and zero Output errors. | Pending Studio or upload | UI/HudScreen.bindings, UI/Sheet, C/InputController, SIM/ClientUi, `docs/design-refs/polish-audit-approved.md`. Lune exercises models and fixtures, not Roblox input. |
| Music, SFX and UI groups. Lake beds, weather, soft toybox day, eerie night, pitch ladder, ducking, crossfades, mute and five steady voices or six traveling. Keep asset 0 silent. | Done | CFG/Audio, U/AudioPlan, C/SoundController.playId, layerGain and gore, SIM/MenusAudio, SIM/VoiceCap, SIM/Release |
| No verified match for whoosh, bedMistwood or bedGlacier. Check playback rights, travel crossfades, trigger timing, Tidebell, night and stylized turn sounds. Avoid screams and realistic injury audio. | Pending Studio or upload | `docs/audio-candidates.md`, `Sound-Bible.md`, `PENDING-UPLOADS.md`. The current 38-cue table has 16 populated and 22 silent keys. The larger sound plan remains unproduced. |

## Social, persistence and release

| Decision | Status | File and test evidence |
|---|---|---|
| Same-server visits, registered tank landing, five-second cooldown, distinct visit quests, votes within 30 studs. One Shell per owner/day, ten given, forty counted per owner. No engagement rewards. | Done | CFG/Social, SV/PlotService, SV/VisitService, S/ShellSpot, S/ShellRules, DATA/LiveOps |
| Friend gifts, age and playtime checks, daily limits, three-second hold, 60 s expiry, Mythic and regift limits. Name recipients and show empty states. | Fixed in this pass | CFG/Social.gift, SH/GiftGate, SV/GiftService, S/GiftRules, S/GiftHold, U/SocialModel, C/MenuController, SIM/ClientUi |
| Invite failure feedback. Friend Pack after 30 min and six placed. Two earned potions and Ripple per side. Remember inviter, save before sending, deduplicate delivery and cap inviter at ten. | Fixed in this pass | C/HUDController, S/Referral, SV/DataService.watchReferrals, SV/LoginService, S/ProfileSchema, SIM/Release |
| Longest Chain, Aquarium Value, Rarest Catch and Top Aquariums. Weekly and lifetime scopes as configured. Rare announcements with cooldowns and visibility choice. | Done | CFG/Leaderboards, S/BoardScores, SV/LeaderboardService, SV/AnnouncementService, C/WorldBoardController, U/BoardSchedule, DATA/LiveOps |
| Earned vs paid timers, 10× boost cap, restricted paid luck filtering, quote freshness and odds before purchase. One receipt grant, archive and retry handling. | Done | CFG/Boosts, SV/PolicyGate, SV/QuoteService, S/QuoteBook, S/ReceiptHandler, SV/ReceiptService, DATA/PolicyClear, DATA/Receipts, DATA/Products, ECON/Odds |
| Profile migration, session ownership, rollback on failed mutations, Studio mock store, ingress limits, owner-only inventory, regenerated Zap wire, analytics and funnels. | Fixed in this pass | S/ProfileSchema, SV/DataService, SV/RemoteIngress, SV/PlayerSync, SV/Metrics, `net/net.zap`, `common/shared/Net/{Types,Server,Client}.luau`, DATA/Migration, DATA/WireSize, DATA/MetricsMap |
| Configure authorized IDs for six passes, products, group perk and campaigns. Test payment cancellation, duplicate receipts, restricted accounts, cross-server referral replay, two-client gifting, rejoin, boards, live analytics and admin event delivery. | Pending Studio or upload | CFG/Products, CFG/Social.groupId, SV/GamepassService, SV/CodesService, SV/WorldService.setAdmin, `docs/growth/checklist.md`. Zero IDs stay unavailable. |
| Keep Skip and Summon and chain variant for beta. Pixel title tests only after the art gate. Check keywords, genre, device support, links and truthful update dates. No gore in thumbnails. Only change one store variable per test. | Pending Studio or upload | `docs/growth/store-page.md`, `docs/growth/icon-thumbnail-briefs.md`, `docs/growth/launch-plan.md`. No page or public media was changed. |
| Submit the strongest visible effects, including the first minute, repeated cartoon violence, heavy fantasy blood, fear and paid random items. Target Moderate and plan for age-checked 16+. Roblox assigns the label. | Pending Studio or upload | `docs/design/gore-v1.md` §9 and `docs/growth/store-page.md`, Maturity and compliance |
| Performance and release readiness. Profile phone frame time, asset load stalls, four full plots, night effects, high latency, clipping, streaming and a full day/night loop. | Pending Studio or upload | `docs/GDD.md` sections 13–14, `docs/STUDIO_TODO.md`, TEST/HubBudget. The place is a local candidate. |
| Retain roadmap boundaries. No live lakes 4–6, trading, cross-server visits, rebirth, mutation index, clans, seasonal pass, Frostival or Leviathan launch. | Done | `docs/GDD.md` §13, CFG/Lakes.later, CFG/Events, CFG/OuterZones |

## Dusk audit and regression evidence

The reported **1,127,699/s** came from `legacyDuskMinutes = 12`. SV/NightService pays only on validated interactions. CFG/Night and S/NightRewards limit a player to eight eye chests at 150 and five lanterns at 160 times the highest unlocked lake multiplier. Together these give at most 2,000, 24,000 or 288,000 coins. Drowned Bells gives bait. The server has no automatic income grant at dusk.

`lune run tests/econ/stacked_report --dusk` runs 200 seeds per case. ECON/lib/Simulate deliberately gives every eye and lantern each dusk even when those happenings would not both run. It also combines peak pet benefits, perfect target collection and a modeled night boost. These are stress medians, not production telemetry or a bound on every seed.

| Scenario | Day 3 median coins/s | Day 7 median coins/s | Lake 2 / 3 median active seconds |
|---|---:|---:|---:|
| Original 3% cap, all claims | 941,624.352 | 3,626,802.216 | 1,299.5 / 5,932 |
| Original 3% cap, fictitious 12 min | 1,127,699.208 | 3,990,579.264 | historical comparison |
| Release 2% cap, all claims | **924,286.464** | 3,608,580.888 | 1,300 / 5,944 |
| Release 2% cap, fictitious 12 min | 1,094,443.272 | 3,866,193.720 | 1,020 / 5,850 |

**Fixed in this pass.** The claim model clears the Day 3 limit of 1,056,875 by 132,588.536 coins/s. The historical grant still exceeds it. ECON/stacked_report enforces the server-model Day 3 and Day 7 ceilings and unlock floors, prints both Day 3 results and checks that the synthetic grant is costlier. Do not introduce the old payment.

## Local gates

| Check run in `out/repo` | Status |
|---|---|
| `stylua common places tests tools/world` and `stylua --check common places tests` | Done · passed |
| `selene common places tests` | Done · 0 errors, 0 warnings, 0 parse errors |
| `rojo build places/main -o build/r2.rbxl` | Done · reopened `repo/build/r2.rbxl` with Lune and confirmed 305 HUD images, 0 HUD scripts, 51 world keys and 53 inscriptions |
| `lune run tests/run` | Done · 25,776 assertions passed |

