--!strict

-- F7: one-time compensation is once per account, plot release survives a failed
-- broadcast, and confirming purchases clear on owned, unpublished, and unknown notices.

return function(t: any)
	local fs = require("@lune/fs")
	local NoticeMap = t.load("common/client/Util/NoticeMap.luau")
	local ShopFlow = t.load("common/client/Util/ShopFlow.luau")
	local Notices = t.load("common/server/Config/Notices.luau")
	local Products = t.load("common/server/Products.luau")
	local PlotSeat = t.load("common/server/PlotSeat.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local TankBadge = t.load("common/server/TankBadge.luau")
	local Aquarium = t.load("common/shared/Config/Aquarium.luau")
	local ProductConfig = t.load("common/shared/Config/Products.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local Formulas = t.load("common/shared/Util/Formulas.luau")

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

	local function receipt(player, handler, archive, purchaseId: string, income: number, eventMult: number, policy)
		return ReceiptHandler.process(player, {
			PurchaseId = purchaseId,
			ProductId = 11,
			PlayerId = 7,
		}, {
			products = { [11] = handler },
			archive = archive,
			policy = policy,
			incomePerSec = income,
			eventMult = eventMult,
		})
	end

	local function reload(player, label: string)
		player:Save()
		local loaded, reason = ProfileSchema.migrate(player.LastSavedData)
		t.assertEq(reason, nil, label .. " reloads")
		assert(loaded ~= nil, label .. " reloads")
		t.assertEq(loaded.OneTimeComp[label] == true, true, label .. " flag survives save/load")
		return profile(loaded)
	end

	local income = 100
	local eventMult = 2
	local coinLine = Formulas.incomeMinutes(income, 20, 5000)
	local compensation = ProductConfig.oneTimeRepeatFloor * eventMult
	t.assertEq(ProductConfig.oneTimeRepeatFloor, 5000, "repeat floor is 5,000")
	t.assertEq(compensation, 10000, "compensation is the floor times the event multiplier")
	t.assertEq(coinLine > compensation, true, "the pack coin line is larger than one compensation")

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
	local eligible = function()
		return "eligible"
	end
	local starterPlayer = profile(nil)
	local starterArchive = ReceiptHandler.memoryArchive()
	local first = receipt(starterPlayer, starter[11], starterArchive, "pack-1", income, eventMult, eligible)
	t.assertEq(first, "PurchaseGranted", "first starter pack grants")
	t.assertEq(starterPlayer.Data.Coins, coinLine, "first pack pays its coin line")
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "first pack grants potions")
	t.assertEq(starterPlayer.Data.OneTime.StarterPack, true, "first pack sets ownership")
	t.assertEq(starterPlayer.Data.OneTimeComp.StarterPack, nil, "the first grant is not compensation")

	local paid = receipt(starterPlayer, starter[11], starterArchive, "pack-2", income, eventMult, eligible)
	t.assertEq(paid, "PurchaseGranted", "first repeat is saved")
	t.assertEq(
		starterPlayer.Data.Coins,
		coinLine + compensation,
		"first repeat pays the floor times the event multiplier"
	)
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "repeat does not grant potions")
	t.assertEq(starterPlayer.Data.Cosmetics.Trail, "Starter Ripple", "repeat does not change the trail")
	t.assertEq(starterPlayer.Data.OneTimeComp.StarterPack, true, "first repeat sets the compensation flag")
	t.assertEq(starterPlayer.LastSavedData.OneTimeComp.StarterPack, true, "the flag is in the saved snapshot")
	t.assertEq(ReceiptHandler.hasPurchase(starterPlayer.LastSavedData, "pack-2"), true, "the paying receipt is saved")

	local loadedStarter = reload(starterPlayer, "StarterPack")
	local again = receipt(loadedStarter, starter[11], starterArchive, "pack-3", income, eventMult, eligible)
	t.assertEq(again, "PurchaseGranted", "second repeat is saved")
	t.assertEq(loadedStarter.Data.Coins, coinLine + compensation, "second repeat pays nothing")
	t.assertEq(ReceiptHandler.hasPurchase(loadedStarter.Data, "pack-3"), true, "second repeat records the receipt")
	t.assertEq(ReceiptHandler.hasPurchase(loadedStarter.LastSavedData, "pack-3"), true, "second repeat is in the save")
	local third = receipt(loadedStarter, starter[11], starterArchive, "pack-4", income, eventMult, eligible)
	t.assertEq(third, "PurchaseGranted", "third repeat is saved")
	t.assertEq(loadedStarter.Data.Coins, coinLine + compensation, "third repeat pays nothing")
	t.assertEq(
		ReceiptHandler.hasPurchase(loadedStarter.LastSavedData, "pack-4"),
		true,
		"third repeat records the receipt"
	)
	t.assertEq(loadedStarter.Data.OneTimeComp.StarterPack, true, "the flag stays set")
	t.assertEq(loadedStarter.Data.Items.LuckPotionPaid, 3, "later repeats grant no potions")

	local restricted = Products.compile({
		row("RestrictedStarter", {
			once = true,
			restrictedOnly = true,
			trail = "Starter Ripple",
		}),
	})
	local restrictedPlayer = profile(nil)
	local restrictedArchive = ReceiptHandler.memoryArchive()
	local restrictedFirst =
		receipt(restrictedPlayer, restricted[11], restrictedArchive, "rest-1", income, eventMult, nil)
	t.assertEq(restrictedFirst, "PurchaseGranted", "restricted starter grants")
	t.assertEq(restrictedPlayer.Data.Coins, 0, "restricted starter's first grant has no coins")
	t.assertEq(restrictedPlayer.Data.OneTimeComp.RestrictedStarter, nil, "restricted first grant is not compensation")
	local restrictedPaid =
		receipt(restrictedPlayer, restricted[11], restrictedArchive, "rest-2", income, eventMult, nil)
	t.assertEq(restrictedPaid, "PurchaseGranted", "restricted repeat is saved")
	t.assertEq(restrictedPlayer.Data.Coins, compensation, "restricted repeat pays the same scaled floor")
	t.assertEq(restrictedPlayer.Data.OneTimeComp.RestrictedStarter, true, "restricted repeat sets the flag")
	local loadedRestricted = reload(restrictedPlayer, "RestrictedStarter")
	local restrictedAgain =
		receipt(loadedRestricted, restricted[11], restrictedArchive, "rest-3", income, eventMult, nil)
	t.assertEq(restrictedAgain, "PurchaseGranted", "second restricted repeat is saved")
	t.assertEq(loadedRestricted.Data.Coins, compensation, "second restricted repeat pays nothing")
	t.assertEq(
		ReceiptHandler.hasPurchase(loadedRestricted.LastSavedData, "rest-3"),
		true,
		"second restricted receipt is saved"
	)
	local restrictedThird =
		receipt(loadedRestricted, restricted[11], restrictedArchive, "rest-4", income, eventMult, nil)
	t.assertEq(restrictedThird, "PurchaseGranted", "third restricted repeat is saved")
	t.assertEq(loadedRestricted.Data.Coins, compensation, "third restricted repeat pays nothing")
	t.assertEq(
		ReceiptHandler.hasPurchase(loadedRestricted.LastSavedData, "rest-4"),
		true,
		"third restricted receipt is saved"
	)

	local shared = profile(nil)
	local sharedArchive = ReceiptHandler.memoryArchive()
	local sharedFirst = receipt(shared, starter[11], sharedArchive, "cross-1", income, eventMult, eligible)
	t.assertEq(sharedFirst, "PurchaseGranted", "cross account starter grants")
	local sharedRepeat = receipt(shared, starter[11], sharedArchive, "cross-2", income, eventMult, eligible)
	t.assertEq(sharedRepeat, "PurchaseGranted", "cross account starter repeat grants")
	t.assertEq(shared.Data.Coins, coinLine + compensation, "starter repeat pays the one account payout")
	local sharedRest = receipt(shared, restricted[11], sharedArchive, "cross-3", income, eventMult, nil)
	t.assertEq(sharedRest, "PurchaseGranted", "cross account restricted starter grants")
	t.assertEq(shared.Data.Coins, coinLine + compensation, "restricted first grant adds no coins")
	local sharedAgain = receipt(shared, restricted[11], sharedArchive, "cross-4", income, eventMult, nil)
	t.assertEq(sharedAgain, "PurchaseGranted", "cross account restricted repeat is saved")
	t.assertEq(shared.Data.Coins, coinLine + compensation, "starter repeat then restricted repeat pays only once")
	t.assertEq(shared.Data.OneTimeComp.StarterPack, true, "the paying pack keeps its flag")
	t.assertEq(shared.Data.OneTimeComp.RestrictedStarter, nil, "the second pack does not set another flag")
	t.assertEq(ReceiptHandler.hasPurchase(shared.LastSavedData, "cross-4"), true, "the unpaid repeat is still saved")

	local stale = ProfileSchema.template()
	stale.OneTimeComp = nil
	local filled, fillReason = ProfileSchema.migrate(stale)
	t.assertEq(fillReason, nil, "a profile without the flag migrates")
	assert(filled ~= nil, "a profile without the flag migrates")
	t.assertEq(filled.OneTimeComp.StarterPack, nil, "migration default is unpaid")

	local keys = ProductConfig.missingKeys()
	local warning = ProductConfig.warnMissing("server")
	t.assertEq(
		warning,
		`server: Roblox ids are 0, shop shows Coming soon: {table.concat(keys, ", ")}`,
		"warnMissing lists the missing keys"
	)
	t.assertEq(string.find(warning :: string, "StarterPack", 1, true) ~= nil, true, "warnMissing names StarterPack")
	t.assertEq(ProductConfig.warnMissing("client"), nil, "warnMissing runs once")

	t.assertEq(type(Aquarium.incomeSyncSec), "number", "incomeSyncSec is a number")
	t.assertEq(Aquarium.incomeSyncSec > 0, true, "incomeSyncSec is positive")
	local gap = Aquarium.incomeSyncSec
	local mem, sent = TankBadge.step(TankBadge.fresh(), 3, 20, gap)
	t.assertEq(sent, true, "the first badge rate is sent")
	local heldMem, held = TankBadge.step(mem, 8, 20 + gap - 0.01, gap)
	t.assertEq(held, false, "the badge waits inside incomeSyncSec")
	local _, sentLater = TankBadge.step(heldMem, 8, 20 + gap, gap)
	t.assertEq(sentLater, true, "the badge sends when incomeSyncSec elapses")
	local syncSrc = fs.readFile(t.root .. "/common/server/Services/PlayerSync.luau")
	t.assertEq(
		string.find(syncSrc, "Aquarium.incomeSyncSec", 1, true) ~= nil,
		true,
		"PlayerSync throttles badges with incomeSyncSec"
	)

	local dataSrc = fs.readFile(t.root .. "/common/server/Services/DataService.luau")
	t.assertEq(
		string.find(dataSrc, "WorldService.incomeMult()", 1, true) ~= nil,
		true,
		"receipts read the live event multiplier"
	)
	t.assertEq(
		string.find(dataSrc, "TankRate.perSec(data, coinsPassOf(player), eventMult)", 1, true) ~= nil,
		true,
		"income products include the event multiplier"
	)
	t.assertEq(
		string.find(dataSrc, "eventMult = eventMult", 1, true) ~= nil,
		true,
		"compensation receives the event multiplier"
	)

	local player = {}
	local book = PlotSeat.empty()
	book.owned[player] = 4
	book.occupied[4] = player
	book.placed[player] = true
	local announced = 0
	local sawFree = false
	local released = PlotSeat.release(book, player, function(plot: number)
		announced = plot
		sawFree = book.owned[player] == nil and book.placed[player] == nil and book.occupied[4] == nil
	end)
	t.assertEq(released, 4, "release returns the plot")
	t.assertEq(announced, 4, "the broadcast receives the plot")
	t.assertEq(sawFree, true, "the plot is free before the broadcast")
	t.assertEq(book.owned[player], nil, "release clears owned")
	t.assertEq(book.placed[player], nil, "release clears placed")
	t.assertEq(book.occupied[4], nil, "release frees the plot")

	book.owned[player] = 4
	book.occupied[4] = player
	book.placed[player] = true
	local failed = PlotSeat.release(book, player, function(_plot: number)
		error("FireAll failed")
	end)
	t.assertEq(failed, 4, "a failing fire still returns the plot")
	t.assertEq(book.owned[player], nil, "a failing fire still clears owned")
	t.assertEq(book.placed[player], nil, "a failing fire still clears placed")
	t.assertEq(book.occupied[4], nil, "a failing fire still frees the plot")

	local plotSrc = fs.readFile(t.root .. "/common/server/Services/PlotService.luau")
	local releaseAt = string.find(plotSrc, "local function release", 1, true)
	local assignAt = string.find(plotSrc, "function PlotService.assign", 1, true)
	t.assertEq(releaseAt ~= nil and assignAt ~= nil, true, "PlotService.release exists")
	local releaseBody = string.sub(plotSrc, releaseAt :: number, assignAt :: number)
	local seatAt = string.find(releaseBody, "PlotSeat.release", 1, true)
	local pcallAt = string.find(releaseBody, "pcall", 1, true)
	local fireAt = string.find(releaseBody, "PlotReleased.FireAll", 1, true)
	t.assertEq(
		seatAt ~= nil and pcallAt ~= nil and fireAt ~= nil and (seatAt :: number) < (fireAt :: number),
		true,
		"PlotService frees the seat before FireAll"
	)
	t.assertEq(
		pcallAt ~= nil and fireAt ~= nil and (pcallAt :: number) < (fireAt :: number),
		true,
		"PlotService wraps FireAll in pcall"
	)

	local ownedEffect = NoticeMap.purchase(Notices.AlreadyOwned, true)
	t.assertEq(ownedEffect.toast, Strings.toast.already, "owned notice toasts Already bought")
	t.assertEq(ownedEffect.clearConfirm, true, "owned notice clears confirming")
	t.assertEq(ownedEffect.closeQuote, true, "owned notice closes the quote")
	t.assertEq(ownedEffect.buyText, Strings.shop.already, "owned notice labels the button")
	local ownedQueue, _, ownedItem = NoticeMap.push({}, Notices.AlreadyOwned, 1, 1)
	t.assertEq(ownedItem ~= nil, true, "owned notice produces a toast")
	t.assertEq(NoticeMap.head(ownedQueue), Strings.toast.already, "the owned toast is shown")

	local soonEffect = NoticeMap.purchase(Notices.Unpublished, true)
	t.assertEq(soonEffect.toast, Strings.toast.soon, "unpublished notice toasts Coming soon")
	t.assertEq(soonEffect.clearConfirm, true, "unpublished notice clears confirming")
	t.assertEq(soonEffect.closeQuote, true, "unpublished notice closes the quote")
	local soonQueue, _, soonItem = NoticeMap.push({}, Notices.Unpublished, 1, 1)
	t.assertEq(soonItem ~= nil, true, "unpublished notice produces a toast")
	t.assertEq(NoticeMap.head(soonQueue), Strings.toast.soon, "the unpublished toast is shown")

	local unknown = NoticeMap.purchase(42, true)
	t.assertEq(unknown.toast, nil, "an unknown code has no toast")
	t.assertEq(unknown.clearConfirm, true, "an unknown code clears confirming")
	t.assertEq(unknown.closeQuote, false, "an unknown code leaves the quote open")
	t.assertEq(unknown.buyText, Strings.shop.buy, "an unknown code restores Buy")
	local _, _, dropped = NoticeMap.push({}, 42, 1, 1)
	t.assertEq(dropped, nil, "an unknown code is not a toast")
	local idle = NoticeMap.purchase(42, false)
	t.assertEq(idle.clearConfirm, false, "an unknown code while idle changes nothing")

	t.assertEq(ShopFlow.notice("product:1", Notices.AlreadyOwned), "", "shop confirming clears on already owned")
	t.assertEq(ShopFlow.notice("product:1", Notices.Unpublished), "", "shop confirming clears on unpublished")
	t.assertEq(ShopFlow.notice("product:1", 42), "", "shop confirming clears on an unknown code")
	t.assertEq(ShopFlow.notice("product:1", Notices.BucketFull), "product:1", "a normal toast leaves confirming")
	t.assertEq(ShopFlow.notice("", 42), "", "an idle shop stays idle")

	local quoteSrc = fs.readFile(t.root .. "/common/client/Controllers/QuoteController.luau")
	t.assertEq(string.find(quoteSrc, "NoticeMap.purchase", 1, true) ~= nil, true, "the quote follows purchase notices")
	local menuSrc = fs.readFile(t.root .. "/common/client/Controllers/MenuController.luau")
	t.assertEq(string.find(menuSrc, "ShopFlow.notice", 1, true) ~= nil, true, "the shop follows purchase notices")
end
