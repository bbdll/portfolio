--!strict

-- Eight species have weight 0.25 by day. They join
-- their lake's tier pool at weight 1 at night, the disclosed odds sum to 1 in both phases, and the
-- quote signature flips at dusk and dawn.

-- any: runner harness
return function(t: any)
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")
	local Night = t.load("common/shared/Config/Night.luau")
	local Pets = t.load("common/shared/Config/Pets.luau")
	local NightSchedule = t.load("common/shared/Util/NightSchedule.luau")
	local Roll = t.load("common/shared/Util/Roll.luau")
	local Income = t.load("common/shared/Util/Income.luau")
	local WorldClock = t.load("common/server/WorldClock.luau")
	local RNG = t.load("common/shared/Util/RNG.luau")

	local DAY_T = 1500 * 1000 + 100
	local NIGHT_T = 1500 * 1000 + Night.daySec + 50
	local DUSK_T = 1500 * 1000 + Night.daySec
	local LAKE_MULT = { 12 ^ 0, 12 ^ 1, 12 ^ 2 }

	local expected = {
		[151] = { lake = 1, tier = "Uncommon" },
		[152] = { lake = 1, tier = "Epic" },
		[153] = { lake = 1, tier = "Mythic" },
		[251] = { lake = 2, tier = "Rare" },
		[252] = { lake = 2, tier = "Legendary" },
		[253] = { lake = 2, tier = "Secret" },
		[351] = { lake = 3, tier = "Rare" },
		[352] = { lake = 3, tier = "Mythic" },
	}

	-- Roster shape.
	t.assertEq(#Creatures.night, 8, "8 night-only species")
	t.assertEq(#Creatures.list, 30, "day roster still has 30 creatures")
	t.assertEq(#Creatures.events, 3, "event roster unchanged")
	for _, def in Creatures.list do
		t.assertEq(def.night, false, def.name .. " is a day creature")
	end
	local names: { [string]: boolean } = {}
	for _, def in Creatures.list do
		names[string.lower(def.name)] = true
	end
	for _, def in Creatures.events do
		names[string.lower(def.name)] = true
	end
	for _, pet in Pets.list or {} do
		if type(pet) == "table" and type(pet.name) == "string" then
			names[string.lower(pet.name)] = true
		end
	end
	local banned = { "blood", "gore", "crimson", "ethereal", "mystic", "ancient" }
	for _, def in Creatures.night do
		local want = expected[def.id]
		t.checkTrue(want ~= nil, def.name .. " has a planned slot", "slot", tostring(def.id))
		if want == nil then
			continue
		end
		t.assertEq(def.night, true, def.name .. " is flagged night-only")
		t.assertEq(def.lake, want.lake, def.name .. " lake")
		t.assertEq(def.tier, want.tier, def.name .. " tier")
		t.assertEq(Creatures.byId[def.id], def, def.name .. " resolves by id")
		local rate = Rarities.byTier[def.tier].income * LAKE_MULT[def.lake] * 1.5
		t.assertEq(def.income, rate, def.name .. " income is tier x lake x 1.5")
		local lower = string.lower(def.name)
		t.checkTrue(names[lower] == nil, def.name .. " name is unique", "unique", "duplicate")
		names[lower] = true
		for _, word in banned do
			t.checkTrue(string.find(lower, word, 1, true) == nil, def.name .. " avoids " .. word, "absent", word)
		end
		t.checkTrue(#def.name <= 18, def.name .. " name fits a card", "<= 18", tostring(#def.name))
		local dayPool = Creatures.poolByLakeTier[def.lake][def.tier]
		t.checkTrue(table.find(dayPool, def.id) == nil, def.name .. " is not in the day pool", "absent", "present")
		local nightPool = Creatures.nightPoolByLakeTier[def.lake][def.tier]
		t.checkTrue(table.find(nightPool, def.id) ~= nil, def.name .. " is in the night pool", "present", "absent")
		local model = CreatureModels.byId[def.id]
		t.checkTrue(model ~= nil, def.name .. " has a model entry", "model", "nil")
		if model ~= nil then
			t.checkTrue(
				string.find(model.file, tostring(def.id), 1, true) ~= nil,
				def.name .. " model file",
				"id",
				model.file
			)
		end
	end
	-- Day creature ids are unchanged.
	for lake = 1, 3 do
		for slot = 1, 10 do
			local id = lake * 100 + slot
			local def = Creatures.byId[id]
			t.checkTrue(def ~= nil and def.night == false, "day id " .. id .. " intact", "day", "missing")
		end
	end

	-- Schedule flag.
	t.assertEq(NightSchedule.mods(DAY_T).night, false, "mods.night is false by day")
	t.assertEq(NightSchedule.mods(NIGHT_T).night, true, "mods.night is true at night")
	t.assertEq(NightSchedule.mods(DUSK_T - 1).night, false, "one second before dusk is day")
	t.assertEq(NightSchedule.mods(DUSK_T).night, true, "dusk starts the night")
	t.checkTrue(
		WorldClock.nightSignature(DUSK_T - 1) ~= WorldClock.nightSignature(DUSK_T),
		"quote signature flips at dusk",
		"changed",
		"same"
	)
	local dawn = 1500 * 1001
	t.checkTrue(
		WorldClock.nightSignature(dawn - 1) ~= WorldClock.nightSignature(dawn),
		"quote signature flips at dawn",
		"changed",
		"same"
	)

	-- Picks: reduced weight by day, equal share of the tier at night.
	for _, def in Creatures.night do
		local dayRng = RNG.new(def.id)
		local nightRng = RNG.new(def.id)
		local dayHits, nightHits = 0, 0
		local draws = 6000
		for _ = 1, draws do
			if Roll.pickCreature(def.lake, def.tier, nil, dayRng, nil, false) == def.id then
				dayHits += 1
			end
			if Roll.pickCreature(def.lake, def.tier, nil, nightRng, nil, true) == def.id then
				nightHits += 1
			end
		end
		local dayCount = #Creatures.poolByLakeTier[def.lake][def.tier]
		local nightCount = #Creatures.nightPoolByLakeTier[def.lake][def.tier]
		local dayShare = Night.daySpeciesWeight / (dayCount + nightCount * Night.daySpeciesWeight)
		t.assertNear(dayHits / draws, dayShare, 0.03, def.name .. " day share (0.25 weight)")
		local share = 1 / (dayCount + nightCount)
		t.assertNear(nightHits / draws, share, 0.03, def.name .. " night share")
	end
	local oldRng, newRng = RNG.new(7), RNG.new(7)
	local stream = true
	for _ = 1, 400 do
		if Roll.pickCreature(1, "Rare", nil, oldRng) ~= Roll.pickCreature(1, "Rare", nil, newRng, nil, false) then
			stream = false
		end
	end
	t.checkTrue(stream, "day picks keep the old RNG stream", "same", "diverged")

	-- A session keeps misses through daylight and other lakes. Catching the species resets it.
	local misses = 0
	for _ = 1, Night.secretMisses do
		misses = Roll.nextSecretMisses(misses, 2, true, 201)
	end
	t.assertEq(misses, 30, "pity starts after 30 eligible misses")
	t.assertEq(Roll.nextSecretMisses(misses, 2, true, 210), misses, "pity saturates")
	t.assertEq(Roll.nextSecretMisses(12, 2, false, 201), 12, "day pauses pity")
	t.assertEq(Roll.nextSecretMisses(12, 1, true, 101), 12, "other lakes pause pity")
	t.assertEq(Roll.nextSecretMisses(misses, 2, true, 253), 0, "Yawn Ferry resets pity")
	local rng = RNG.new(253)
	local hits = 0
	for _ = 1, 6000 do
		if Roll.pickCreature(2, "Secret", nil, rng, nil, true, true) == 253 then
			hits += 1
		end
	end
	t.assertNear(hits / 6000, 5 / 9, 0.025, "pity draw within Secret")

	-- Disclosed odds sum to one in both phases.
	for lake = 1, 3 do
		local function rows(night: boolean, pity: boolean?): ({ any }, number, { [number]: number })
			local out = Roll.outcomeOdds({
				luck = 4,
				lakeId = lake,
				chain = 3,
				rain = false,
				surgingId = nil,
				eventId = nil,
				shinyMult = 1,
				hugeMult = 1,
				mutationMult = if night then 2 else nil,
				nightMutationChance = if night then 0.025 else nil,
				night = night,
				secretPity = pity,
			})
			local sum = 0
			local per: { [number]: number } = {}
			for _, row in out do
				sum += row.probability
				per[row.creatureId] = (per[row.creatureId] or 0) + row.probability
			end
			return out, sum, per
		end
		local _, daySum, dayPer = rows(false)
		local _, nightSum, nightPer = rows(true)
		if lake == 2 then
			local _, sum, boosted = rows(true, true)
			local _, _, paused = rows(false, true)
			t.assertNear(sum, 1, 1e-9, "pity quotes sum to one")
			t.assertNear(boosted[253] / nightPer[253], 10 / 9, 1e-9, "quotes use boosted Secret share")
			t.assertNear(paused[253], dayPer[253], 1e-12, "pity does not change day odds")
		end
		t.assertNear(daySum, 1, 1e-9, "lake " .. lake .. " day odds sum to 1")
		t.assertNear(nightSum, 1, 1e-9, "lake " .. lake .. " night odds sum to 1")
		for _, def in Creatures.night do
			if def.lake == lake then
				local ratio = nightPer[def.id] / dayPer[def.id]
				t.assertNear(
					ratio,
					if #Creatures.poolByLakeTier[lake][def.tier] == 2 then 3 else 2.5,
					1e-9,
					def.name .. " base night ratio"
				)
				t.checkTrue((dayPer[def.id] or 0) > 0, def.name .. " has reduced daytime odds", "> 0", "0")
				t.checkTrue(
					(nightPer[def.id] or 0) > (dayPer[def.id] or 0),
					def.name .. " has higher odds at night than by day",
					"night > day",
					"not higher"
				)
			end
		end
		-- Tier mass is the same in both phases; only the split inside a tier changes.
		local dayTier: { [string]: number } = {}
		local nightTier: { [string]: number } = {}
		for id, p in dayPer do
			local tier = Creatures.byId[id].tier
			dayTier[tier] = (dayTier[tier] or 0) + p
		end
		for id, p in nightPer do
			local tier = Creatures.byId[id].tier
			nightTier[tier] = (nightTier[tier] or 0) + p
		end
		for tier, p in dayTier do
			t.assertNear(nightTier[tier] or 0, p, 1e-9, "lake " .. lake .. " " .. tier .. " mass unchanged at night")
		end
	end

	-- Income works like any lake creature (Aquarium placement uses the same path).
	local uncommonDay = Income.creatureIncome({ id = 103, m = {}, s = false, h = false, lake = 1 })
	local uncommonNight = Income.creatureIncome({ id = 151, m = {}, s = false, h = false, lake = 1 })
	t.assertNear(uncommonNight / uncommonDay, 1.5, 1e-9, "night Uncommon pays 1.5x the day Uncommon")
	local tide = Income.creatureIncome({ id = 252, m = { 10 }, s = false, h = false, lake = 2 })
	local plain = Income.creatureIncome({ id = 252, m = {}, s = false, h = false, lake = 2 })
	t.assertNear(tide / plain, 6, 1e-9, "Tidebell x6 stacks on a night species")
end
