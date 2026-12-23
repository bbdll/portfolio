--!strict

-- Pets, Basic to Divine: tier ladder, egg odds, hatch and coin spend, equip cap, bonus caps,
-- collection unlock, save round-trip through ProfileSchema.migrate, and model files per pet.

-- any: runner harness
return function(t: any)
	local function check(cond: boolean, name: string)
		t.checkTrue(cond, name, "true", "false")
	end
	local Pets = t.load("common/shared/Config/Pets.luau")
	local PetRules = t.load("common/server/PetRules.luau")
	local Profile = t.load("common/server/ProfileSchema.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")

	local ORDER = { "Basic", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }
	t.assertEq(#Pets.tiers, 7, "seven pet tiers")
	for i, name in ORDER do
		t.assertEq(Pets.tiers[i].name, name, "pet tier " .. i .. " is " .. name)
		t.assertEq(Pets.tiers[i].index, i, name .. " index")
	end
	t.assertEq(Pets.tiers[1].name, "Basic", "ladder starts at Basic")
	t.assertEq(Pets.tiers[#Pets.tiers].name, "Divine", "ladder peaks at Divine")

	t.assertEq(#Pets.list, 14, "fourteen pets")
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")
	local source = serde.decode("json", fs.readFile(t.root .. "/art/models/pets/src/pets.json"))
	t.assertEq(Pets.caps.coins, 0.02, "pet coin cap")
	t.assertEq(Pets.luckKnee, source.luckKnee, "pet luck knee matches source")
	t.assertEq(Pets.indexSpeciesPerThrow, source.indexSpeciesPerThrow, "Index step matches source")
	for kind, cap in source.caps do
		t.assertEq(Pets.caps[kind], cap, kind .. " cap matches source")
	end
	local names: { [string]: boolean } = {}
	for _, c in Creatures.list do
		names[string.lower(c.name)] = true
	end
	local perTier: { [string]: number } = {}
	local lastTier = 0
	for _, def in Pets.list do
		perTier[def.tier] = (perTier[def.tier] or 0) + 1
		check(def.tierIndex >= lastTier, def.name .. " listed in ladder order")
		lastTier = def.tierIndex
		t.assertEq(Pets.tiers[def.tierIndex].name, def.tier, def.name .. " tier index matches")
		t.assertEq(def.id, 1000 + def.tierIndex * 100 + (def.id % 100), def.name .. " id encodes its tier")
		check(string.match(def.key, "^%d+_[a-z0-9_]+$") ~= nil, def.name .. " key shape")
		check(names[string.lower(def.name)] ~= true, def.name .. " does not reuse a creature name")
		check(Rarities.byTier[def.name] == nil, def.name .. " is not a rarity name")
		local row = source[def.key]
		t.assertEq(def.modelAssetId, row.modelAssetId, def.name .. " keeps its model")
		t.assertEq(def.bonus.kind, "luck", def.name .. " always adds luck")
		t.assertEq(def.bonus.pct, row.bonus.pct, def.name .. " luck matches source")
		t.assertEq(Pets.extraThrows[def.tier], source.extraThrows[def.tier], def.name .. " burst matches source")
		if row.bonus2 then
			t.assertEq(def.bonus2.kind, row.bonus2.kind, def.name .. " secondary kind")
			t.assertEq(def.bonus2.pct, row.bonus2.pct, def.name .. " secondary percent")
			check(def.bonus2.kind ~= def.bonus.kind, def.name .. " second bonus is a different kind")
			if def.bonus2.kind == "coins" then
				check(def.bonus2.pct <= 100 * Pets.caps.coins, def.name .. " fits the passive coin cap")
			end
		else
			t.assertEq(def.bonus2, nil, def.name .. " has no secondary bonus")
		end
		check(#def.flavor > 0 and #def.flavor <= 70, def.name .. " flavor fits one line")
		check(def.follow == "hover" or def.follow == "hop" or def.follow == "paddle", def.name .. " follow style")
	end
	for _, name in ORDER do
		t.assertEq(perTier[name], 2, "two pets in " .. name)
	end

	-- Compare the weakest of each tier with the strongest below it, including night luck.
	for _, night in { false, true } do
		local previous = 0
		for _, tier in ORDER do
			local highest = 0
			for _, def in Pets.byTier[tier] do
				local data = Profile.template()
				data.Pets.Owned["1"] = { id = def.id }
				PetRules.equip(data, "1")
				local luck = PetRules.luckMult(data, night) - 1
				check(
					luck > previous,
					def.name .. " beats the previous tier " .. (if night then "at night" else "by day")
				)
				highest = math.max(highest, luck)
			end
			previous = highest
		end
	end

	-- Eggs: coins only, gated, weights point at real pets, best pet between 0.05% and 1%.
	t.assertEq(#Pets.eggs, 4, "four eggs")
	local nightEggs = 0
	for _, egg in Pets.eggs do
		local total, bestTier, bestW = 0, 0, 0
		for _, row in egg.weights do
			local def = Pets.byId[row.id]
			check(def ~= nil, egg.name .. " rolls a real pet " .. row.id)
			total += row.w
			if def ~= nil and def.tierIndex >= bestTier then
				bestTier, bestW = def.tierIndex, row.w
			end
		end
		check(total > 0, egg.name .. " has weight")
		local p = bestW / total
		check(p >= 0.0005 - 1e-12 and p <= 0.01 + 1e-12, egg.name .. " best pet odds between 0.05% and 1%")
		check(egg.price > 0 and egg.price % 1 == 0, egg.name .. " has a whole coin price")
		if egg.nightOnly then
			nightEggs += 1
			check(egg.lake >= 2, egg.name .. " needs Lake 2")
		end
		-- Roll edges stay inside the table.
		t.assertEq(PetRules.roll(egg, 0), egg.weights[1].id, egg.name .. " roll 0 is the first row")
		t.assertEq(PetRules.roll(egg, 0.9999999), egg.weights[#egg.weights].id, egg.name .. " roll ~1 is the last row")
		-- Frequencies over an even grid match weights.
		local hits: { [number]: number } = {}
		local N = 20000
		for k = 0, N - 1 do
			local id = PetRules.roll(egg, (k + 0.5) / N)
			hits[id] = (hits[id] or 0) + 1
		end
		for _, row in egg.weights do
			t.assertNear((hits[row.id] or 0) / N, row.w / total, 0.0006, egg.name .. " grid share of " .. row.id)
		end
	end
	t.assertEq(nightEggs, 1, "one night-only egg")

	-- Divine hooks: one egg slot, one collection unlock.
	local divineInEgg = 0
	for _, egg in Pets.eggs do
		for _, row in egg.weights do
			if Pets.byId[row.id].tier == "Divine" then
				divineInEgg += 1
			end
		end
	end
	t.assertEq(divineInEgg, 1, "exactly one Divine drops from an egg")
	t.assertEq(#Pets.unlocks, 1, "one collection unlock")
	local unlock = Pets.unlocks[1]
	t.assertEq(Pets.byId[unlock.id].tier, "Divine", "the collection unlock grants a Divine")
	t.assertEq(#unlock.requires, 12, "collection needs all 12 Basic to Mythic pets")

	-- Hatching spends coins, respects lake gate, night gate and storage cap.
	local eggA = Pets.eggs[1]
	local Economy = t.load("common/server/Services/EconomyService.luau")
	local legacyWallet = Profile.template()
	legacyWallet.Version = 2
	legacyWallet.PaidCoins = nil
	legacyWallet.NightClaims = nil
	legacyWallet.Coins = eggA.price
	local upgraded = assert(Profile.migrate(legacyWallet))
	t.assertEq(upgraded.PaidCoins, 0, "pre-sale v2 coins remain earned")
	t.assertEq(PetRules.hatch(upgraded, eggA.key, { isNight = false }, 0), true, "legacy earned balance hatches")
	local mixed = Profile.template()
	mixed.Coins = eggA.price * 2
	mixed.PaidCoins = mixed.Coins
	t.assertEq(PetRules.hatch(mixed, eggA.key, { isNight = false }, 0), false, "paid-only wallet cannot hatch")
	t.assertEq(Economy.debitCoins(mixed, 1, "PetEgg", eggA.key), false, "egg debit rejects paid coins")
	Economy.creditCoins(mixed, eggA.price - 1, "Income", "tank")
	t.assertEq(PetRules.hatch(mixed, eggA.key, { isNight = false }, 0), false, "paid coins cannot top up an egg")
	Economy.creditCoins(mixed, 1, "Income", "tank")
	t.assertEq(PetRules.hatch(mixed, eggA.key, { isNight = false }, 0), true, "enough earned coins hatch")
	t.assertEq(mixed.Coins, mixed.PaidCoins, "hatch leaves all purchased coins")
	t.assertEq(Economy.debitCoins(mixed, 1, "Stone", "2"), true, "ordinary purchase can spend paid coins")
	t.assertEq(mixed.PaidCoins, eggA.price * 2 - 1, "paid balance follows normal spending")
	mixed.PaidCoins = mixed.Coins + 1
	t.assertEq(Profile.migrate(mixed), nil, "invalid paid balance rejected")

	local data = Profile.template()
	data.Coins = eggA.price - 1
	local okPoor, _, _, why = PetRules.hatch(data, eggA.key, { isNight = false }, 0.5)
	t.assertEq(okPoor, false, "short balance cannot hatch")
	t.assertEq(why, "Coins", "short balance reason")
	t.assertEq(data.Coins, eggA.price - 1, "refused hatch keeps coins")
	data.Coins = eggA.price * 3
	local okA, uidA, petA = PetRules.hatch(data, eggA.key, { isNight = false }, 0)
	t.assertEq(okA, true, "first egg hatches")
	t.assertEq(petA, eggA.weights[1].id, "roll 0 gives the first pet")
	t.assertEq(data.Coins, eggA.price * 2, "hatch debits the egg price")
	check(data.Pets.Owned[uidA :: string] ~= nil, "hatched pet is stored")

	local night
	for _, egg in Pets.eggs do
		if egg.nightOnly then
			night = egg
		end
	end
	local nd = Profile.template()
	nd.Coins = night.price * 2
	nd.Lakes.Unlocked[tostring(night.lake)] = true
	local okDay, _, _, whyDay = PetRules.hatch(nd, night.key, { isNight = false }, 0.1)
	t.assertEq(okDay, false, "night egg refuses by day")
	t.assertEq(whyDay, "NightOnly", "night egg day reason")
	t.assertEq((PetRules.hatch(nd, night.key, { isNight = true }, 0.1)), true, "night egg hatches at night")
	local locked = Profile.template()
	locked.Coins = Pets.eggs[2].price
	local _, _, _, whyLake = PetRules.hatch(locked, Pets.eggs[2].key, { isNight = false }, 0.1)
	t.assertEq(whyLake, "LakeLocked", "lake-gated egg needs the lake")

	local full = Profile.template()
	full.Coins = eggA.price * (Pets.storeCap + 2)
	for _ = 1, Pets.storeCap do
		PetRules.hatch(full, eggA.key, { isNight = false }, 0.3)
	end
	local _, _, _, whyFull = PetRules.hatch(full, eggA.key, { isNight = false }, 0.3)
	t.assertEq(whyFull, "Full", "storage cap refuses the next egg")

	-- Equip cap, unequip, release.
	local eq = Profile.template()
	local uids = {}
	for i, def in Pets.list do
		if i > 5 then
			break
		end
		local uid = tostring(eq.Pets.NextUid)
		eq.Pets.NextUid += 1
		eq.Pets.Owned[uid] = { id = def.id }
		table.insert(uids, uid)
	end
	for i = 1, Pets.equipCap do
		t.assertEq((PetRules.equip(eq, uids[i])), true, "equip slot " .. i)
	end
	local okOver, whyOver = PetRules.equip(eq, uids[Pets.equipCap + 1])
	t.assertEq(okOver, false, "equip cap holds")
	t.assertEq(whyOver, "EquipFull", "equip cap reason")
	t.assertEq((PetRules.equip(eq, "999999")), false, "cannot equip an unowned pet")
	t.assertEq((PetRules.equip(eq, uids[1])), true, "re-equip is a no-op success")
	t.assertEq(#eq.Pets.Equipped, Pets.equipCap, "no duplicate equip")
	t.assertEq(PetRules.unequip(eq, uids[1]), true, "unequip")
	t.assertEq(PetRules.release(eq, uids[2]), true, "release an equipped pet")
	t.assertEq(table.find(eq.Pets.Equipped, uids[2]), nil, "released pet left the equip list")

	-- Bonus math and caps: three Divines cannot pass the caps.
	local stack = Profile.template()
	local previous, gain = 0, math.huge
	for i = 1, Pets.equipCap do
		local uid = tostring(i)
		stack.Pets.Owned[uid] = { id = 1701 }
		PetRules.equip(stack, uid)
		local raw = Pets.byId[1701].bonus.pct * i / 100
		local luck = PetRules.sum(stack).luck
		t.assertNear(luck, Pets.caps.luck * raw / (raw + Pets.luckKnee), 1e-9, "luck curve at " .. i)
		check(luck > previous and luck - previous < gain, "each Stag adds less luck at " .. i)
		previous, gain = luck, luck - previous
	end
	stack.Pets.Owned["1"].id = 1702
	stack.Pets.Owned["2"].id = 1601
	t.assertEq(PetRules.sum(stack).coins, Pets.caps.coins, "stacked coins stop at the cap")
	t.assertEq(PetRules.sum(stack).extraThrows, 3, "best pet sets extra throws without stacking")
	local strong = Profile.template()
	for i = 1, 3 do
		local def = if i == 2 then Pets.byId[1702] else Pets.byId[1701]
		strong.Pets.Owned[tostring(i)] = { id = def.id }
		table.insert(strong.Pets.Equipped, tostring(i))
	end
	local s = PetRules.sum(strong)
	check(s.luck <= Pets.caps.luck + 1e-9, "luck sum capped")
	check(s.coins <= Pets.caps.coins + 1e-9, "coins sum capped")
	check(s.night <= Pets.caps.night + 1e-9, "night sum capped")
	t.assertNear(PetRules.luckMult(strong, false), 1 + s.luck, 1e-9, "day luck multiplier")
	t.assertNear(PetRules.luckMult(strong, true), 1 + s.luck + s.night, 1e-9, "night adds night luck")

	local one = Profile.template()
	local basic = Pets.byId[1101]
	one.Pets.Owned["1"] = { id = basic.id }
	one.Pets.Equipped = { "1" }
	local expect = { luck = 0, coins = 0, power = 0, night = 0 }
	local raw = basic.bonus.pct / 100
	expect.luck = Pets.caps.luck * raw / (raw + Pets.luckKnee)
	local got = PetRules.sum(one)
	t.assertNear(got.luck, expect.luck, 1e-9, "one Basic luck")
	t.assertNear(got.coins, expect.coins, 1e-9, "one Basic coins")
	t.assertNear(PetRules.coinMult(Profile.template()), 1, 1e-9, "no pets, no coin bonus")
	t.assertNear(PetRules.powerMult(Profile.template()), 1, 1e-9, "no pets, no power bonus")
	check(PetRules.powerMult(strong) <= 1 + Pets.caps.power + 1e-9, "power multiplier capped")

	-- equipBest picks the top luck pets.
	local pick = Profile.template()
	for i, def in Pets.list do
		pick.Pets.Owned[tostring(i)] = { id = def.id }
	end
	local bestList = PetRules.equipBest(pick, "luck")
	t.assertEq(#bestList, Pets.equipCap, "equipBest fills the cap")
	t.assertEq(pick.Pets.Owned[bestList[1]].id, 1701, "equipBest puts the strongest luck pet first")

	-- Collection unlock grants the Divine once.
	local coll = Profile.template()
	for _, id in unlock.requires do
		coll.Pets.Seen[tostring(id)] = 1
	end
	local granted = PetRules.checkUnlocks(coll)
	t.assertEq(#granted, 1, "collection unlock fires")
	t.assertEq(granted[1], unlock.id, "collection unlock grants its Divine")
	t.assertEq(#PetRules.checkUnlocks(coll), 0, "collection unlock fires once")

	-- Save round-trip and old saves.
	local saved = Profile.template()
	saved.Pets.Owned["7"] = { id = 1302 }
	saved.Pets.Equipped = { "7" }
	saved.Pets.NextUid = 8
	saved.Pets.Seen["1302"] = 1
	local back, reason = Profile.migrate(saved)
	t.assertEq(reason, nil, "pet profile migrates")
	t.assertEq(back.Pets.Owned["7"].id, 1302, "owned pet survives the round-trip")
	t.assertEq(back.Pets.Equipped[1], "7", "equip survives the round-trip")
	local old = Profile.template() :: any
	old.Pets = nil
	local filled, oldReason = Profile.migrate(old)
	t.assertEq(oldReason, nil, "a save without Pets still loads")
	t.assertEq(filled.Pets.NextUid, 1, "old saves get an empty pet box")
	local bad = Profile.template() :: any
	bad.Pets.Owned["1"] = { id = "x" }
	local _, badReason = Profile.migrate(bad)
	t.assertEq(badReason, "malformed", "a malformed pet record is rejected")
	local stale = Profile.template()
	stale.Pets.Owned["1"] = { id = 1101 }
	stale.Pets.Owned["2"] = { id = 4242 }
	stale.Pets.Equipped = { "1", "1", "2", "9" }
	PetRules.sanitize(stale)
	t.assertEq(stale.Pets.Owned["2"], nil, "sanitize drops unknown pets")
	t.assertEq(#stale.Pets.Equipped, 1, "sanitize drops stale and duplicate equips")
end
