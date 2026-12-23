--!strict

-- Regressions for review c4: data lock, quotes, funnels, codes are covered with the
-- modules they name. ThrowEcho size and fog pairs live in WireSize and PlotFog.

-- any: runner harness
return function(t: any)
	local fs = require("@lune/fs")
	local Assist = t.load("common/server/Pipeline/Assist.luau")
	local EconomyService = t.load("common/server/Services/EconomyService.luau")
	local FirstIncome = t.load("common/server/FirstIncome.luau")
	local MetricsMap = t.load("common/server/MetricsMap.luau")
	local QuoteBook = t.load("common/server/QuoteBook.luau")
	local QuoteOdds = t.load("common/server/QuoteOdds.luau")
	local QuotePrompt = t.load("common/shared/Util/QuotePrompt.luau")
	local Stones = t.load("common/shared/Config/Stones.luau")
	local Launchers = t.load("common/shared/Config/Launchers.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local Pipeline = t.load("common/shared/Config/Pipeline.luau")
	local AntiCheat = t.load("common/server/Services/AntiCheat.luau")

	local metrics = fs.readFile(t.root .. "/common/server/Services/Metrics.luau")
	local ledgerAt = string.find(metrics, "local function onLedger", 1, true)
	local afterLedger = string.find(metrics, "local function indexFull", 1, true)
	t.assertEq(ledgerAt ~= nil and afterLedger ~= nil, true, "the income ledger is in Metrics")
	local ledger = if ledgerAt ~= nil and afterLedger ~= nil then string.sub(metrics, ledgerAt, afterLedger - 1) else ""
	t.assertEq(string.find(ledger, "OnboardingService", 1, true), nil, "the income ledger does not step onboarding")
	t.assertEq(string.find(ledger, "mutate", 1, true), nil, "the income ledger does not re-enter the data lock")

	local held = true
	local waited = false
	local stepped = 0
	local function acquire()
		if held then
			waited = true
			coroutine.yield()
		end
		held = true
	end
	EconomyService.setLedger(function(entry)
		if entry.reason == "Aquarium" and FirstIncome.due(entry.amount) then
			return
		end
	end)
	local purse = { Coins = 0, LifetimeCoins = 0 }
	local thread = coroutine.create(function()
		return EconomyService.creditCoins(purse, 1, "Aquarium", "tick")
	end)
	local resumed, credited = coroutine.resume(thread)
	t.assertEq(resumed, true, "aquarium credit resumes")
	t.assertEq(coroutine.status(thread), "dead", "aquarium credit returns without waiting on a held lock")
	t.assertEq(credited, true, "aquarium credit grants one coin")
	t.assertEq(waited, false, "the grant does not wait")
	t.assertEq(stepped, 0, "step 6 waits until the outer mutate returns")
	t.assertEq(
		FirstIncome.afterUnlock(1, true, function()
			acquire()
			stepped = 6
			return true
		end),
		false,
		"a held lock does not advance onboarding"
	)
	t.assertEq(stepped, 0, "step 6 was not called while the lock was held")
	held = false
	t.assertEq(
		FirstIncome.afterUnlock(1, false, function(step)
			stepped = step
			return true
		end),
		true,
		"step 6 runs after the lock is released"
	)
	t.assertEq(stepped, 6, "the first aquarium coin is onboarding step 6")
	EconomyService.setLedger(nil)

	t.assertEq(QuoteBook.allowPrompt("restricted", true, false), false, "restricted policy skips the prompt")
	t.assertEq(QuoteBook.allowPrompt("failed", true, false), false, "failed policy skips the prompt")
	t.assertEq(QuoteBook.allowPrompt("eligible", true, false), true, "eligible policy allows the prompt")
	t.assertEq(QuoteBook.decide("signed", "changed", 1), "stale", "a changed fingerprint is QuoteStale")
	t.assertEq(
		QuoteBook.capNote(QuoteBook.changesLuck("CoinSplashS"), 4, 4),
		false,
		"coin splash does not claim the luck cap"
	)
	t.assertEq(QuoteBook.capNote(true, 50, 50), true, "a luck product at the cap says so")
	t.assertEq(QuoteOdds.referencePower / 100, 0.6, "the reference throw is P = 0.60")
	t.assertEq(QuoteOdds.referenceAQ, Pipeline.Skip.params.qualityGood, "the reference angle quality is Good")
	t.assertEq(Pipeline.Skip.params.angleFactor.Good, 0.97, "Good angleFactor is 0.97")

	local pebble = Stones.byId[1]
	local hand = Launchers.byId[1]
	local pond = Lakes.byId[1]
	local reference = QuoteOdds.referenceChain({
		retention = pebble.retention,
		luck = pebble.luck,
		grip = pebble.grip,
	}, {
		power = hand.power,
		luck = hand.luck,
	}, {
		length = pond.length,
	}, 1)
	local rows = QuoteOdds.rows(reference, 1, pond.id, false, nil, nil, 1, 1)
	local total = QuoteOdds.sum(rows)
	t.assertEq(math.abs(total - 1) <= 1e-4, true, "reference probabilities sum to 1")
	local creatureRow = false
	for _, row in rows do
		if row.creatureId > 0 then
			creatureRow = true
			break
		end
	end
	t.assertEq(creatureRow, true, "the quote payload includes a creature row")
	local lastRows = QuoteOdds.rows({
		steps = 11,
		perfectSteps = 7,
		bestChain = 5,
		zone = "Far",
	}, 2, pond.id, false, nil, nil, 1, 1)
	t.assertEq(math.abs(QuoteOdds.sum(lastRows) - 1) <= 1e-4, true, "last-throw probabilities sum to 1")

	t.assertEq(QuotePrompt.matches(2, 20, 77, 1, 10, 50), false, "confirming product A after quote B does not prompt B")
	t.assertEq(QuotePrompt.matches(1, 10, 50, 1, 10, 50), true, "a matching quote prompts that product")

	local giftStep, giftName = MetricsMap.recordFunnel(0, "Gift", 2, true)
	t.assertEq(giftName, "Offered", "a server Gift step 2 logs Offered with an empty counter")
	t.assertEq(giftStep, 2, "the Gift counter moves to Offered")
	local blockedStep, blockedName = MetricsMap.recordFunnel(0, "Shop", 4, false)
	t.assertEq(blockedStep, nil, "a client Shop step 4 does not move the counter")
	t.assertEq(blockedName, nil, "a client Shop step 4 is ignored")
	local boughtStep, boughtName = MetricsMap.recordFunnel(0, "Shop", 4, true)
	t.assertEq(boughtName, "Purchased", "a later receipt still logs Purchased")
	t.assertEq(boughtStep, 4, "the receipt records Shop step 4")

	t.assertEq(MetricsMap.passCustom("Catch", 1, nil, 1), true, "the first Catch passes the gate")
	t.assertEq(MetricsMap.passCustom("Catch", 1.2, 1, 1), true, "a second Catch 0.2s later still passes")
	t.assertEq(MetricsMap.passCustom("Throw", 3, nil, 1), true, "the first Throw passes the gate")
	t.assertEq(MetricsMap.passCustom("Throw", 3.2, 3, 1), false, "a second Throw inside 1s collapses")

	local function landed(current: number, kind: string): number
		local requested = Assist.purchaseStep(kind)
		if requested == nil then
			return current
		end
		return Assist.advance(current, requested)
	end
	t.assertEq(landed(7, "Slot"), 7, "a slot buy on step 7 stays put")
	t.assertEq(landed(7, "Stone"), 8, "a stone buy on step 7 records FirstUpgrade")
	t.assertEq(landed(7, "Launcher"), 8, "a launcher buy on step 7 records FirstUpgrade")
	t.assertEq(landed(8, "Slot"), 9, "a slot buy on step 8 records FirstSlot")

	local Players = t.service("Players")
	local kicks = { 0 }
	local player = {
		UserId = 42,
		Parent = Players,
	}
	function player:Kick(_reason: string)
		kicks[1] += 1
		self.Parent = nil
	end
	for _ = 1, 30 do
		AntiCheat.noteFlood(player)
	end
	t.assertEq(kicks[1], 0, "30 rate-limit misses do not kick")
	t.assertEq(player.Parent, Players, "rate-limit misses leave the player in the server")
	for _ = 1, 5 do
		AntiCheat.flag(player, "expired token")
	end
	t.assertEq(kicks[1], 1, "the fifth protocol flag inside 10 minutes kicks")
	t.assertEq(player.Parent, nil, "the kicked player leaves the server")
end
