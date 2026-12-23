--!strict

-- any: runner harness
return function(t: any)
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")
	local Mutations = t.load("common/shared/Config/Mutations.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local Roll = t.load("common/shared/Util/Roll.luau")
	local Income = t.load("common/shared/Util/Income.luau")
	local Format = t.load("common/shared/Util/Format.luau")
	local RNG = t.load("common/shared/Util/RNG.luau")

	local weightSum = 0
	for _, rarity in Rarities.list do
		weightSum += rarity.weight
	end
	t.assertNear(weightSum, 100, 1e-9, "tier weights sum to 100")

	local shareSum = 0
	for _, mutation in Mutations.ordinary do
		shareSum += mutation.share
	end
	t.assertNear(shareSum, 1, 1e-12, "ordinary mutation shares sum to 1")

	local shares = { 0.40, 0.25, 0.15, 0.10, 0.075, 0.02, 0.005 }
	local mults = { 1.5, 2, 2.5, 3, 5, 8, 15 }
	local e1 = 0
	for index, share in shares do
		e1 += share * mults[index]
	end
	local e2 = 0
	for i, share in shares do
		local inner = 0
		for j, other in shares do
			if i ~= j then
				inner += (other / (1 - share)) * mults[i] * mults[j]
			end
		end
		e2 += share * inner
	end
	local literalMean = 0.80 * 1 + 0.18 * e1 + 0.02 * e2
	t.assertNear(e1, 2.385, 1e-12, "one ordinary mutation averages 2.385")
	t.assertNear(e2, 5.975682, 1e-6, "two ordinary mutations average 5.975682")
	t.assertNear(literalMean, 1.348814, 5e-7, "base mutation mean is 1.348814")
	t.assertNear(Roll.baseMutationMean(), literalMean, 1e-9, "Roll mean matches the ordinary shares")

	t.assertNear(Roll.mutationChance(0, false), 0.20, 1e-12, "p1 at C = 0")
	t.assertNear(Roll.mutationChance(10, false), 0.26, 1e-12, "p1 at C = 10")
	t.assertNear(Roll.mutationChance(25, false), 0.35, 1e-12, "p1 at C = 25")
	t.assertNear(Roll.mutationChance(25, true), 0.35, 1e-12, "rain is capped at 35%")

	-- Unrounded w/Σw, independent of the display rounding. Half away from zero is checked on the strings.
	local unrounded = {
		[1] = {
			0.600000000000,
			0.250000000000,
			0.100000000000,
			0.040000000000,
			0.009000000000,
			0.000900000000,
			0.000100000000,
		},
		[5] = {
			0.338713835309,
			0.315577983613,
			0.204577416365,
			0.112904611770,
			0.025403537648,
			0.002540353765,
			0.000282261529,
		},
		[20] = {
			0.157208211394,
			0.292940206081,
			0.287837896868,
			0.209610948525,
			0.047162463418,
			0.004716246342,
			0.000524027371,
		},
		[40] = {
			0.098460022405,
			0.259464941059,
			0.313874961854,
			0.262560059746,
			0.059076013443,
			0.005907601344,
			0.000656400149,
		},
		[50] = {
			0.083865738520,
			0.247091801737,
			0.319601882575,
			0.279552461734,
			0.062899303890,
			0.006289930389,
			0.000698881154,
		},
		[100] = {
			0.049664468072,
			0.206935283635,
			0.329529681023,
			0.331096453816,
			0.074496702109,
			0.007449670211,
			0.000827741135,
		},
		[500] = {
			0.013152942480,
			0.122545306207,
			0.316262481308,
			0.438431416004,
			0.098647068601,
			0.009864706860,
			0.001096078540,
		},
		[1000] = {
			0.007174925776,
			0.094537947889,
			0.300376645043,
			0.478328385034,
			0.107623886633,
			0.010762388663,
			0.001195820963,
		},
		[5000] = {
			0.001669886395,
			0.049199499728,
			0.253344616103,
			0.556628798219,
			0.125241479599,
			0.012524147960,
			0.001391571996,
		},
	}
	for luck, expected in unrounded do
		local odds = Luck.tierOdds(luck)
		local total = 0
		for index, probability in odds do
			total += probability
			t.assertNear(
				probability,
				expected[index],
				1e-9,
				string.format("L=%s tier %d unrounded", tostring(luck), index)
			)
		end
		t.assertNear(total, 1, 1e-9, "odds sum to 1 at L=" .. tostring(luck))
		t.assertNear(odds[5] / odds[6], 10, 1e-6, "Legendary:Mythic stays 10 at L=" .. tostring(luck))
		t.assertNear(odds[6] / odds[7], 9, 1e-6, "Mythic:Secret stays 9 at L=" .. tostring(luck))
		if odds[6] >= 0.018 then
			t.fail(string.format("Mythic share at L=%s is %s, ceiling is 1.8%%", tostring(luck), tostring(odds[6])))
		end
	end

	local cells = {
		{
			L = 1,
			pct = {
				{ 2, "60.00%" },
				{ 2, "25.00%" },
				{ 2, "10.00%" },
				{ 2, "4.00%" },
				{ 3, "0.900%" },
				{ 4, "0.0900%" },
				{ 4, "0.0100%" },
			},
			one = { { 0, "111" }, { 0, "1,111" }, { 0, "10,000" } },
		},
		{
			L = 5,
			pct = {
				{ 2, "33.87%" },
				{ 2, "31.56%" },
				{ 2, "20.46%" },
				{ 2, "11.29%" },
				{ 3, "2.540%" },
				{ 4, "0.2540%" },
				{ 4, "0.0282%" },
			},
			one = { { 0, "39" }, { 0, "394" }, { 0, "3,543" } },
		},
		{
			L = 20,
			pct = {
				{ 2, "15.72%" },
				{ 2, "29.29%" },
				{ 2, "28.78%" },
				{ 2, "20.96%" },
				{ 3, "4.716%" },
				{ 4, "0.4716%" },
				{ 4, "0.0524%" },
			},
			one = { { 0, "21" }, { 0, "212" }, { 0, "1,908" } },
		},
		{
			L = 40,
			pct = {
				{ 2, "9.85%" },
				{ 2, "25.95%" },
				{ 2, "31.39%" },
				{ 2, "26.26%" },
				{ 3, "5.908%" },
				{ 4, "0.5908%" },
				{ 4, "0.0656%" },
			},
			one = { { 0, "17" }, { 0, "169" }, { 0, "1,523" } },
		},
		{
			L = 100,
			pct = {
				{ 2, "4.97%" },
				{ 2, "20.69%" },
				{ 2, "32.95%" },
				{ 2, "33.11%" },
				{ 3, "7.450%" },
				{ 4, "0.7450%" },
				{ 4, "0.0828%" },
			},
			one = { { 1, "13.4" }, { 0, "134" }, { 0, "1,208" } },
		},
		{
			L = 1000,
			pct = {
				{ 2, "0.72%" },
				{ 2, "9.45%" },
				{ 2, "30.04%" },
				{ 2, "47.83%" },
				{ 2, "10.76%" },
				{ 4, "1.0762%" },
				{ 4, "0.1196%" },
			},
			one = { { 1, "9.3" }, { 0, "93" }, { 0, "836" } },
		},
	}
	for _, cell in cells do
		local odds = Luck.tierOdds(cell.L)
		for index, spec in cell.pct do
			local text = Luck.formatPercent(odds[index], spec[1])
			t.assertEq(text, spec[2], string.format("L=%d percent %d", cell.L, index))
		end
		for offset, spec in cell.one do
			local text = Luck.formatOneIn(odds[4 + offset], spec[1])
			t.assertEq(text, spec[2], string.format("L=%d 1 in X %d", cell.L, offset))
		end
	end

	local goldenHuge = {
		id = 109,
		m = { 2 },
		s = false,
		h = true,
		lake = 1,
	}
	t.assertNear(
		Income.baseProbability(goldenHuge),
		6.4476e-8,
		1e-14,
		"Huge Golden non-Shiny Mythic product (with 0.25 day night-species weight)"
	)
	t.assertEq(Income.oneInX(goldenHuge), 15509647, "1 in 15,509,647")
	t.assertEq(Format.oneInX(12407718), "1 in 12,407,718", "Format 1 in 12,407,718")

	t.assertEq(Income.offlineEarned(1600, 10800, 10800), 5184000, "3h offline at 1,600/s")
	t.assertEq(Income.offlineEarned(1600, 59, 10800), 0, "offline under 60s is 0")
	t.assertNear(
		Income.creatureIncome({ id = 209, m = {}, s = false, h = false, lake = 2 }),
		1800,
		1e-9,
		"Moonveil Manta ownRate"
	)
	t.assertEq(
		Income.sellValue({ id = 101, m = {}, s = false, h = false, lake = 1 }),
		30,
		"sell value is 30 × ownRate"
	)

	local noBoost = Luck.boostMult(nil)
	t.assertEq(noBoost, 1, "no boosts")
	local capped = Luck.boostMult({
		earnedPotion = 3,
		luckyBait = true,
		serverLuck = true,
		canReceivePaidLuck = true,
		friendMult = 1.3,
		groupMult = 1.05,
		eventMult = 1.5,
	})
	t.assertEq(capped, 10, "boost cap is 10")
	local restricted = Luck.boostMult({
		goldenTide = true,
		serverLuck = true,
		canReceivePaidLuck = false,
	})
	t.assertEq(restricted, 2, "restricted thrower keeps Golden Tide and drops Server Luck")
	local highest = Luck.boostMult({ earnedPotion = 3, paidPotion = 2, paidEligible = true })
	t.assertEq(highest, 3, "highest eligible potion, pools do not multiply")
	t.assertEq(
		Luck.boostMult({ paidPotion = 3, paidEligible = true }),
		3,
		"paid potion applies when eligibility is true"
	)
	t.assertEq(Luck.boostMult({ paidPotion = 3, paidEligible = false }), 1, "paid potion is off when restricted")
	t.assertEq(Luck.boostMult({ paidPotion = 3 }), 1, "paid potion is off when eligibility is unknown")
	t.assertEq(
		Luck.boostMult({ paidPotion = 3, canReceivePaidLuck = false }),
		1,
		"paid potion is off when the thrower cannot receive paid luck"
	)
	t.assertEq(
		Luck.boostMult({ serverLuck = true, canReceivePaidLuck = true }),
		2,
		"Server Luck applies when eligibility is true"
	)
	t.assertEq(
		Luck.boostMult({ serverLuck = true, canReceivePaidLuck = false }),
		1,
		"Server Luck is off when restricted"
	)
	t.assertEq(Luck.boostMult({ serverLuck = true }), 1, "Server Luck is off when eligibility is unknown")
	t.assertEq(
		Luck.boostMult({ paidEligible = false, serverLuck = true }),
		1,
		"a false eligibility flag blocks Server Luck"
	)
	t.assertEq(
		Luck.boostMult({ earnedPotion = 3, paidPotion = 2, canReceivePaidLuck = false }),
		3,
		"earned potion stays on for a restricted thrower"
	)
	t.assertNear(Luck.boostMult({ friendMult = 5 }), 1.3, 1e-12, "friend luck caps at ×1.30")
	t.assertNear(Luck.boostMult({ friendMult = 1.1 }), 1.1, 1e-12, "friend luck under the cap is kept")
	local tideRestricted = Luck.boostMult({
		goldenTide = true,
		serverLuck = true,
		paidPotion = 3,
		paidEligible = false,
	})
	t.assertEq(tideRestricted, 2, "Golden Tide still applies when paid luck is restricted")

	local alwaysFirst = {
		NextNumber = function(_self: any, _min: number, _max: number): number
			return 0
		end,
	}
	local muts = Roll.rollMutations(1, alwaysFirst, nil)
	t.assertEq(muts[1], 1, "first ordinary weight is Glowing")
	t.assertEq(muts[2], 2, "second draw skips Glowing and walks to Golden")

	local midpoint = {
		NextNumber = function(_self: any, min: number, max: number): number
			return min + (max - min) * 0.5
		end,
	}
	t.assertEq(Roll.pickTier({ 1, 3 }, midpoint), 2, "weighted pick walks the array, not a dictionary")

	local trialLuck = 20
	local odds = Luck.tierOdds(trialLuck)
	local trials = 1000000
	local counts = { 0, 0, 0, 0, 0, 0, 0 }
	local rng = RNG.new(1)
	for _ = 1, trials do
		local index = Roll.pickTier(odds, rng)
		counts[index] += 1
	end
	for index, probability in odds do
		local expected = probability * trials
		local sigma = math.sqrt(trials * probability * (1 - probability))
		local delta = math.abs(counts[index] - expected)
		if delta > 3 * sigma then
			t.fail(
				string.format(
					"monte carlo tier %d: expected %.1f ± %.1f, got %d",
					index,
					expected,
					3 * sigma,
					counts[index]
				)
			)
		else
			t.ok(string.format("monte carlo tier %d within 3 sigma", index))
		end
	end

	local totalP = 0
	local lakePool = t.load("common/shared/Config/Creatures.luau").poolByLakeTier[1]
	local ordinary = Mutations.ordinary
	local patterns: { { number } } = { {} }
	for _, def in ordinary do
		table.insert(patterns, { def.id })
	end
	for _, first in ordinary do
		for _, second in ordinary do
			if first.id ~= second.id then
				table.insert(patterns, { first.id, second.id })
			end
		end
	end
	local nightLakePool = Creatures.nightPoolByLakeTier[1]
	for _, rarity in Rarities.list do
		local pool = table.clone(lakePool[rarity.tier])
		local nightTier = if nightLakePool ~= nil then nightLakePool[rarity.tier] else nil
		if nightTier ~= nil then
			for _, nid in nightTier do
				table.insert(pool, nid)
			end
		end
		for _, creatureId in pool do
			for _, pattern in patterns do
				for _, shiny in { false, true } do
					for _, huge in { false, true } do
						totalP += Roll.outcomeProbability({
							luck = 1,
							lakeId = 1,
							creatureId = creatureId,
							muts = pattern,
							shiny = shiny,
							huge = huge,
							chain = 0,
							rain = false,
							surgingId = nil,
							shinyMult = 1,
							hugeMult = 1,
						})
					end
				end
			end
		end
	end
	t.assertNear(totalP, 1, 1e-8, "outcome rows on Pebble Pond sum to 100%")

	local bloodEvent = Events.byId[1].id
	local tideEvent = Events.byId[2].id
	local frostEvent = Events.byId[3].id
	local bloodId = Mutations.event[1].id
	local festiveId = Mutations.event[2].id
	t.assertEq(Events.byId[1].name, "Blood Moon Weekend", "event 1 is Blood Moon")
	t.assertEq(Events.byId[2].name, "Golden Tide", "event 2 is Golden Tide")
	t.assertEq(Events.byId[3].name, "Frostival", "event 3 is Frostival")
	t.assertEq(Events.byId[1].mutationId, bloodId, "Blood Moon resolves to the Blood mutation")
	t.assertEq(Events.byId[3].mutationId, festiveId, "Frostival resolves to the Festive mutation")
	t.assertEq(Events.byId[2].mutationId, nil, "Golden Tide has no event mutation")
	t.assertNear(Roll.mutationPath({}, 0, false, nil), 0.80, 1e-12, "Clear unmutated path is 80%")
	t.assertNear(Roll.mutationPath({}, 0, false, bloodEvent), 0.76, 1e-12, "Blood Moon unmutated path is 95% × 80%")
	t.assertNear(Roll.mutationPath({}, 0, false, frostEvent), 0.76, 1e-12, "Frostival unmutated path is 95% × 80%")
	t.assertNear(Roll.mutationPath({}, 0, false, tideEvent), 0.80, 1e-12, "Golden Tide unmutated path stays 80%")
	t.assertEq(Roll.mutationPath({ 1, 1 }, 0, false, nil), 0, "duplicate ordinary pair is impossible")
	t.assertEq(Roll.mutationPath({ bloodId }, 0, false, nil), 0, "Blood is impossible in Clear")
	t.assertEq(Roll.mutationPath({ festiveId }, 0, false, bloodEvent), 0, "Festive is impossible during Blood Moon")
	t.assertEq(Roll.mutationPath({ bloodId }, 0, false, frostEvent), 0, "Blood is impossible during Frostival")
	t.assertEq(Roll.mutationPath({ bloodId }, 0, false, tideEvent), 0, "Blood is impossible during Golden Tide")

	local function sumTable(eventId: number?)
		local rows = Roll.outcomeOdds({
			luck = 1,
			lakeId = 1,
			chain = 0,
			rain = false,
			surgingId = nil,
			eventId = eventId,
			shinyMult = 1,
			hugeMult = 1,
		})
		local total = 0
		for _, row in rows do
			total += row.probability
		end
		return total, #rows
	end
	local function speciesOf(eventId: number?): { [number]: boolean }
		local rows = Roll.outcomeOdds({
			luck = 1,
			lakeId = 1,
			chain = 0,
			rain = false,
			surgingId = nil,
			eventId = eventId,
			shinyMult = 1,
			hugeMult = 1,
		})
		local seen: { [number]: boolean } = {}
		for _, row in rows do
			seen[row.creatureId] = true
		end
		return seen
	end
	local clearMass, clearRows = sumTable(nil)
	local bloodMass, bloodRows = sumTable(bloodEvent)
	local festiveMass, festiveRows = sumTable(frostEvent)
	local tideMass, tideRows = sumTable(tideEvent)
	t.assertNear(clearMass, 1, 1e-8, "Clear outcomeOdds sums to 100%")
	t.assertNear(bloodMass, 1, 1e-8, "Blood Moon outcomeOdds sums to 100%")
	t.assertNear(festiveMass, 1, 1e-8, "Frostival outcomeOdds sums to 100%")
	t.assertNear(tideMass, 1, 1e-8, "Golden Tide outcomeOdds sums to 100%")
	if bloodRows <= clearRows then
		t.fail("Blood Moon adds event creatures and mutation paths")
	else
		t.ok("Blood Moon table is larger than Clear")
	end
	if festiveRows <= clearRows then
		t.fail("Frostival adds mutation paths")
	else
		t.ok("Frostival table is larger than Clear")
	end
	t.assertEq(tideRows, clearRows, "Golden Tide adds no species and no mutation paths")
	local clearSpecies = speciesOf(nil)
	local bloodSpecies = speciesOf(bloodEvent)
	local frostSpecies = speciesOf(frostEvent)
	local tideSpecies = speciesOf(tideEvent)
	for creatureId = 101, 110 do
		t.assertEq(clearSpecies[creatureId], true, "Clear keeps Pebble species " .. tostring(creatureId))
		t.assertEq(bloodSpecies[creatureId], true, "Blood Moon keeps Pebble species " .. tostring(creatureId))
		t.assertEq(frostSpecies[creatureId], true, "Frostival keeps Pebble species " .. tostring(creatureId))
		t.assertEq(tideSpecies[creatureId], true, "Golden Tide keeps Pebble species " .. tostring(creatureId))
	end
	for _, creatureId in { 901, 902, 903 } do
		t.assertEq(bloodSpecies[creatureId], true, "Blood Moon includes species " .. tostring(creatureId))
		t.assertEq(clearSpecies[creatureId] == true, false, "Clear excludes species " .. tostring(creatureId))
		t.assertEq(frostSpecies[creatureId] == true, false, "Frostival excludes species " .. tostring(creatureId))
		t.assertEq(tideSpecies[creatureId] == true, false, "Golden Tide excludes species " .. tostring(creatureId))
	end

	local function quote(creatureId: number, lakeId: number, eventId: number?, surgingId: number?)
		return Roll.outcomeProbability({
			luck = 1,
			lakeId = lakeId,
			creatureId = creatureId,
			muts = {},
			shiny = false,
			huge = false,
			chain = 0,
			rain = false,
			surgingId = surgingId,
			eventId = eventId,
			shinyMult = 1,
			hugeMult = 1,
		})
	end
	t.assertEq(quote(209, 1, nil, nil), 0, "Moonveil Manta is absent from a Pebble Pond quote")
	t.assertNear(quote(101, 1, nil, 101) / quote(102, 1, nil, 101), 3, 1e-9, "Surging weight is ×3")
	t.assertNear(
		quote(107, 1, bloodEvent, nil) / quote(901, 1, bloodEvent, nil),
		2,
		1e-9,
		"Blood Moon creature weight is ×0.5"
	)
	t.assertEq(quote(901, 1, nil, nil), 0, "Crimson Koi is absent when Blood Moon is off")
	t.assertEq(quote(901, 1, frostEvent, nil), 0, "Crimson Koi is absent during Frostival")
	t.assertEq(quote(901, 1, tideEvent, nil), 0, "Crimson Koi is absent during Golden Tide")

	local pickBlood = {
		NextNumber = function(_self: any, _min: number, max: number): number
			return max - 0.01
		end,
	}
	t.assertEq(Roll.pickCreature(1, "Epic", nil, pickBlood, bloodEvent), 901, "Blood Moon pick can draw Crimson Koi")
	t.assertEq(
		Creatures.byId[Roll.pickCreature(1, "Epic", nil, pickBlood, nil)].lake,
		1,
		"Clear pick stays in the throw lake"
	)
	t.assertEq(
		Creatures.byId[Roll.pickCreature(1, "Epic", nil, pickBlood, frostEvent)].lake,
		1,
		"Frostival pick stays in the throw lake"
	)
	t.assertEq(
		Creatures.byId[Roll.pickCreature(1, "Epic", nil, pickBlood, tideEvent)].lake,
		1,
		"Golden Tide pick stays in the throw lake"
	)

	local tideDraws = 0
	local tideRng = {
		NextNumber = function(_self: any, _min: number, _max: number): number
			tideDraws += 1
			if tideDraws > 1 then
				error("Golden Tide drew a second number")
			end
			return 0.99
		end,
	}
	local tideMuts = Roll.rollMutations(Roll.mutationChance(0, false), tideRng, tideEvent)
	t.assertEq(#tideMuts, 0, "Golden Tide does not occupy a mutation slot")
	t.assertEq(tideDraws, 1, "Golden Tide skips the event occupancy roll")
end
