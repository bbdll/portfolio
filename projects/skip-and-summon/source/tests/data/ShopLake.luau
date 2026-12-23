--!strict

-- Shop rejection on a short balance, and the lake index gate (GDD §5.2, §5.5, §14.3).

-- any: runner harness
return function(t: any)
	local Shop = t.load("common/server/ShopRules.luau")
	local Lakes = t.load("common/server/LakeRules.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local LakeConfig = t.load("common/shared/Config/Lakes.luau")

	local function indexLake(data, lakeId: number, count: number)
		local filled = 0
		local Creatures = t.load("common/shared/Config/Creatures.luau")
		for _, def in Creatures.list do
			if def.lake == lakeId and filled < count then
				data.Index[tostring(def.id)] = 1
				filled += 1
			end
		end
	end

	local poor = Profile.template()
	poor.Coins = 100
	local bought, spent, name = Shop.buy(poor, "Stone", 2, false)
	t.assertEq(bought, false, "Flat Slate refuses 100 coins")
	t.assertEq(spent, 0, "a refused stone purchase charges nothing")
	t.assertEq(name, "", "a refused stone purchase has no sku")
	t.assertEq(poor.Coins, 100, "a refused stone purchase leaves the balance")
	t.assertEq(poor.Gear.Stone, 1, "a refused stone purchase leaves Pebble equipped")
	t.assertEq(poor.Gear.Stones["Flat Slate"] == true, false, "Flat Slate stays unowned")

	local sling = Profile.template()
	sling.Coins = 1499
	local slingOk = Shop.buy(sling, "Launcher", 2, false)
	t.assertEq(slingOk, false, "Willow Sling refuses 1,499 coins")
	t.assertEq(sling.Coins, 1499, "a refused launcher purchase leaves the balance")
	t.assertEq(sling.Gear.Launchers["Willow Sling"] == true, false, "Willow Sling stays unowned")

	local skip = Profile.template()
	skip.Coins = 3000
	local skipped = Shop.buy(skip, "Stone", 3, false)
	t.assertEq(skipped, false, "River Disc refuses when Flat Slate is unowned")
	t.assertEq(skip.Coins, 3000, "a skipped tier does not spend")

	local afford = Profile.template()
	afford.Coins = 200
	local slate, slateCost, slateName = Shop.buy(afford, "Stone", 2, false)
	t.assertEq(slate, true, "Flat Slate buys at 200")
	t.assertEq(slateCost, 200, "Flat Slate charges its Config price")
	t.assertEq(slateName, "Flat Slate", "the purchase sku is the stone name")
	t.assertEq(afford.Coins, 0, "the stone purchase spends 200")
	t.assertEq(afford.LifetimeCoins, 0, "a spend does not raise lifetime coins")
	t.assertEq(afford.Gear.Stones["Flat Slate"], true, "Flat Slate is owned")
	t.assertEq(afford.Gear.Stone, 2, "the purchase equips Flat Slate")

	local flying = Profile.template()
	flying.Coins = 200
	local inAir, _airCost, _airName = Shop.buy(flying, "Stone", 2, true)
	t.assertEq(inAir, true, "a stone can be bought during a throw")
	t.assertEq(flying.Gear.Stones["Flat Slate"], true, "the in-air purchase still grants the stone")
	t.assertEq(flying.Gear.Stone, 1, "an in-air purchase does not equip")

	local gated = Profile.template()
	gated.Coins = 2000000
	gated.Gear.Stones["Flat Slate"] = true
	gated.Gear.Stones["River Disc"] = true
	gated.Gear.Stones["Moonskipper"] = true
	local agate = Shop.buy(gated, "Stone", 5, false)
	t.assertEq(agate, false, "Mist Agate refuses while Mistwood is locked")
	t.assertEq(gated.Coins, 2000000, "a locked lake gate does not spend")

	local early = Profile.template()
	early.Coins = 600000
	indexLake(early, 1, 6)
	local glacier = Lakes.unlock(early, 3)
	t.assertEq(glacier, false, "Glacier refuses while Mistwood is still locked")
	t.assertEq(early.Lakes.Unlocked["3"] == true, false, "a skipped lake stays locked")
	t.assertEq(early.Coins, 600000, "a skipped lake does not spend")

	local shortGate = Profile.template()
	shortGate.Coins = 600000
	indexLake(shortGate, 1, 5)
	t.assertEq(Lakes.caught(shortGate, 1), 5, "five Pebble creatures are in the index")
	local five = Lakes.unlock(shortGate, 2)
	t.assertEq(five, false, "Mistwood refuses at 5 of 10")
	t.assertEq(shortGate.Coins, 600000, "a missed index gate does not spend")
	t.assertEq(shortGate.Lakes.Unlocked["2"] == true, false, "Mistwood stays locked at 5 of 10")

	local broke = Profile.template()
	broke.Coins = 599999
	indexLake(broke, 1, 6)
	local shortCoins = Lakes.unlock(broke, 2)
	t.assertEq(shortCoins, false, "Mistwood refuses at 599,999")
	t.assertEq(broke.Coins, 599999, "a short lake balance stays put")
	t.assertEq(broke.Lakes.Unlocked["2"] == true, false, "Mistwood stays locked without the price")

	local ready = Profile.template()
	ready.Coins = 600000
	indexLake(ready, 1, 6)
	t.assertEq(Lakes.caught(ready, 1), 6, "six Pebble creatures meet the gate")
	local opened, lakeCost = Lakes.unlock(ready, 2)
	t.assertEq(opened, true, "Mistwood unlocks at 600,000 and 6 of 10")
	t.assertEq(lakeCost, LakeConfig.byId[2].unlockCost, "Mistwood charges its Config price")
	t.assertEq(ready.Coins, 0, "the lake purchase spends 600,000")
	t.assertEq(ready.Lakes.Unlocked["2"], true, "Mistwood stays unlocked")
	t.assertEq(Lakes.unlock(ready, 2), false, "an unlocked lake is not bought again")

	t.assertEq(Lakes.travel(ready, 2, true), false, "travel refuses while a throw is in the air")
	t.assertEq(ready.Lakes.Current, 1, "a refused travel leaves Pebble Pond")
	t.assertEq(Lakes.travel(ready, 2, false), true, "travel switches to an unlocked lake")
	t.assertEq(ready.Lakes.Current, 2, "the current lake is Mistwood")
	t.assertEq(Lakes.travel(ready, 3, false), false, "travel refuses a locked lake")
	t.assertEq(ready.Lakes.Current, 2, "a locked travel leaves Mistwood")

	local shop = Profile.template()
	shop.Event.Shards = 40
	local startsAt = Events.byId[1].startsAt
	local inactive = Shop.buyOffer(shop, 3, startsAt - 1)
	t.assertEq(inactive, false, "a Blood Moon offer refuses before the window")
	t.assertEq(shop.Event.Shards, 40, "an inactive offer does not spend shards")
	shop.Event.Shards = 50
	local bait, baitCost = Shop.buyOffer(shop, 3, startsAt + 1)
	t.assertEq(bait, true, "Lucky Bait buys for 50 shards during Blood Moon")
	t.assertEq(baitCost, 50, "the shard price is the Config price")
	t.assertEq(shop.Event.Shards, 0, "the offer spends the shards")
	t.assertEq(shop.Items.LuckyBait, 1, "the offer grants one Lucky Bait")
	shop.Event.Shards = 50
	shop.Items.LuckyBait = 99
	local capped = Shop.buyOffer(shop, 3, startsAt + 1)
	t.assertEq(capped, false, "Lucky Bait refuses at the cap of 99")
	t.assertEq(shop.Event.Shards, 50, "a capped offer does not spend shards")
end
