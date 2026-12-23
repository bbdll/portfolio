--!strict

-- Splash-out timing. Per-rarity rise and card, skip settles, cleanup drops the hero pivot.

-- any: runner harness
return function(t: any)
	local Motion = t.load("common/shared/Config/Motion.luau")
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local CreatureLook = t.load("common/client/Util/CreatureLook.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")

	local spec = {
		{ tier = "Common", rise = 400, card = 620, frac = 0.26, length = 3 },
		{ tier = "Uncommon", rise = 450, card = 700, frac = 0.24, length = 3.75 },
		{ tier = "Rare", rise = 600, card = 960, frac = 0.21, length = 4.5 },
		{ tier = "Epic", rise = 750, card = 1250, frac = 0.18, length = 5.75 },
		{ tier = "Legendary", rise = 950, card = 1550, frac = 0.16, length = 7 },
		{ tier = "Mythic", rise = 1150, card = 2000, frac = 0.14, length = 9 },
		{ tier = "Secret", rise = 1500, card = 2520, frac = 0.12, length = 12 },
	}

	local function heightOf(tier: string, huge: boolean, reduced: boolean): number
		local height = Motion.riseFraction(tier, false) * Motion.length(tier, huge)
		if reduced then
			return height * 0.5
		end
		return height
	end

	local function extraOf(reduced: boolean): number
		if reduced then
			return Vfx.riseOvershoot * 0.5
		end
		return Vfx.riseOvershoot
	end

	local function peakOf(tier: string, huge: boolean, reduced: boolean, rise: number, card: number): number
		local span = card - rise
		local peak = 0
		for step = 0, 40 do
			local age = rise + span * (step / 40)
			local sample = Vfx.riseSample(tier, age, huge, reduced, false, 10, false)
			if sample.y > peak then
				peak = sample.y
			end
		end
		return peak
	end

	t.assertEq(Vfx.liveCap, 150, "particle cap stays 150")
	t.assertEq(Vfx.riseOvershoot, 0.08, "overshoot cap is 0.08 studs")
	t.assertEq(Motion.pivotCap, 120, "pivot cap stays 120")
	t.assertEq(Motion.hz(10, false, true), 60, "the hero path is 60 Hz")
	t.assertEq(Motion.hz(10, true, true), 60, "a low-end hero is still 60 Hz")
	t.assertEq(Motion.hz(10, false, false), 30, "tanks nearby stay at 30 Hz")

	for _, row in spec do
		local tier = row.tier
		local got = Vfx.reveal(tier)
		local height = heightOf(tier, false, false)
		local extra = extraOf(false)
		local span = row.card - row.rise
		local mid = row.rise + span * 0.5
		t.assertEq(got.riseMs, row.rise, tier .. " rise")
		t.assertEq(got.cardMs, row.card, tier .. " card")
		t.assertEq(Motion.riseFraction(tier, false), row.frac, tier .. " rise fraction")
		t.assertEq(Motion.length(tier, false), row.length, tier .. " length")
		t.assertEq(Motion.length(tier, true), row.length * 2, tier .. " huge length")
		t.assertNear(height, row.frac * row.length, 1e-9, tier .. " rise height")

		local hidden = Vfx.riseSample(tier, row.rise - 1, false, false, false, 10, false)
		t.assertEq(hidden.shown, false, tier .. " stays in the splash")
		t.assertEq(hidden.cleanup, false, tier .. " is still pooled before the rise")
		t.assertEq(hidden.y, 0, tier .. " has not left the splash")
		t.assertEq(hidden.pivots, 0, tier .. " spends no pivot before the rise")

		local emerge = Vfx.riseSample(tier, row.rise, false, false, false, 10, false)
		t.assertEq(emerge.shown, true, tier .. " emerges at the rise")
		t.assertNear(emerge.y, 0, 1e-6, tier .. " starts at the splash")
		t.assertEq(emerge.hz, 60, tier .. " steps on the hero clock")
		t.assertEq(emerge.hz, Motion.hz(10, false, true), tier .. " uses the hero path")
		t.assertEq(emerge.pivots, 1, tier .. " takes one pivot")
		t.assertEq(emerge.pivots <= Motion.pivotCap, true, tier .. " stays inside the pivot cap")
		t.assertEq(emerge.particles, 0, tier .. " model adds no particles")
		t.assertEq(emerge.settled, false, tier .. " has not settled yet")
		t.assertEq(emerge.cleanup, false, tier .. " stays out during the rise")

		local climbing = Vfx.riseSample(tier, row.rise + span * 0.4, false, false, false, 10, false)
		t.assertNear(climbing.y, (height + extra) * 0.75, 1e-4, tier .. " quad out")
		local settling = Vfx.riseSample(tier, row.rise + span * 0.9, false, false, false, 10, false)
		t.assertNear(settling.y, height + extra * 0.5, 1e-4, tier .. " sine settle")
		local crest = peakOf(tier, false, false, row.rise, row.card)
		t.assertNear(crest, height + extra, 1e-3, tier .. " peaks with the overshoot")
		t.checkTrue(
			crest <= height + Vfx.riseOvershoot + 1e-4,
			tier .. " overshoot stays at 0.08",
			"<=0.08",
			tostring(crest - height)
		)

		local done = Vfx.riseSample(tier, row.card, false, false, false, 10, false)
		t.assertEq(done.settled, true, tier .. " settles at the card")
		t.assertEq(done.handoff, true, tier .. " hands off at the card")
		t.assertEq(done.cleanup, true, tier .. " cleanup at the card")
		t.assertEq(done.shown, false, tier .. " leaves the world at the card")
		t.assertEq(done.pivots, 0, tier .. " frees the pivot at the card")
		t.assertNear(done.y, height, 1e-6, tier .. " held height")
		local later = Vfx.riseSample(tier, row.card + 5000, false, false, false, 10, false)
		t.assertEq(later.cleanup, true, tier .. " stays cleaned up")
		t.assertEq(later.pivots, 0, tier .. " does not take a pivot again")

		local skipped = Vfx.riseSample(tier, mid, false, false, true, 10, false)
		t.assertEq(skipped.settled, true, tier .. " skip settles")
		t.assertEq(skipped.cleanup, true, tier .. " skip cleanup")
		t.assertEq(skipped.handoff, true, tier .. " skip hands off")
		t.assertEq(skipped.shown, false, tier .. " skip removes it")
		t.assertEq(skipped.pivots, 0, tier .. " skip frees the pivot")
		t.assertEq(skipped.hz, 0, tier .. " skip stops the hero clock")
		t.assertNear(skipped.y, height, 1e-6, tier .. " skip uses the settled height")
		local skippedEarly = Vfx.riseSample(tier, 0, false, false, true, 10, false)
		t.assertNear(skippedEarly.y, height, 1e-6, tier .. " skip from the splash still settles")
		t.assertEq(skippedEarly.cleanup, true, tier .. " skip from the splash cleans up")

		local half = heightOf(tier, false, true)
		local reducedDone = Vfx.riseSample(tier, row.card, false, true, false, 10, false)
		t.assertNear(reducedDone.y, half, 1e-6, tier .. " reduced rise is half")
		local reducedPeak = peakOf(tier, false, true, row.rise, row.card)
		t.assertNear(reducedPeak, half + extraOf(true), 1e-3, tier .. " reduced overshoot is half")
		t.checkTrue(
			reducedPeak - half <= Vfx.riseOvershoot + 1e-4,
			tier .. " reduced overshoot stays under 0.08",
			"<=0.08",
			tostring(reducedPeak - half)
		)

		local hugeHeight = heightOf(tier, true, false)
		local hugeDone = Vfx.riseSample(tier, row.card, true, false, false, 10, false)
		t.assertNear(hugeDone.y, hugeHeight, 1e-6, tier .. " huge rise scales with length")
		local hugePeak = peakOf(tier, true, false, row.rise, row.card)
		t.checkTrue(
			hugePeak - hugeHeight <= Vfx.riseOvershoot + 1e-4,
			tier .. " huge overshoot stays 0.08 studs",
			"<=0.08",
			tostring(hugePeak - hugeHeight)
		)

		local far = Vfx.riseSample(tier, mid, false, false, false, 200, false)
		t.assertEq(far.hz, 0, tier .. " past 200 studs is hidden")
		t.assertEq(far.shown, false, tier .. " a far hero is not shown")
		t.assertEq(far.pivots, 0, tier .. " a far hero spends no pivot")
		t.assertEq(far.cleanup, false, tier .. " distance does not clean it up")

		local low = Vfx.riseSample(tier, mid, false, false, false, 10, true)
		t.assertEq(low.hz, 60, tier .. " low-end hero stays at 60")

		local addon = Vfx.addonMs(tier)
		t.assertEq(addon >= row.rise and addon <= row.card, true, tier .. " add-on is inside the rise")
		local mist, flecks, sparks = Vfx.revealCounts(tier, true, false)
		t.assertEq(mist + flecks + sparks + emerge.particles <= Vfx.liveCap, true, tier .. " rise stays inside 150")
	end

	local missing = Vfx.riseSample("Nope", 40, false, false, true, 0, false)
	t.assertEq(missing.settled, true, "unknown skip settles")
	t.assertEq(missing.cleanup, true, "unknown skip cleans up")
	t.assertEq(missing.pivots, 0, "unknown skip has no pivot")
	local held = Vfx.riseSample("Nope", 40, false, false, false, 0, false)
	t.assertEq(held.shown, false, "unknown tier stays hidden")
	t.assertEq(held.cleanup, false, "unknown tier is not a cleanup")

	local model = CreatureModels.byId[101]
	local plain = CreatureLook.resolve(101, false, false, nil)
	t.assertEq(plain ~= nil, true, "101 has a look")
	if model.meshAssetId == 0 then
		t.assertEq(plain.source, "blocks", "101 falls back to blocks")
	else
		t.assertEq(plain.source, "mesh", "101 uses the uploaded mesh")
		t.assertEq(plain.meshId, `rbxassetid://{model.meshAssetId}`, "mesh id")
	end
	local shiny = CreatureLook.resolve(101, true, true, nil)
	t.assertEq(shiny.scale, CreatureModels.hugeScale, "huge scale")
	t.assertEq(shiny.bodyColor, "#35C993", "shiny uses the second palette")
	local golden = CreatureLook.resolve(101, false, false, { 2 })
	t.assertEq(golden.material, "Metal", "golden material")
	t.assertEq(golden.bodyColor, "#C4A15A", "golden colour")
	local crystal = CreatureLook.resolve(101, false, false, { 4 })
	t.assertEq(crystal.material, "SmoothPlastic", "crystal material")
	t.assertEq(crystal.bodyColor, "#A8F679", "crystal keeps the body colour")
end
