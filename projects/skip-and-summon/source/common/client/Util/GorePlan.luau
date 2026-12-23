--!strict

-- Pure gore timings, budgets, and colours. No instances, so Lune can assert the spec.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gore = require(ReplicatedStorage.Shared.Config.Gore)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)

local GorePlan = {}

export type Spray = {
	role: string,
	count: number,
	lifeSec: number,
	fadeStart: number,
	shrinkStart: number,
	color: string,
	opacity: number,
}

export type Hit = {
	sprays: { Spray },
	total: number,
	lights: number,
}

export type Punch = {
	studs: number,
	rollDeg: number,
	durationMs: number,
	fovDeg: number,
	fovMs: number,
}

export type Grab = {
	hitPauseMs: number,
	liftMs: number,
	liftStuds: number,
	tossMs: number,
	blendMs: number,
	settleMs: number,
	respawnMs: number,
	immunityMs: number,
}

export type Turn = {
	squashMs: number,
	morphMs: number,
	holdMs: number,
	returnMs: number,
	blinkMs: number,
	totalMs: number,
	ichor: boolean,
	teeth: boolean,
	prey: boolean,
}

export type Voice = {
	cue: string,
	pitch: number,
	ms: number,
}

export type Ledger = {
	cap: { [string]: number },
	made: { [string]: number },
	free: { [string]: number },
	busy: { [string]: number },
}

