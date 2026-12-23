--!strict

-- Bucket capacity, auto-sell, auto-place, and the committed catch (GDD §2.7, §2.9, §4.1).

-- any: runner harness
return function(t: any)
	local Catch = t.load("common/server/Pipeline/CatchToAquarium.luau")
	local Snapshot = t.load("common/server/Util/Snapshot.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local Income = t.load("common/shared/Util/Income.luau")
	local Onboarding = t.load("common/shared/Config/Onboarding.luau")

	local function creature(id: number, locked: boolean?)
		return {
			id = id,
			m = {},
			s = false,
			h = false,
			t = 1,
			lake = 1,
			ob = false,
			l = locked,
		}
	end

	local function fill(data, count: number, id: number, locked: boolean?)
		for index = 1, count do
			data.Creatures[tostring(index)] = creature(id, locked)
		end
		data.NextUid = count + 1
	end

	t.assertEq(Catch.capacity(false), 50, "bucket holds 50")
	t.assertEq(Catch.capacity(true), 150, "Big Bucket holds 150")

	local off = ProfileSchema.template()
	off.Settings.AutoSell = 0
	fill(off, 50, 101, false)
	local allowed = Catch.prepareForToken(off, false)
	t.assertEq(allowed, false, "a full bucket with auto-sell off refuses the token")
	t.assertEq(Catch.unplacedCount(off), 50, "a refused token sells nothing")

	local commons = ProfileSchema.template()
	fill(commons, 50, 101, false)
	commons.Creatures["1"].m = { 2 }
	local opened, sale = Catch.prepareForToken(commons, false)
	t.assertEq(opened, true, "auto-sell frees one slot")
	t.assertEq(sale.uid, 2, "the lowest-income common is sold")
	t.assertEq(sale.coins, 30, "a plain common sells for 30")
	t.assertEq(Catch.unplacedCount(commons), 49, "one common left the bucket")
	t.assertEq(commons.Coins, 30, "the sale is paid into coins")
	t.assertEq(commons.Creatures["1"] ~= nil, true, "the richer common stays")

	local locked = ProfileSchema.template()
	fill(locked, 50, 101, true)
	local lockedOk = Catch.prepareForToken(locked, false)
	t.assertEq(lockedOk, false, "locked commons are not auto-sold")

	local epics = ProfileSchema.template()
	fill(epics, 50, 107, false)
	local epicOk = Catch.prepareForToken(epics, false)
	t.assertEq(epicOk, false, "a bucket of Epics blocks throwing")

	local mixed = ProfileSchema.template()
	mixed.Settings.AutoSell = 1
	fill(mixed, 49, 107, true)
	mixed.Creatures["50"] = creature(103, false)
	mixed.NextUid = 51
	local uncommonOnly = Catch.prepareForToken(mixed, false)
	t.assertEq(uncommonOnly, false, "Commons mode does not sell an Uncommon")
	mixed.Settings.AutoSell = 2
	local uncommonSold = Catch.prepareForToken(mixed, false)
	t.assertEq(uncommonSold, true, "Commons + Uncommons sells the Uncommon")
	t.assertEq(mixed.Creatures["50"], nil, "the Uncommon was the creature sold")

	local wide = ProfileSchema.template()
	fill(wide, 50, 101, false)
	local wideOk, wideSale = Catch.prepareForToken(wide, true)
	t.assertEq(wideOk, true, "Big Bucket is not full at 50")
	t.assertEq(wideSale, nil, "Big Bucket does not sell")

	local mythic = ProfileSchema.template()
	fill(mythic, 49, 107, true)
	mythic.Creatures["50"] = creature(109, false)
	mythic.NextUid = 51
	mythic.Settings.AutoSell = 2
	local mythicOk = Catch.prepareForToken(mythic, false)
	t.assertEq(mythicOk, false, "Mythic+ stays when the bucket is full")

	local placeData = ProfileSchema.template()
	placeData.Settings.AutoPlace = 1
	for slot = 1, 6 do
		placeData.Creatures[tostring(slot)] = creature(101, false)
		placeData.Aquarium.Placed[slot] = slot
	end
	placeData.NextUid = 7
	local placed = Catch.resolve({
		data = placeData,
		lakeId = 1,
		throwIndex = 21,
		chain = { steps = 4, bestChain = 2 },
		weekId = 4,
		bigBucket = false,
		now = 50,
	}, {
		tier = "Epic",
		creatureId = 107,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(placed.autoPlaced, true, "a better catch replaces the weakest")
	t.assertEq(placeData.Aquarium.Placed[1], 7, "the lowest uid is the one replaced")
	t.assertEq(placeData.Creatures["1"] ~= nil, true, "the replaced creature is in the bucket")
	t.assertEq(placeData.Stats.BestChain, 2, "throw 21 writes BestChain")
	t.assertEq(placeData.Index["107"], 1, "the index counts the catch")

	local keep = ProfileSchema.template()
	keep.Settings.AutoPlace = 1
	for slot = 1, 6 do
		keep.Creatures[tostring(slot)] = creature(107, false)
		keep.Aquarium.Placed[slot] = slot
	end
	keep.NextUid = 7
	local kept = Catch.resolve({
		data = keep,
		lakeId = 1,
		throwIndex = 21,
		chain = { steps = 1, bestChain = 0 },
		weekId = 4,
		bigBucket = false,
		now = 50,
	}, {
		tier = "Common",
		creatureId = 101,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(kept.autoPlaced, false, "a weaker catch stays in the bucket")
	t.assertEq(kept.sold, false, "the new catch is not sold")
	t.assertEq(keep.Creatures["7"] ~= nil, true, "closing the card leaves the creature owned")
	local serde = require("@lune/serde")
	local encoded = serde.encode("json", keep)
	t.assertEq(type(encoded), "string", "the owned catch encodes")
	keep = nil
	local fresh = serde.decode("json", encoded)
	local loaded, loadReason = ProfileSchema.migrate(fresh :: any)
	t.assertEq(loadReason, nil, "the owned catch loads")
	t.assertEq(loaded.Creatures["7"].id, 101, "reload still owns the revealed uid")

	local empty = ProfileSchema.template()
	empty.Settings.AutoPlace = 1
	empty.Creatures["1"] = creature(101, false)
	empty.Aquarium.Placed[1] = 1
	empty.NextUid = 2
	local filled = Catch.autoPlace(empty, Catch.insert(empty, creature(103, false)))
	t.assertEq(filled, true, "auto-place fills an empty slot")
	t.assertEq(empty.Aquarium.Placed[2], 2, "the first empty slot is used")

	local flip = ProfileSchema.template()
	flip.Settings.AutoPlace = 0
	local twentieth = Catch.resolve({
		data = flip,
		lakeId = 1,
		throwIndex = 20,
		chain = { steps = 6, bestChain = 1 },
		weekId = 1,
		bigBucket = false,
		now = 20,
	}, {
		tier = "Common",
		creatureId = 101,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(twentieth.autoPlaced, false, "throw 20 still uses the off setting")
	t.assertEq(flip.Settings.AutoPlace, 1, "auto-place turns on after throw 20")
	local twentyFirst = Catch.resolve({
		data = flip,
		lakeId = 1,
		throwIndex = 21,
		chain = { steps = 6, bestChain = 1 },
		weekId = 1,
		bigBucket = false,
		now = 21,
	}, {
		tier = "Common",
		creatureId = 101,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(twentyFirst.autoPlaced, true, "throw 21 auto-places into an empty tank")

	local boards = ProfileSchema.template()
	Catch.resolve({
		data = boards,
		lakeId = 1,
		throwIndex = 1,
		chain = { steps = 9, bestChain = 8 },
		weekId = 2,
		bigBucket = false,
		now = 1,
	}, {
		tier = "Uncommon",
		creatureId = 103,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(boards.Creatures["1"].ob, true, "resolve marks throw 1")
	t.assertEq(boards.Stats.BestChain, 0, "throw 1 leaves BestChain at 0")
	t.assertEq(boards.Stats.BestBounces, 0, "throw 1 leaves BestBounces at 0")
	Catch.resolve({
		data = boards,
		lakeId = 1,
		throwIndex = 4,
		chain = { steps = 5, bestChain = 3 },
		weekId = 2,
		bigBucket = false,
		now = 4,
	}, {
		tier = "Common",
		creatureId = 101,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(boards.Creatures["2"].ob, false, "throw 4 is not an onboarding catch")
	t.assertEq(boards.Stats.BestChain, 3, "throw 4 writes BestChain")
	t.assertEq(boards.Stats.BestBounces, 5, "throw 4 writes BestBounces")
	t.assertEq(boards.Stats.WeekId, 2, "the week id is stored with the record")

	local swap = ProfileSchema.template()
	swap.Settings.AutoSell = 1
	for index = 1, 49 do
		swap.Creatures[tostring(index)] = creature(107, true)
	end
	swap.Creatures["50"] = creature(101, false)
	swap.Creatures["51"] = creature(101, false)
	swap.Aquarium.Placed[1] = 51
	swap.NextUid = 52
	local swapped = Catch.place(swap, 50, 1, false)
	t.assertEq(swapped, true, "a full bucket still accepts a swap")
	t.assertEq(swap.Aquarium.Placed[1], 50, "the chosen creature is in the tank")
	t.assertEq(swap.Creatures["51"], nil, "the displaced common was auto-sold")
	t.assertEq(swap.Coins, 30, "the displaced common paid 30 coins")

	local owned = ProfileSchema.template()
	local uid = Catch.insert(owned, creature(101, false))
	t.assertEq(owned.Creatures[tostring(uid)] ~= nil, true, "the catch is owned as soon as it is committed")
	t.assertEq(Catch.remove(owned, uid) ~= nil, true, "an unplaced creature can be removed")
	t.assertEq(owned.Creatures[tostring(uid)], nil, "remove drops it from the bucket")

	local mythicSell = ProfileSchema.template()
	mythicSell.Creatures["1"] = creature(109, false)
	mythicSell.NextUid = 2
	local blockedSell = Catch.sell(mythicSell, { 1 }, false)
	t.assertEq(blockedSell, false, "Mythic+ is excluded unless requested")
	local allowedSell, paid = Catch.sell(mythicSell, { 1 }, true)
	t.assertEq(allowedSell, true, "Include Mythic+ sells the Mythic")
	t.assertEq(paid, 4500, "Mythic sell value is 30 × 150")
	local dup = ProfileSchema.template()
	dup.Creatures["1"] = creature(101, false)
	dup.NextUid = 2
	local dupOk = Catch.sell(dup, { 1, 1 }, false)
	t.assertEq(dupOk, false, "a duplicate uid refuses the sale")
	t.assertEq(dup.Creatures["1"] ~= nil, true, "a refused sale keeps the creature")

	local clash = ProfileSchema.template()
	clash.Creatures["1"] = creature(101, false)
	clash.NextUid = 1
	local minted = Catch.insert(clash, creature(102, false))
	t.assertEq(minted, 2, "a taken NextUid skips to a free uid")
	t.assertEq(clash.Creatures["1"].id, 101, "the existing creature stays")
	t.assertEq(clash.Creatures["2"].id, 102, "the new creature gets the free uid")
	t.assertEq(clash.NextUid, 3, "NextUid follows the allocated uid")

	local edge = ProfileSchema.template()
	edge.NextUid = 4294967295
	local edgeUid = Catch.insert(edge, creature(101, false))
	t.assertEq(edgeUid, 4294967295, "the last u32 uid is usable")
	t.assertEq(edge.NextUid, 1, "NextUid wraps after the last u32")

	local wrappedProfile = ProfileSchema.template()
	wrappedProfile.Creatures["4294967295"] = creature(101, false)
	wrappedProfile.NextUid = 4294967295
	local wrapped = Catch.insert(wrappedProfile, creature(102, false))
	t.assertEq(wrapped, 1, "a colliding max uid wraps to a free uid")
	t.assertEq(wrappedProfile.Creatures["4294967295"].id, 101, "the max uid is not overwritten")
	t.assertEq(wrappedProfile.Creatures["1"].id, 102, "the wrapped uid is the new creature")
	t.assertEq(wrappedProfile.NextUid, 2, "NextUid continues after the wrap")

	local function same(left, right): boolean
		if type(left) ~= type(right) then
			return false
		end
		if type(left) ~= "table" then
			return left == right
		end
		local seen = {}
		for key, value in left :: { [any]: any } do
			seen[key] = true
			if not same(value, (right :: { [any]: any })[key]) then
				return false
			end
		end
		for key in right :: { [any]: any } do
			if not seen[key] then
				return false
			end
		end
		return true
	end

	local broken = ProfileSchema.template()
	broken.Settings.AutoPlace = 1
	broken.Creatures["1"] = creature(101, false)
	broken.Creatures["1"].m = { 999 }
	broken.Aquarium.Placed[1] = 1
	broken.NextUid = 2
	local before = Snapshot.clone(broken)
	local failed = Catch.resolve({
		data = broken,
		lakeId = 1,
		throwIndex = 21,
		chain = { steps = 1, bestChain = 0 },
		weekId = 1,
		bigBucket = false,
		now = 21,
	}, {
		tier = "Common",
		creatureId = 102,
		muts = {},
		shiny = false,
		huge = false,
	})
	t.assertEq(failed, nil, "a placement error does not commit")
	t.assertEq(same(before, broken), true, "a failed placement leaves the profile unchanged")

	local held = ProfileSchema.template()
	fill(held, 50, 101, false)
	held.Aquarium.Placed[1] = 1
	t.assertEq(Catch.freeSlots(held, false, 1), 0, "the live token holds the last slot")
	local reserved, reservedSale = Catch.prepareForToken(held, false, 1)
	t.assertEq(reserved, false, "a hold on the last slot refuses the token")
	t.assertEq(reservedSale, nil, "a hold does not sell a creature")
	t.assertEq(Catch.unplacedCount(held), 49, "the hold leaves the bucket alone")
	t.assertEq(Catch.unplace(held, 1, false, 1), false, "unplace refuses while the token holds the slot")
	t.assertEq(held.Aquarium.Placed[1], 1, "the refused unplace stays in the tank")
	t.assertEq(Catch.unplace(held, 1, false, 0), true, "unplace works once the hold is gone")

	local packed = ProfileSchema.template()
	fill(packed, 50, 101, false)
	local packedCoins = packed.Coins
	local packedCount = Catch.unplacedCount(packed)
	local packedOk, packedSale = Catch.prepareForToken(packed, false, 1)
	t.assertEq(packedOk, false, "a full bucket with a hold refuses the token")
	t.assertEq(packedSale, nil, "a refused hold does not report a sale")
	t.assertEq(Catch.unplacedCount(packed), packedCount, "creature count stays put")
	t.assertEq(packed.Coins, packedCoins, "coins stay put")

	local lockedSwap = ProfileSchema.template()
	lockedSwap.Settings.AutoSell = 1
	for index = 1, 48 do
		lockedSwap.Creatures[tostring(index)] = creature(107, true)
	end
	lockedSwap.Creatures["49"] = creature(101, false)
	lockedSwap.Creatures["50"] = creature(102, false)
	lockedSwap.Creatures["51"] = creature(101, true)
	lockedSwap.Aquarium.Placed[1] = 51
	lockedSwap.NextUid = 52
	local placedLocked = Catch.place(lockedSwap, 50, 1, false)
	t.assertEq(placedLocked, true, "a locked displacement still places")
	t.assertEq(lockedSwap.Aquarium.Placed[1], 50, "the incoming creature takes the slot")
	t.assertEq(lockedSwap.Creatures["51"] ~= nil, true, "the locked displaced creature stays")
	t.assertEq(lockedSwap.Creatures["49"].id, 101, "another common is not sold")
	t.assertEq(lockedSwap.Coins, 0, "a locked displacement pays nothing")

	local welcome = ProfileSchema.template()
	welcome.Onboarding.Step = 4
	local welcomeUid = Catch.insert(welcome, creature(101, false))
	local firstPlace = Catch.place(welcome, welcomeUid :: number, 1, false)
	t.assertEq(firstPlace, true, "the first placement succeeds")
	t.assertEq(welcome.Onboarding.Step, 5, "first placement reaches FirstPlace")
	t.assertEq(Onboarding.welcomeSplash, 150, "Welcome Splash is 150 coins")
	t.assertEq(welcome.Coins, 150, "Welcome Splash pays 150")
	t.assertEq(welcome.LifetimeCoins, 150, "Welcome Splash counts as lifetime coins")
	t.assertEq(welcome.OneTime.WelcomeSplash, true, "Welcome Splash is marked paid")
	local secondUid = Catch.insert(welcome, creature(102, false))
	local secondPlace = Catch.place(welcome, secondUid :: number, 2, false)
	t.assertEq(secondPlace, true, "a later placement still succeeds")
	t.assertEq(welcome.Coins, 150, "Welcome Splash does not pay twice")
	t.assertEq(welcome.Onboarding.Step, 5, "a later placement does not move the step")

	local eventRec = { id = 901, m = { 8 }, s = false, h = false, lake = 1 }
	local eventOne = Income.oneInX(eventRec, 1)
	local ordinaryOne = Income.oneInX(eventRec)
	t.assertEq(ordinaryOne, 0, "Crimson Koi is absent from the ordinary pool")
	t.assertEq(eventOne > 1, true, "Blood Moon prices Crimson Koi in the event pool")
	local eventData = ProfileSchema.template()
	local eventCatch = Catch.resolve({
		data = eventData,
		lakeId = 1,
		throwIndex = 30,
		chain = { steps = 1, bestChain = 0 },
		weekId = 1,
		bigBucket = false,
		now = 30,
		eventId = 1,
	}, {
		tier = "Epic",
		creatureId = 901,
		muts = { 8 },
		shiny = false,
		huge = false,
	})
	local eventLog = math.clamp(math.floor(math.log(eventOne, 10) * 1000 + 0.5), 0, 65535)
	t.assertEq(eventCatch.oneInXLog, eventLog, "the reveal uses the event-pool rarity")
	t.assertEq(eventCatch.oneInXLog > 0, true, "an event catch is not scored as zero")
	local ordinaryData = ProfileSchema.template()
	local ordinaryCatch = Catch.resolve({
		data = ordinaryData,
		lakeId = 1,
		throwIndex = 30,
		chain = { steps = 1, bestChain = 0 },
		weekId = 1,
		bigBucket = false,
		now = 30,
	}, {
		tier = "Epic",
		creatureId = 901,
		muts = { 8 },
		shiny = false,
		huge = false,
	})
	t.assertEq(ordinaryCatch.oneInXLog, 0, "without the event the same catch scores zero")
end
