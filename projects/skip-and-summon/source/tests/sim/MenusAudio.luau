--!strict

-- any: runner harness
return function(t: any)
	local Audio = t.load("common/shared/Config/Audio.luau")
	local AudioPlan = t.load("common/client/Util/AudioPlan.luau")
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local FocusPlan = t.load("common/client/Util/FocusPlan.luau")
	local IndexModel = t.load("common/client/Util/IndexModel.luau")
	local LayoutPlan = t.load("common/client/Util/LayoutPlan.luau")
	local LeaderboardModel = t.load("common/client/Util/LeaderboardModel.luau")
	local OnboardingPlan = t.load("common/client/Util/OnboardingPlan.luau")
	local SettingsModel = t.load("common/client/Util/SettingsModel.luau")
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")

	local function near(actual: number, expected: number, name: string)
		t.assertNear(actual, expected, 0.0001, name)
	end

	t.assertEq(AudioPlan.duckGain({ "reveal", "menu" }), AudioPlan.db(-3), "reveal duck wins over menu")
	t.assertEq(AudioPlan.duckGain({}), 1, "no duck is unity")
	t.assertEq(AudioPlan.duckSeconds(1, AudioPlan.db(-3), "reveal"), 0.060, "reveal attack is 60 ms")
	t.assertEq(AudioPlan.duckSeconds(AudioPlan.db(-3), 1, "reveal"), 0.220, "reveal release is 220 ms")
	t.assertEq(AudioPlan.crossfadeSec(false), 1, "lake travel is 1 s")
	t.assertEq(AudioPlan.crossfadeSec(true), 0.900, "blood travel is 0.9 s")
	t.assertEq(AudioPlan.otherSlot(1), 2, "slot 1 crosses to slot 2")
	t.assertEq(AudioPlan.otherSlot(2), 1, "slot 2 crosses to slot 1")
	near(AudioPlan.trim(-12, 0.6) * 0.6, AudioPlan.db(-12), "music trim lands on -12 dBr")
	near(
		AudioPlan.finalGain(AudioPlan.trim(-12, 0.6), 1, AudioPlan.db(-3)) * 0.6,
		AudioPlan.db(-15),
		"reveal duck lands on -15 dBr"
	)
	t.assertEq(AudioPlan.volume(60), 0.60, "music slider 60")
	t.assertEq(AudioPlan.volume(80), 0.80, "sfx slider 80")
	t.assertEq(AudioPlan.volume(70), 0.70, "ui slider 70")
	t.assertEq(AudioPlan.stemCount(4), 0, "chain 4 has no stem")
	t.assertEq(AudioPlan.stemCount(5), 1, "chain 5 fades the first stem")
	t.assertEq(AudioPlan.stemCount(10), 2, "chain 10 fades the second stem")
	t.assertEq(AudioPlan.stemDb(1), -9, "first stem is -9 dB")
	t.assertEq(AudioPlan.stemDb(2), -12, "second stem is -12 dB")
	t.assertEq(AudioPlan.bedDb(1), -22, "pebble bed")
	t.assertEq(AudioPlan.bedDb(2), -24, "mistwood bed")
	t.assertEq(AudioPlan.bedDb(3), -23, "glacier bed")
	t.assertEq(AudioPlan.weatherDb(2), 2, "wind lifts the bed")
	t.assertEq(AudioPlan.weatherDb(1), 0, "rain does not lift the bed")
	t.assertEq(AudioPlan.rainWash(1), true, "rain uses the wash")
	t.assertEq(AudioPlan.spotDelay(1, 0), 12, "bird spot starts at 12 s")
	t.assertEq(AudioPlan.spotDelay(1, 1), 22, "bird spot ends at 22 s")
	t.assertEq(AudioPlan.spotDelay(2, 0), 18, "owl spot starts at 18 s")
	t.assertEq(AudioPlan.spotDelay(3, 0.5), 0, "glacier has no periodic spot")
	t.assertEq(AudioPlan.sine(0), 0, "sine fade starts at 0")
	t.assertEq(AudioPlan.sine(1), 1, "sine fade ends at 1")
	t.assertEq(AudioPlan.musicCue(1, true), "musicBlood", "blood replaces the lake loop")
	t.assertEq(AudioPlan.musicCue(2, false), "musicMistwood", "mistwood loop")
	t.assertEq(AudioPlan.voiceCap(false), 5, "steady voice cap")
	t.assertEq(AudioPlan.voiceCap(true), 6, "travel voice cap")
	t.assertEq(Audio.slots, 2, "two music slots")
	for cue, hint in Audio.hints do
		local id = Audio.ids[cue]
		t.assertEq(hint ~= "", true, `search hint stays for {cue}`)
		t.assertEq(type(id) == "number" and id >= 0, true, `asset id is a number for {cue}`)
	end

	local function guide(patch: { [string]: any }): any
		local ctx = {
			step = 1,
			throwsDone = 0,
			phase = "Power",
			coins = 0,
			reduced = false,
			ageMs = 0,
			menuOpen = false,
			revealOpen = false,
			confirm = false,
		}
		for key, value in patch do
			ctx[key] = value
		end
		return OnboardingPlan.cue(ctx)
	end

	t.assertEq(OnboardingPlan.handOffset(0, false), 0, "hand starts at rest")
	t.assertEq(OnboardingPlan.handOffset(180, false), 8, "hand reaches 8 px")
	t.assertEq(OnboardingPlan.handOffset(180, true), 8, "reduced hand stays at 8 px")
	t.assertNear(OnboardingPlan.pulseScale(275, false, "skip"), 1.05, 0.0001, "skip pulse peaks at 5%")
	t.assertEq(OnboardingPlan.pulseScale(1100, false, "skip"), 1, "pulse rests after two cycles")
	t.assertEq(OnboardingPlan.pulseScale(275, true, "skip"), 1, "reduced pulse is still")
	t.assertEq(OnboardingPlan.arrowBob(100, true), 0, "reduced arrow does not bob")
	local first = guide({ ageMs = 0 })
	t.assertEq(first.hand, false, "the hand waits half a second")
	t.assertEq(first.dim, false, "no dim on the first beat")
	t.assertEq(first.blocks, false, "the first beat does not block taps")
	local shown = guide({ ageMs = 500 })
	t.assertEq(shown.hand, true, "the hand appears at 500 ms")
	t.assertEq(shown.handOffset, 0, "the hand offset starts when it appears")
	local moved = guide({ ageMs = 680 })
	t.assertEq(moved.handOffset, 8, "the hand has traveled 8 px at 680 ms")
	t.assertEq(guide({ step = 2, phase = "Angle" }).text, Strings.skip.hintAngle, "throw two asks for the angle")
	t.assertEq(guide({ phase = "Flight" }).text, "", "flight clears the hand")
	local place = guide({ step = 4, phase = "Reveal", revealOpen = true })
	t.assertEq(place.hand, false, "place has no hand")
	t.assertEq(place.arrow, true, "place points at the tank")
	t.assertEq(place.text, Strings.reveal.place, "place copy")
	local confirm = guide({ step = 4, phase = "Reveal", revealOpen = true, confirm = true })
	t.assertEq(confirm.text, Strings.reveal.confirm, "confirm copy")
	t.assertEq(confirm.target, "confirm", "confirm pulses the confirm button")
	local shop = guide({ step = 6, throwsDone = 3, coins = 200, phase = "Power" })
	t.assertEq(shop.target, "shop", "the shop button pulses at 200 coins")
	t.assertEq(shop.text, Strings.onboard.flatSlate, "flat slate copy stays the GDD line")
	t.assertEq(guide({ menuOpen = true, step = 1 }).hand, false, "a menu pauses the hand")
	for _, line in OnboardingPlan.shortCopy() do
		t.assertEq(OnboardingPlan.words(line) <= 8, true, `hint stays within 8 words: {line}`)
		t.assertEq(#line <= 44, true, `hint stays within 44 characters: {line}`)
	end
	t.assertEq(OnboardingPlan.shouldReplay(5, 8, 0, 0, false), true, "idle 5 s replays")
	t.assertEq(OnboardingPlan.shouldReplay(5, 8, 2, 0, false), false, "replay stops after two")
	t.assertEq(OnboardingPlan.shouldReplay(5, 8, 0, 0, true), false, "a menu pauses replay")
	local phone = LayoutPlan.uiScale(320, 320)
	t.assertEq(phone < 1, true, "a 320 px screen scales down")
	t.assertEq(LayoutPlan.touchPx(phone) * phone >= 44, true, "scaled controls stay at least 44 px")
	t.assertEq(LayoutPlan.shopColumns(400, 800), 2, "portrait shop is 2 columns")
	t.assertEq(LayoutPlan.shopColumns(900, 500), 3, "phone landscape shop is 3 columns")
	t.assertEq(LayoutPlan.shopColumns(1280, 720), 4, "desktop shop is 4 columns")
	local indexCols, indexH, indexArt = LayoutPlan.indexGrid(400, 800)
	t.assertEq(indexCols, 2, "portrait index columns")
	t.assertEq(indexH, 136, "portrait index card height")
	t.assertEq(indexArt, 64, "portrait index art")
	local deskCols, deskH, deskArt = LayoutPlan.indexGrid(1280, 720)
	t.assertEq(deskCols, 5, "desktop index columns")
	t.assertEq(deskH, 156, "desktop index card height")
	t.assertEq(deskArt, 64, "desktop index art")
	t.assertEq(LayoutPlan.cellWidth(100, 2, 8), 46, "cell width subtracts the gap")

	t.assertEq(
		FocusPlan.initial("settings", { "Close", "setting:Music:up" }),
		"setting:Music:up",
		"settings focus starts on a control"
	)
	local shopFocus = FocusPlan.initial("shopBuy", { "detail:stone:2:buy", "Close" })
	t.assertEq(shopFocus, "Close", "a shop buy is not the default focus")
	t.assertEq(
		FocusPlan.initial("shopDetail", { "detail:product:1", "detail:product:1:buy", "Close" }),
		"detail:product:1",
		"details can take focus"
	)

	t.assertEq(SettingsModel.snap(64), 60, "slider snaps to tens")
	t.assertEq(SettingsModel.fromTrack(60, 14.4, 144), 70, "a tenth of the track is ten points")
	local restored, restoredMark = SettingsModel.resolve(60, 70, false)
	t.assertEq(restored, 60, "a failed save restores the slider")
	t.assertEq(restoredMark, false, "a failed save hides the check")
	local saved, savedMark = SettingsModel.resolve(60, 70, true)
	t.assertEq(saved, 70, "a good save keeps the new value")
	t.assertEq(savedMark, true, "a good save shows the check")

	local shopState = ClientStore.empty()
	shopState.ready = true
	shopState.restricted = false
	shopState.coins = 200
	shopState.unlocked = { [1] = true }
	local goalRows = ShopModel.rows(shopState, "Stones", { pending = "", thanks = "" })
	local slate = nil
	for _, row in goalRows do
		if row.id == "stone:2:buy" then
			slate = row
		end
	end
	t.assertEq(slate ~= nil, true, "flat slate row exists")
	t.assertEq(slate.goal, true, "flat slate is the next goal")
	t.assertEq(string.find(slate.detail, Strings.shop.nextGoal, 1, true), 1, "next-goal edge")
	local pendingRows = ShopModel.rows(shopState, "Stones", { pending = "stone:2", thanks = "" })
	for _, row in pendingRows do
		if row.id == "stone:2:buy" then
			slate = row
		end
	end
	t.assertEq(slate.detail, Strings.shop.pending, "the card says it is confirming")
	t.assertEq(slate.enabled, false, "a pending card cannot be tapped again")
	local thanksRows = ShopModel.rows(shopState, "Stones", { pending = "", thanks = "stone:2" })
	for _, row in thanksRows do
		if row.id == "stone:2:buy" then
			slate = row
		end
	end
	t.assertEq(string.sub(slate.detail, 1, 7), "Thanks!", "the card says thanks")

	local indexState = ClientStore.empty()
	indexState.ready = true
	local hidden = IndexModel.rows(indexState, 1, nil, nil)
	local silhouette = nil
	for _, row in hidden do
		if row.art == "silhouette" then
			silhouette = row
			break
		end
	end
	t.assertEq(silhouette ~= nil, true, "uncaught cards use a silhouette")
	t.assertEq(silhouette.enabled, true, "a silhouette can expand")
	local creatureId = tonumber(string.match(silhouette.id, "^index:(%d+)"))
	local creatureName = ""
	for _, def in Creatures.list do
		if def.id == creatureId then
			creatureName = def.name
		end
	end
	t.assertEq(silhouette.text == creatureName, false, "a silhouette hides the name")
	t.assertEq(IndexModel.fresh({}, { [creatureId] = 1 }), creatureId, "a new catch is the highlight id")
	t.assertEq(IndexModel.fresh({ [creatureId] = 1 }, { [creatureId] = 2 }), nil, "a repeat catch is not fresh")
	indexState.index = { [creatureId] = 1 }
	local openId = `index:{creatureId}`
	local opened = IndexModel.rows(indexState, 1, creatureId, openId)
	local caught = nil
	for _, row in opened do
		if row.id == openId then
			caught = row
		end
	end
	t.assertEq(caught.art, "icon", "a caught card shows its icon")
	t.assertEq(caught.highlight, true, "a fresh catch is highlighted")
	t.assertEq(caught.status, "open", "tap-to-expand marks the card open")

	t.assertEq(#LeaderboardModel.boards(), 4, "four leaderboards")
	t.assertEq(LeaderboardModel.scopes(2)[2], 2, "aquarium value skips weekly")
	t.assertEq(#LeaderboardModel.scopes(2), 2, "aquarium value has two scopes")
	t.assertEq(LeaderboardModel.scopes(4)[1], 1, "top aquariums starts on weekly")
	t.assertEq(LeaderboardModel.status(0, 3, false, 0, false), "error", "three seconds without a page is an error")
	t.assertEq(LeaderboardModel.status(0, 1, true, 0, false), "empty", "an arrived empty page is empty")
	local errorRows = LeaderboardModel.rows(1, 0, "error", {})
	t.assertEq(errorRows[#errorRows].id, "lb:retry", "an error offers retry")

	local stepped = ClientStore.applySnapshot(ClientStore.empty(), {
		coins = 0,
		data = {
			onboardingStep = 4,
			ownedStones = {},
			ownedLaunchers = {},
		},
	})
	t.assertEq(stepped.onboardingStep, 4, "a snapshot copies the onboarding step")
	local zero = ClientStore.applySnapshot(stepped, {
		coins = 0,
		data = {
			onboardingStep = 0,
			ownedStones = {},
			ownedLaunchers = {},
		},
	})
	t.assertEq(zero.onboardingStep, 0, "step 0 is a real step")
end
