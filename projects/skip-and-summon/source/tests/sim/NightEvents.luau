--!strict

-- Night Events v1 (17 Dec 2026): five new happenings, their throw/roll multipliers, Lantern Trail
-- rewards, and the night-only Tidebell mutation. Aligned to the 25 min cycle (17 min day, 8 min night).

-- any: runner harness
return function(t: any)
	local Night = t.load("common/shared/Config/Night.luau")
	local NightSchedule = t.load("common/shared/Util/NightSchedule.luau")
	local Mutations = t.load("common/shared/Config/Mutations.luau")
	local Roll = t.load("common/shared/Util/Roll.luau")
	local Income = t.load("common/shared/Util/Income.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local WorldClock = t.load("common/server/WorldClock.luau")
	local NightRewards = t.load("common/server/NightRewards.luau")
	local QuoteBook = t.load("common/server/QuoteBook.luau")
	local RNG = t.load("common/shared/Util/RNG.luau")

	-- Cycle alignment.
	t.assertEq(Night.cycleSec, 1500, "cycle is 25 min")
	t.assertEq(Night.cycleSec - Night.daySec, 480, "night is 8 min")

	-- Roster.
	local expected = {
		Moonwind = { id = 7, field = "windMult", value = 1.2 },
		WatcherBloom = { id = 8, field = "mutationMult", value = 2 },
		GiantsInTheMist = { id = 9, field = "hugeMult", value = 2.5 },
		MoonMirror = { id = 10, field = "shinyMult", value = 2.5 },
		LanternTrail = { id = 11, field = "reward", value = 0 },
	}
	t.assertEq(#Night.happenings, 11, "10 weighted happenings + the finale")
	local banned = { "epic", "ultimate", "unleash", "realm", "journey", "embark", "blood", "gore", "red " }
	for key, want in expected do
		local def = Night.byKey[key]
		t.checkTrue(def ~= nil, key .. " exists", "def", "nil")
		if def == nil then
			continue
		end
		t.assertEq(def.id, want.id, key .. " id")
		t.checkTrue(def.weight >= 1 and def.weight <= 3, key .. " weight 1..3", "1..3", tostring(def.weight))
		t.checkTrue(not def.finale, key .. " is not a finale", "false", "true")
		t.checkTrue(def.luckMult == 1, key .. " leaves luck alone", "1", tostring(def.luckMult))
		t.checkTrue(not def.goreSurge, key .. " no gore surge", "false", "true")
		t.checkTrue(#def.name <= 22, key .. " name fits", "<=22", tostring(#def.name))
		t.checkTrue(utf8.len(def.banner) <= 72, key .. " banner fits", "<=72", tostring(utf8.len(def.banner)))
		t.checkTrue(
			def.hudLine ~= nil and utf8.len(def.hudLine) <= 40,
			key .. " hud line fits",
			"<=40",
			tostring(def.hudLine)
		)
		local lower = string.lower(def.banner .. " " .. (def.hudLine or ""))
		for _, word in banned do
			t.checkTrue(string.find(lower, word, 1, true) == nil, key .. " copy avoids " .. word, "absent", "present")
		end
		local g = def.effects.grade
		t.checkTrue(g[3] >= g[1] or g[2] >= g[1], key .. " grade is cool", "purple/teal", "warm")
		if want.field ~= "reward" then
			t.assertEq((def :: any)[want.field], want.value, key .. " " .. want.field)
		end
	end
	-- Five distinct main hooks.
	local hooks: { [string]: boolean } = {}
	for _, want in expected do
		hooks[want.field] = true
	end
	local hookCount = 0
	for _ in hooks do
		hookCount += 1
	end
	t.assertEq(hookCount, 5, "five different main hooks")
	t.assertEq(Night.byKey.DrownedBells.nightMutationMult, 2, "Drowned Bells doubles Tidebell")
	t.assertEq(Night.byKey.LanternTrail.reward.kind, "Lantern", "Lantern Trail pays per lantern")
	t.assertEq(Night.byKey.LanternTrail.reward.claimsPerPlayer, 5, "five lanterns per player")
	t.assertEq(Night.byKey.WatcherBloom.effects.watchers, true, "Watcher Bloom wakes the watchers")
	t.assertEq(Night.byKey.GiantsInTheMist.effects.silhouettes, true, "Giants raise the silhouettes")
	for _, h in Night.happenings do
		t.checkTrue((h.windMult or 1) <= Night.caps.windMult, h.key .. " wind cap", "<=cap", tostring(h.windMult))
		for _, f in { "mutationMult", "hugeMult", "shinyMult", "nightMutationMult" } do
			local v = (h :: any)[f] or 1
			t.checkTrue(v >= 1 and v <= Night.caps.rollMult, h.key .. " " .. f .. " cap", "1..cap", tostring(v))
		end
	end
	t.checkTrue(string.format(Strings.night.leftHud, "A", "B", 5) == "A · B · 5s", "hud banner format", "ok", "bad")

	-- Every night starts with a happening right after dusk, and nothing overlaps the finale banner.
	local startsOk, announceOk = true, true
	local finaleId = Night.byKey[Night.finaleKey].id
	for n = 0, 799 do
		local plan = NightSchedule.plan(n)
		local nightStart = n * Night.cycleSec + Night.daySec
		if plan[1].startsAt ~= nightStart + Night.firstOffsetSec or plan[1].id == finaleId then
			startsOk = false
		end
		local finaleSlot = plan[#plan]
		for i = 1, #plan - 1 do
			if plan[i].endsAt > finaleSlot.announceAt then
				announceOk = false
			end
		end
	end
	t.checkTrue(startsOk, "every night opens with a happening at dusk + firstOffset", "ok", "bad")
	t.checkTrue(announceOk, "happenings end before the finale announce", "ok", "bad")

	-- Find a running slot of a key.
	local function slotOf(key: string): any
		local id = Night.byKey[key].id
		for n = 0, 4000 do
			for _, slot in NightSchedule.plan(n) do
				if slot.id == id then
					return slot
				end
			end
		end
		return nil
	end

	-- Mods by day, between happenings, and inside each new happening.
	local day = NightSchedule.mods(5)
	t.assertEq(day.windMult, 1, "day wind 1")
	t.assertEq(day.nightMutationChance, 0, "no Tidebell by day")
	t.assertEq(NightSchedule.signature(5), "d:0", "day signature")
	local dusk = NightSchedule.mods(Night.daySec + 5)
	t.assertEq(dusk.hugeMult, 1, "no multiplier before the first happening")
	t.assertNear(dusk.nightMutationChance, Mutations.nightChance, 1e-12, "Tidebell rolls all night")
	t.assertEq(NightSchedule.signature(Night.daySec + 5), "n:0", "night signature between happenings")
	for key, want in expected do
		local slot = slotOf(key)
		t.checkTrue(slot ~= nil, key .. " reachable", "slot", "nil")
		if slot ~= nil then
			local mid = (slot.startsAt + slot.endsAt) / 2
			local mods = NightSchedule.mods(mid)
			if want.field ~= "reward" then
				t.assertNear((mods :: any)[want.field], want.value, 1e-12, key .. " mods while running")
			end
			t.assertEq(NightSchedule.signature(mid), "n:" .. want.id, key .. " signature")
			local after = NightSchedule.mods(slot.endsAt + 0.5)
			if want.field ~= "reward" then
				t.checkTrue((after :: any)[want.field] == 1, key .. " cleans up when it ends", "1", "stuck")
			end
			local wc = WorldClock.nightMods(mid)
			t.assertEq(wc.windMult, mods.windMult, key .. " WorldClock reads the schedule")
		end
	end
	local bells = slotOf("DrownedBells")
	t.assertNear(
		NightSchedule.mods((bells.startsAt + bells.endsAt) / 2).nightMutationChance,
		Mutations.nightChance * 2,
		1e-12,
		"Drowned Bells doubles the Tidebell chance"
	)

	-- Tidebell config.
	local tide = Mutations.byId[Mutations.nightMutationId]
	t.assertEq(tide.name, "Tidebell", "night mutation name")
	t.assertEq(tide.mult, 6, "Tidebell x6")
	t.assertEq(tide.event, true, "Tidebell rides the event slot")
	t.assertEq(tide.share, 0, "Tidebell is not in the ordinary walk")
	t.assertEq(Vfx.mutationColor(10), "#2FD6C3", "Tidebell is teal")

	-- Slot-1 chance boost.
	t.assertNear(Roll.mutationChance(0, false, nil), 0.2, 1e-12, "no boost keeps 20%")
	t.assertNear(Roll.mutationChance(0, false, 2), 0.4, 1e-12, "Watcher Bloom doubles slot 1")
	t.assertNear(Roll.mutationChance(40, true, 2), 0.7, 1e-12, "boosted cap is 70%")
	t.assertNear(Roll.mutationChance(0, false, 0 / 0), 0.2, 1e-12, "NaN boost is ignored")

	-- Tidebell roll: rate, weekend precedence, day.
	local rng = RNG.new(1717)
	local hits, n = 0, 40000
	for _ = 1, n do
		local muts = Roll.rollMutations(0.2, rng, nil, 0.025)
		if table.find(muts, 10) ~= nil then
			hits += 1
		end
	end
	t.checkTrue(math.abs(hits / n - 0.025) < 0.004, "Tidebell lands near 2.5%", "~0.025", tostring(hits / n))
	local blood = 1
	local leaked = false
	local dayLeak = false
	for _ = 1, 5000 do
		if table.find(Roll.rollMutations(0.2, rng, blood, 0.05), 10) ~= nil then
			leaked = true
		end
		if table.find(Roll.rollMutations(0.2, rng, nil, nil), 10) ~= nil then
			dayLeak = true
		end
	end
	t.checkTrue(not leaked, "a weekend event mutation wins over Tidebell", "none", "leak")
	t.checkTrue(not dayLeak, "no Tidebell by day", "none", "leak")
	-- Same RNG stream when no night chance is given (old callers unchanged).
	local a, b = RNG.new(9), RNG.new(9)
	local same = true
	for _ = 1, 500 do
		local x = Roll.rollMutations(0.3, a, nil)
		local y = Roll.rollMutations(0.3, b, nil, 0)
		if #x ~= #y or x[1] ~= y[1] or x[2] ~= y[2] then
			same = false
		end
	end
	t.checkTrue(same, "night chance 0 matches the old roll stream", "same", "diverged")

	-- Disclosed odds include Tidebell at night and still sum to 1.
	local function odds(chance: number?, mult: number?): ({ any }, number, boolean)
		local rows = Roll.outcomeOdds({
			luck = 3,
			lakeId = 1,
			chain = 4,
			rain = false,
			surgingId = nil,
			eventId = nil,
			shinyMult = 2.5,
			hugeMult = 1,
			mutationMult = mult,
			nightMutationChance = chance,
		})
		local sum, hasTide = 0, false
		for _, row in rows do
			sum += row.probability
			if table.find(row.muts, 10) ~= nil then
				hasTide = true
			end
		end
		return rows, sum, hasTide
	end
	local _, nightSum, nightTide = odds(0.05, 2)
	t.assertNear(nightSum, 1, 1e-9, "night odds sum to 1")
	t.assertEq(nightTide, true, "night odds list Tidebell")
	local _, daySum, dayTide = odds(nil, nil)
	t.assertNear(daySum, 1, 1e-9, "day odds sum to 1")
	t.assertEq(dayTide, false, "day odds have no Tidebell")
	t.assertNear(
		Roll.mutationPath({ 10 }, 0, false, nil, 0.05, nil),
		0.05 * (10 / 11) * 0.9,
		1e-12,
		"Tidebell alone path"
	)
	t.assertEq(Roll.mutationPath({ 10 }, 0, false, nil, nil, nil), 0, "Tidebell impossible by day")

	-- Income x6.
	local creature = Creatures.list[1].id
	local base = Income.creatureIncome({ id = creature, m = {}, s = false, h = false, lake = 1 })
	local tided = Income.creatureIncome({ id = creature, m = { 10 }, s = false, h = false, lake = 1 })
	t.assertNear(tided, base * 6, 1e-9, "Tidebell pays x6")

	-- Lantern Trail rewards.
	local trail = Night.byKey.LanternTrail
	t.assertEq(
		NightRewards.lanternCoins(trail.id, 1),
		math.floor(160 * Lakes.byId[1].incomeMult),
		"lantern coins lake 1"
	)
	t.assertEq(
		NightRewards.lanternCoins(trail.id, 3),
		math.floor(160 * Lakes.byId[3].incomeMult),
		"lantern coins lake 3"
	)
	t.assertEq(NightRewards.lanternCoins(Night.byKey.PurpleEclipse.id, 1), 0, "no lantern coins outside the trail")
	t.assertEq(NightRewards.eyeCoins(trail.id, 1), 0, "lanterns are not eye chests")
	local claims = {}
	for i = 1, 5 do
		t.assertEq(NightRewards.claim(claims, "9", trail.id, "Lantern", "L0" .. i), true, "lantern claim " .. i)
	end
	t.assertEq(NightRewards.claim(claims, "9", trail.id, "Lantern", "L06"), false, "sixth lantern refused")
	t.assertEq(NightRewards.claim(claims, "9", trail.id, "Lantern", "L01"), false, "same lantern twice refused")
	t.assertEq(NightRewards.claim({}, "9", trail.id, "EyeChest", "L01"), false, "wrong kind refused")

	-- Quote fingerprint follows the night.
	local spec = {
		lakeId = 1,
		weatherId = 0,
		surgingId = 0,
		eventId = 0,
		luckCap = 10,
		stoneId = 1,
		launcherId = 1,
		boost = "x",
		productKey = "LuckPotion",
	}
	local nightSpec = table.clone(spec)
	nightSpec.night = "n:9"
	t.checkTrue(
		QuoteBook.fingerprint(spec) ~= QuoteBook.fingerprint(nightSpec),
		"a night happening changes the quote fingerprint",
		"different",
		"same"
	)
end
