--!strict

-- Night cycle, happening rotation, server hooks (luck, Surging override, gore surge), and rewards.

-- any: runner harness
return function(t: any)
	local Night = t.load("common/shared/Config/Night.luau")
	local NightSchedule = t.load("common/shared/Util/NightSchedule.luau")
	local WorldClock = t.load("common/server/WorldClock.luau")
	local Creatures = t.load("common/shared/Config/Creatures.luau")
	local Lakes = t.load("common/shared/Config/Lakes.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local NightRewards = t.load("common/server/NightRewards.luau")

	-- Config sanity.
	t.assertEq(Night.cycleSec, 1500, "cycle is 1500 s")
	t.assertEq(Night.daySec, 1020, "day is 1020 s")
	t.assertEq(Night.nightSec, 480, "night is 480 s")
	t.assertEq(Night.nightSec, Night.cycleSec - Night.daySec, "nightSec is cycle minus day")
	local nightLen = Night.nightSec
	t.checkTrue(Night.daySec > nightLen, "day is longer than night", ">", tostring(nightLen))
	t.checkTrue(Night.maxFlickerHz <= 3, "flicker cap is photosensitivity-safe", "<=3", tostring(Night.maxFlickerHz))
	local finales = 0
	local longest = 0
	for _, h in Night.happenings do
		t.checkTrue(h.durationSec > 0, h.key .. " has a duration", ">0", tostring(h.durationSec))
		t.checkTrue(h.luckMult >= 1 and h.luckMult <= 2, h.key .. " luck in 1..2", "1..2", tostring(h.luckMult))
		local g = h.effects.grade
		-- Moderate rating: no red-dominant grade (purple/teal only).
		t.checkTrue(not (g[1] > g[3] + 20 and g[2] < g[1] - 40), h.key .. " grade is not red", "purple/teal", "red")
		t.checkTrue(type(h.banner) == "string" and #h.banner > 0, h.key .. " banner", "text", "empty")
		if h.finale then
			finales += 1
			t.assertEq(h.weight, 0, "the finale is not in the weighted pool")
		else
			t.checkTrue(h.weight > 0, h.key .. " weight", ">0", tostring(h.weight))
			longest = math.max(longest, h.durationSec)
		end
	end
	t.assertEq(finales, 1, "one finale (Night Howl)")
	t.assertEq(Night.byKey[Night.finaleKey].finale, true, "finaleKey points at the finale")
	local finale = Night.byKey[Night.finaleKey]
	t.checkTrue(
		Night.firstOffsetSec + longest * 2 + Night.gapSec + finale.durationSec <= nightLen - Night.dawnPadSec,
		"two longest happenings and the finale end at least 10 s before dawn",
		"fits",
		"overflows"
	)

	-- Phase and clock.
	local p0 = NightSchedule.phase(10)
	t.assertEq(p0.night, false, "start of a cycle is day")
	t.assertEq(p0.blend, 0, "day blend is 0")
	local mid = NightSchedule.phase(Night.daySec + nightLen / 2)
	t.assertEq(mid.night, true, "mid-night is night")
	t.assertNear(mid.blend, 1, 1e-9, "mid-night blend is 1")
	t.assertNear(mid.clockTime, 0, 1e-6, "mid-night clock is midnight")
	t.assertNear(NightSchedule.phase(Night.daySec / 2).clockTime, 12, 1e-6, "mid-day clock is noon")
	t.assertNear(NightSchedule.phase(Night.daySec + Night.duskSec / 2).blend, 0.5, 1e-9, "dusk fades in")
	t.assertEq(NightSchedule.phase(0 / 0).index, 0, "NaN time falls back to 0")

	-- Rotation over many nights: deterministic, distinct, ordered, inside the night, finale last.
	local seen: { [number]: number } = {}
	local counts = { [1] = 0, [2] = 0 }
	local ok = true
	for n = 0, 599 do
		local picks = NightSchedule.picks(n)
		local again = NightSchedule.picks(n)
		if #picks ~= #again then
			ok = false
		end
		local plan = NightSchedule.plan(n)
		local nightStart = n * Night.cycleSec + Night.daySec
		local nightEnd = (n + 1) * Night.cycleSec
		t.checkTrue(#plan == 2 or #plan == 3, "night has 1-2 happenings + finale", "2..3", tostring(#plan))
		counts[#plan - 1] += 1
		t.assertEq(plan[#plan].id, finale.id, "finale is last")
		t.assertEq(plan[#plan].endsAt, nightEnd - Night.dawnPadSec, "finale ends 10 s before dawn")
		if #plan == 3 and plan[1].id == plan[2].id then
			ok = false
		end
		for i, slot in plan do
			if
				slot.startsAt < nightStart
				or slot.endsAt > nightEnd - Night.dawnPadSec
				or slot.announceAt ~= slot.startsAt - Night.announceSec
			then
				ok = false
			end
			if i > 1 and slot.startsAt < plan[i - 1].endsAt then
				ok = false
			end
			if again[i] ~= picks[i] then
				ok = false
			end
			seen[slot.id] = (seen[slot.id] or 0) + 1
		end
	end
	t.checkTrue(ok, "plans are deterministic, distinct, ordered, and inside the night", "ok", "bad")
	local clearsDawn = true
	for n = 0, 499 do
		local nightEnd = (n + 1) * Night.cycleSec
		for _, slot in NightSchedule.plan(n) do
			if slot.endsAt > nightEnd - Night.dawnPadSec then
				clearsDawn = false
			end
		end
	end
	t.checkTrue(clearsDawn, "every slot in 500 nights ends at least 10 s before dawn", ">=10s", "late")
	for _, h in Night.happenings do
		t.checkTrue((seen[h.id] or 0) > 0, "rotation reaches " .. h.key, ">0", tostring(seen[h.id]))
	end
	t.checkTrue(counts[1] > 0 and counts[2] > counts[1], "some nights have one happening, most two", "mix", "no mix")

	-- Active window, announce, and next slot.
	local plan = NightSchedule.plan(7)
	local first = plan[1]
	local active = NightSchedule.active(first.startsAt + 1)
	t.assertEq(if active ~= nil then active.id else 0, first.id, "first happening is active after it starts")
	t.assertEq(NightSchedule.active(first.endsAt), nil, "a happening ends at endsAt")
	local soon = NightSchedule.announcing(first.startsAt - 5)
	t.assertEq(if soon ~= nil then soon.id else 0, first.id, "announced before it starts")
	t.assertEq(NightSchedule.active(7 * Night.cycleSec + 5), nil, "nothing runs by day")
	t.assertEq(
		NightSchedule.nextSlot(7 * Night.cycleSec + 5).startsAt,
		first.startsAt,
		"next slot by day is tonight's first"
	)
	t.assertEq(NightSchedule.luckMult(7 * Night.cycleSec + 5), 1, "day luck is 1")

	-- Find one running slot of a key.
	local function find(key: string): any
		local id = Night.byKey[key].id
		for n = 0, 2000 do
			for _, slot in NightSchedule.plan(n) do
				if slot.id == id then
					return slot
				end
			end
		end
		return nil
	end

	local eclipse = find("PurpleEclipse")
	t.checkTrue(eclipse ~= nil, "an eclipse is scheduled", "found", "none")
	if eclipse ~= nil then
		t.assertEq(NightSchedule.luckMult(eclipse.startsAt + 1), 1.5, "Purple Eclipse is x1.5 luck")
		t.assertEq(WorldClock.nightLuck(eclipse.startsAt + 1), 1.5, "WorldClock reads the night luck")
		t.assertEq(NightSchedule.surgeTier(eclipse.startsAt + 1), nil, "eclipse has no surge tier")
	end
	local storm = find("AshStorm")
	t.checkTrue(storm ~= nil, "an ash storm is scheduled", "found", "none")
	if storm ~= nil then
		local at = storm.startsAt + 1
		t.assertEq(NightSchedule.surgeTier(at), "Mythic", "Ash Storm surges Mythics")
		for lakeId = 1, 3 do
			local id = WorldClock.surging(lakeId, at)
			local def = if id ~= nil then Creatures.byId[id] else nil
			t.checkTrue(
				def ~= nil and def.lake == lakeId and def.tier == "Mythic",
				"Ash Storm surging is lake " .. tostring(lakeId) .. "'s Mythic",
				"Mythic",
				tostring(id)
			)
			t.assertEq(WorldClock.roster(at)[lakeId], id, "wire roster matches the override " .. tostring(lakeId))
		end
		t.assertEq(WorldClock.goreSurge(at), true, "Ash Storm juices gore")
		local ends = WorldClock.surgingEndsAt(at)
		t.checkTrue(
			ends <= storm.endsAt and ends > at,
			"Ash Storm timer counts to the storm end",
			tostring(storm.endsAt),
			tostring(ends)
		)
		local after = WorldClock.surgingEndsAt(storm.endsAt + 1)
		t.checkTrue(after > storm.endsAt + 1, "after the storm the timer is the normal slot", ">now", tostring(after))
	end
	local rift = find("LakeRift")
	if rift ~= nil then
		t.assertEq(WorldClock.goreSurge(rift.startsAt + 1), true, "Lake Rift juices true forms")
		t.assertEq(NightSchedule.luckMult(rift.startsAt + 1), 2, "Lake Rift is x2 luck")
	end
	t.assertEq(WorldClock.goreSurge(5), WorldClock.bloodMoonPhase(5), "by day gore surge is just Blood Moon")

	-- Luck row: night multiplier joins the boost product, ignores junk, and respects the cap.
	t.assertNear(Luck.boostMult({ nightMult = 1.5 }), 1.5, 1e-9, "night x1.5 in the boost row")
	t.assertNear(Luck.boostMult({ nightMult = 0 / 0 }), 1, 1e-9, "NaN night mult is ignored")
	t.assertNear(Luck.boostMult({ nightMult = 0.2 }), 1, 1e-9, "night mult below 1 is ignored")

	-- Rewards.
	t.assertEq(NightRewards.topLake({ ["1"] = true, ["2"] = true }), 2, "top lake is the highest unlocked")
	t.assertEq(NightRewards.topLake(nil), 1, "no unlocks reads as lake 1")
	local eyes = Night.byKey.EyesInTheTreeline
	local bells = Night.byKey.DrownedBells
	t.assertEq(
		NightRewards.eyeCoins(eyes.id, 1),
		eyes.reward.coinsPerIncomeMult * Lakes.byId[1].incomeMult,
		"eye coins lake 1"
	)
	t.assertEq(
		NightRewards.eyeCoins(eyes.id, 3),
		eyes.reward.coinsPerIncomeMult * Lakes.byId[3].incomeMult,
		"eye coins scale with the lake"
	)
	t.assertEq(NightRewards.eyeCoins(bells.id, 1), 0, "bells pay no eye coins")
	local claims = {}
	t.assertEq(NightRewards.claim(claims, "100", eyes.id, "EyeChest", "Eye01"), true, "first eye claim")
	t.assertEq(NightRewards.claim(claims, "100", eyes.id, "EyeChest", "Eye01"), false, "same eye twice is refused")
	t.assertEq(
		NightRewards.claim(claims, "100", bells.id, "EyeChest", "Eye02"),
		false,
		"wrong happening kind is refused"
	)
	for i = 2, eyes.reward.claimsPerPlayer do
		NightRewards.claim(claims, "100", eyes.id, "EyeChest", string.format("Eye%02d", i))
	end
	t.assertEq(NightRewards.claim(claims, "100", eyes.id, "EyeChest", "Eye99"), false, "per-player cap holds")
	t.assertEq(NightRewards.claim(claims, "200", eyes.id, "EyeChest", "Eye01"), true, "a new slot resets claims")
	t.assertEq(claims["100"], nil, "only the current slot is kept")
	t.assertEq(NightRewards.addBait(3, bells.id), 4, "a bell adds one Lucky Bait")
	t.assertEq(NightRewards.addBait(999, bells.id), 999, "bait stays capped")
	t.assertEq(NightRewards.addBait(nil, bells.id), 1, "missing bait reads as 0")
	t.assertEq(NightRewards.addBait(3, eyes.id), 3, "eyes give no bait")
	local inRange = true
	for n = 0, 50 do
		local spot = NightRewards.bellSpot(n, 5)
		if spot < 1 or spot > 5 then
			inRange = false
		end
	end
	t.checkTrue(inRange, "bell spot stays in 1..5", "1..5", "out")

	-- Rehoming: the deep-band roster stays whole (33 incl. events) and Fogfin Perch (201) is free to reach.
	local lakeCounts = { 0, 0, 0 }
	for _, def in Creatures.list do
		lakeCounts[def.lake] += 1
	end
	t.assertEq(lakeCounts[2], 10, "lake 2 (deep band) keeps its 10 creatures")
	t.assertEq(lakeCounts[3], 10, "lake 3 (deepest band) keeps its 10 creatures")
	local perch = Creatures.byId[201]
	t.assertEq(perch.name, "Fogfin Perch", "201 is Fogfin Perch")
	t.assertEq(perch.lake, 2, "Fogfin Perch rolls in lake 2")
	t.assertEq(perch.tier, "Common", "Fogfin Perch is Common")
	t.checkTrue(type(Lakes.byId[2].unlockCost) == "number", "lake 2 unlocks with coins", "coins", "none")
	t.checkTrue(
		Lakes.byId[2].length > 140,
		"lake 2 throws reach past the shallows",
		">140",
		tostring(Lakes.byId[2].length)
	)
end
