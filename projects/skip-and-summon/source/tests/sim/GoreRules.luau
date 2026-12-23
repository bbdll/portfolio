--!strict

-- any: runner harness
return function(t: any)
	local Gore = t.load("common/shared/Config/Gore.luau")
	local GoreRules = t.load("common/server/GoreRules.luau")
	local PlotLayout = t.load("common/server/PlotLayout.luau")
	local RNG = t.load("common/shared/Util/RNG.luau")

	t.assertEq(Gore.flags.jawbeads, false, "jawbeads stay off")
	t.assertEq(Gore.flags.enabled, true, "gore is on")
	t.assertEq(Gore.flags.hook, false, "once-per-account dock grab stays off")
	t.assertEq(Gore.flags.turns, true, "true-form turns stay on")
	t.assertEq(Gore.pollHz, 4, "zone poll is 4 Hz")
	t.assertEq(Gore.pollSec, 0.25, "zone poll period")
	t.assertEq(Gore.turn.common, 0, "common turn chance")
	t.assertEq(Gore.turn.uncommon, 0.25, "uncommon turn chance")
	t.assertEq(Gore.turn.rareUp, 0.6, "rare and up turn chance")
	t.assertEq(Gore.turn.bloodMoon, 1, "blood moon turn chance")
	t.assertEq(Gore.ripplejaw.zoneChancePerSec, 0.12, "zone chance")
	t.assertEq(Gore.ripplejaw.zoneChanceBlood, 0.2, "blood zone chance")
	t.assertEq(Gore.ripplejaw.splashChance, 0.35, "splash chance")
	t.assertEq(Gore.ripplejaw.splashChanceBlood, 0.6, "blood splash chance")
	t.assertEq(Gore.ripplejaw.cooldownSec, 40, "grab cooldown")
	t.assertEq(Gore.ripplejaw.cooldownBloodSec, 25, "blood grab cooldown")
	t.assertEq(Gore.ripplejaw.grabCap, 6, "grabs per 10 minutes")
	t.assertEq(Gore.ripplejaw.immunitySec, 5, "respawn immunity")
	t.assertEq(Gore.ripplejaw.joinGraceSec, 20, "join grace")
	t.assertEq(Gore.fend.windowSec, 1.8, "fend window")
	t.assertEq(Gore.fend.rings, 3, "fend rings")
	t.assertEq(Gore.fend.hitsNeeded, 2, "fend hits")
	t.assertEq(Gore.fend.minCoins, 25, "fend minimum")
	t.assertEq(Gore.fend.maxCoins, 5000, "fend maximum")
	t.assertEq(Gore.fend.perHour, 6, "fend rewards per hour")
	t.assertEq(Gore.predation.everySec, 60, "predation period")
	t.assertEq(Gore.predation.jitterSec, 15, "predation jitter")
	t.assertEq(Gore.jawbeads.dailyCap, 120, "jawbead daily cap")
	t.assertEq(Gore.timeline.respawnMs, 1500, "respawn delay")
	t.assertEq(Gore.hook.afterDismissSec, 2, "dock beat after dismiss")
	t.assertEq(Gore.hook.idleSec, 6, "dock beat if the reveal stays up")
	t.assertEq(table.isfrozen(Gore), true, "gore config is frozen")

	local function channel(hex: string, offset: number): number
		return tonumber(string.sub(hex, offset, offset + 1), 16) or 0
	end
	local function notRed(hex: string): boolean
		local red = channel(hex, 2)
		local green = channel(hex, 4)
		local blue = channel(hex, 6)
		return blue > red or green > red
	end
	t.assertEq(string.sub(Gore.ichor.core, 1, 1), "#", "ichor core is a hex colour")
	t.assertEq(notRed(Gore.ichor.core), true, "ichor core is not realistic red")
	t.assertEq(notRed(Gore.ichor.highlight), true, "ichor highlight is not realistic red")
	t.assertEq(notRed(Gore.ichor.secondary), true, "ichor secondary is not realistic red")

	local dockX, dockY, dockZ = PlotLayout.spawn(1)
	t.assertEq(Gore.docks[1].x, dockX, "dock 1 x matches the plot pad")
	t.assertEq(Gore.docks[1].y, dockY, "dock 1 y matches the plot pad")
	t.assertEq(Gore.docks[1].z, dockZ, "dock 1 z matches the plot pad")

	local murky = { x = 0, y = 0, z = 60 }
	local dock = { x = dockX, y = dockY, z = dockZ }
	local meadow = { x = 0, y = 1, z = 4 }
	t.assertEq(GoreRules.inMurkyFallback(murky), true, "pond water is murky")
	t.assertEq(GoreRules.inSafe(murky), false, "pond water is not safe")
	t.assertEq(GoreRules.onDock(dock), true, "the pad is a dock")
	t.assertEq(GoreRules.inSafe(dock), true, "the pad is safe")
	t.assertEq(GoreRules.inMurkyFallback(dock), false, "the pad is not murky")
	t.assertEq(GoreRules.inSafe(meadow), true, "the hub meadow is safe")
	t.assertEq(GoreRules.inMurkyFallback(meadow), false, "the hub meadow is not murky")

	local splash = { x = 0, y = 0, z = 0 }
	GoreRules.placeSplash(splash, dockX, 80, 0)
	t.assertEq(splash.x, dockX, "splash keeps the dock x")
	t.assertEq(splash.z, 80, "splash uses the landing")
	t.assertEq(GoreRules.inMurkyFallback(splash), true, "a long splash lands in murky water")
	t.assertEq(GoreRules.inSafe(splash), false, "a long splash is not in a safe area")

	local front = { x = dockX, y = dockY, z = dockZ + Gore.safe.dockRadius + 3 }
	local reach = front.z - dockZ
	t.assertEq(reach > Gore.safe.dockRadius, true, "near murky water is outside the starting dock radius")
	t.assertEq(GoreRules.onDock(front), false, "near murky water is outside the dock pad")
	t.assertEq(GoreRules.inSafe(front), false, "near murky water is outside safe ground")
	t.assertEq(GoreRules.inMurkyFallback(front), true, "murky water sits just outside the starting dock")
	local lip = { x = dockX, y = dockY, z = 10 }
	t.assertEq(GoreRules.inSafe(lip), true, "the shore lip stays safe")
	t.assertEq(GoreRules.inMurkyFallback(lip), false, "the shore lip is not murky")
	local lanesClear = true
	for plot = 1, PlotLayout.plots do
		local x, y, z = PlotLayout.spawn(plot)
		local sample = { x = x, y = y, z = z + Gore.safe.dockRadius + 3 }
		local lane = { x = x, y = y, z = 0 }
		local yard = { x = x, y = y, z = -30 }
		if GoreRules.inSafe(sample) or not GoreRules.inMurkyFallback(sample) then
			lanesClear = false
		end
		if not GoreRules.inSafe(lane) or GoreRules.inMurkyFallback(lane) then
			lanesClear = false
		end
		if not GoreRules.inSafe(yard) or GoreRules.inMurkyFallback(yard) then
			lanesClear = false
		end
	end
	t.assertEq(lanesClear, true, "murky water stays out of docks, skip lanes, and plots")

	local otherMurky = { x = 20, y = 0, z = 70 }
	local lane = { x = dockX, y = dockY, z = 0 }
	local yard = { x = dockX, y = dockY, z = -30 }
	local dry = { x = 0, y = 0, z = 10.5 }
	t.assertEq(GoreRules.hazardUser(10, murky, 99, otherMurky, nil), 10, "murky presence targets the actor")
	t.assertEq(GoreRules.hazardUser(10, dock, 99, otherMurky, nil), nil, "another player's water cannot grab you")
	t.assertEq(GoreRules.hazardUser(10, dock, 99, dock, splash), nil, "splash with thrower in safe area -> no grab")
	t.assertEq(
		GoreRules.hazardUser(10, lane, 99, otherMurky, splash),
		nil,
		"splash with thrower in the skip lane -> no grab"
	)
	t.assertEq(
		GoreRules.hazardUser(10, meadow, 99, otherMurky, splash),
		nil,
		"splash with thrower in the hub -> no grab"
	)
	t.assertEq(GoreRules.hazardUser(10, yard, 99, otherMurky, splash), nil, "splash with thrower on a plot -> no grab")
	t.assertEq(GoreRules.inSafe(dry), false, "the gap past the shore lip is not safe")
	t.assertEq(GoreRules.inMurkyFallback(dry), false, "the gap past the shore lip is not murky")
	t.assertEq(
		GoreRules.hazardUser(10, dry, 99, otherMurky, splash),
		10,
		"a splash outside safe ground still targets the thrower"
	)
	t.assertEq(GoreRules.hazardUser(10, murky, 99, otherMurky, splash) == 99, false, "a neighbour is never the target")

	local function query(patch: { [string]: any }): any
		local row = {
			causeIsSelf = true,
			scripted = false,
			enabled = true,
			ripplejaw = true,
			tokenOpen = false,
			now = 1000,
			immuneUntil = 0,
			joinedAt = 0,
			lastGrabAt = 0,
			grabsInWindow = 0,
			bloodMoon = false,
			autoSkip = false,
			onDock = false,
			inSafe = false,
			inZone = true,
		}
		for key, value in patch do
			row[key] = value
		end
		return row
	end

	t.assertEq(GoreRules.rippleBlock(query({})), nil, "an eligible player can be grabbed")
	t.assertEq(GoreRules.rippleBlock(query({ causeIsSelf = false })), "pvp", "another player cannot cause your grab")
	t.assertEq(GoreRules.rippleBlock(query({ enabled = false })), "flag", "master flag blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ ripplejaw = false })), "flag", "ripplejaw flag blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ tokenOpen = true })), "token", "an open throw blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ immuneUntil = 1001 })), "immune", "respawn immunity blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ joinedAt = 990 })), "grace", "join grace blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ lastGrabAt = 970 })), "cooldown", "40s cooldown blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ lastGrabAt = 970, bloodMoon = true })), nil, "blood moon cooldown is 25s")
	t.assertEq(
		GoreRules.rippleBlock(query({ lastGrabAt = 980, bloodMoon = true })),
		"cooldown",
		"blood moon cooldown still applies"
	)
	t.assertEq(GoreRules.rippleBlock(query({ grabsInWindow = 6 })), "cap", "six grabs in ten minutes blocks the next")
	t.assertEq(GoreRules.rippleBlock(query({ grabsInWindow = 5 })), nil, "five grabs in ten minutes is under the cap")
	t.assertEq(GoreRules.rippleBlock(query({ inSafe = true })), "safe", "safe ground blocks grabs")
	t.assertEq(GoreRules.rippleBlock(query({ inZone = false })), "zone", "dry ground is not a zone")
	t.assertEq(
		GoreRules.rippleBlock(query({ autoSkip = true, onDock = true })),
		"autoskip",
		"auto skip on a dock is immune"
	)
	t.assertEq(
		GoreRules.rippleBlock(query({ autoSkip = true, onDock = false })),
		nil,
		"auto skip off the dock can still be grabbed"
	)

	t.assertEq(
		GoreRules.rippleBlock(
			query({ scripted = true, joinedAt = 990, lastGrabAt = 990, grabsInWindow = 6, inSafe = true })
		),
		nil,
		"a scripted check skips grace, cooldown, cap, and safe ground"
	)
	t.assertEq(
		GoreRules.rippleBlock(query({ scripted = true, immuneUntil = 1001 })),
		"immune",
		"random eligibility still sees immunity"
	)
	t.assertEq(
		GoreRules.rippleBlock(query({ scripted = true, autoSkip = true, onDock = true })),
		"autoskip",
		"random eligibility still sees auto skip"
	)
	t.assertEq(
		GoreRules.rippleBlock(query({ scripted = true, inZone = false })),
		"zone",
		"random eligibility still needs the zone"
	)
	t.assertEq(GoreRules.scriptedBlock(true, true, false), nil, "the dock beat ignores safe ground and immunity")
	t.assertEq(GoreRules.scriptedBlock(true, true, true), "token", "the dock beat waits out an open throw")
	t.assertEq(GoreRules.scriptedBlock(false, true, false), "flag", "the dock beat needs gore enabled")
	t.assertEq(GoreRules.scriptedBlock(true, false, false), "flag", "the dock beat needs the hook flag")
	t.assertEq(
		GoreRules.scriptedBlock(Gore.flags.enabled, Gore.flags.hook, false),
		"flag",
		"hook flag off never fires the dock grab"
	)
	t.assertEq(GoreRules.windowAction(false, true, 2), "abort", "token issued mid-window -> no grab/pay")
	t.assertEq(GoreRules.windowAction(false, true, 0), "abort", "token issued mid-window does not grab")
	t.assertEq(GoreRules.windowAction(true, true, 0), "hold", "a scripted window waits until the token closes")
	t.assertEq(GoreRules.windowAction(false, false, 2), "pay", "a clear window still pays")
	t.assertEq(GoreRules.tokenWindow("idle", false), "none", "a token with no window does nothing")
	t.assertEq(GoreRules.saveHookSeen(false), false, "hook HookSeen only after window opens")
	t.assertEq(GoreRules.saveHookSeen(true), true, "an open dock window may save HookSeen")
	t.assertEq(GoreRules.phaseAfterFend(false), "window", "failed mutate keeps the window")
	t.assertEq(GoreRules.phaseAfterFend(true), "idle", "a saved fend leaves the window")

	t.assertEq(GoreRules.zoneChance(0.25, false), 0.03, "zone chance per poll")
	t.assertEq(GoreRules.zoneChance(0.25, true), 0.05, "blood zone chance per poll")
	t.assertEq(GoreRules.splashChance(false), 0.35, "splash roll")
	t.assertEq(GoreRules.splashChance(true), 0.6, "blood splash roll")

	local stamps = { 100, 500 }
	local same = stamps
	t.assertEq(GoreRules.countRecent(stamps, 1000, 600), 1, "only the recent grab counts")
	GoreRules.noteGrab(stamps, 1000, 600)
	t.assertEq(stamps == same, true, "grab stamps stay in the same array")
	t.assertEq(#stamps, 2, "old grab stamp is dropped")
	t.assertEq(stamps[2], 1000, "the new grab stamp is stored")

	t.assertEq(GoreRules.ringAt(0, 0), 1, "first ring")
	t.assertEq(GoreRules.ringAt(0, 0.59), 1, "first ring still owns 0.59s")
	t.assertEq(GoreRules.ringAt(0, 0.6), 2, "second ring")
	t.assertEq(GoreRules.ringAt(0, 1.2), 3, "third ring")
	t.assertEq(GoreRules.ringAt(0, 1.8), nil, "the window is closed at 1.8s")
	t.assertEq(GoreRules.ringAt(0, -0.01), nil, "a tap before the window misses")
	local earlyHits, earlyOk, earlyClosed = GoreRules.fendScore(0, { 0.1, 0.1, 0.7 }, 0.7)
	t.assertEq(earlyHits, 2, "two taps in one ring count once")
	t.assertEq(earlyOk, true, "two rings succeed before the window ends")
	t.assertEq(earlyClosed, false, "the window is still open")
	local oneHit, oneOk = GoreRules.fendScore(0, { 0.1, 0.2 }, 1.8)
	t.assertEq(oneHit, 1, "one ring is not enough")
	t.assertEq(oneOk, false, "one ring fails the fend")

	local function fixed(unit: number): any
		return {
			NextNumber = function(_self: any, _min: number, _max: number): number
				return unit
			end,
		}
	end

	t.assertEq(GoreRules.rollTurn(nil, "Common", false, 2), false, "common does not turn")
	t.assertEq(GoreRules.rollTurn(nil, "Common", true, 2), true, "blood moon turns every tier")
	t.assertEq(GoreRules.rollTurn(nil, "Common", false, 1), true, "throw 1 is forced")
	t.assertEq(GoreRules.rollTurn(nil, "Common", false, 3), true, "throw 3 is forced")
	t.assertEq(GoreRules.rollTurn(nil, "Common", true, 1, false), false, "turns flag off blocks a forced throw")
	t.assertEq(GoreRules.turnsActive(false, true), false, "turned flag respects flags.enabled")
	t.assertEq(
		GoreRules.rollTurn(nil, "Common", false, 1, GoreRules.turnsActive(false, true)),
		false,
		"turned flag respects flags.enabled on a forced throw"
	)
	t.assertEq(
		GoreRules.rollTurn(nil, "Common", false, 1, GoreRules.turnsActive(Gore.flags.enabled, Gore.flags.turns)),
		true,
		"onboarding throw 1 still forces a true form when the hook is off"
	)
	t.assertEq(
		GoreRules.rollTurn(nil, "Common", false, 3, GoreRules.turnsActive(Gore.flags.enabled, Gore.flags.turns)),
		true,
		"onboarding throw 3 still forces a true form when the hook is off"
	)
	t.assertEq(GoreRules.rollTurn(fixed(0.249), "Uncommon", false, 2), true, "uncommon roll under 0.25 turns")
	t.assertEq(GoreRules.rollTurn(fixed(0.25), "Uncommon", false, 2), false, "uncommon roll at 0.25 stays")
	t.assertEq(GoreRules.rollTurn(nil, "Rare", false, 2), false, "a missing rng does not turn a rare")
	t.assertEq(GoreRules.canTurn(2), false, "uncommon does not turn in the tank")
	t.assertEq(GoreRules.canTurn(3), true, "rare can turn in the tank")

	for _, tier in { "Rare", "Epic", "Legendary", "Mythic", "Secret" } do
		t.assertEq(GoreRules.turnChance(tier, false, 2), 0.6, tier .. " uses Rare+ odds")
		t.assertEq(GoreRules.rollTurn(fixed(0.599), tier, false, 2), true, tier .. " turns just below threshold")
		t.assertEq(GoreRules.rollTurn(fixed(0.6), tier, false, 2), false, tier .. " stays at threshold")
	end
	local fs = require("@lune/fs")
	local service = fs.readFile(t.root .. "/common/server/Services/GoreService.luau")
	t.assertEq(string.find(service, "Net.GoreEvent.FireAll", 1, true), nil, "no broadcast gore events")
	t.assertEq(
		string.find(service, "Net.GoreEvent.Fire(player,", 1, true) ~= nil,
		true,
		"send only to triggering player"
	)
	local uncommonTurns = 0
	local uncommonSamples = 4000
	for id = 1, uncommonSamples do
		if GoreRules.rollTurn(RNG.new(RNG.scenarioSeed(id)), "Uncommon", false, 2) then
			uncommonTurns += 1
		end
	end
	t.assertNear(uncommonTurns / uncommonSamples, 0.25, 0.03, "uncommon turn rate")

	local commonTurns = 0
	for id = 1, 400 do
		if GoreRules.rollTurn(RNG.new(RNG.scenarioSeed(id + 5000)), "Common", false, 4) then
			commonTurns += 1
		end
	end
	t.assertEq(commonTurns, 0, "common turn rate is zero")

	local rareTurns = 0
	local rareSamples = 2000
	for id = 1, rareSamples do
		if GoreRules.rollTurn(RNG.new(RNG.scenarioSeed(id + 9000)), "Rare", false, 4) then
			rareTurns += 1
		end
	end
	t.assertNear(rareTurns / rareSamples, 0.6, 0.05, "rare turn rate")

	local low, lowStart, lowCount = GoreRules.fendCoins(0, 0, 0, 5000)
	t.assertEq(low, 25, "zero income still pays the minimum")
	t.assertEq(lowStart, 5000, "the hour window starts now")
	t.assertEq(lowCount, 1, "the first reward counts")
	local midCoins = GoreRules.fendCoins(100, 0, 0, 5000)
	t.assertEq(midCoins, 3000, "thirty seconds of income")
	local capped = GoreRules.fendCoins(200, 0, 0, 5000)
	t.assertEq(capped, 5000, "fend coins cap at 5000")
	local sixth, sixthStart, sixthCount = GoreRules.fendCoins(1, 5, 5000, 5000)
	t.assertEq(sixth, 30, "the sixth reward still pays")
	t.assertEq(sixthStart, 5000, "the hour window stays")
	t.assertEq(sixthCount, 6, "the sixth reward fills the hour")
	local blocked, blockedStart, blockedCount = GoreRules.fendCoins(1, 6, 5000, 5000)
	t.assertEq(blocked, 0, "the seventh reward in the hour pays nothing")
	t.assertEq(blockedStart, 5000, "a blocked reward keeps the window")
	t.assertEq(blockedCount, 6, "a blocked reward does not increment")
	local renewed, _, renewedCount = GoreRules.fendCoins(1, 6, 5000, 5000 + 3600)
	t.assertEq(renewed, 30, "a new hour pays again")
	t.assertEq(renewedCount, 1, "a new hour starts the count over")

	t.assertEq(GoreRules.predationDelay(fixed(0)), 45, "predation delay minimum")
	t.assertEq(GoreRules.predationDelay(fixed(1)), 75, "predation delay maximum")
	local delayOk = true
	for id = 1, 30 do
		local delay = GoreRules.predationDelay(RNG.new(RNG.scenarioSeed(id)))
		if delay < 45 or delay > 75 then
			delayOk = false
		end
	end
	t.assertEq(delayOk, true, "predation delay stays inside a minute plus or minus 15s")
	t.assertEq(GoreRules.pickCreature({}, fixed(0)), nil, "an empty tank has no prey")
	t.assertEq(GoreRules.pickCreature({ 105 }, fixed(0.4)), 105, "one placed creature is the hunter")

	local beads = {
		HookSeen = false,
		Jawbeads = 9,
		LifetimeJawbeads = 9,
		JawbeadsDay = 4,
		JawbeadsToday = 9,
		Grabs = 0,
		Fends = 0,
		FendRewardsHour = 0,
		FendHourStart = 0,
	}
	t.assertEq(GoreRules.takeJawbeads(beads, 3, 4, false), 0, "jawbeads flag off grants nothing")
	t.assertEq(beads.Jawbeads, 9, "jawbeads flag off does not write the balance")
	t.assertEq(beads.JawbeadsToday, 9, "jawbeads flag off does not write the daily count")
	t.assertEq(GoreRules.takeJawbeads(beads, Gore.jawbeads.perFend, 4, true), 3, "a fend grants 3")
	t.assertEq(beads.Jawbeads, 12, "fend jawbeads are stored")
	beads.JawbeadsToday = 119
	t.assertEq(GoreRules.takeJawbeads(beads, 3, 4, true), 1, "the daily cap grants only the remainder")
	t.assertEq(beads.JawbeadsToday, 120, "the daily cap is full")
	t.assertEq(GoreRules.takeJawbeads(beads, 1, 4, true), 0, "a full day grants nothing")
	local balance = beads.Jawbeads
	t.assertEq(GoreRules.takeJawbeads(beads, Gore.jawbeads.perPredation, 5, true), 1, "the next day grants again")
	t.assertEq(beads.JawbeadsToday, 1, "a new day resets today's count")
	t.assertEq(beads.Jawbeads, balance + 1, "a new day keeps the balance")

	local serde = require("@lune/serde")
	local layout = serde.decode("json", fs.readFile(t.root .. "/tools/world/mapv3/layout.json"))
	local PondRegions = t.load("common/shared/Config/PondRegions.luau")
	local bases = layout.bases
	t.assertEq(bases.count, PlotLayout.plots, "bases match the plot count")
	t.assertEq(bases.pitch, PlotLayout.pitch, "base pitch matches the docks")
	local function overlaps(a: any, b: any): boolean
		return a.minX <= b.maxX
			and a.maxX >= b.minX
			and a.minY <= b.maxY
			and a.maxY >= b.minY
			and a.minZ <= b.maxZ
			and a.maxZ >= b.minZ
	end
	local function sphereHits(area: any, x: number, y: number, z: number, radius: number): boolean
		local cx = math.clamp(x, area.minX, area.maxX)
		local cy = math.clamp(y, area.minY, area.maxY)
		local cz = math.clamp(z, area.minZ, area.maxZ)
		local dx = cx - x
		local dy = cy - y
		local dz = cz - z
		return dx * dx + dy * dy + dz * dz <= radius * radius
	end
	local half = bases.footprint.width / 2
	local dockHalf = bases.dock.width / 2
	local near = false
	for _, area in Gore.murkyFallback do
		local pond = {
			minX = layout.pond.x[1],
			maxX = layout.pond.x[2],
			minY = -20,
			maxY = 20,
			minZ = layout.pond.z[1],
			maxZ = layout.pond.z[2],
		}
		local inside = area.minX >= pond.minX
			and area.maxX <= pond.maxX
			and area.minZ >= pond.minZ
			and area.maxZ <= pond.maxZ
		t.assertEq(inside, true, "murky water stays inside the pond")
		t.assertEq(area.minZ >= layout.pond.z[1] and area.maxZ <= layout.pond.z[2], true, "murky z stays in the pond")
		local midX = (area.minX + area.maxX) / 2
		local midZ = (area.minZ + area.maxZ) / 2
		t.assertEq(PondRegions.at(midX, midZ) ~= nil, true, "murky water sits in a pond region")
		local spawnZ = select(3, PlotLayout.spawn(1))
		if area.minZ <= spawnZ + Gore.safe.dockRadius + 8 then
			near = true
		end
		for index = 1, bases.count do
			local x = bases.centerX + (index - (bases.count + 1) / 2) * bases.pitch
			t.assertEq(x, PlotLayout.dockX(index), "walled base lines up with dock " .. tostring(index))
			local plot = {
				minX = x - half,
				maxX = x + half,
				minY = -8,
				maxY = bases.wallHeight,
				minZ = bases.footprint.z[1],
				maxZ = bases.footprint.z[2],
			}
			local deck = {
				minX = x - dockHalf,
				maxX = x + dockHalf,
				minY = -4,
				maxY = 8,
				minZ = bases.dock.z[1],
				maxZ = bases.dock.z[2],
			}
			t.assertEq(overlaps(area, plot), false, "murky water stays outside a walled base")
			t.assertEq(overlaps(area, deck), false, "murky water stays outside a dock deck")
			local sx, sy, sz = PlotLayout.spawn(index)
			t.assertEq(
				sphereHits(area, sx, sy, sz, Gore.safe.dockRadius),
				false,
				"murky water stays outside the dock pad"
			)
		end
		for _, laneBox in Gore.safe.skipLanes do
			t.assertEq(overlaps(area, laneBox), false, "murky water stays outside a skip lane")
		end
		for _, yardBox in Gore.safe.plots do
			t.assertEq(overlaps(area, yardBox), false, "murky water stays outside a plot yard")
		end
		for _, hub in Gore.safe.hub do
			t.assertEq(overlaps(area, hub), false, "murky water stays outside the hub")
		end
		local plaza = layout.plaza
		local walk = layout.walkway
		t.assertEq(
			overlaps(area, {
				minX = plaza.x[1],
				maxX = plaza.x[2],
				minY = -8,
				maxY = 40,
				minZ = plaza.z[1],
				maxZ = plaza.z[2],
			}),
			false,
			"murky water stays outside the plaza"
		)
		t.assertEq(
			overlaps(area, {
				minX = walk.x[1],
				maxX = walk.x[2],
				minY = -8,
				maxY = 40,
				minZ = walk.z[1],
				maxZ = walk.z[2],
			}),
			false,
			"murky water stays outside the promenade"
		)
	end
	t.assertEq(near, true, "one murky zone is reachable from the starting dock")

	t.assertEq(GoreRules.legacyHookSeen(2, 4), false, "two throws is not a veteran")
	t.assertEq(GoreRules.legacyHookSeen(3, 0), true, "three throws is a veteran")
	t.assertEq(GoreRules.legacyHookSeen(0, 13), true, "a finished funnel is a veteran")
end
