--!strict

-- Gore VFX budgets, timelines, comfort swaps, and the onboarding hint.

-- any: runner harness
return function(t: any)
	local Vfx = t.load("common/shared/Config/Vfx.luau")
	local Strings = t.load("common/shared/Config/Strings.luau")
	local CreatureModels = t.load("common/shared/Config/CreatureModels.luau")
	local GorePlan = t.load("common/client/Util/GorePlan.luau")
	local OnboardingPlan = t.load("common/client/Util/OnboardingPlan.luau")

	local gore = Vfx.gore
	local timeline = t.load("common/shared/Config/Gore.luau").timeline
	t.assertEq(gore.particleCap, 60, "gore particle cap is 60")
	t.assertEq(gore.lightCap, 3, "gore light cap is 3")
	t.assertEq(gore.core, "#5B2A86", "ichor core")
	t.assertEq(gore.highlight, "#B44CFF", "ichor highlight")
	t.assertEq(gore.secondary, "#2FD6C3", "ichor bubbles")
	t.assertEq(gore.mild, "#2FD6C3", "mild swaps to teal")
	t.assertEq(gore.ichorLowMin, 19, "low ichor minimum")
	t.assertEq(gore.ichorLowMax, 22, "low ichor maximum")
	t.assertEq(gore.ichorFullMin, 38, "full ichor minimum")
	t.assertEq(gore.ichorFullMax, 44, "full ichor maximum")
	t.assertEq(gore.ichorLifeMin, 0.6, "ichor life minimum")
	t.assertEq(gore.ichorLifeMax, 1.2, "ichor life maximum")
	t.assertEq(gore.shrinkStart, 0.6, "size shrinks over the last 40%")
	t.assertEq(gore.fadeStartMin, 0.5, "fade can cover the last 50%")
	t.assertEq(gore.fadeStartMax, 0.7, "fade can cover the last 30%")
	t.assertEq(gore.secondaryMin, 6, "secondary minimum")
	t.assertEq(gore.secondaryMax, 8, "secondary maximum")
	t.assertEq(gore.secondaryLifeMin, 0.8, "secondary life minimum")
	t.assertEq(gore.secondaryLifeMax, 1.5, "secondary life maximum")
	t.assertEq(gore.mistMax, 8, "thick mist")
	t.assertEq(gore.mistLifeMax, 1.6, "mist life cap")
	t.assertEq(gore.mistOpacity, 0.48, "mist opacity cap")
	t.assertEq(gore.telegraphFadeSec, 2, "telegraph fades separately from blood")
	t.assertEq(gore.punchMin, 0.36, "punch offset minimum")
	t.assertEq(gore.punchMax, 0.55, "punch offset maximum")
	t.assertEq(gore.rollMax, 1.5, "roll cap")
	t.assertEq(gore.punchMsMin, 180, "punch duration minimum")
	t.assertEq(gore.punchMsMax, 250, "punch duration maximum")
	t.assertEq(gore.fovMax, 5, "fov punch cap")
	t.assertEq(gore.fovMs, 150, "fov punch length")
	t.assertEq(gore.shakeHalfBelow, 50, "shake under 50 halves the punch")
	t.assertEq(gore.squashMs, 120, "turn squash")
	t.assertEq(gore.morphMinMs, 250, "morph minimum")
	t.assertEq(gore.morphMaxMs, 400, "morph maximum")
	t.assertEq(gore.holdMinMs, 900, "hold minimum")
	t.assertEq(gore.holdMaxMs, 1200, "hold maximum")
	t.assertEq(gore.returnMinMs, 400, "return minimum")
	t.assertEq(gore.returnMaxMs, 600, "return maximum")
	t.assertEq(gore.blendMinMs, 80, "ragdoll blend minimum")
	t.assertEq(gore.blendMaxMs, 120, "ragdoll blend maximum")
	t.assertEq(gore.settleMs, 1200, "ragdoll settles by 1.2s")
	t.assertEq(gore.respawnMs, 1500, "respawn by 1.5s")
	t.assertEq(gore.pool.chunk, 12, "twelve pooled abstract chunks")
	t.assertEq(gore.pool.stain, 8, "pool covers overlapping water marks")
	t.assertEq(timeline.stainHoldSec >= 4, true, "pool holds four seconds before fading")
	t.assertEq(timeline.stainHoldSec + timeline.stainFadeSec <= 6, true, "pool gone within six seconds")
	t.assertEq(GorePlan.stainFade(4), 0, "stain stays visible")
	t.assertNear(GorePlan.stainFade(5), 0.5, 1e-6, "water stain halfway faded")
	t.assertEq(GorePlan.stainFade(5.5), 1, "stain fully gone")
	t.assertEq(timeline.slowSec >= 0.4 and timeline.slowSec <= 0.8, true, "local slow motion duration")
	local frozen, stopped = GorePlan.impactAge(0.09)
	t.assertEq(frozen, 0, "hit stop freezes chunks")
	t.assertEq(stopped, 0, "hit stop freezes spray")
	local slow, rate = GorePlan.impactAge(0.395)
	t.assertNear(slow, 0.3 * 0.38, 1e-6, "local chunk time")
	t.assertEq(rate, 0.38, "local emitter time scale")
	local resumed, speed = GorePlan.impactAge(0.745)
	t.assertNear(resumed, 0.55 * 0.38 + 0.1, 1e-6, "no time jump on recovery")
	t.assertEq(speed, 1, "normal time resumes")
	t.assertEq(GorePlan.allowImpact(true, false, false, 0.499), false, "no impact faster than 2 Hz")
	t.assertEq(GorePlan.allowImpact(true, false, false, 0.5), true, "next impact at 500 ms")
	t.assertEq(GorePlan.allowImpact(true, true, false, 1), false, "comfort settings disable cinematic impact")
	t.assertEq(GorePlan.allowImpact(false, false, false, 1), false, "no spectator impact")
	t.assertEq(GorePlan.allowImpact(true, false, true, 1), false, "meter suppresses impact")
	t.assertEq(GorePlan.gentle(false, false, false, false), false, "full effects allowed")
	t.assertEq(GorePlan.gentle(false, true, false, false), true, "reduced motion alone gives gentle bubbles")
	t.assertEq(GorePlan.gentle(false, false, true, false), true, "reduced flashes alone gives gentle bubbles")
	t.assertEq(GorePlan.gentle(true, false, false, false), true, "Mild alone gives gentle bubbles")
	t.assertEq(GorePlan.gentle(false, false, false, true), true, "meter gives gentle bubbles")
	local flat, lift = GorePlan.impulse(1)
	t.assertEq(flat, 48, "stronger horizontal toss")
	t.assertEq(lift, 16, "stronger vertical toss")
	t.assertEq(Vfx.hitPauseMs, 60, "hit pause stays 60ms")
	t.assertEq(gore.fendRings, 3, "three fend rings")
	t.assertEq(gore.fendWindowSec, 1.8, "fend window is 1.8s")
	t.assertEq(gore.fendButtonPx >= 44, true, "fend button is at least 44px")
	t.assertEq(gore.telegraphSec, 0.8, "telegraph is 0.8s")
	t.assertEq(gore.soundLayers, 3, "three sound layers")
	t.assertEq(gore.pitchMin, 0.05, "pitch floor is 5%")
	t.assertEq(gore.pitchMax, 0.08, "pitch ceiling is 8%")
	t.assertEq(Vfx.liveCap, 150, "world particle cap stays 150")

	local swatches =
		{ gore.core, gore.highlight, gore.secondary, gore.mild, gore.black, gore.jaw, gore.tooth, gore.eye }
	local allowed =
		{ ["#5B2A86"] = true, ["#B44CFF"] = true, ["#2FD6C3"] = true, ["#000000"] = true, ["#FFFFFF"] = true }
	for _, color in gore do
		if type(color) == "string" then
			t.assertEq(allowed[color], true, "gore palette excludes red, pink and orange")
		end
	end
	for _, hex in swatches do
		t.assertEq(GorePlan.redDominant(hex), false, `gore colour is not red-dominant {hex}`)
	end

	local function inBand(value: number, min: number, max: number): boolean
		return value >= min and value <= max
	end

	for seed = 1, 8 do
		local low = GorePlan.hit("low", seed, false, 0, 0)
		local full = GorePlan.hit("full", seed, false, 0, 0)
		t.assertEq(low.total <= 60, true, "low hit stays inside 60")
		t.assertEq(full.total <= 60, true, "full hit stays inside 60")
		t.assertEq(low.total <= Vfx.liveCap, true, "low hit stays inside the live cap")
		t.assertEq(full.lights <= 1, true, "a burst uses at most one light")
		for _, spray in low.sprays do
			t.assertEq(GorePlan.redDominant(spray.color), false, "low spray colour")
			t.assertEq(inBand(spray.fadeStart, 0.5, 0.7), true, "low fade start")
			t.assertEq(spray.shrinkStart, 0.6, "low shrink start")
			if spray.role == "ichor" then
				t.assertEq(inBand(spray.count, 19, 22), true, "low ichor count")
				t.assertEq(inBand(spray.lifeSec, 0.6, 1.2), true, "low ichor life")
				t.assertEq(spray.color, gore.core, "low ichor is violet")
			elseif spray.role == "secondary" then
				t.assertEq(inBand(spray.count, 6, 8), true, "low secondary count")
				t.assertEq(inBand(spray.lifeSec, 0.8, 1.5), true, "low secondary life")
			else
				t.assertEq(spray.count == 4, true, "low mist count")
				t.assertEq(spray.lifeSec <= 1.6, true, "low mist life")
				t.assertEq(spray.opacity == 0.48, true, "low mist opacity")
			end
		end
		for _, spray in full.sprays do
			t.assertEq(GorePlan.redDominant(spray.color), false, "full spray colour")
			if spray.role == "ichor" then
				t.assertEq(inBand(spray.count, 38, 44), true, "full ichor count")
				t.assertEq(inBand(spray.lifeSec, 0.6, 1.2), true, "full ichor life")
			end
		end
		local mild = GorePlan.hit("full", seed, true, 0, 0)
		for _, spray in mild.sprays do
			t.assertEq(spray.color, gore.mild, "mild replaces ichor with teal")
		end
		local grab = GorePlan.grab(seed)
		t.assertEq(grab.respawnMs <= 1500, true, "respawn by 1500ms")
		t.assertEq(inBand(grab.blendMs, 80, 120), true, "ragdoll blend")
		t.assertEq(grab.hitPauseMs, 95, "grab uses the stronger hit pause")
		t.assertEq(mild.total <= 8 and mild.lights == 0, true, "gentle bubbles only")
		t.assertEq(full.total >= 52, true, "heavy spray plus mist")
		t.assertEq(full.sprays[3].count, 8, "full mist count")
		t.assertEq(full.sprays[3].color, "#B44CFF", "purple mist")
	end

	local lowClipped = GorePlan.hit("low", 2, false, 0, 70)
	t.assertEq(lowClipped.total, 2, "low tier respects its smaller live cap")
	local clipped = GorePlan.hit("full", 2, false, 55, 0)
	t.assertEq(clipped.total <= 5, true, "gore budget clips a late burst")
	local world = GorePlan.hit("full", 2, false, 0, 148)
	t.assertEq(world.total <= 2, true, "live cap clips a late burst")

	t.assertEq(GorePlan.lightCount("full", false, true, true), 3, "eyes plus a burst light")
	t.assertEq(GorePlan.lightCount("low", false, true, true), 0, "low tier adds no lights")
	t.assertEq(GorePlan.lightCount("full", true, true, true), 0, "reduced flashes add no lights")
	t.assertEq(GorePlan.lightCount("full", false, true, true) <= 3, true, "lights never pass 3")

	t.assertEq(GorePlan.sizeScale(0.6, 0.6), 1, "size holds until the shrink")
	t.assertEq(GorePlan.sizeScale(1, 0.6), 0, "size ends at nothing")
	t.assertEq(GorePlan.fadeAlpha(0.5, 0.5), 0, "fade has not started")
	t.assertEq(GorePlan.fadeAlpha(1, 0.5), 1, "fade ends clear")

	local fullPunch = GorePlan.punch(80, false, false, 4)
	local halfPunch = GorePlan.punch(40, false, false, 4)
	t.assertNear(halfPunch.studs, fullPunch.studs * 0.5, 1e-6, "shake under 50 halves the punch")
	t.assertNear(halfPunch.fovDeg, fullPunch.fovDeg * 0.5, 1e-6, "shake under 50 halves the fov kick")
	t.assertEq(inBand(fullPunch.studs, 0.36, 0.55), true, "full punch offset")
	t.assertEq(inBand(fullPunch.durationMs, 180, 250), true, "full punch duration")
	t.assertEq(fullPunch.rollDeg <= 1.5, true, "roll stays within 1.5 degrees")
	t.assertEq(fullPunch.fovDeg <= 5, true, "fov punch stays within 5 degrees")
	t.assertEq(fullPunch.fovMs, 150, "fov punch is about 150ms")
	t.assertEq(GorePlan.punch(80, true, false, 4).studs, 0, "reduced motion zeros the punch")
	t.assertEq(GorePlan.punch(0, false, false, 4).studs, 0, "shake 0 zeros the punch")
	t.assertEq(GorePlan.punch(100, false, true, 4).studs, 0, "meter timing zeros the punch")
	t.assertEq(GorePlan.punch(100, false, true, 4).fovDeg, 0, "meter timing zeros the fov kick")

	local turn = GorePlan.turn(6, false, false)
	local bite = GorePlan.biteAt(turn)
	t.assertEq(GorePlan.jawDeg(turn, bite - 65), 64, "wide windup")
	t.assertEq(GorePlan.jawDeg(turn, bite), 0, "bite snaps shut")
	t.assertEq(GorePlan.jawDeg(turn, bite + 90), 0, "bite holds through hit-stop")
	t.assertEq(GorePlan.jawDeg(turn, bite + 170), 64, "jaws spring back")
	t.assertEq((bite - turn.squashMs) >= 500, true, "reveal and kill respect impact gap")
	t.assertEq(turn.squashMs, 120, "squash is 120ms")
	t.assertEq(inBand(turn.morphMs, 250, 400), true, "morph window")
	t.assertEq(inBand(turn.holdMs, 900, 1200), true, "hold window")
	t.assertEq(inBand(turn.returnMs, 400, 600), true, "return window")
	t.assertEq(turn.teeth, true, "true form keeps teeth")
	t.assertEq(turn.ichor, true, "full turn includes an ichor puff")
	t.assertEq(turn.prey, true, "the hold snaps a spinefry")
	t.assertEq(GorePlan.tagOn(turn, 0), false, "the tag waits for the hold")
	t.assertEq(GorePlan.tagOn(turn, turn.squashMs + turn.morphMs + 20), true, "the tag is on during the hold")
	t.assertEq(GorePlan.phase(turn, turn.totalMs + 1), "done", "the turn ends")
	local mildTurn = GorePlan.turn(6, true, false)
	t.assertEq(mildTurn.ichor, false, "mild turn drops the ichor puff")
	t.assertEq(mildTurn.teeth, true, "mild turn keeps teeth")
	local yawn = GorePlan.turn(6, false, true)
	t.assertEq(yawn.morphMs, 500, "a yawn opens for 0.5s")
	t.assertEq(yawn.returnMs, 500, "a yawn closes for 0.5s")
	t.assertEq(yawn.prey, false, "a yawn does not spawn prey")
	t.assertEq(yawn.ichor, false, "a yawn has no ichor")

	local impact = GorePlan.voices("impact", 9, 5, 0)
	t.assertEq(#impact, 3, "an impact plays three layers")
	for _, voice in impact do
		local mag = math.abs(voice.pitch - 1)
		t.assertEq(mag >= 0.05 and mag <= 0.08, true, "pitch stays within 5-8%")
		t.assertEq(inBand(voice.ms, 80, 400), true, "layer length")
	end
	t.assertEq(#GorePlan.voices("impact", 9, 5, 4), 1, "the voice cap keeps one slot")
	t.assertEq(#GorePlan.voices("impact", 9, 5, 5), 0, "a full voice cap admits nothing")
	t.assertEq(GorePlan.voices("telegraph", 1, 5, 0)[1].cue, "RippleTelegraph", "telegraph cue")
	t.assertEq(GorePlan.voices("turn", 1, 5, 0)[1].cue, "TurnSting", "turn cue")

	local firstRing, firstClose = GorePlan.fendRing(0)
	t.assertEq(firstRing, 1, "the first ring opens with the window")
	t.assertEq(firstClose, 0, "the first ring starts open")
	local secondRing = GorePlan.fendRing(0.7)
	t.assertEq(secondRing, 2, "the second ring is up after 0.6s")
	local thirdRing = GorePlan.fendRing(1.3)
	t.assertEq(thirdRing, 3, "the third ring is up after 1.2s")
	local closed = GorePlan.fendRing(1.8)
	t.assertEq(closed, nil, "the window closes at 1.8s")
	t.assertEq(GorePlan.buttonPx() >= 44, true, "planner button is at least 44px")
	t.assertEq(GorePlan.blocksInput(), false, "the hint does not block taps")
	t.assertEq(GorePlan.fendRing(0.3) ~= nil, true, "a ring is up inside the window")

	t.assertEq(OnboardingPlan.words(GorePlan.hint()) <= 8, true, "fend hint is at most 8 words")
	t.assertEq(GorePlan.hint(), Strings.onboard.fend, "fend hint copy")
	t.assertEq(Strings.reveal.trueForm, "TRUE FORM", "card tag")
	t.assertEq(Strings.settings.spooky, "Spooky effects", "settings title")
	t.assertEq(Strings.settings.spookyFull, "Full", "full label")
	t.assertEq(Strings.settings.spookyMild, "Mild", "mild label")
	t.assertEq(Strings.settings.spookyNote, "Comfort only. The age rating stays the same.", "comfort sub-label")
	t.assertEq(CreatureModels.trueFormSuffix(), "_TrueForm", "published true-form suffix")

	local ledger = GorePlan.warm()
	local made = GorePlan.madeCount(ledger)
	t.assertEq(made > 0, true, "the pool warms")
	for _ = 1, 30 do
		t.assertEq(GorePlan.checkout(ledger, "emitter"), false, "emitters do not grow after warm-up")
		t.assertEq(GorePlan.checkout(ledger, "chunk"), false, "chunks do not grow after warm-up")
		t.assertEq(GorePlan.checkout(ledger, "light"), false, "lights do not grow after warm-up")
	end
	t.assertEq(GorePlan.madeCount(ledger), made, "warm-up size stays fixed")

	local function banned(text: string): string?
		local lower = string.lower(text)
		if string.find(lower, "disguise", 1, true) ~= nil then
			return "disguise"
		end
		if string.find(lower, "gloomling", 1, true) ~= nil then
			return "gloomling"
		end
		if string.find(lower, "butcher", 1, true) ~= nil then
			return "butcher"
		end
		if string.find(lower, "lab tank", 1, true) ~= nil then
			return "lab tank"
		end
		if string.find(lower, "bait pack", 1, true) ~= nil then
			return "bait pack"
		end
		if string.find(lower, "%f[%a]vet%f[%A]") ~= nil then
			return "vet"
		end
		return nil
	end

	local function walk(value: any)
		if type(value) == "string" then
			t.assertEq(banned(value), nil, `strings stay clear: {value}`)
		elseif type(value) == "table" then
			for _, child in value do
				walk(child)
			end
		end
	end
	walk(Strings)
end
