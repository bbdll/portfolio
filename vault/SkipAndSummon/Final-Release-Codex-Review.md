# Skip and Summon release review

## 1. Verdict and score

**6/10. Hold public release.** The first three throws look fun. Two timed taps turn into a chain, a catch and a surprise when the toy creature bares its teeth. The first real choice breaks that rhythm. Choose Keep and the Aquarium gives you no way to select that catch again. Players can build a collection they cannot manage.

I would run a closed Studio test after fixing inventory and sales. The build contains a playable loop on paper. I cannot vouch for tap timing, frame rate or repeat play without a hands-on session.

**All four gates passed** on a temporary copy so fixture writes left the candidate untouched. `stylua --check common places tests` passed. `selene common places tests` reported zero errors, warnings and parse errors. `rojo build places/main -o rebuilt.rbxl` succeeded. `lune run tests/run` passed 25,776 assertions. Lune's `deserializePlace` found matching source text at all 309 script paths in the rebuild and `build/r2.rbxl`. The supplied tree has no Git history to verify its revision. I did not run Studio, upload or publish.

**Economy.** I ran `lune run tests/econ/report` and `lune run tests/econ/stacked_report` and replayed the old 3% pet coin bonus in memory. These are 200-seed medians in coins per second.

| Scenario | Day 3 | Day 7 | Day 3 vs 1,056,875/s |
|---|---:|---:|---:|
| Baseline | 506,943.600 | 2,775,987.000 | Pass |
| 2% pet cap, full stack, all claims | 924,286.464 | 3,608,580.888 | 132,588.536 below |
| 2% pet cap, 12 minutes at dusk | 1,094,443.272 | 3,866,193.720 | 37,568.272 above |
| 3% comparison, all claims | 941,624.352 | 3,626,802.216 | Pass |
| 3% comparison, 12 minutes at dusk | 1,127,699.208 | 3,990,579.264 | Fail |

**Keep the 2% cap and interaction rewards. Reject the 12-minute grant.** The server pays for eyes and lanterns. Bells give bait. Eight eyes at 150 plus five lanterns at 160 yield 2,000, 24,000 or 288,000 coins by highest unlocked lake in one uninterrupted session. There is no automatic dusk payment in `common/server/Services/NightService.luau:73–140`. The alternative in `tests/econ/lib/Simulate.luau:629–642` pays 720 seconds of current income, accelerating each upgrade.

The all-claims run assumes both events every dusk and combines pet benefits that cannot all fit in three slots. Median lake unlocks were 21m 40s and 99m 04s of active play. Baseline Day 3 p90 reached 1,070,328/s. The cap tests the median, so watch the fastest players separately. Paid active earnings reached 2.058 times free manual earnings against a limit of 6.

## 2. What works well

- **A strong first catch.** The 6/6/9 bounce floors and guaranteed Uncommon and Rare on throws one and three let beginners see the payoff. Slower meters teach timing without a compulsory movie. Assisted chains stay off the board. A fresh profile actually starts at zero. First manual placement pays the 150 Welcome Splash, leaving 50 to earn toward Flat Slate. I verified that sequence in Lune. See `common/shared/Config/Onboarding.luau:12–30` and `common/server/Pipeline/CatchToAquarium.luau:424–438`.
- **A reason to return at dusk.** Eight night species remain catchable by day at quarter weight. The 17-minute day and eight-minute night give players time to pursue a target. Yawn Ferry rowing dreams back to pillows gives the ferryman's lost-property box in Story a second meaning. I verified the four pages unlock after the first throw, two lake unlocks and 30 regular discoveries. The last carousel line earns its scare. See `common/shared/Config/Strings.luau:220–240`, `Creatures.luau:94–127` and `common/client/Util/QuestModel.luau:90–109`.
- **The world and HUD survived packaging.** Lune's `deserializeModel` found 1,760 descendants in MainHUD, 305 images, Montserrat Heavy on SKIP and zero scripts, remotes or bindables. Both rails, Settings, Auto and SKIP have active hit targets. The built place has four plots, 11,968 parts, 104 glass panes, 53 inscriptions and 169 tagged placements covering all 51 world keys. All 41 creature and 14 pet IDs match approved entries in the local registry.
- **The horror has clear limits.** The dock ambush and Jawbeads are off. Turns one and three remain guaranteed. The server sends the effect to its owner. The purple and teal palette, temporary pools and intact avatar fit the project's Moderate target. Mild retains teeth and the toss. Reduced Motion or Reduced Flashes suppresses the toss. Roblox assigns the rating. See `common/shared/Config/Gore.luau:75–112,130–174`, `common/server/Services/GoreService.luau:136–159` and `common/client/Controllers/GoreController.luau:291–338`.

