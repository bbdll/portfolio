--!strict

-- Meter throw, bounce chain, luck, and a seeded roll (GDD §2.5, §2.8, §2.9).

-- any: runner harness
return function(t: any)
	local Assist = t.load("common/server/Pipeline/Assist.luau")
	local BounceChain = t.load("common/server/Pipeline/BounceChain.luau")
	local LuckRoll = t.load("common/server/Pipeline/LuckRoll.luau")
	local Runner = t.load("common/server/Pipeline/Runner.luau")
	local ThrowDelivery = t.load("common/server/Pipeline/ThrowDelivery.luau")
	local Wire = t.load("common/server/Pipeline/Wire.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local RNG = t.load("common/shared/Util/RNG.luau")
	local Stones = t.load("common/shared/Config/Stones.luau")
	local Launchers = t.load("common/shared/Config/Launchers.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")

	local pebble = Stones.byId[1]
	local hand = Launchers.byId[1]
	local pond = Lakes.byId[1]
	local clear = { windMult = 1, jitter = false }
	local good = { power = 60, angle = 12, pQ = 0.5, aQ = 0.5 }

	local chain = BounceChain.resolve({
		stone = pebble,
		launcher = hand,
		lake = pond,
		weather = clear,
	}, good, nil)
	t.assertEq(chain.steps, 6, "Good/Good chain has 6 bounces")
	t.assertEq(chain.zone, "Near", "Good/Good lands Near")
	t.assertEq(chain.landingStuds, 59, "credited 58.623 studs rounds to 59")
	local luck = Luck.throwLuck({
		steps = chain.steps,
		perfectSteps = 2,
		bestChain = 1,
		zone = chain.zone,
	}, pebble, hand)
	t.assertNear(luck, 2.4624, 1e-6, "chain fields feed the case A luck product")

	local plunk = { power = 10, angle = 0, pQ = 0, aQ = 0 }
	local short = BounceChain.resolve({
		stone = pebble,
		launcher = hand,
		lake = pond,
		weather = clear,
	}, plunk, nil)
	t.assertEq(short.steps, 1, "a plunk is one bounce")
	local floored = BounceChain.resolve({
		stone = pebble,
		launcher = hand,
		lake = pond,
		weather = clear,
		minBounces = 6,
	}, plunk, nil)
	t.assertEq(floored.steps >= 6, true, "onboarding adds bounces up to the floor")

	local function rollOnce(seed: number, forceId: number?)
		return LuckRoll.resolve({
			stoneLuck = 1,
			launcherLuck = 1,
			luckCap = 50,
			lakeId = 1,
			rain = false,
			shinyMult = 1,
			hugeMult = 1,
			forceCreatureId = forceId,
			forceSlowMo = false,
		}, {
			steps = 6,
			perfectSteps = 0,
			bestChain = 0,
			zone = "Near",
		}, RNG.new(seed))
	end

	local expectedDraws = {
		0.00025044335075695374,
		0.41841844042615822,
		0.1793703098589278,
		0.67680422139987739,
		0.04855159674636237,
		0.0056898677308949343,
		0.50542771863325286,
		0.72367093965753071,
	}
	local base = RNG.new(32)
	local draws = {}
	local recording = {}
	function recording:NextNumber(a, b)
		local n = base:NextNumber(a, b)
		table.insert(draws, n)
		return n
	end
	local pinned = LuckRoll.resolve({
		stoneLuck = 1,
		launcherLuck = 1,
		luckCap = 50,
		lakeId = 1,
		rain = false,
		shinyMult = 1,
		hugeMult = 1,
		forceCreatureId = nil,
		forceSlowMo = false,
	}, {
		steps = 6,
		perfectSteps = 0,
		bestChain = 0,
		zone = "Near",
	}, recording)
	t.assertEq(#draws, #expectedDraws, "seed 32 takes eight draws")
	for index, value in expectedDraws do
		t.assertNear(draws[index], value, 1e-12, "seed 32 draw " .. tostring(index))
	end
	t.assertEq(pinned.creatureId, 101, "seed 32 creature")
	t.assertEq(table.concat(pinned.muts, ","), "3,1", "seed 32 mutation ids")
	local forcedA = rollOnce(1, 103)
	local forcedB = rollOnce(99, 103)
	t.assertEq(forcedA.creatureId, 103, "throw 1 is Bubble Toad")
	t.assertEq(forcedB.creatureId, 103, "the forced creature ignores the seed")
	t.assertEq(forcedA.tier, "Uncommon", "throw 1 tier is Uncommon")
	t.assertEq(forcedA.onboarding, true, "a forced catch is marked onboarding")

	local paidOn = Luck.boostMult({
		earnedPotion = 1,
		paidPotion = 2,
		canReceivePaidLuck = true,
		paidEligible = true,
	})
	local paidOff = Luck.boostMult({
		earnedPotion = 1,
		paidPotion = 2,
		canReceivePaidLuck = false,
		paidEligible = false,
	})
	t.assertEq(paidOn, 2, "an eligible paid potion applies")
	t.assertEq(paidOff, 1, "a failed policy drops the paid potion")

	t.assertEq(Assist.advance(0, 1), 1, "funnel starts at Spawned")
	t.assertEq(Assist.advance(1, 3), 1, "funnel does not skip")
	t.assertEq(Assist.advance(1, 2), 2, "funnel accepts the next step")
	t.assertEq(Assist.isOnboardingCatch(1), true, "throw 1 is an onboarding catch")
	t.assertEq(Assist.isOnboardingCatch(2), false, "throw 2 is not forced")
	t.assertEq(Assist.isOnboardingCatch(3), true, "throw 3 is an onboarding catch")
	t.assertEq(Assist.countsForBoards(3), false, "throws 1–3 skip the boards")
	t.assertEq(Assist.countsForBoards(4), true, "throw 4 counts")

	local function runThrow(index: number)
		local data = ProfileSchema.template()
		data.Onboarding.ThrowsDone = index - 1
		return Runner.run(nil, "Skip", {
			meter = {
				seed = 0,
				powerPeriodSec = 1.8,
				anglePeriodSec = 1.6,
				issuedAt = 0,
				goodGood = true,
			},
			intent = { powerAt = 0, angleAt = 0, powerAuto = false, angleAuto = false },
			stone = pebble,
			launcher = hand,
			lake = pond,
			weather = clear,
			rain = false,
			shinyMult = 1,
			hugeMult = 1,
			catch = {
				data = data,
				lakeId = 1,
				throwIndex = index,
				chain = { steps = 0, bestChain = 0 },
				weekId = 1,
				bigBucket = false,
				now = 1_000,
			},
			rng = RNG.new(3),
		}),
			data
	end

	local throw1, data1 = runThrow(1)
	t.assertEq(throw1.roll.creatureId, 103, "pipeline throw 1 grants Bubble Toad")
	t.assertEq(throw1.chain.steps >= 6, true, "pipeline throw 1 has at least 6 bounces")
	t.assertEq(throw1.catchInfo.uid, 1, "first catch uid")
	t.assertEq(data1.Creatures["1"].ob, true, "throw 1 sets ob")
	t.assertEq(data1.Stats.BestChain, 0, "throw 1 does not write BestChain")
	t.assertEq(data1.Onboarding.ThrowsDone, 1, "throw 1 increments ThrowsDone")

	local throw3, data3 = runThrow(3)
	t.assertEq(throw3.roll.creatureId, 105, "pipeline throw 3 grants Dewfin Axolotl")
	t.assertEq(throw3.roll.slowMo, true, "throw 3 forces the slow-mo camera")
	local owner3 = ThrowDelivery.owner(3, throw3.chain, throw3.roll.luck, throw3.catchInfo, throw3.roll, false, false)
	t.assertEq(owner3.wire.slowMo, true, "throw 3 slow-mo is on the ThrowResult Fire payload")
	local quietChain = { steps = 9, perfectSteps = 0, bestChain = 1, zone = "Near" }
	local quiet = LuckRoll.resolve({
		stoneLuck = 1,
		launcherLuck = 1,
		luckCap = 50,
		lakeId = 1,
		rain = false,
		shinyMult = 1,
		hugeMult = 1,
		forceCreatureId = 105,
		forceSlowMo = true,
	}, quietChain, RNG.new(1))
	local plainRare = LuckRoll.resolve({
		stoneLuck = 1,
		launcherLuck = 1,
		luckCap = 50,
		lakeId = 1,
		rain = false,
		shinyMult = 1,
		hugeMult = 1,
		forceCreatureId = 105,
		forceSlowMo = false,
	}, quietChain, RNG.new(1))
	t.assertEq(plainRare.tier, "Rare", "the nine-bounce catch is Rare")
	t.assertEq(plainRare.slowMo, false, "a nine-bounce Rare misses the normal camera triggers")
	t.assertEq(quiet.slowMo, true, "the forced flag still turns the camera on")
	local delivered = ThrowDelivery.owner(
		9,
		{
			landingStuds = 10,
			zone = "Near",
			events = {},
		},
		quiet.luck,
		{
			uid = 1,
			creatureId = quiet.creatureId,
			muts = quiet.muts,
			shiny = quiet.shiny,
			huge = quiet.huge,
			oneInXLog = 0,
			autoPlaced = false,
			sold = false,
			turned = false,
		},
		quiet,
		false,
		false
	)
	local fired = nil
	local function Fire(_player, payload)
		fired = payload
	end
	Fire(nil, delivered.wire)
	t.assertEq(fired.slowMo, true, "forced slow-mo is on the table passed to Fire")
	t.assertEq(throw3.chain.steps >= 9, true, "pipeline throw 3 has at least 9 bounces")
	t.assertEq(data3.Creatures["1"].ob, true, "throw 3 sets ob")

	local payload = Wire.throwResult(7, throw1.chain, throw1.roll.luck, throw1.catchInfo, throw1.roll.slowMo)
	t.assertEq(#payload.events, 60, "ThrowResult always carries 60 bounces")
	t.assertEq(payload.zone, 1, "Near is zone 1")
	t.assertEq(payload.events[1].perfect == 0 or payload.events[1].perfect == 1, true, "perfect is 0 or 1")
	t.assertEq(payload.tokenId, 7, "wire keeps the token id")

	Runner.install("MeterThrow", nil)
	local missing = runThrow(4)
	Runner.reset("MeterThrow")
	t.assertEq(missing, nil, "removing MeterThrow changes which stage runs")

	Runner.install("LuckRoll", {
		resolve = function()
			return {
				tier = "Common",
				creatureId = 102,
				muts = {},
				shiny = false,
				huge = false,
				luck = 12345,
				slowMo = false,
				onboarding = false,
			}
		end,
	})
	local swapped = runThrow(4)
	Runner.reset("LuckRoll")
	t.assertEq(swapped.roll.creatureId, 102, "the runner calls the installed LuckRoll")
	t.assertEq(swapped.roll.luck, 12345, "the installed roll's luck is kept")
	t.assertEq(swapped.catchInfo.creatureId, 102, "the catch uses the installed creature")
end
