--!strict

-- First-session guidance. The server step picks the beat. Nothing here blocks a tap or dims the world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Config.Strings)

export type Context = {
	step: number,
	throwsDone: number,
	phase: string,
	coins: number,
	reduced: boolean,
	ageMs: number,
	menuOpen: boolean,
	revealOpen: boolean,
	confirm: boolean,
}

export type Cue = {
	text: string,
	hand: boolean,
	arrow: boolean,
	pulse: boolean,
	highlight: string,
	animate: boolean,
	handOffset: number,
	arrowBob: number,
	pulseScale: number,
	target: string,
	dim: boolean,
	blocks: boolean,
}

local OnboardingPlan = {}

local function blank(): Cue
	return {
		text = "",
		hand = false,
		arrow = false,
		pulse = false,
		highlight = "",
		animate = false,
		handOffset = 0,
		arrowBob = 0,
		pulseScale = 1,
		target = "",
		dim = false,
		blocks = false,
	}
end

-- Quad Out over 180 ms, hold 120, Quad InOut return 220, rest 160. Reduced Flashes stays at 8 px.
function OnboardingPlan.handOffset(ageMs: number, reduced: boolean): number
	if reduced then
		return 8
	end
	local age = ageMs
	if age ~= age or age < 0 then
		age = 0
	end
	local t = age % 680
	if t < 180 then
		local u = t / 180
		local eased = 1 - (1 - u) * (1 - u)
		return 8 * eased
	end
	if t < 300 then
		return 8
	end
	if t < 520 then
		local u = (t - 300) / 220
		local eased = if u < 0.5 then 2 * u * u else 1 - ((-2 * u + 2) ^ 2) / 2
		return 8 * (1 - eased)
	end
	return 0
end

-- SKIP uses ±5%. Other targets stay at ±4%. Two cycles, then a still outline.
function OnboardingPlan.pulseScale(ageMs: number, reduced: boolean, target: string): number
	if reduced then
		return 1
	end
	local age = ageMs
	if age ~= age or age < 0 or age >= 1100 then
		return 1
	end
	local amp = if target == "skip" then 0.05 else 0.04
	local u = (age % 550) / 550
	return 1 + amp * math.sin(math.pi * u)
end

-- ±3 px over 850 ms. Reduced Flashes does not bob.
function OnboardingPlan.arrowBob(ageMs: number, reduced: boolean): number
	if reduced then
		return 0
	end
	local age = ageMs
	if age ~= age or age < 0 then
		age = 0
	end
	return 3 * math.sin((age / 850) * math.pi * 2)
end

-- Re-show at most twice, and only after 8 s, when the player has been idle 5 s or missed twice.
function OnboardingPlan.shouldReplay(
	idleSec: number,
	sinceShow: number,
	replays: number,
	misses: number,
	paused: boolean
): boolean
	if paused or replays >= 2 or sinceShow < 8 then
		return false
	end
	if idleSec >= 5 or misses >= 2 then
		return true
	end
	return false
end

-- Word count for hint lines. Each onboarding hint stays within 8 words.
function OnboardingPlan.words(text: string): number
	local count = 0
	for _ in string.gmatch(text, "%S+") do
		count += 1
	end
	return count
end

-- Onboarding hints. Each one is verb-first and at most 8 words.
function OnboardingPlan.shortCopy(): { string }
	return {
		Strings.skip.hintPower,
		Strings.skip.hintAngle,
		Strings.reveal.place,
		Strings.reveal.confirm,
		Strings.onboard.flatSlate,
	}
end

local function present(cue: Cue, ctx: Context, handAge: number): Cue
	local still = ctx.reduced
	cue.dim = false
	cue.blocks = false
	cue.animate = not still
	if cue.hand then
		cue.handOffset = OnboardingPlan.handOffset(handAge, still)
	end
	if cue.arrow then
		cue.arrowBob = OnboardingPlan.arrowBob(ctx.ageMs, still)
	end
	if cue.pulse then
		cue.pulseScale = OnboardingPlan.pulseScale(ctx.ageMs, still, cue.target)
	else
		cue.pulseScale = 1
	end
	return cue
end

-- One cue for this server step. Menus pause it. Flight and the reveal card get no hand.
function OnboardingPlan.cue(ctx: Context): Cue
	if ctx.menuOpen or ctx.step <= 0 or ctx.step >= 11 then
		return blank()
	end
	local age = ctx.ageMs
	if age ~= age or age < 0 then
		age = 0
	end
	if ctx.phase == "Flight" or ctx.phase == "Await" then
		return blank()
	end
	if ctx.step == 4 then
		if ctx.confirm then
			return present({
				text = Strings.reveal.confirm,
				hand = false,
				arrow = false,
				pulse = true,
				highlight = "confirm",
				animate = true,
				handOffset = 0,
				arrowBob = 0,
				pulseScale = 1,
				target = "confirm",
				dim = false,
				blocks = false,
			}, ctx, age)
		end
		return present({
			text = Strings.reveal.place,
			hand = false,
			arrow = true,
			pulse = true,
			highlight = "place",
			animate = true,
			handOffset = 0,
			arrowBob = 0,
			pulseScale = 1,
			target = "place",
			dim = false,
			blocks = false,
		}, ctx, age)
	end
	if ctx.coins >= 200 and ctx.step >= 5 and ctx.step < 8 and ctx.phase ~= "Reveal" and not ctx.revealOpen then
		return present({
			text = Strings.onboard.flatSlate,
			hand = false,
			arrow = false,
			pulse = true,
			highlight = "shop",
			animate = true,
			handOffset = 0,
			arrowBob = 0,
			pulseScale = 1,
			target = "shop",
			dim = false,
			blocks = false,
		}, ctx, age)
	end
	if ctx.throwsDone >= 3 or ctx.revealOpen or ctx.phase == "Reveal" then
		return blank()
	end
	if ctx.throwsDone >= 1 and (ctx.phase == "Power" or ctx.phase == "Angle") then
		return present({
			text = "",
			hand = false,
			arrow = false,
			pulse = true,
			highlight = "skip",
			animate = true,
			handOffset = 0,
			arrowBob = 0,
			pulseScale = 1,
			target = "skip",
			dim = false,
			blocks = false,
		}, ctx, age)
	end
	if ctx.step >= 2 or ctx.phase == "Angle" then
		return present({
			text = Strings.skip.hintAngle,
			hand = true,
			arrow = false,
			pulse = true,
			highlight = "skip",
			animate = true,
			handOffset = 0,
			arrowBob = 0,
			pulseScale = 1,
			target = "skip",
			dim = false,
			blocks = false,
		}, ctx, age)
	end
	local handAge = math.max(0, age - 500)
	return present({
		text = Strings.skip.hintPower,
		hand = age >= 500,
		arrow = false,
		pulse = true,
		highlight = "skip",
		animate = true,
		handOffset = 0,
		arrowBob = 0,
		pulseScale = 1,
		target = "skip",
		dim = false,
		blocks = false,
	}, ctx, handAge)
end

return OnboardingPlan
