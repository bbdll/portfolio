--!strict

-- Regressions for the phase 2(b) economy review. The 200-seed run lives in DayModel.

-- any: runner harness
return function(t: any)
	local RNG = t.load("common/shared/Util/RNG.luau")
	local Simulate = t.load("tests/econ/lib/Simulate.luau")

	local fix = Simulate.reviewFixtures()
	t.assertEq(fix.day4Day, 4, "Glacier bought from the Day 4 claim is calendar day 4")
	t.assertEq(fix.day4Active, 8100, "that claim is still at 8,100 active seconds")
	t.assertEq(fix.day4Session, "morning-claim", "the purchase is the morning claim, not Day 3 play")
	t.assertEq(fix.day4Counted, false, "Day 4's claim does not count toward the Day 3 logout share")
	t.assertEq(fix.day4Offline, 3240, "Night Light 4 does not extend the 3 h absence")
	t.assertEq(fix.day3Counted, true, "the same active second on Day 3 does count")
	t.assertEq(fix.day3Active, fix.day4Active, "the two unlocks share an active-time stamp")

	t.assertEq(fix.handNight0, 5184000, "3 h at 1,600/s is 5,184,000")
	t.assertEq(fix.handNight1, fix.handNight0, "Night Light 1 does not lengthen the hand-budget absence")
	t.assertEq(fix.handNight4, fix.handNight0, "Night Light 4 does not lengthen the hand-budget absence")
	t.assertEq(fix.fullNight1, 6480000, "full-cap Night Light 1 pays 3 h 45 min")
	t.assertEq(fix.fullNight4, 10368000, "full-cap Night Light 4 pays 6 h")

	t.assertEq(fix.loginPaid, fix.loginAtPostRate, "Day 2 login is priced after the claim's purchases")
	if fix.loginAtPostRate == fix.loginAtPreRate then
		t.fail("the claim should buy a filter before login minutes are priced")
	else
		t.ok("login minutes use the post-purchase rate")
	end
	t.assertEq(fix.questFirst, fix.questIfBatched, "the first quest on a throw uses the pre-buy rate")
	if fix.questSecond <= fix.questIfBatched then
		t.fail("the second quest should see the filter bought by the first")
	else
		t.ok("two quests on one throw buy between the credits")
	end

	t.assertEq(fix.protectedDraws, 0, "a full locked bucket consumes no reward RNG")
	t.assertEq(fix.protectedThrows, 0, "a refused throw does not count")
	t.assertEq(fix.protectedSales, 0, "locked Epics are not sold")
	t.assertEq(fix.mixedSales, 30, "the mixed bucket sells the Common, not a Legendary")
	t.assertEq(fix.mixedLegendaries, 49, "Legendaries stay in the mixed bucket")
	if fix.mixedDraws <= 0 then
		t.fail("freeing a slot should allow the throw")
	else
		t.ok("a mixed bucket still throws")
	end
	t.assertEq(fix.displacedSales, 0, "a displaced creature is not sold when the bucket has room")
	t.assertEq(fix.displacedKept, 6, "the displaced creature stays in inventory")
	t.assertEq(fix.fullDisplaceSales, 30, "only the auto-sold Common is sold when making room")
	t.assertEq(fix.fullDisplaceKept, 6, "the displaced creature is kept after that sale")
	t.assertEq(fix.gateAfterNight, false, "five regulars plus a night species cannot open Mistwood")
	t.assertEq(fix.gateAtFive, false, "five species do not open the lake")
	t.assertEq(fix.gateAfterDuplicate, false, "a duplicate does not open the lake")
	t.assertEq(fix.gateAtSix, true, "the sixth distinct species opens the lake")

	local perfect = 0
	local good = 0
	local bad = 0
	for id = 1, 200 do
		local rng = RNG.new(RNG.scenarioSeed(id))
		local draw = rng:NextNumber(0, 1)
		if draw < 0.45 then
			perfect += 1
		elseif draw < 0.90 then
			good += 1
		else
			bad += 1
		end
	end
	if perfect == 200 then
		t.fail("scenario seeds 1..200 must not all open on a Perfect power tap")
	else
		t.ok("first-throw cohort is not all Perfect")
	end
	t.checkTrue(perfect >= 50 and perfect <= 140, "first-throw Perfect count", "50..140 of 200", tostring(perfect))
	t.checkTrue(good >= 50 and good <= 140, "first-throw Good count", "50..140 of 200", tostring(good))
	t.checkTrue(bad >= 8 and bad <= 50, "first-throw Bad count", "8..50 of 200", tostring(bad))

	local longRng = RNG.new(RNG.scenarioSeed(1))
	local trials = 20000
	local longPerfect = 0
	for _ = 1, trials do
		if longRng:NextNumber(0, 1) < 0.45 then
			longPerfect += 1
		end
	end
	local perfectShare = longPerfect / trials
	t.checkTrue(
		perfectShare > 0.42 and perfectShare < 0.48,
		"long-run Perfect frequency",
		"0.42..0.48",
		string.format("%.4f", perfectShare)
	)
end
