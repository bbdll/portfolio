--!strict

-- any: runner harness (assertEq, assertNear, load)
return function(t: any)
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local Stones = t.load("common/shared/Config/Stones.luau")
	local Launchers = t.load("common/shared/Config/Launchers.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local Mutations = t.load("common/shared/Config/Mutations.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")

	t.assertEq(#Creatures.list, 30, "30 creatures")
	t.assertEq(#Creatures.events, 3, "3 event creatures")
	t.assertEq(Creatures.byId[101].name, "Mossback Minnow", "creature 101")
	t.assertEq(Creatures.byId[310].name, "Hoarfrost Titan", "creature 310")
	t.assertEq(Creatures.byId[901].name, "Crimson Koi", "event creature 901")
	t.assertEq(#Creatures.poolByLakeTier[1].Common, 2, "Pebble Pond commons")
	t.assertEq(#Creatures.poolByLakeTier[3].Secret, 1, "Glacier secret")

	t.assertEq(#Stones.list, 8, "8 stones")
	t.assertEq(Stones.list[1].name, "Pebble", "first stone")
	t.assertEq(Stones.list[8].name, "Aurora Shard", "eighth stone")
	t.assertEq(#Launchers.list, 5, "5 launchers")
	t.assertEq(Launchers.list[5].name, "Tide Cannon", "fifth launcher")
	t.assertEq(#Lakes.list, 3, "3 lakes")
	t.assertEq(Lakes.list[3].name, "Blinkfrost Lake", "third lake")
	t.assertEq(Lakes.list[3].luckCap, 5000, "Glacier luck cap")
	t.assertEq(#Mutations.ordinary, 7, "7 mutations")
	t.assertEq(Mutations.ordinary[1].name, "Glowing", "first mutation")

	local weightSum = 0
	for _, rarity in Rarities.list do
		weightSum += rarity.weight
	end
	t.assertNear(weightSum, 100, 1e-6, "rarity weights sum to 100")

	local shareSum = 0
	for _, mutation in Mutations.ordinary do
		shareSum += mutation.share
	end
	t.assertNear(shareSum, 1, 1e-9, "ordinary mutation shares sum to 1")

	local legacy = {
		Version = 1,
		Currency = { Gems = 3, Coins = 40 },
		Inventory = {},
		Pity = { legendary = 1, mythic = 0, secret = 0 },
		Purchases = { zed = true, amy = true },
		Settings = { AutoSkip = 1 },
		RewardedMatches = { m1 = true },
	}
	local migrated, migrateErr = ProfileSchema.migrate(legacy)
	if migrated == nil then
		t.fail("migrate old profile: " .. tostring(migrateErr))
	end
	t.assertEq(migrated.Version, 3, "old profile becomes the current profile")
	t.assertEq(migrated.Gore.HookSeen, false, "legacy save has not seen the dock beat")
	t.assertEq(migrated.Settings.Spooky, 0, "legacy save starts on full spooky effects")
	t.assertEq(migrated.Coins, 40, "old coins are kept")
	t.assertEq(migrated.Gear.Stone, 1, "migrated profile starts on Pebble")
	t.assertEq(migrated.Gear.Launcher, 1, "migrated profile starts on Hand")
	t.assertEq(migrated.Purchases.Ring[1], "amy", "legacy purchase order is sorted")
	t.assertEq(migrated.Purchases.Ring[2], "zed", "legacy purchase order keeps both ids")
	t.assertEq(migrated.Purchases.Set.amy, true, "legacy id is in the purchase set")
	t.assertEq(migrated.Purchases.Head, 2, "ring head is the newest index")
	t.assertEq(migrated.Settings.AutoSkip, 1, "numeric settings are kept")
	t.assertEq(legacy.Version, 1, "migration leaves the source profile untouched")
	t.assertEq(legacy.Purchases.zed, true, "migration does not rewrite the source map")
	t.assertEq(migrated.Gems, nil, "retired gems are not copied")

	local ordered = {
		Version = 2,
		Purchases = { Order = { "b", "a" } },
		RewardedMatches = { Order = { "m" } },
		Currency = { Coins = 0, Gems = 9 },
	}
	local fromOrder = ProfileSchema.migrate(ordered)
	t.assertEq(fromOrder.Version, 3, "old v2 order log becomes the current profile")
	t.assertEq(fromOrder.Purchases.Ring[1], "b", "v2 purchase order stays insertion order")
	t.assertEq(fromOrder.Purchases.Ring[2], "a", "v2 second id stays put")

	local future, futureReason = ProfileSchema.migrate({ Version = 9 })
	t.assertEq(future, nil, "future profile version is rejected")
	t.assertEq(futureReason, "future", "future profile version reason")

	local currentShape = ProfileSchema.migrate({
		Version = 2,
		Coins = 1,
		Creatures = {},
		Gear = {},
	})
	t.assertEq(currentShape.Version, 3, "sparse version 2 upgrades")
	t.assertEq(currentShape.Coins, 1, "sparse version 2 keeps coins")
	t.assertEq(currentShape.Gore.HookSeen, false, "sparse version 2 has not seen the dock beat")
	t.assertEq(currentShape.Settings.Spooky, 0, "sparse version 2 defaults spooky effects to full")
	t.assertEq(currentShape.Gear.Stone, 1, "sparse gear fills the starting stone")

	local fresh = ProfileSchema.template()
	fresh.Coins = 7
	local again = ProfileSchema.migrate(fresh)
	t.assertEq(again.Version, 3, "current load keeps version 3")
	t.assertEq(again.Coins, 7, "v1 load keeps coins")
	t.assertEq(again.Aquarium.Slots, 6, "v1 load keeps the starting tank")
	t.assertEq(fresh.Coins, 7, "v1 load does not rewrite the source")
	t.assertEq(#again.Purchases.Ring, 0, "fresh purchase ring is empty")

	local futureNamed = {
		Version = 99,
		Currency = {},
		FutureField = "kept",
		Coins = 5,
	}
	local rejectedFuture, futureNamedReason = ProfileSchema.migrate(futureNamed)
	t.assertEq(rejectedFuture, nil, "version 99 with legacy field names is rejected")
	t.assertEq(futureNamedReason, "future", "version 99 reason")
	t.assertEq(futureNamed.Version, 99, "version 99 is not rewritten")
	t.assertEq(futureNamed.FutureField, "kept", "version 99 extra field stays")
	t.assertEq(futureNamed.Coins, 5, "version 99 coins stay")
	t.assertEq(type(futureNamed.Currency), "table", "version 99 currency field stays")

	local badItems = ProfileSchema.template()
	badItems.Items = false
	local badItemsResult, badItemsReason = ProfileSchema.migrate(badItems)
	t.assertEq(badItemsResult, nil, "Items = false is rejected")
	t.assertEq(badItemsReason, "malformed", "Items = false reason")
	t.assertEq(badItems.Items, false, "malformed Items is not rewritten")

	local badCoins = ProfileSchema.template()
	badCoins.Coins = "40"
	local badCoinsResult, badCoinsReason = ProfileSchema.migrate(badCoins)
	t.assertEq(badCoinsResult, nil, "Coins string is rejected")
	t.assertEq(badCoinsReason, "malformed", "Coins string reason")
	t.assertEq(badCoins.Coins, "40", "string coins are not rewritten")

	local nested = ProfileSchema.template()
	nested.Creatures = { ["4"] = false }
	local nestedResult, nestedReason = ProfileSchema.migrate(nested)
	t.assertEq(nestedResult, nil, "malformed creature record is rejected")
	t.assertEq(nestedReason, "malformed", "malformed creature reason")
	t.assertEq(nested.Creatures["4"], false, "malformed creature is not rewritten")
	t.assertEq(nested.Version, 3, "malformed profile version stays")

	local stamped = ProfileSchema.template()
	t.assertEq(stamped.FirstJoin, 0, "new profile has no FirstJoin yet")
	t.assertEq(ProfileSchema.stampFirstJoin(stamped, 1_700_000_000), true, "FirstJoin is stamped once")
	t.assertEq(stamped.FirstJoin, 1_700_000_000, "FirstJoin stores the server time")
	t.assertEq(ProfileSchema.stampFirstJoin(stamped, 1_800_000_000), false, "FirstJoin is not moved")
	t.assertEq(stamped.FirstJoin, 1_700_000_000, "later stamp leaves FirstJoin")
end