local function finite(n: number, fallback: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function hash(seed: number, salt: number): number
	local n = finite(seed, 1)
	n = math.floor(math.abs(n)) % 1000003
	local mixed = (n + 1) * 1103515245 + salt * 12345
	mixed = math.floor(math.abs(mixed)) % 2147483647
	return mixed
end

local function unit(seed: number, salt: number): number
	local u = hash(seed, salt) / 2147483646
	if u > 1 then
		return 1
	end
	return u
end

local function pickInt(seed: number, salt: number, min: number, max: number): number
	local span = max - min + 1
	if span < 1 then
		return min
	end
	local u = unit(seed, salt)
	if u >= 1 then
		u = 0.999999
	end
	return min + math.floor(u * span)
end

local function lerp(seed: number, salt: number, min: number, max: number): number
	return min + unit(seed, salt) * (max - min)
end

-- 0–255 channels. Missing digits read as 0.
function GorePlan.rgb(hex: string): (number, number, number)
	local body = string.gsub(hex, "^#", "")
	local function channel(offset: number): number
		local pair = string.sub(body, offset, offset + 1)
		local value = tonumber(pair, 16)
		if value == nil then
			return 0
		end
		return value
	end
	return channel(1), channel(3), channel(5)
end

-- True when red is stronger than green and blue together.
function GorePlan.redDominant(hex: string): boolean
	local r, g, b = GorePlan.rgb(hex)
	return r > g + b
end

-- Shared ichor, or teal when Spooky is Mild.
function GorePlan.swatches(mild: boolean): { string }
	local g = Vfx.gore
	if mild then
		return { g.mild, g.mild, g.secondary }
	end
	return { g.core, g.highlight, g.secondary }
end

local function clip(want: number, room: number): number
	if want < 0 then
		return 0
	end
	if want > room then
		return room
	end
	return want
end

-- One hit's emitters. Counts stay in the spec band when the budgets have room, and never pass 60 or liveCap.
function GorePlan.hit(tier: string, seed: number, mild: boolean, goreAlive: number, worldAlive: number): Hit
	local g = Vfx.gore
	local goreRoom = g.particleCap - math.floor(finite(goreAlive, 0))
	local worldRoom = (if tier == "low" then Vfx.lowCap else Vfx.liveCap) - math.floor(finite(worldAlive, 0))
	if goreRoom < 0 then
		goreRoom = 0
	end
	if worldRoom < 0 then
		worldRoom = 0
	end
	local room = math.min(goreRoom, worldRoom)
	local low = tier == "low"
	local ichorMin = if low then g.ichorLowMin else g.ichorFullMin
	local ichorMax = if low then g.ichorLowMax else g.ichorFullMax
	local ichorCount = if mild then 0 else clip(pickInt(seed, 1, ichorMin, ichorMax), room)
	room -= ichorCount
	local secondaryCount = clip(pickInt(seed, 2, g.secondaryMin, g.secondaryMax), room)
	room -= secondaryCount
	local mistCount = if mild then 0 else clip(if low then g.mistMax / 2 else g.mistMax, room)
	local colors = GorePlan.swatches(mild)
	local ichorColor = colors[1]
	local fade = lerp(seed, 3, g.fadeStartMin, g.fadeStartMax)
	local sprays: { Spray } = {
		{
			role = "ichor",
			count = ichorCount,
			lifeSec = lerp(seed, 4, g.ichorLifeMin, g.ichorLifeMax),
			fadeStart = fade,
			shrinkStart = g.shrinkStart,
			color = ichorColor,
			opacity = 1,
		},
		{
			role = "secondary",
			count = secondaryCount,
			lifeSec = lerp(seed, 5, g.secondaryLifeMin, g.secondaryLifeMax),
			fadeStart = fade,
			shrinkStart = g.shrinkStart,
			color = colors[3],
			opacity = 1,
		},
		{
			role = "mist",
			count = mistCount,
			lifeSec = math.min(lerp(seed, 6, 1.2, g.mistLifeMax), g.mistLifeMax),
			fadeStart = fade,
			shrinkStart = g.shrinkStart,
			color = colors[2],
			opacity = g.mistOpacity,
		},
	}
	local lights = 0
	if not low and not mild and ichorCount > 0 then
		lights = 1
	end
	return {
		sprays = sprays,
		total = ichorCount + secondaryCount + mistCount,
		lights = lights,
	}
end

-- Eyes plus a burst light. Low tier and reduced flashes stay dark.
function GorePlan.lightCount(tier: string, reduced: boolean, eyes: boolean, burst: boolean): number
	if tier == "low" or reduced then
		return 0
	end
	local count = 0
	if eyes then
		count += 2
	end
	if burst then
		count += 1
	end
	if count > Vfx.gore.lightCap then
		return Vfx.gore.lightCap
	end
	return count
end

-- Size stays full until the last 40%, then shrinks to nothing.
function GorePlan.sizeScale(ageFrac: number, shrinkStart: number): number
	local age = finite(ageFrac, 0)
	local start = finite(shrinkStart, Vfx.gore.shrinkStart)
	if age <= start then
		return 1
	end
	if age >= 1 or start >= 1 then
		return 0
	end
	return 1 - (age - start) / (1 - start)
end

-- Transparency stays put until the fade window, then reaches fully clear.
function GorePlan.fadeAlpha(ageFrac: number, fadeStart: number): number
	local age = finite(ageFrac, 0)
	local start = finite(fadeStart, Vfx.gore.fadeStartMin)
	if age <= start then
		return 0
	end
	if start >= 1 then
		return 1
	end
	return math.clamp((age - start) / (1 - start), 0, 1)
end

local function zeroPunch(): Punch
	return {
		studs = 0,
		rollDeg = 0,
		durationMs = 0,
		fovDeg = 0,
		fovMs = 0,
	}
end

-- Shake 0, reduced motion, and the local meter zero the punch. Shake under 50 halves it.
function GorePlan.punch(shake: number, reducedMotion: boolean, metering: boolean, seed: number): Punch
	local g = Vfx.gore
	local slider = finite(shake, 0)
	if reducedMotion or metering or slider <= 0 then
		return zeroPunch()
	end
	local scale = if slider < g.shakeHalfBelow then 0.5 else 1
	return {
		studs = lerp(seed, 11, g.punchMin, g.punchMax) * scale,
		rollDeg = lerp(seed, 12, 0, g.rollMax) * scale,
		durationMs = lerp(seed, 13, g.punchMsMin, g.punchMsMax),
		fovDeg = g.fovMax * scale,
		fovMs = g.fovMs,
	}
end

-- Impact time runs only on local particles and chunks. Gameplay stays on server time.
function GorePlan.impactAge(elapsed: number): (number, number)
	local t = Gore.timeline
	local after = elapsed - t.hitPauseMs / 1000
	if after < 0 then
		return 0, 0
	end
	local slow = math.min(after, t.slowSec)
	return slow * t.slowScale + (after - slow), if after < t.slowSec then t.slowScale else 1
end

function GorePlan.gentle(mild: boolean, motionReduced: boolean, flashesOff: boolean, metering: boolean): boolean
	return mild or motionReduced or flashesOff or metering
end

function GorePlan.allowImpact(own: boolean, reduced: boolean, metering: boolean, sinceLast: number): boolean
	return own and not reduced and not metering and sinceLast >= Vfx.flashGapSec
end

function GorePlan.stainFade(ageSec: number): number
	return math.clamp((ageSec - Gore.timeline.stainHoldSec) / Gore.timeline.stainFadeSec, 0, 1)
end

-- Grab clock from the server stamp.
function GorePlan.grab(seed: number): Grab
	local g = Vfx.gore
	return {
		hitPauseMs = Gore.timeline.hitPauseMs,
		liftMs = g.liftMs,
		liftStuds = g.liftStuds,
		tossMs = g.liftMs,
		blendMs = lerp(seed, 32, g.blendMinMs, g.blendMaxMs),
		settleMs = g.settleMs,
		respawnMs = g.respawnMs,
		immunityMs = g.immunitySec * 1000,
	}
end

-- Squash, morph, hold, return, blink. A yawn only opens and closes.
function GorePlan.turn(seed: number, mild: boolean, yawn: boolean): Turn
	local g = Vfx.gore
	if yawn then
		local openMs = g.yawnOpenMs
		local closeMs = g.yawnCloseMs
		return {
			squashMs = 0,
			morphMs = openMs,
			holdMs = 0,
			returnMs = closeMs,
			blinkMs = 0,
			totalMs = openMs + closeMs,
			ichor = false,
			teeth = true,
			prey = false,
		}
	end
	local morphMs = lerp(seed, 41, g.morphMinMs, g.morphMaxMs)
	local holdMs = lerp(seed, 42, g.holdMinMs, g.holdMaxMs)
	local returnMs = lerp(seed, 43, g.returnMinMs, g.returnMaxMs)
	local total = g.squashMs + morphMs + holdMs + returnMs + g.blinkMs
	return {
		squashMs = g.squashMs,
		morphMs = morphMs,
		holdMs = holdMs,
		returnMs = returnMs,
		blinkMs = g.blinkMs,
		totalMs = total,
		ichor = not mild,
		teeth = true,
		prey = true,
	}
end

-- Phase name and 0–1 progress inside it. `done` means the cute form is back.
function GorePlan.phase(plan: Turn, ageMs: number): (string, number)
	local age = finite(ageMs, 0)
	if age < 0 then
		age = 0
	end
	local cursor = age
	if cursor < plan.squashMs then
		local span = plan.squashMs
		return "squash", if span <= 0 then 1 else cursor / span
	end
	cursor -= plan.squashMs
	if cursor < plan.morphMs then
		local span = plan.morphMs
		return "morph", if span <= 0 then 1 else cursor / span
	end
	cursor -= plan.morphMs
	if cursor < plan.holdMs then
		local span = plan.holdMs
		return "hold", if span <= 0 then 1 else cursor / span
	end
	cursor -= plan.holdMs
	if cursor < plan.returnMs then
		local span = plan.returnMs
		return "return", if span <= 0 then 1 else cursor / span
	end
	cursor -= plan.returnMs
	if cursor < plan.blinkMs then
		local span = plan.blinkMs
		return "blink", if span <= 0 then 1 else cursor / span
	end
	return "done", 1
end

-- Card tag is only on during the hold.
function GorePlan.tagOn(plan: Turn, ageMs: number): boolean
	local name = GorePlan.phase(plan, ageMs)
	return name == "hold"
end

function GorePlan.biteAt(plan: Turn): number
	return plan.squashMs + plan.morphMs + plan.holdMs * 0.7
end

-- Close sharply on contact, hold through hit-stop, then spring back.
function GorePlan.snap(plan: Turn, ageMs: number): number
	if not plan.prey then
		return 0
	end
	local dt = ageMs - GorePlan.biteAt(plan)
	local t = Gore.timeline
	local distance = math.max(-dt, dt - t.hitPauseMs, 0)
	return math.max(0, 1 - distance / t.snapMs)
end

-- Jaw opening in degrees. Cute is closed.
function GorePlan.jawDeg(plan: Turn, ageMs: number): number
	local name, alpha = GorePlan.phase(plan, ageMs)
	local open = if plan.prey then 64 else 48
	if name == "morph" then
		return open * alpha
	end
	if name == "hold" then
		return open * (1 - GorePlan.snap(plan, ageMs))
	end
	if name == "return" then
		return open * (1 - alpha)
	end
	return 0
end

-- Pupil scale. Blink flattens the eyes at the end of the return.
function GorePlan.pupil(plan: Turn, ageMs: number): number
	local name, alpha = GorePlan.phase(plan, ageMs)
	if name == "morph" then
		return 1 - 0.85 * alpha
	end
	if name == "hold" then
		return 0.15
	end
	if name == "return" then
		return 0.15 + 0.85 * alpha
	end
	if name == "blink" then
		return 0.08
	end
	return 1
end

-- Squash scale on Y during the anticipation beat.
function GorePlan.squash(plan: Turn, ageMs: number): number
	local name, alpha = GorePlan.phase(plan, ageMs)
	if name ~= "squash" then
		return 1
	end
	return 1 - 0.18 * math.sin(alpha * math.pi)
end

local IMPACT = { "GoreChomp", "GoreSquelch", "GoreBubbles" }
local TURN_CUES = { "TurnSting", "GoreChomp", "GoreBubbles" }

-- Pitch stays 5–8% off 1. The voice cap drops layers that would not fit.
function GorePlan.voices(kind: string, seed: number, cap: number, playing: number): { Voice }
	local g = Vfx.gore
	local cues = IMPACT
	if kind == "telegraph" then
		cues = { "RippleTelegraph" }
	elseif kind == "splash" then
		cues = { "RippleSplash" }
	elseif kind == "turn" then
		cues = TURN_CUES
	end
	local limit = math.floor(finite(cap, 0))
	local used = math.floor(finite(playing, 0))
	if limit < 0 then
		limit = 0
	end
	if used < 0 then
		used = 0
	end
	local room = limit - used
	if room < 0 then
		room = 0
	end
	local want = math.min(#cues, g.soundLayers, room)
	local list: { Voice } = {}
	for index = 1, want do
		local mag = lerp(seed, 50 + index, g.pitchMin, g.pitchMax)
		local sign = if hash(seed, 70 + index) % 2 == 0 then -1 else 1
		table.insert(list, {
			cue = cues[index],
			pitch = 1 + sign * mag,
			ms = lerp(seed, 80 + index, g.soundMsMin, g.soundMsMax),
		})
	end
	return list
end

-- Active ring index and how closed it is (1 = on the mark). Nil once the window ends.
function GorePlan.fendRing(elapsedSec: number): (number?, number)
	local g = Vfx.gore
	local elapsed = finite(elapsedSec, -1)
	if elapsed < 0 or elapsed >= g.fendWindowSec or g.fendRings < 1 then
		return nil, 0
	end
	local slice = g.fendWindowSec / g.fendRings
	local index = math.floor(elapsed / slice) + 1
	local close = (elapsed - (index - 1) * slice) / slice
	return index, close
end

-- Touch target. Never under 44 px.
function GorePlan.buttonPx(): number
	return Vfx.gore.fendButtonPx
end

-- The hint never eats taps.
function GorePlan.blocksInput(): boolean
	return false
end

function GorePlan.hint(): string
	return Strings.onboard.fend
end

-- Ledger sized to Vfx.gore.pool. Later checkouts reuse those ids.
function GorePlan.warm(): Ledger
	local cap: { [string]: number } = {}
	local made: { [string]: number } = {}
	local free: { [string]: number } = {}
	local busy: { [string]: number } = {}
	for kind, count in Vfx.gore.pool do
		cap[kind] = count
		made[kind] = count
		free[kind] = count
		busy[kind] = 0
	end
	return {
		cap = cap,
		made = made,
		free = free,
		busy = busy,
	}
end

export type MotorIn = {
	name: string,
	enabled: boolean,
	alive: boolean,
}

export type FlagIn = {
	requiresNeck: boolean,
	breakJointsOnDeath: boolean,
	platformStand: boolean,
	state: string,
}

export type MotorOut = {
	name: string,
	enabled: boolean,
	socket: boolean,
}

export type RagdollOut = {
	requiresNeck: boolean,
	breakJointsOnDeath: boolean,
	platformStand: boolean,
	state: string,
	motors: { MotorOut },
	savedRequiresNeck: boolean,
	savedBreakJointsOnDeath: boolean,
	savedPlatformStand: boolean,
	savedState: string,
}

-- R15 `Root` and R6 `RootJoint` stay driven. Limb motors are the ones that swap.
function GorePlan.isRootMotor(name: string): boolean
	return name == "Root" or name == "RootJoint"
end

-- 1 while the limb motor still holds, 0 once `blendMs` after the toss has elapsed.
function GorePlan.limbHold(ageMs: number, tossMs: number, blendMs: number): number
	local age = finite(ageMs, 0)
	local toss = finite(tossMs, 0)
	local blend = finite(blendMs, 0)
	if age < toss then
		return 1
	end
	if blend <= 0 then
		return 0
	end
	local t = (age - toss) / blend
	if t >= 1 then
		return 0
	end
	if t < 0 then
		return 1
	end
	return 1 - t
end

-- Flags go false before the socket swap. The root motor stays enabled. Dead parts are skipped.
function GorePlan.ragdoll(
	motors: { MotorIn },
	flags: FlagIn,
	ageMs: number,
	tossMs: number,
	blendMs: number
): RagdollOut
	local list: { MotorOut } = {}
	local hold = GorePlan.limbHold(ageMs, tossMs, blendMs)
	for _, motor in motors do
		if motor.alive then
			local root = GorePlan.isRootMotor(motor.name)
			local enabled = motor.enabled
			if not root and hold <= 0 then
				enabled = false
			end
			table.insert(list, {
				name = motor.name,
				enabled = enabled,
				socket = not root,
			})
		end
	end
	return {
		requiresNeck = false,
		breakJointsOnDeath = false,
		platformStand = true,
		state = "Physics",
		motors = list,
		savedRequiresNeck = flags.requiresNeck,
		savedBreakJointsOnDeath = flags.breakJointsOnDeath,
		savedPlatformStand = flags.platformStand,
		savedState = flags.state,
	}
end

-- Values to write back after the motors are on and the sockets are gone.
function GorePlan.restoreFlags(plan: RagdollOut): FlagIn
	return {
		requiresNeck = plan.savedRequiresNeck,
		breakJointsOnDeath = plan.savedBreakJointsOnDeath,
		platformStand = plan.savedPlatformStand,
		state = plan.savedState,
	}
end

-- Restore writes motors, then destroys sockets, then the saved humanoid flags.
function GorePlan.restoreOrder(): { string }
	return { "motors", "sockets", "flags" }
end

-- 1 at the toss, 0 by settleMs, so the body is at rest at 1.2 s.
function GorePlan.settleScale(ageMs: number, tossMs: number, settleMs: number): number
	local age = finite(ageMs, 0)
	local toss = finite(tossMs, 0)
	local settle = finite(settleMs, 0)
	if age < toss then
		return 1
	end
	if settle <= toss or age >= settle then
		return 0
	end
	local t = (age - toss) / (settle - toss)
	return (1 - t) * (1 - t)
end

-- Horizontal studs/s and upward studs/s for the current settle scale.
function GorePlan.impulse(scale: number): (number, number)
	local s = finite(scale, 0)
	if s < 0 then
		s = 0
	end
	if s > 1 then
		s = 1
	end
	return Gore.timeline.tossSpeed * s, Gore.timeline.tossLift * s
end

-- Splash-mark transparency. `fadeSec` after the telegraph the mark is gone.
function GorePlan.markTransparency(base: number, ageSec: number, fadeSec: number): number
	local start = finite(base, 0)
	if start < 0 then
		start = 0
	end
	if start > 1 then
		start = 1
	end
	local span = finite(fadeSec, 0)
	local fade = 1
	if span > 0 then
		fade = math.clamp(finite(ageSec, 0) / span, 0, 1)
	end
	return start + (1 - start) * fade
end

function GorePlan.isLocal(localUser: number, eventUser: number): boolean
	return localUser == eventUser
end

-- Eye lamps. Flashes off and reduced motion both stay dark.
function GorePlan.eyeLights(tier: string, motionReduced: boolean, flashesOff: boolean, shown: number): number
	return GorePlan.lightCount(tier, motionReduced or flashesOff, shown > 0.4, false)
end

function GorePlan.madeCount(ledger: Ledger): number
	local total = 0
	for _, count in ledger.made do
		total += count
	end
	return total
end

-- False when the warm-up already covers this checkout, including a recycle at the cap.
function GorePlan.checkout(ledger: Ledger, kind: string): boolean
	local cap = ledger.cap[kind]
	if cap == nil then
		return false
	end
	local free = ledger.free[kind] or 0
	local busy = ledger.busy[kind] or 0
	if free > 0 then
		ledger.free[kind] = free - 1
		ledger.busy[kind] = busy + 1
		return false
	end
	if busy > 0 then
		return false
	end
	ledger.made[kind] = (ledger.made[kind] or 0) + 1
	ledger.busy[kind] = busy + 1
	return true
end

return GorePlan
