--!strict

-- Kling motion budgets: counts, caps, timing, colour, comfort toggles, pool, and the parked hook.

local fs = require("@lune/fs")

-- any: runner harness
return function(t: any)
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local GorePlan = t.load("common/client/Util/GorePlan.luau")
	local KlingPlan = t.load("common/client/Util/KlingPlan.luau")

	local k = Vfx.kling
	t.assertEq(k.cullStuds, 120, "other players cull at 120 studs")
	t.assertEq(k.otherScale, 0.5, "other players render at half")
	t.assertEq(k.ringLifeMin, 0.35, "shockwave life minimum")
	t.assertEq(k.ringLifeMax, 0.5, "shockwave life maximum")
	t.assertEq(k.ringScaleStart, 1, "shockwave starts at 1 stud")
	t.assertEq(k.ringScaleEnd, 6, "shockwave ends at 6 studs")
	t.assertEq(k.ringFadeStart, 0.5, "shockwave fades over the last half")
	t.assertEq(k.ringColor, "#FFC64D", "shockwave gold")
	t.assertEq(k.sparksFull, 8, "full bounce sparkle cap")
	t.assertEq(k.sparksLow, 4, "low bounce sparkle is about half")
	t.assertEq(k.perfectRings, 2, "a perfect bounce adds a second ring")
	t.assertEq(k.flareSec, 0.15, "summon ring flares in 0.15s")
	t.assertEq(k.spinDegMin, 90, "summon spin minimum")
	t.assertEq(k.spinDegMax, 180, "summon spin maximum")
	t.assertEq(k.fadeAfterRiseSec, 0.4, "summon ring fades 0.4s after the rise")
	t.assertEq(k.columnFull, 30, "full water column particles")
	t.assertEq(k.columnLow, 15, "low water column is half")
	t.assertEq(k.segmentsFull, 3, "full column segments")
	t.assertEq(k.segmentsLow, 1, "low column segments are about half")
	t.assertEq(k.tiltDegMin, 6, "tilt minimum")
	t.assertEq(k.tiltDegMax, 10, "tilt maximum")
	t.assertEq(k.tiltSec, 0.4, "tilt rises over 0.4s")
	t.assertEq(k.eyeOpenSec, 0.3, "eyes open over 0.3s")
	t.assertEq(k.eyeColor, "#2FD6C3", "telegraph eyes")
	t.assertEq(k.flashMinMs, 60, "impact flash minimum")
	t.assertEq(k.flashMaxMs, 90, "impact flash maximum")
	t.assertEq(k.lineMinMs, 180, "speed lines minimum")
	t.assertEq(k.lineMaxMs, 250, "speed lines maximum")
	t.assertEq(k.lineOpacity <= 0.5, true, "speed line opacity stays at or under 0.5")
	t.assertEq(k.gooLifeMax, 1.2, "goo is gone by 1.2s")
	t.assertEq(k.gooCore, "#5B2A86", "goo core")
	t.assertEq(k.gooHighlight, "#B44CFF", "goo highlight")
	t.assertEq(k.gooLow * 2, k.gooFull, "low goo is half")
	t.assertEq(k.lakes[1], "#6CF0C2", "pebble summon colour")
	t.assertEq(k.lakes[2], "#FFD27A", "mistwood summon colour")
	t.assertEq(k.lakes[3], "#9FE8FF", "glacier summon colour")
	t.assertEq(k.blood, "#B44CFF", "blood moon summon colour")

	local function inBand(value: number, min: number, max: number): boolean
		return value >= min and value <= max
	end

	for _, hex in KlingPlan.swatches(true) do
		t.assertEq(GorePlan.redDominant(hex), false, `kling colour is not red-dominant {hex}`)
	end

	for seed = 1, 6 do
		local full = KlingPlan.shock("full", false, false, "local", 0, seed)
		local perfect = KlingPlan.shock("full", true, false, "local", 0, seed)
		local low = KlingPlan.shock("low", true, false, "local", 0, seed)
		t.assertEq(full.rings, 1, "a bounce uses one ring")
		t.assertEq(full.sparks, 0, "a normal bounce has no sparkle")
		t.assertEq(perfect.rings, 2, "a perfect bounce uses two rings")
		t.assertEq(perfect.sparks, 8, "a perfect bounce stays at 8 sparks")
		t.assertEq(perfect.sparks <= 8, true, "sparks never pass 8")
		t.assertEq(low.sparks, 4, "low perfect sparks are half")
		t.assertEq(inBand(perfect.lifeSec, 0.35, 0.5), true, "shockwave life stays in band")
		t.assertEq(perfect.scaleStart, 1, "shockwave scale start")
		t.assertEq(perfect.scaleEnd, 6, "shockwave scale end")
		t.assertEq(GorePlan.redDominant(perfect.color), false, "shockwave gold is not red")
		local quiet = KlingPlan.shock("full", true, true, "local", 0, seed)
		t.assertEq(quiet.sparks, 0, "reduced flashes drop the sparkle")
	end

	local other = KlingPlan.shock("full", true, false, "other", 40, 2)
	t.assertEq(other.sparks, 4, "a nearby player sees half the sparks")
	t.assertEq(other.rings, 1, "a nearby player sees one ring")
	local far = KlingPlan.shock("full", true, false, "other", 121, 2)
	t.assertEq(far.rings, 0, "a far player sees no ring")
	t.assertEq(far.sparks, 0, "a far player sees no sparks")
	local mine, theirs = KlingPlan.grant(50, 40, 60)
	t.assertEq(mine, 50, "the local effect is granted first")
	t.assertEq(theirs, 10, "other players get only the leftover budget")

	t.assertEq(KlingPlan.ringFade(0.5), 0, "the ring is solid through half its life")
	t.assertEq(KlingPlan.ringFade(1), 1, "the ring is gone at the end")
	t.assertEq(KlingPlan.eyeOpen(0), 0, "eyes start shut")
	t.assertNear(KlingPlan.eyeOpen(0.15), 0.5, 1e-6, "eyes are half open at 0.15s")
	t.assertEq(KlingPlan.eyeOpen(0.3), 1, "eyes are open at 0.3s")

	for lake = 1, 3 do
		local circle = KlingPlan.circle("full", lake, false, false, lake)
		t.assertEq(circle.parts, 2, "a full summon uses the ring and the rune")
		t.assertEq(circle.lights, 1, "a summon uses one light")
		t.assertEq(circle.beams, false, "the summon ring is not a beam")
		t.assertEq(circle.trails, false, "the summon ring has no trail")
		t.assertEq(inBand(circle.spinDeg, 90, 180), true, "summon spin stays in band")
		t.assertEq(GorePlan.redDominant(circle.color), false, "lake colour is not red")
		local lowCircle = KlingPlan.circle("low", lake, false, false, lake)
		t.assertEq(lowCircle.parts, 1, "low summon drops the rune ring")
		t.assertEq(lowCircle.lights, 0, "low summon adds no light")
	end
	t.assertEq(KlingPlan.lakeColor(1, true), k.blood, "blood moon recolours the circle")
	t.assertEq(KlingPlan.circle("full", 1, false, true, 1).lights, 0, "reduced flashes drop the summon light")
	t.assertEq(KlingPlan.circleAlpha(0, 0.4, 0.15, 0.4), 0, "the circle starts dark")
	t.assertEq(KlingPlan.circleAlpha(0.15, 0.4, 0.15, 0.4), 1, "the circle is flared at 0.15s")
	t.assertEq(KlingPlan.circleAlpha(0.3, 0.4, 0.15, 0.4), 1, "the circle holds until the rise")
	t.assertEq(KlingPlan.circleAlpha(0.8, 0.4, 0.15, 0.4), 0, "the circle is gone 0.4s after the rise")

	local fullColumn = KlingPlan.column("full", false, "local", 0)
	local lowColumn = KlingPlan.column("low", false, "local", 0)
	t.assertEq(fullColumn.segments, 3, "full column uses three segments")
	t.assertEq(fullColumn.particles, 30, "full column particle count")
	t.assertEq(fullColumn.particles <= 30, true, "column stays inside its budget")
	t.assertEq(fullColumn.beams, true, "full column may use a beam")
	t.assertEq(fullColumn.trails, true, "full quality keeps trails")
	t.assertEq(lowColumn.segments, 1, "low column uses one segment")
	t.assertEq(lowColumn.particles, 15, "low column particle count")
	t.assertEq(lowColumn.beams, false, "low quality has no beams")
	t.assertEq(lowColumn.trails, false, "low quality has no trails")
	t.assertEq(KlingPlan.column("full", true, "local", 0).particles, 0, "a skipped rise has no column")
	local halfColumn = KlingPlan.column("full", false, "other", 30)
	t.assertEq(halfColumn.particles, 15, "another player sees half the column")
	t.assertEq(KlingPlan.column("full", false, "other", 200).particles, 0, "a far column is culled")

	for seed = 1, 6 do
		local peak = KlingPlan.tiltPeak(seed, false, false)
		local half = KlingPlan.tiltPeak(seed, true, false)
		t.assertEq(inBand(peak, 6, 10), true, "tilt stays between 6 and 10 degrees")
		t.assertNear(half, peak * 0.5, 1e-6, "reduced motion halves the tilt")
		t.assertEq(KlingPlan.tiltPeak(seed, false, true), 0, "a skipped rise does not tilt")
		t.assertEq(KlingPlan.tiltAt(0, peak, 0.4), 0, "tilt starts level")
		t.assertNear(KlingPlan.tiltAt(0.4, peak, 0.4), peak, 1e-6, "tilt settles at 0.4s")
		local mid = KlingPlan.tiltAt(0.2, peak, 0.4)
		t.assertEq(mid > 0 and mid < peak, true, "tilt eases up through the 0.4s")
	end

	for seed = 1, 6 do
		local hit = KlingPlan.clash(seed, false)
		local off = KlingPlan.clash(seed, true)
		t.assertEq(inBand(hit.flashMs, 60, 90), true, "impact flash stays in 60-90ms")
		t.assertEq(inBand(hit.lineMs, 180, 250), true, "speed lines stay in 0.18-0.25s")
		t.assertEq(hit.opacity <= 0.5 and hit.opacity > 0, true, "speed line opacity")
		t.assertEq(GorePlan.redDominant(hit.color), false, "the flash is white-teal")
		t.assertEq(off.flashMs, 0, "reduced flashes zero the impact flash")
		t.assertEq(off.lineMs, 0, "reduced flashes zero the speed lines")
		t.assertEq(off.opacity, 0, "reduced flashes zero the overlay")
		t.assertEq(off.lines, 0, "reduced flashes draw no lines")
	end

	for seed = 1, 4 do
		local full = KlingPlan.goo("full", false, "local", 0, 0, 0, seed)
		local low = KlingPlan.goo("low", false, "local", 0, 0, 0, seed)
		local mild = KlingPlan.goo("full", true, "local", 0, 0, 0, seed)
		t.assertEq(full.count, k.gooFull, "full goo count")
		t.assertEq(low.count, k.gooLow, "low goo count")
		t.assertEq(full.lifeSec <= 1.2, true, "goo life ends by 1.2s")
		t.assertEq(full.core, "#5B2A86", "goo stays violet")
		t.assertEq(full.highlight, "#B44CFF", "goo highlight")
		t.assertEq(full.gravity < 0, true, "goo arcs fall")
		t.assertEq(mild.core, Vfx.gore.mild, "mild goo is teal")
		t.assertEq(mild.gravity > 0, true, "mild goo rises as bubbles")
		t.assertEq(GorePlan.redDominant(full.core), false, "goo core is not red")
		t.assertEq(GorePlan.redDominant(mild.core), false, "mild goo is not red")
	end
	local clipped = KlingPlan.goo("full", false, "local", 0, 55, 0, 1)
	t.assertEq(clipped.count <= 5, true, "goo clips to the gore cap")
	local worldClipped = KlingPlan.goo("full", false, "local", 0, 0, 148, 1)
	t.assertEq(worldClipped.count <= 2, true, "goo clips to the live cap")
	t.assertEq(KlingPlan.goo("full", false, "other", 0, 0, 0, 1).count, 0, "no spectator goo even at contact")
	t.assertEq(KlingPlan.goo("full", false, "other", 200, 0, 0, 1).count, 0, "far goo is culled")

	for _, tier in { "full", "low" } do
		local stack = KlingPlan.overlap(tier, false, false)
		local calm = KlingPlan.overlap(tier, true, false)
		t.assertEq(stack.gore <= 60, true, "summon plus grab stays inside 60 gore particles")
		t.assertEq(stack.total <= 150, true, "summon plus grab stays inside 150 live particles")
		t.assertEq(stack.lights <= 3, true, "summon plus grab stays inside 3 lights")
		t.assertEq(stack.water <= 30, true, "the column stays inside its own budget")
		t.assertEq(calm.lights, 0, "reduced flashes add no lights to the overlap")
		if tier == "low" then
			t.assertEq(stack.lights, 0, "low quality adds no lights to the overlap")
			t.assertEq(stack.water, 15, "low overlap uses the half column")
		end
	end

	local ledger = KlingPlan.warm()
	local made = KlingPlan.madeCount(ledger)
	t.assertEq(made > 0, true, "the kling pool warms")
	for _ = 1, 30 do
		t.assertEq(KlingPlan.checkout(ledger, "shock"), false, "shock rings do not grow after warm-up")
		t.assertEq(KlingPlan.checkout(ledger, "column"), false, "column segments do not grow after warm-up")
		t.assertEq(KlingPlan.checkout(ledger, "circle"), false, "summon parts do not grow after warm-up")
		t.assertEq(KlingPlan.checkout(ledger, "line"), false, "speed lines do not grow after warm-up")
		t.assertEq(KlingPlan.checkout(ledger, "goo"), false, "goo hosts do not grow after warm-up")
	end
	t.assertEq(KlingPlan.madeCount(ledger), made, "kling warm-up size stays fixed")

	local plan = fs.readFile(t.root .. "/common/client/Util/OnboardingPlan.luau")
	local controller = fs.readFile(t.root .. "/common/client/Controllers/OnboardingController.luau")
	local gore = fs.readFile(t.root .. "/common/client/Controllers/GoreController.luau")
	t.assertEq(string.find(string.lower(plan), "avatar", 1, true), nil, "OnboardingPlan has no avatar beat")
	t.assertEq(string.find(plan, "onboard.fend", 1, true), nil, "OnboardingPlan does not use the hook hint")
	t.assertEq(string.find(plan, "grab", 1, true), nil, "OnboardingPlan has no grab beat")
	t.assertEq(string.find(controller, "hinting", 1, true), nil, "onboarding does not watch a scripted grab")
	t.assertEq(string.find(gore, "GoreHookDone", 1, true), nil, "the client does not send GoreHookDone")
end
