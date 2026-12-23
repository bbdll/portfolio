--!strict

-- Bounce examples from GDD §2.3 and §2.5, plus the §5.2 jitter-off column.

-- any: runner harness
return function(t: any)
	local SkipSim = t.load("common/shared/Util/SkipSim.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local Stones = t.load("common/shared/Config/Stones.luau")
	local Launchers = t.load("common/shared/Config/Launchers.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")

	local clear = { windMult = 1, jitter = false }

	local function simulate(power: number, angle: number, pQ: number, aQ: number, stone, launcher, lake)
		return SkipSim.simulate({
			power = power,
			angle = angle,
			pQ = pQ,
			aQ = aQ,
		}, stone, launcher, lake, clear, nil)
	end

	local pebble = Stones.byId[1]
	local hand = Launchers.byId[1]
	local pond = Lakes.byId[1]
	local caseA = simulate(60, 12, 0.5, 0.5, pebble, hand, pond)
	t.assertEq(caseA.steps, 6, "case A bounces")
	t.assertNear(caseA.rawStuds, 58.623, 0.001, "case A raw distance")
	t.assertNear(caseA.creditedStuds, 58.623, 0.001, "case A credited distance")
	t.assertEq(caseA.zone, "Near", "case A zone")
	t.assertNear(caseA.reachFrac, 0.39082, 0.00001, "case A fraction")
	local luckA = Luck.throwLuck({
		steps = caseA.steps,
		perfectSteps = 2,
		bestChain = 1,
		zone = caseA.zone,
	}, pebble, hand)
	t.assertNear(luckA, 2.4624, 1e-6, "case A luck")

	local moonskipper = Stones.byId[4]
	local sling = Launchers.byId[2]
	local caseB = simulate(88, 20, 1, 1, moonskipper, sling, pond)
	t.assertEq(caseB.steps, 12, "case B bounces")
	t.assertNear(caseB.rawStuds, 144.652, 0.001, "case B raw distance")
	t.assertNear(caseB.creditedStuds, 150, 1e-9, "case B credited distance")
	t.assertEq(caseB.zone, "Shore", "case B zone")
	local chainB = { steps = caseB.steps, perfectSteps = 9, bestChain = 7, zone = caseB.zone }
	t.assertNear(Luck.throwLuck(chainB, moonskipper, sling), 72.211, 0.001, "case B luck before the cap")
	t.assertEq(Luck.finalLuck(chainB, moonskipper, sling, pond.luckCap, nil), 50, "case B capped at 50")

	local aurora = Stones.byId[8]
	local tide = Launchers.byId[5]
	local glacier = Lakes.byId[3]
	local caseC = simulate(88, 20, 1, 1, aurora, tide, glacier)
	t.assertEq(caseC.steps, 26, "case C bounces")
	t.assertNear(caseC.rawStuds, 519.303, 0.001, "case C raw distance")
	t.assertNear(caseC.creditedStuds, 519.303, 0.001, "case C credited distance")
	t.assertEq(caseC.zone, "Far", "case C zone")
	local chainC = { steps = caseC.steps, perfectSteps = 16, bestChain = 9, zone = caseC.zone }
	t.assertNear(Luck.throwLuck(chainC, aurora, tide), 458.412, 0.001, "case C luck")
	local potion = { earnedPotion = 2 }
	t.assertNear(
		Luck.finalLuck(chainC, aurora, tide, glacier.luckCap, potion),
		916.823,
		0.001,
		"case C with Luck Potion"
	)

	local function column(stoneId: number, launcherId: number, lakeId: number)
		return simulate(88, 20, 1, 1, Stones.byId[stoneId], Launchers.byId[launcherId], Lakes.byId[lakeId])
	end

	local pebbleHand = column(1, 1, 1)
	t.assertEq(pebbleHand.steps, 7, "Pebble + Hand bounces")
	t.assertNear(pebbleHand.rawStuds, 75.235, 0.001, "Pebble + Hand raw")

	local slate = column(2, 1, 1)
	t.assertEq(slate.steps, 8, "Flat Slate + Hand bounces")
	t.assertNear(slate.rawStuds, 84.155, 0.001, "Flat Slate + Hand raw")

	t.assertEq(column(3, 2, 1).steps, 11, "River Disc + Willow Sling bounces")
	local moon = column(4, 2, 1)
	t.assertEq(moon.steps, 12, "Moonskipper + Willow Sling bounces")
	t.assertEq(moon.zone, "Shore", "Moonskipper reaches the Pebble Shore")

	t.assertEq(column(5, 3, 2).steps, 16, "Mist Agate + Reed Rod bounces")
	local fog = column(6, 4, 2)
	t.assertEq(fog.steps, 19, "Fogglass + Copper Catapult bounces")
	t.assertEq(fog.zone, "Far", "Fogglass reaches Mistwood Far")

	t.assertEq(column(7, 5, 3).steps, 24, "Frost Prism + Tide Cannon bounces")
	local shard = column(8, 5, 3)
	t.assertEq(shard.steps, 26, "Aurora Shard + Tide Cannon bounces")
	t.assertEq(shard.zone, "Far", "Aurora Shard reaches Glacier Far")

	t.assertNear(caseA.durationSec, 0.6 + 0.18 * 6, 1e-12, "flight is 0.6 + 0.18 × N")
	t.assertEq(caseB.landingStuds, 150, "shore landing is the lake length in whole studs")

	local windy = SkipSim.simulate({
		power = 60,
		angle = 12,
		pQ = 0.5,
		aQ = 0.5,
	}, pebble, hand, pond, { windMult = 1.1, jitter = false }, nil)
	if windy.rawStuds <= caseA.rawStuds then
		t.fail("wind should throw farther than Clear on the same Good/Good skip")
	else
		t.ok("wind multiplies distance")
	end

	local Roll = t.load("common/shared/Util/Roll.luau")
	local Rarities = t.load("common/shared/Config/Rarities.luau")
	local Mutations = t.load("common/shared/Config/Mutations.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local Pipeline = t.load("common/shared/Config/Pipeline.luau")
	local jitter = Pipeline.Skip.params.jitter

	type RngCall = { min: number, max: number }

	local function scripted(draws: { number })
		local index = 0
		local calls: { RngCall } = {}
		return {
			NextNumber = function(_self: any, min: number, max: number): number
				index += 1
				if index > #draws then
					error("rng exhausted")
				end
				table.insert(calls, { min = min, max = max })
				return min + (max - min) * draws[index]
			end,
			consumed = function(): number
				return index
			end,
			calls = calls,
			expected = #draws,
		}
	end

	local function assertExhausted(rng, label: string)
		t.assertEq(rng.consumed(), rng.expected, label .. " used every scripted draw")
		local okExhaust, _message = pcall(function()
			rng.NextNumber(rng, 0, 1)
		end)
		t.assertEq(okExhaust, false, label .. " rng is exhausted")
	end

	local function assertRange(call: RngCall, min: number, max: number, label: string)
		t.assertEq(call.min, min, label .. " min")
		t.assertEq(call.max, max, label .. " max")
	end

	-- Fraction 0.5 of (-jitter, jitter) is a zero speed change, so distance stays on the worked skip.
	local chainDraws: { number } = {}
	for _, perfect in { 0, 0.99, 0, 0, 0, 0 } do
		table.insert(chainDraws, perfect)
		table.insert(chainDraws, 0.5)
	end
	local chainRng = scripted(chainDraws)
	local chained = SkipSim.simulate({
		power = 60,
		angle = 12,
		pQ = 0.5,
		aQ = 0.5,
	}, pebble, hand, pond, { windMult = 1, jitter = true }, chainRng)
	t.assertEq(chained.steps, 6, "scripted Good/Good still bounces 6 times")
	t.assertNear(chained.rawStuds, caseA.rawStuds, 1e-9, "zero jitter samples keep the worked distance")
	t.assertNear(chained.rawStuds, 58.623, 0.001, "scripted distance stays on case A")
	t.assertEq(chained.events[1].perfect, true, "first scripted bounce is Perfect")
	t.assertEq(chained.events[2].perfect, false, "second scripted bounce misses")
	t.assertEq(chained.bestChain, 4, "a miss resets the chain and later Perfects rebuild it")
	t.assertEq(#chainRng.calls, 12, "six bounces draw a Perfect check and a jitter sample each")
	for index, call in chainRng.calls do
		if index % 2 == 1 then
			assertRange(call, 0, 1, "chain perfect " .. tostring(index))
		else
			assertRange(call, -jitter, jitter, "chain jitter " .. tostring(index))
		end
	end
	assertExhausted(chainRng, "chain")

	local shoreDraws: { number } = { 0.5 }
	local shoreKinds: { string } = { "jitter" }
	for _ = 2, 11 do
		table.insert(shoreDraws, 0)
		table.insert(shoreDraws, 0.5)
		table.insert(shoreKinds, "perfect")
		table.insert(shoreKinds, "jitter")
	end
	table.insert(shoreDraws, 0)
	table.insert(shoreKinds, "perfect")
	local shoreRng = scripted(shoreDraws)
	local shore = SkipSim.simulate({
		power = 88,
		angle = 20,
		pQ = 1,
		aQ = 1,
	}, moonskipper, sling, pond, { windMult = 1, jitter = true }, shoreRng)
	t.assertEq(shore.steps, 12, "Shore stops the loop")
	t.assertEq(shore.zone, "Shore", "credited zone is Shore")
	t.assertNear(shore.rawStuds, caseB.rawStuds, 1e-9, "zero jitter samples keep the Shore distance")
	t.assertNear(shore.rawStuds, 144.652, 0.001, "Shore distance stays on case B")
	t.assertEq(#shoreRng.calls, #shoreKinds, "Shore draw count")
	t.assertEq(shoreRng.calls[1].min, -jitter, "guaranteed first Perfect does not draw; jitter is first")
	for index, kind in shoreKinds do
		local call = shoreRng.calls[index]
		if kind == "perfect" then
			assertRange(call, 0, 1, "Shore perfect " .. tostring(index))
		else
			assertRange(call, -jitter, jitter, "Shore jitter " .. tostring(index))
		end
	end
	assertExhausted(shoreRng, "Shore")

	local quietPlunk = simulate(60, 0, 0, 0, pebble, hand, pond)
	t.assertEq(quietPlunk.steps, 1, "Plunk is one bounce")
	local plunkRng = scripted({ 0.99 })
	local plunk = SkipSim.simulate({
		power = 60,
		angle = 0,
		pQ = 0,
		aQ = 0,
	}, pebble, hand, pond, { windMult = 1, jitter = true }, plunkRng)
	t.assertEq(plunk.steps, 1, "scripted Plunk stops before jitter")
	t.assertEq(#plunk.events, 1, "Plunk records one bounce")
	t.assertNear(plunk.rawStuds, quietPlunk.rawStuds, 1e-9, "Plunk distance ignores the Perfect draw")
	t.assertEq(#plunkRng.calls, 1, "Plunk draws the Perfect check and not jitter")
	assertRange(plunkRng.calls[1], 0, 1, "Plunk perfect")
	assertExhausted(plunkRng, "Plunk")

	local bloodEvent = Events.byId[1].id
	local bloodId = Mutations.event[1].id
	t.assertEq(Events.byId[1].mutationId, bloodId, "Blood Moon event resolves to the Blood mutation")
	local rewardRng = scripted({ 0, 0, 0, 0.95, 0, 0, 0.5 })
	local tier = Roll.pickTier(Luck.tierOdds(1), rewardRng)
	local creatureId = Roll.pickCreature(pond.id, Rarities.list[tier].tier, nil, rewardRng, bloodEvent)
	local muts = Roll.rollMutations(Roll.mutationChance(0, false), rewardRng, bloodEvent)
	local shiny, huge = Roll.rollVariants({ shinyMult = 1, hugeMult = 1 }, rewardRng)
	t.assertEq(tier, 1, "tier is the first weight")
	t.assertEq(creatureId, 101, "creature is the first pool entry")
	t.assertEq(#muts, 2, "event on slot 2 still has an ordinary partner")
	t.assertEq(muts[1], 1, "slot 1 ordinary is Glowing")
	t.assertEq(muts[2], bloodId, "slot 2 is the event mutation")
	t.assertEq(shiny, true, "Shiny is drawn after mutations")
	t.assertEq(huge, false, "Huge is drawn after Shiny")
	local tierTotal = 0
	for _, weight in Luck.tierOdds(1) do
		tierTotal += weight
	end
	local pool = Creatures.poolByLakeTier[pond.id][Rarities.list[tier].tier]
	local creatureTotal = #pool
	assertRange(rewardRng.calls[1], 0, tierTotal, "tier roll")
	assertRange(rewardRng.calls[2], 0, creatureTotal, "creature roll")
	assertRange(rewardRng.calls[3], 0, 1, "event check")
	assertRange(rewardRng.calls[4], 0, Mutations.eventSlot1Weight + Mutations.eventSlot2Weight, "event slot")
	assertRange(rewardRng.calls[5], 0, 1, "ordinary mutation")
	assertRange(rewardRng.calls[6], 0, 1, "shiny")
	assertRange(rewardRng.calls[7], 0, 1, "huge")
	t.assertEq(#rewardRng.calls, 7, "event on slot 2 does not roll the second-slot check")
	assertExhausted(rewardRng, "reward")
end