## 3. Remaining defects and release risks

Paths below start at `out/repo/common/` unless marked otherwise.

### P0 · Block release

1. **Kept and removed creatures disappear from the selection list.** `client/Util/AquariumModel.luau:113–184` creates creature buttons only for placed slots. Place, Gift and individual Sell need a selected unplaced creature. `client/Controllers/MenuController.luau:1012–1043` clears selection on removal. In Lune I placed, locked and removed a catch. Its owner record survived at slot zero. The only enabled rows were Index, Leaderboards and Decor. Show every bucket UID, including locked catches. Test Keep, reopen, lock, remove, unlock, place and gift through the actual row IDs.
2. **Bulk sale can sell a different set from the one first shown.** `client/Controllers/MenuController.luau:1101–1124` sets an invisible confirmation flag and rebuilds the sale list on the next press. Changing Mythic inclusion leaves it armed. A 51-item selection also fails because the wire accepts 50 and Big Bucket holds 150. See `out/repo/net/net.zap:72–74` and `shared/Config/Aquarium.luau:50–51`. Show a distinct confirmation with count, value and Cancel. Bind it to the reviewed UIDs, reset on changes and offer explicit batches of at most 50.

### P1 · Fix before shipping the affected feature

- **Aiming blocks equipment and travel while menus are open.** `client/Controllers/SkipController.luau:458–472,744–763` requests a token automatically. `server/Pipeline/Loadout.luau:17–24,49–60` treats that token as flight. In Lune, two seconds after issue, buying Flat Slate spent 200 but left Pebble equipped. Equip and travel to an unlocked lake both failed. The 12-second auto-lock can still finish a throw under a menu. Cancel unused aim tokens and release their bucket hold on menu entry. Resume on close and preserve the real flight lock.
- **The reveal covers its own rewards on phones.** At 844×390, the card is at most 234 px tall. Before safe insets, actions occupy y=178–222 over income at 176–200 and discovery text at 208–256. At 320×568 the stacked actions start at 181. At 1280×720 they start at 376 and clear the text. See `client/UI/RevealScreen.luau:109–115,297–320,509–526` and `client/Util/Presentation.luau:32–37`. Reserve the action area and reflow the body above it. The Flat Slate card also yields 29 px wide buttons at 568×320 after padding and scaling. Stack them below 44 px (`client/Controllers/OnboardingController.luau:127–132,176–181,206–212`).
- **A completed daily can become incomplete.** In Lune at Unix time 1797759200, daily row three paid at 6/6. On an identical profile, traveling to lake two and improving to seven changed it to 7/9 and refused the claim. `server/QuestBoard.luau:65–67,154–158,304–312` rewrites the goal on each new best. Store the goal when dealing the quest and keep it until reset. Test travel followed by a better chain.
- **Event prices change after travel.** The owner record omits origin lake. A plain Pebble Crimson Koi displayed 51,840 coins at Blinkfrost in Lune. The server paid 360. Weakest-slot selection makes the same mistake. Send the saved lake and use it for both views. See `server/OwnerSnapshot.luau:72–81`, `client/Util/AquariumModel.luau:61–73`, `client/Controllers/SkipController.luau:275–290` and `server/Pipeline/CatchToAquarium.luau:523–529`.
- **Controller users lack a route to key menus.** `client/UI/UIKit.luau:179–187` disables HUD selection. `client/Util/InputMap.luau:5–14` maps only Aquarium, Shop, Lakes and Quests. Pets, Jobs and Invite depend on rail callbacks in `client/Controllers/HUDController.luau:198–202`. Add a focusable menu route and verify controller-only navigation.
- **Paid coins could fund random eggs.** Starter Pack and Coin Splash credit the wallet used by hatching. The hatch path checks funds and egg gates without distinguishing paid coins. Product IDs are zero today. Before enabling sales, keep egg funds earned-only or apply the applicable paid-random restrictions and odds disclosure to this path. See `shared/Config/Products.luau:83–91,112–114`, `server/Products.luau:39–48`, `server/PetRules.luau:61–74,126–128` and `server/Services/PetService.luau:107–124`.
- **Night claim limits reset on reconnect.** `server/Services/NightService.luau:42–48,85,106,130,261–264` drops the claim record on leave. The same target and slot returned true, false, then true with a fresh claim table. Persist the active slot and claimed targets with the award to enforce the per-event cap.

