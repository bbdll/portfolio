--!strict

-- any: runner harness
return function(t: any)
	local Products = t.load("common/server/Products.luau")
	local ProductConfig = t.load("common/shared/Config/Products.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local PolicyDecision = t.load("common/server/PolicyDecision.luau")

	t.assertEq(PolicyDecision.fromRestricted(true), "restricted", "restricted policy flag")
	t.assertEq(PolicyDecision.fromRestricted(false), "eligible", "eligible policy flag")
	t.assertEq(PolicyDecision.fromRestricted(nil), "failed", "failed policy lookup")

	local unpublished = Products.handlers()
	t.assertEq(next(unpublished), nil, "placeholder product ids stay unpublished")

	local function row(key: string, productId: number, paidRandom: boolean, extra)
		local def = {
			key = key,
			name = key,
			price = 39,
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

	local function buy(handler, policy, incomePerSec)
		local player = profile()
		local archive = ReceiptHandler.memoryArchive()
		local decision = ReceiptHandler.process(player, {
			PurchaseId = "sku-1",
			ProductId = 11,
			PlayerId = 7,
		}, {
			products = { [11] = handler },
			archive = archive,
			policy = policy,
			incomePerSec = incomePerSec,
		})
		return decision, player
	end

	local paid = Products.compile({
		row("LuckPotion", 11, true, { item = "LuckPotionPaid", amount = 1 }),
	})
	local restrictedDecision, restrictedPlayer = buy(paid[11], function()
		return "restricted"
	end, 0)
	t.assertEq(restrictedDecision, "NotProcessedYet", "restricted paid potion -> NotProcessedYet")
	t.assertEq(restrictedPlayer.Data.Items.LuckPotionPaid, 0, "restricted paid potion does not grant")

	local failedDecision, failedPlayer = buy(paid[11], function()
		return "failed"
	end, 0)
	t.assertEq(failedDecision, "NotProcessedYet", "failed policy lookup -> NotProcessedYet")
	t.assertEq(failedPlayer.Data.Items.LuckPotionPaid, 0, "failed policy lookup does not grant")

	local missingDecision, missingPlayer = buy(paid[11], nil, 0)
	t.assertEq(missingDecision, "NotProcessedYet", "missing policy callback -> NotProcessedYet")
	t.assertEq(missingPlayer.Data.Items.LuckPotionPaid, 0, "missing policy callback does not grant")

	local eligibleDecision, eligiblePlayer = buy(paid[11], function()
		return "eligible"
	end, 0)
	t.assertEq(eligibleDecision, "PurchaseGranted", "eligible paid potion -> PurchaseGranted")
	t.assertEq(eligiblePlayer.Data.Items.LuckPotionPaid, 1, "eligible paid potion grants one")

	local splash = Products.compile({
		row("CoinSplashS", 11, true, { incomeMinutes = 20, minCoins = 2000 }),
	})
	local splashDecision, splashPlayer = buy(splash[11], function()
		return "eligible"
	end, 0)
	t.assertEq(splashDecision, "PurchaseGranted", "published Coin Splash is a known product")
	t.assertEq(splashPlayer.Data.Coins, 2000, "Coin Splash pays the floor when income is zero")

	t.assertEq(splashPlayer.LastSavedData.PaidCoins, 2000, "Coin Splash coins saved as paid")
	local rich = Products.compile({
		row("CoinSplashM", 11, true, { incomeMinutes = 120, minCoins = 15000 }),
	})
	local _, richPlayer = buy(rich[11], function()
		return "eligible"
	end, 10)
	t.assertEq(richPlayer.Data.Coins, 72000, "Coin Splash uses current income above the floor")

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
	local starterDecision, starterPlayer = buy(starter[11], function()
		return "eligible"
	end, 0)
	t.assertEq(starterDecision, "PurchaseGranted", "published Starter Pack is a known product")
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "Starter Pack grants three paid potions")
	t.assertEq(starterPlayer.Data.Coins, 5000, "Starter Pack grants the income floor")
	t.assertEq(starterPlayer.Data.Cosmetics.Trail, "Starter Ripple", "Starter Pack grants the trail")
	t.assertEq(starterPlayer.Data.OneTime.StarterPack, true, "Starter Pack sets the one-time marker")

	t.assertEq(starterPlayer.LastSavedData.PaidCoins, 5000, "Starter Pack coins saved as paid")
	local again = ReceiptHandler.process(starterPlayer, {
		PurchaseId = "sku-2",
		ProductId = 11,
		PlayerId = 7,
	}, {
		products = { [11] = starter[11] },
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "eligible"
		end,
	})
	t.assertEq(again, "PurchaseGranted", "second Starter Pack receipt is saved")
	t.assertEq(starterPlayer.Data.Items.LuckPotionPaid, 3, "second Starter Pack does not grant potions again")
	t.assertEq(starterPlayer.Data.Coins, 10000, "second Starter Pack credits the coin floor once")

	t.assertEq(starterPlayer.Data.PaidCoins, 10000, "repeat Starter Pack compensation stays paid")
	local serverLuck = Products.compile({
		row("ServerLuck", 11, true, { durationSec = 600, mult = 2 }),
	})
	local _, luckPlayer = buy(serverLuck[11], function()
		return "eligible"
	end, 0)
	t.assertEq(luckPlayer.Data.ServerLuck["sku-1"].state, "Pending", "Server Luck saves a pending entitlement")

	local cosmetic = Products.compile({
		row("TrailRipple", 11, false, { name = "Ripple" }),
	})
	local cosmeticDecision, cosmeticPlayer = buy(cosmetic[11], nil, 0)
	t.assertEq(cosmeticDecision, "PurchaseGranted", "published trail is a known product")
	t.assertEq(cosmeticPlayer.Data.Cosmetics.Owned.TrailRipple, true, "trail receipt marks the cosmetic owned")
	t.assertEq(cosmeticPlayer.Data.Cosmetics.Trail, "Ripple", "trail receipt equips the product name")

	local duplicateOk, duplicateErr = pcall(function()
		Products.compile({
			row("LuckPotion", 4, true, nil),
			row("SuperLuck", 4, true, nil),
		})
	end)
	t.assertEq(duplicateOk, false, "duplicate positive product ids are rejected")
	t.assertEq(string.find(tostring(duplicateErr), "duplicate") ~= nil, true, "duplicate id error names the clash")

	t.assertEq(ProductConfig.products[1].item, "LuckPotionPaid", "Starter Pack names the paid potion pool")
	t.assertEq(ProductConfig.products[1].amount, 3, "Starter Pack amount stays 3")
end
