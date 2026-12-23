--!strict

-- F6: owned one-time packs, unpublished ids, confirm timeout, post-grant
-- pcall, neighbour badge refresh, departed tank rows, and AppleDouble skips.

return function(t: any)
	local fs = require("@lune/fs")
	local ClientStore = t.load("common/client/Util/ClientStore.luau")
	local NoticeMap = t.load("common/client/Util/NoticeMap.luau")
	local ShopFlow = t.load("common/client/Util/ShopFlow.luau")
	local ShopModel = t.load("common/client/Util/ShopModel.luau")
	local Notices = t.load("common/server/Config/Notices.luau")
	local Products = t.load("common/server/Products.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local QuoteBook = t.load("common/server/QuoteBook.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local ReceiptNotify = t.load("common/server/ReceiptNotify.luau")
	local TankBadge = t.load("common/server/TankBadge.luau")
	local TankRate = t.load("common/server/TankRate.luau")
	local ProductConfig = t.load("common/shared/Config/Products.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local Formulas = t.load("common/shared/Util/Formulas.luau")
	local QuotePrompt = t.load("common/shared/Util/QuotePrompt.luau")
	local Include = t.load("tests/lib/include.luau")

	local function findRow(rows, id: string)
		for _, row in rows do
			if row.id == id or row.text == id then
				return row
			end
		end
		return nil
	end

	local function profile()
		local data = ProfileSchema.template()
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

	local function row(key: string, productId: number, paidRandom: boolean, extra)
		local def = {
			key = key,
			name = key,
			price = 99,
			productId = productId,
			paidRandom = paidRandom,
		}
		if extra ~= nil then
			for field, value in extra do
				def[field] = value
			end
		end
		return def
	end

	local function buy(handler, purchaseId: string, incomePerSec: number, policy)
		local player = profile()
		local archive = ReceiptHandler.memoryArchive()
		local decision = ReceiptHandler.process(player, {
			PurchaseId = purchaseId,
			ProductId = 11,
			PlayerId = 7,
		}, {
			products = { [11] = handler },
			archive = archive,
			policy = policy,
			incomePerSec = incomePerSec,
		})
		return decision, player, archive
	end

	t.assertEq(QuoteBook.promptGate(11, true, true, true), "owned", "owned one-time pack is refused")
	t.assertEq(QuoteBook.promptGate(11, true, false, true), "ok", "unowned one-time pack may prompt")
	t.assertEq(QuoteBook.promptGate(11, true, false, false), "closed", "one-time pack without data fails closed")
	t.assertEq(QuoteBook.promptGate(0, true, false, true), "unpublished", "id 0 never prompts")
	t.assertEq(QuotePrompt.allow(true, false, false, false, 0), false, "client refuses catalog id 0")
	t.assertEq(Notices.AlreadyOwned, NoticeMap.code.AlreadyOwned, "owned notice code matches")
	t.assertEq(NoticeMap.text(Notices.AlreadyOwned), Strings.toast.already, "client shows already bought")
	t.assertEq(NoticeMap.clearsShop(Notices.AlreadyOwned), true, "owned notice clears confirming")

	local quoteSrc = fs.readFile(t.root .. "/common/server/Services/QuoteService.luau")
	local confirmAt = string.find(quoteSrc, "function QuoteService.confirm", 1, true)
	t.assertEq(confirmAt ~= nil, true, "confirm exists")
	local confirmStart = confirmAt :: number
	local nextFn = string.find(quoteSrc, "\nfunction ", confirmStart + 1, true)
	local confirmEnd = if nextFn == nil then #quoteSrc else nextFn
	local confirmBody = string.sub(quoteSrc, confirmStart, confirmEnd)
	t.assertEq(string.find(confirmBody, "denyPrompt", 1, true) ~= nil, true, "confirm refuses before the prompt")
	local promptAt = string.find(confirmBody, "PurchasePrompt.Fire", 1, true)
	local denyAt = string.find(confirmBody, "denyPrompt", 1, true)
	t.assertEq(
		denyAt ~= nil and promptAt ~= nil and (denyAt :: number) < (promptAt :: number),
		true,
		"gate runs before PurchasePrompt"
	)

	local starter = Products.compile({
		row("StarterPack", 11, true, {
			once = true,
			item = "LuckPotionPaid",
			amount = 3,
			incomeMinutes = 20,
			minCoins = 5000,
			trail = "Starter Ripple",
		}),
	})
	local eligible = function()
		return "eligible"
	end
	local income = 10
	local coinLine = Formulas.incomeMinutes(income, 20, 5000)
	local firstDecision, starterPlayer, starterArchive = buy(starter[11], "pack-1", income, eligible)
	t.assertEq(firstDecision, "PurchaseGranted", "first starter pack grants")
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "first pack grants potions")
	t.assertEq(starterPlayer.Data.Coins, coinLine, "first pack grants its coin line")
	t.assertEq(starterPlayer.Data.OneTime.StarterPack, true, "first pack sets the flag")

	local again = ReceiptHandler.process(starterPlayer, {
		PurchaseId = "pack-2",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = starter[11] },
		archive = starterArchive,
		policy = eligible,
		incomePerSec = income,
	})
	t.assertEq(again, "PurchaseGranted", "repeat starter receipt is saved")
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "repeat starter does not grant potions")
	t.assertEq(starterPlayer.Data.Cosmetics.Trail, "Starter Ripple", "repeat starter does not change the trail")
	t.assertEq(
		starterPlayer.Data.Coins,
		coinLine + ProductConfig.oneTimeRepeatFloor,
		"repeat starter credits the floor once"
	)

	local replay = ReceiptHandler.process(starterPlayer, {
		PurchaseId = "pack-2",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = starter[11] },
		archive = starterArchive,
		policy = eligible,
		incomePerSec = income,
	})
	t.assertEq(replay, "PurchaseGranted", "same PurchaseId is granted without paying twice")
	t.assertEq(
		starterPlayer.Data.Coins,
		coinLine + ProductConfig.oneTimeRepeatFloor,
		"the same PurchaseId does not pay the floor again"
	)

	local restricted = Products.compile({
		row("RestrictedStarter", 11, false, {
			once = true,
			restrictedOnly = true,
			trail = "Starter Ripple",
		}),
	})
	local restrictedDecision, restrictedPlayer, restrictedArchive = buy(restricted[11], "rest-1", income, nil)
	t.assertEq(restrictedDecision, "PurchaseGranted", "restricted starter grants")
	t.assertEq(restrictedPlayer.Data.Coins, 0, "restricted starter's first grant has no coins")
	t.assertEq(restrictedPlayer.Data.OneTime.RestrictedStarter, true, "restricted starter sets the flag")
	local restrictedAgain = ReceiptHandler.process(restrictedPlayer, {
		PurchaseId = "rest-2",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = restricted[11] },
		archive = restrictedArchive,
		incomePerSec = income,
	})
	t.assertEq(restrictedAgain, "PurchaseGranted", "repeat restricted receipt is saved")
	t.assertEq(
		restrictedPlayer.Data.Coins,
		ProductConfig.oneTimeRepeatFloor,
		"repeat restricted credits the coin floor"
	)
	t.assertEq(restrictedPlayer.Data.Items.LuckPotionPaid, 0, "repeat restricted grants no potions")
	local restrictedReplay = ReceiptHandler.process(restrictedPlayer, {
		PurchaseId = "rest-2",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = restricted[11] },
		archive = restrictedArchive,
		incomePerSec = income,
	})
	t.assertEq(restrictedReplay, "PurchaseGranted", "restricted replay is saved")
	t.assertEq(restrictedPlayer.Data.Coins, ProductConfig.oneTimeRepeatFloor, "restricted compensation is idempotent")
	t.assertEq(ProductConfig.oneTimeRepeatFloor, 5000, "repeat floor is the starter pack minimum")

	local shop = ClientStore.empty()
	shop.restricted = false
	local boosts = ShopModel.rows(shop, "Boosts", { pending = "", thanks = "" })
	local potion = findRow(boosts, "Luck Potion")
	t.assertEq(potion ~= nil, true, "luck potion row")
	assert(potion ~= nil, "potion")
	t.assertEq(potion.enabled, false, "id 0 buy is disabled")
	t.assertEq(string.find(potion.detail, Strings.shop.soon, 1, true) ~= nil, true, "id 0 says Coming soon")
	t.assertEq(string.find(potion.detail, Strings.shop.buy, 1, true) == nil, true, "id 0 does not say Buy")
	local passes = ShopModel.rows(shop, "Robux", { pending = "", thanks = "" })
	local pass = findRow(passes, "pass:AutoSkip")
	t.assertEq(pass ~= nil, true, "auto skip row")
	assert(pass ~= nil, "pass")
	t.assertEq(pass.enabled, false, "pass id 0 is disabled")
	t.assertEq(string.find(pass.detail, Strings.shop.soon, 1, true) ~= nil, true, "pass id 0 says Coming soon")
	t.assertEq(Notices.Unpublished, NoticeMap.code.Unpublished, "unpublished notice code matches")
	t.assertEq(NoticeMap.text(Notices.Unpublished), Strings.toast.soon, "client shows Coming soon")
	t.assertEq(NoticeMap.clearsShop(Notices.Unpublished), true, "unpublished notice clears confirming")

	local keys = ProductConfig.missingKeys()
	t.assertEq(#keys, #ProductConfig.passes + #ProductConfig.products, "every placeholder id is listed")
	local warning, warned = ProductConfig.takeWarning("server", false)
	t.assertEq(
		warning,
		`server: Roblox ids are 0, shop shows Coming soon: {table.concat(keys, ", ")}`,
		"startup warn lists the missing keys"
	)
	local second, still = ProductConfig.takeWarning("client", warned)
	t.assertEq(second, nil, "startup warn fires once")
	t.assertEq(still, true, "the warn flag stays set")
	local warningText = warning :: string
	t.assertEq(string.find(warningText, "StarterPack", 1, true) ~= nil, true, "warn names StarterPack")
	t.assertEq(string.find(warningText, "AutoSkip", 1, true) ~= nil, true, "warn names AutoSkip")

	local held, waiting = ShopFlow.confirmAge("product:1", 100, 100 + ShopFlow.confirmSec - 1)
	t.assertEq(held, "product:1", "confirm stays inside the window")
	t.assertEq(waiting, "", "no notice inside the window")
	local cleared, timed = ShopFlow.confirmAge("product:1", 100, 100 + ShopFlow.confirmSec)
	t.assertEq(cleared, "", "confirm times out")
	t.assertEq(timed, "timeout", "timeout asks for a notice")
	t.assertEq(Strings.shop.confirmLate, "Still confirming. Try again.", "timeout notice copy")
	local gear, gearNote = ShopFlow.confirmAge("stone:2", 1, 1000)
	t.assertEq(gear, "stone:2", "coin buys are not the robux confirm timer")
	t.assertEq(gearNote, "", "coin buys do not time out here")
	t.assertEq(ShopFlow.ownershipWins("StarterPack", { StarterPack = true }), true, "snapshot ownership wins")
	local ownedPending = if ShopFlow.ownershipWins("StarterPack", { StarterPack = true }) then "" else "product:1"
	local afterOwn, afterNote = ShopFlow.confirmAge(ownedPending, 100, 100 + ShopFlow.confirmSec)
	t.assertEq(afterOwn, "", "an owned snapshot is not confirming")
	t.assertEq(afterNote, "", "an owned snapshot does not show the timeout")

	local ran = { 0, 0 }
	local hookOk, hookErr = pcall(function()
		ReceiptNotify.run({
			function()
				ran[1] += 1
				error("reconcile failed")
			end,
			function()
				ran[2] += 1
			end,
		})
	end)
	t.assertEq(hookOk, true, "post-grant errors do not escape")
	t.assertEq(hookErr, nil, "post-grant pcall has no error")
	t.assertEq(ran[1], 1, "reconcile still ran")
	t.assertEq(ran[2], 1, "snapshot still ran after reconcile failed")
	local receiptSrc = fs.readFile(t.root .. "/common/server/Services/ReceiptService.luau")
	local notifyAt = string.find(receiptSrc, "ReceiptNotify.run", 1, true)
	local returnAt = string.find(receiptSrc, "return Enum.ProductPurchaseDecision.PurchaseGranted", 1, true)
	t.assertEq(
		notifyAt ~= nil and returnAt ~= nil and (notifyAt :: number) < (returnAt :: number),
		true,
		"post-grant hooks cannot block PurchaseGranted"
	)

	local data = ProfileSchema.template()
	data.Aquarium.Filter = 0
	data.Aquarium.Placed[1] = 1
	data.Creatures["1"] = {
		id = 101,
		m = {},
		s = false,
		h = false,
		t = 0,
		lake = 1,
		ob = false,
	}
	local placed = TankRate.perSec(data, false, 1)
	t.assertEq(placed > 0, true, "a placed creature has income")
	data.Aquarium.Filter = 10
	local filtered = TankRate.perSec(data, false, 1)
	t.assertEq(filtered > placed, true, "filter changes the resolved rate")
	local withPass = TankRate.perSec(data, true, 1)
	t.assertNear(withPass, filtered * 2, 1e-6, "coins pass changes the resolved rate")
	local withEvent = TankRate.perSec(data, false, 2)
	t.assertNear(withEvent, filtered * 2, 1e-6, "event multiplier changes the resolved rate")
	local mem = TankBadge.fresh()
	local send = false
	mem, send = TankBadge.step(mem, placed, 10, 5)
	t.assertEq(send, true, "a new rate is broadcast")
	mem, send = TankBadge.step(mem, placed, 12, 5)
	t.assertEq(send, false, "an unchanged rate is not broadcast")
	mem, send = TankBadge.step(mem, withEvent, 12, 5)
	t.assertEq(send, false, "a change inside the gap is held")
	mem, send = TankBadge.step(mem, withEvent, 15, 5)
	t.assertEq(send, true, "the held rate is sent when the gap elapses")
	local sentRate = mem.rate :: number
	t.assertNear(sentRate, withEvent, 1e-6, "the sent rate is the new one")

	local tanks = ClientStore.applyTank(ClientStore.empty(), {
		plot = 2,
		slots = { { creatureId = 101, muts = {}, shiny = false, huge = false } },
		decor = {},
		shells = 0,
		incomePerSec = placed,
	})
	tanks = ClientStore.applyTank(tanks, {
		plot = 3,
		slots = {},
		decor = {},
		shells = 1,
		incomePerSec = 4,
	})
	local left = ClientStore.dropPlot(tanks, 2)
	t.assertEq(#left.plots, 1, "departed plot row is removed")
	t.assertEq(left.plots[1].plot, 3, "other tanks stay")
	local absent = ClientStore.absentPlots(left, 8)
	local sawTwo = false
	for _, plot in absent do
		if plot == 2 then
			sawTwo = true
		end
	end
	t.assertEq(sawTwo, true, "the departed plot's badge is in the clear set")
	t.assertEq(#tanks.plots, 2, "drop does not edit the previous snapshot")
	local plotSrc = fs.readFile(t.root .. "/common/server/Services/PlotService.luau")
	t.assertEq(string.find(plotSrc, "PlotReleased.FireAll", 1, true) ~= nil, true, "server signals plot release")
	local stateSrc = fs.readFile(t.root .. "/common/client/Controllers/StateController.luau")
	t.assertEq(string.find(stateSrc, "dropPlot", 1, true) ~= nil, true, "client drops the released row")

	t.assertEq(Include.file("._ReviewF6.luau"), false, "AppleDouble files are not tests")
	t.assertEq(Include.file("ReviewF6.luau"), true, "real test files still run")
	t.assertEq(Include.file("report.luau"), false, "the econ report script is not a test")
	local ignore = fs.readFile(t.root .. "/.gitignore")
	t.assertEq(string.find(ignore, "._*", 1, true) ~= nil, true, "gitignore skips AppleDouble names")
	local runner = fs.readFile(t.root .. "/tests/run.luau")
	t.assertEq(string.find(runner, "Loader.includeTest", 1, true) ~= nil, true, "the runner asks includeTest")
end