### P2 · Polish and test gaps

- **First placement goes missing from analytics.** Placement commits step five before the service tries to advance to five again. Lune returned 5 both times. Only an advance logs the event. Emit it once after placement commits. See `server/Pipeline/CatchToAquarium.luau:429–437`, `server/Services/AquariumService.luau:149–151` and `server/Services/OnboardingService.luau:39–48`.
- **The bucket toast claims a sale that never happened.** With 50 Rare catches, Lune returned false and no sale. The mapped text says “Bucket full — auto-sold”. Tell the player to make room. See `server/Services/SkipService.luau:694–698,751–755`, `client/Util/NoticeMap.luau:33` and `shared/Config/Strings.luau:389`.
- **Dock Job hits can pop in empty water.** `server/Services/FunService.luau:289–299,339–342` removes the target immediately. `client/Controllers/FunController.luau:211–215,613–626` destroys missing targets before the delayed pop, then guesses a midpoint or uses another target of the same kind. Send target ID and impact position. Keep the marker until its bounce.
- **The simulator counts night species toward lake gates.** `out/repo/tests/econ/lib/Simulate.luau:324–325,501–510` counts every non-event species. `server/LakeRules.luau:17–26` counts regulars only. Excluding night species from that counter in memory left both 200-seed stacked medians unchanged. Align the rule and add a five-regulars-plus-one-night test.

## 4. Manual steps before publishing

1. **Rebuild after fixes.** Run all four gates again. Set server capacity to four. Open the rebuilt place in Studio with Output visible. Check fresh and returning profiles, first three throws, Keep and recovery, first income, equip, travel, full tank, bulk sale, daily claims and rejoin.
2. **Import the 51 world FBXs** from `art/models/world/` under the experience owner. Preserve names and pivots. Wire approved Model IDs in `common/shared/Config/WorldModels.luau:5–55`. All 51 are zero today. Verify facing, collision, signs, 59% glass and streaming out and back. Keep the 55 v7 IDs. Test permissions, late and failed loads, hidden forms, Huge scale and follower pivots.
3. **Clear and audition audio.** Set `whoosh`, `bedMistwood` and `bedGlacier` in `common/shared/Config/Audio.luau:46–85`. Resolve the other 19 silent cues, especially both Perfect locks and the Ripplejaw warning. Check the 16 populated cues, mute, sliders and crossfades. Update `tests/sim/Release.luau:68–69` when wiring the three IDs because it currently requires zero.
4. **Run a four-client session** on desktop, low-end phone in both orientations, tablet and controller. Fill all plots. Play a full 25-minute cycle under latency. Check target contact, visits, gifts, referrals, reconnects and frame time. Require at least 30 fps on the low-end phone and no Output errors.
5. **Configure only cleared offers.** Verify the six passes, products, group and code campaigns or leave them disabled. Test restricted and eligible accounts, odds before payment, cancellation, duplicate receipts, saves and cross-server delivery in a private test experience.
6. **Review the strongest Full sequence.** Record both early turns and a grab with a second client observing. Toggle Mild and reduced settings mid-effect. Verify local-only prey, intact avatars, no red injury effects, no lingering spray and clean HUD and store media. Submit repeated violence, heavy stylized blood, fear and any paid random items accurately. Follow `docs/design/gore-v1.md` §§1, 8–9. Plan for age-checked 16+ pending Roblox's rating.
