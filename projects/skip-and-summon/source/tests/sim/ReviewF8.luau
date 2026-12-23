--!strict

-- F8: one compensation flag blocks every one-time pack, onboarding hints stay
-- within 8 words, 150% text scrolls the sheet, and a selected card carries a second ring.

return function(t: any)
	local fs = require("@lune/fs")
	local Products = t.load("common/server/Products.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local IndexModel = t.load("common/client/Util/IndexModel.luau")
	local LayoutPlan = t.load("common/client/Util/LayoutPlan.luau")
	local MenuRow = t.load("common/client/Util/MenuRow.luau")
	local OnboardingPlan = t.load("common/client/Util/OnboardingPlan.luau")
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local TextScale = t.load("common/client/Util/TextScale.luau")
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local Presentation = t.load("common/client/Util/Presentation.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")

	local function profile(seed)
		local data = if seed == nil then ProfileSchema.template() else seed
		return {
			Data = data,
			LastSavedData = ProfileSchema.migrate(data),
			active = true,
			save = "copy",
			IsActive = function(self)
				return self.active
			end,
			Save = function(self)
				if self.save == "copy" then
					self.LastSavedData = ProfileSchema.migrate(self.Data)
				end
			end,
		}
	end

	local function row(key: string, extra)
		local def = {
			key = key,
			name = key,
			price = 99,
			productId = 11,
			paidRandom = key == "StarterPack",
		}
		if extra ~= nil then
			for field, value in extra do
				def[field] = value
			end
		end
		return def
	end

	local seeded = ProfileSchema.template()
	seeded.OneTime.StarterPack = true
	seeded.OneTimeComp.RestrictedStarter = true
	local player = profile(seeded)
	local starter = Products.compile({
		row("StarterPack", {
			once = true,
			item = "LuckPotionPaid",
			amount = 3,
			incomeMinutes = 20,
			minCoins = 5000,
			trail = "Starter Ripple",
		}),
	})
	local decision = ReceiptHandler.process(player, {
		PurchaseId = "cross-flag",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = starter[11] },
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "eligible"
		end,
		incomePerSec = 100,
		eventMult = 2,
	})
	t.assertEq(decision, "PurchaseGranted", "a flagged account still records the receipt")
	t.assertEq(player.Data.Coins, 0, "another pack's flag blocks the payout")
	t.assertEq(player.Data.OneTimeComp.RestrictedStarter, true, "the existing flag stays")
	t.assertEq(player.Data.OneTimeComp.StarterPack, nil, "the blocked pack does not set a new flag")
	t.assertEq(player.Data.Items.LuckPotionPaid, 0, "the blocked repeat grants no potions")

	local function words(text: string): number
		return OnboardingPlan.words(text)
	end
	local function verbFirst(text: string): boolean
		local first = string.match(text, "^(%a+)")
		if first == nil then
			return false
		end
		return first == "Tap" or first == "Place" or first == "Confirm" or first == "Buy" or first == "Equipped"
	end
	for _, line in OnboardingPlan.shortCopy() do
		t.assertEq(words(line) <= 8, true, `onboarding hint stays within 8 words: {line}`)
		t.assertEq(verbFirst(line), true, `onboarding hint is verb-first: {line}`)
	end
	for _, line in Strings.onboard do
		t.assertEq(words(line) <= 8, true, `onboard line stays within 8 words: {line}`)
	end
	t.assertEq(Strings.onboard.flatSlate, "Buy Flat Slate for 200 coins", "the shop hint says what to buy")

	local factor = TextScale.factor("Enum.PreferredTextSize.Large")
	t.assertEq(factor, 1.5, "large text is 150%")
	t.assertEq(TextScale.apply("Enum.PreferredTextSize.Large"), 1.5, "apply stores 150%")
	local _, cardH = LayoutPlan.indexGrid(844, 390)
	local _, _, scaleY, offsetY = LayoutPlan.menu("Index", 844, 390)
	local panelH = scaleY * 390 + offsetY
	local slot = panelH - 104 - 56
	local content = cardH * 2 + LayoutPlan.frame(844, 390).gap
	t.assertEq(LayoutPlan.bodyScrolls(slot, content, 1), false, "the index grid fits at 100%")
	t.assertEq(LayoutPlan.bodyScrolls(slot, content, factor), true, "the index grid exceeds the panel at 150%")
	t.assertEq(LayoutPlan.bodyScrolls(cardH, cardH, factor), true, "a card grows past its box at 150%")
	t.assertEq(LayoutPlan.grown(cardH, 1), cardH, "100% text keeps the authored card height")
	local sheet = fs.readFile(t.root .. "/common/client/UI/Sheet.luau")
	t.assertEq(
		string.find(sheet, "LayoutPlan.bodyScrolls", 1, true) ~= nil,
		true,
		"the sheet asks when the body scrolls"
	)
	t.assertEq(
		string.find(sheet, "body.AutomaticCanvasSize = Enum.AutomaticSize.Y", 1, true) ~= nil,
		true,
		"the sheet body scrolls on Y"
	)
	TextScale.apply("")

	local shop = ClientStore.empty()
	shop.unlocked = { [1] = true }
	local stones = ShopModel.rows(shop, "Stones")
	local pebble = nil
	local slate = nil
	for _, card in stones do
		if card.id == "stone:1:equipped" then
			pebble = card
		elseif string.sub(card.id, 1, 8) == "stone:2:" then
			slate = card
		end
	end
	t.assertEq(pebble ~= nil, true, "the equipped stone card")
	assert(pebble ~= nil, "equipped stone")
	local ring = MenuRow.selectionRing(pebble.id, pebble.focus)
	t.assertEq(ring ~= nil, true, "the equipped stone carries a focus ring")
	assert(ring ~= nil, "focus ring")
	t.assertEq(ring.px, Presentation.strokePx, "the inner ring is 2 px")
	t.assertEq(ring.color, Presentation.paper, "the inner ring uses the highlight colour")
	t.assertEq(slate ~= nil, true, "an unequipped stone card")
	assert(slate ~= nil, "unequipped stone")
	t.assertEq(MenuRow.selectionRing(slate.id, slate.focus), nil, "an unselected stone has no inner ring")
	local picked = MenuRow.selectionRing(slate.id, true)
	t.assertEq(picked ~= nil, true, "selecting that stone carries the ring")
	assert(picked ~= nil, "picked ring")
	t.assertEq(picked.px, 2, "a selected stone uses a 2 px ring")
	t.assertEq(MenuRow.selectionRing("product:LuckPotion", true), nil, "a product card has no gear ring")

	local launchers = ShopModel.rows(shop, "Launchers")
	local hand = nil
	for _, card in launchers do
		if card.id == "launcher:1:equipped" then
			hand = card
		end
	end
	t.assertEq(hand ~= nil, true, "the equipped launcher card")
	assert(hand ~= nil, "equipped launcher")
	t.assertEq(MenuRow.selectionRing(hand.id, hand.focus) ~= nil, true, "the equipped launcher carries the ring")

	local indexState = ClientStore.empty()
	indexState.index = { [101] = 1 }
	local caught = IndexModel.rows(indexState, 1, 101, nil)
	local fresh = nil
	for _, card in caught do
		if card.id == "index:101" then
			fresh = card
		end
	end
	t.assertEq(fresh ~= nil, true, "the new index card")
	assert(fresh ~= nil, "index card")
	t.assertEq(fresh.focus, true, "a new catch is selected")
	local indexRing = MenuRow.selectionRing(fresh.id, fresh.focus)
	t.assertEq(indexRing ~= nil, true, "the index card carries the ring")
	assert(indexRing ~= nil, "index ring")
	t.assertEq(indexRing.px, 2, "the index ring is 2 px")
	t.assertEq(indexRing.color, Presentation.paper, "the index ring uses the highlight colour")
end
