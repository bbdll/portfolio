--!strict

-- Scheduling, distance bands, tank poses, and event overlap. Pure data only.

-- any: runner harness
return function(t: any)
	local Motion = t.load("common/shared/Config/Motion.luau")
	local AquariumLod = t.load("common/client/Util/AquariumLod.luau")
	local EventLook = t.load("common/client/Util/EventLook.luau")
	local Events = t.load("common/shared/Config/Events.luau")

	t.assertEq(Motion.family(101), "fish", "minnow is a fish")
	t.assertEq(Motion.family(103), "amphibian", "103 is an amphibian")
	t.assertEq(Motion.family(9999), "fish", "unknown ids idle as fish")
	t.assertEq(Motion.length("Common", false), 3, "common length")
	t.assertEq(Motion.length("Secret", true), 24, "huge secret is double")
	t.assertEq(Motion.flourishMs("Common"), 180, "common flourish")
	t.assertEq(Motion.flourishMs("Secret"), 420, "secret flourish")
	t.assertEq(Motion.pivotCap, 120, "pivot cap")

	local speed = Motion.swimSpeed(0.42, 0.18, 3.4)
	t.checkTrue(speed < 0.8, "fish swim stays under 0.8 studs/s", "<0.8", tostring(speed))

	local _x, bob = Motion.pose(101, 1, 1.2, "Common", false, false, -1)
	local limit = Motion.bobCap * Motion.length("Common", false)
	t.checkTrue(math.abs(bob) <= limit + 1e-9, "bob stays inside 0.05 L", "<=limit", tostring(bob))
	local _rx, halfBob = Motion.pose(101, 1, 1.2, "Common", false, true, -1)
	t.assertNear(math.abs(halfBob), math.abs(bob) * 0.5, 1e-6, "reduced motion halves the bob")

	t.assertEq(Motion.hz(10, false, false), 30, "nearby is 30 Hz")
	t.assertEq(Motion.hz(10, true, false), 15, "low-end nearby is 15 Hz")
	t.assertEq(Motion.hz(80, false, false), 4, "mid distance is 4 Hz")
	t.assertEq(Motion.hz(200, false, true), 0, "past 200 studs is hidden")
	t.assertEq(Motion.hz(10, false, true), 60, "a hero steps every frame")

	local due = {}
	for _ = 1, 200 do
		table.insert(due, true)
	end
	local first, cursor = Motion.pick(due, 1, 120)
	t.assertEq(#first, 120, "the cap takes 120")
	t.assertEq(first[1], 1, "the first pass starts at 1")
	t.assertEq(first[120], 120, "the first pass ends at 120")
	t.assertEq(cursor, 121, "the cursor continues at 121")
	local second, nextCursor = Motion.pick(due, cursor, 120)
	t.assertEq(second[1], 121, "the next pass continues")
	t.assertEq(second[80], 200, "the pass wraps after 200")
	t.assertEq(second[81], 1, "the wrap fills the cap")
	t.assertEq(#second, 120, "the wrapped pass is still 120")
	t.assertEq(nextCursor, 41, "the cursor lands at 41")

	local yaw0, lift0 = Motion.sway("lily", 1, 0.4, true)
	t.assertEq(yaw0, 0, "reduced sway holds still")
	t.assertEq(lift0, 0, "reduced sway has no lift")

	for slot = 1, 12 do
		local x, y, z, yaw = AquariumLod.display(slot)
		t.checkTrue(math.abs(x) <= AquariumLod.innerHalf, "display x stays in the glass", "inside", tostring(x))
		t.checkTrue(y >= AquariumLod.baseY, "rows step up from the base", "above base", tostring(y))
		-- map v2: the 16-stud tank staggers deeper than the old ±1 row.
		local front = math.abs(z - AquariumLod.frontZ) < 1e-6
		local back = math.abs(z - AquariumLod.backZ) < 1e-6
		t.checkTrue(front or back, "rows stagger front and back", "front or back", tostring(z))
		t.checkTrue(math.abs(z) < AquariumLod.innerLimit, "display z stays inside the glass", "inside", tostring(z))
		t.checkTrue(math.abs(yaw - 180) <= 10, "yaw faces the dock", "180±10", tostring(yaw))
	end
	t.checkTrue(AquariumLod.frontZ > 1, "map v2 spread grew", ">1", tostring(AquariumLod.frontZ))
	t.checkTrue(
		AquariumLod.innerHalf > 3.2 and AquariumLod.innerHalf <= 7.2,
		"map v2 glass half",
		"3.2..7.2",
		tostring(AquariumLod.innerHalf)
	)
	t.checkTrue(AquariumLod.roofPeak >= 20, "map v2 roof peak", ">=20", tostring(AquariumLod.roofPeak))
	local crest = AquariumLod.crest(0.5, Motion.length("Secret", true))
	t.checkTrue(crest > AquariumLod.roofPeak, "a huge secret clears the roof", ">peak", tostring(crest))
	local rising = AquariumLod.rising({
		{ slot = 4, huge = true },
		{ slot = 2, huge = true },
		{ slot = 1, huge = false },
	})
	t.assertEq(rising, 2, "the lowest huge slot rises")
	t.assertEq(
		AquariumLod.rising({
			{ slot = 4, huge = true },
			{ slot = 2, huge = true },
		}, 4),
		4,
		"an owner pick rises"
	)
	t.assertEq(
		AquariumLod.rising({
			{ slot = 4, huge = true },
			{ slot = 2, huge = true },
		}, 9),
		2,
		"a missing pick keeps the lowest huge"
	)

	local start = Events.byId[1].startsAt
	t.assertEq(EventLook.bloodPhase(start), true, "the window opens on an even hour")
	t.assertEq(EventLook.bloodPhase(start + 1200), false, "the phase ends after 20 minutes")
	t.assertEq(EventLook.accent(1, true), 1, "a full entry shows the disc")
	t.assertEq(EventLook.accent(0.25, true), 0, "the disc waits for the second half")
	local held, target = EventLook.tideLatch(false, true, true)
	t.assertEq(held, true, "blood holds the tide latch")
	t.assertEq(target, 1, "the held tide stays on")
	t.assertEq(EventLook.skyOwner(0.4, 0.9), "blood", "blood owns the sky")
	t.assertEq(EventLook.glintCount(true), 0, "low-end omits glints")
	t.assertEq(EventLook.glintCount(false), 4, "full quality shows four glints")
	local gx, gz = EventLook.glintShift(1, 0, true)
	t.assertEq(gx, 0, "frozen flashes hold the glint")
	t.assertEq(gz, 0, "frozen flashes hold the cross axis")
	local ax, az = EventLook.glintShift(1, 0, false)
	local bx, bz = EventLook.glintShift(1, 0.05, false)
	local rate = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 0.05
	t.checkTrue(rate <= 0.81, "glints stay near 0.8 studs/s", "<=0.8", tostring(rate))
end
