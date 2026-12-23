--!strict

-- Kling motion budgets (spec §5.1). Pure numbers so Lune can check caps, timing, and colour.
-- The video is only a timing reference. Rendering stays chunky neon parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)

local KlingPlan = {}

export type Shock = {
	rings: number,
	sparks: number,
	lifeSec: number,
	scaleStart: number,
	scaleEnd: number,
	thinEnd: number,
	color: string,
	thinColor: string,
	fadeStart: number,
}

export type Circle = {
	parts: number,
	lights: number,
	flareSec: number,
	spinDeg: number,
	fadeSec: number,
	color: string,
	beams: boolean,
	trails: boolean,
}

export type Column = {
	segments: number,
	particles: number,
	beams: boolean,
	trails: boolean,
}

export type Clash = {
	flashMs: number,
	lineMs: number,
	opacity: number,
	lines: number,
	color: string,
}

export type Goo = {
	count: number,
	lifeSec: number,
	core: string,
	highlight: string,
	gravity: number,
	neon: number,
}

export type Stack = {
	gore: number,
	total: number,
	lights: number,
	water: number,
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
	local n = math.floor(math.abs(finite(seed, 1))) % 1000003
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

local function lerp(seed: number, salt: number, min: number, max: number): number
	return min + unit(seed, salt) * (max - min)
end

local function clip(want: number, room: number): number
	if want < 0 or room < 0 then
		return 0
	end
	if want > room then
		return room
	end
	return want
end

-- 1 for the local player, 0.5 nearby, 0 past the cull distance.
function KlingPlan.audienceScale(audience: string, distance: number): number
	if audience ~= "other" then
		return 1
	end
	if finite(distance, 0) > Vfx.kling.cullStuds then
		return 0
	end
	return Vfx.kling.otherScale
end

-- Half counts floor. A lone part inside the cull radius still shows. Past the cull, nothing.
function KlingPlan.applyScale(count: number, scale: number): number
	local n = math.floor(finite(count, 0))
	local s = finite(scale, 0)
	if n <= 0 or s <= 0 then
		return 0
	end
	if s >= 1 then
		return n
	end
	local scaled = math.floor(n * s)
	if n == 1 then
		return 1
	end
	if scaled < 1 then
		return 1
	end
	return scaled
end

-- Local effects take the budget first. Whatever remains can go to other players.
function KlingPlan.grant(localWant: number, otherWant: number, cap: number): (number, number)
	local limit = math.max(0, math.floor(finite(cap, 0)))
	local mine = clip(math.floor(finite(localWant, 0)), limit)
	local theirs = clip(math.floor(finite(otherWant, 0)), limit - mine)
	return mine, theirs
end

-- 0 until the last half of the life, then 1 at the end. The ring stays solid, then fades.
function KlingPlan.ringFade(ageFrac: number): number
	local u = finite(ageFrac, 0)
	local start = Vfx.kling.ringFadeStart
	if u <= start then
		return 0
	end
	if start >= 1 then
		return 1
	end
	return math.clamp((u - start) / (1 - start), 0, 1)
end

-- Golden shockwave for one water bounce. Perfect adds the thin ring and the sparkle.
function KlingPlan.shock(
	tier: string,
	perfect: boolean,
	reducedFlashes: boolean,
	audience: string,
	distance: number,
	seed: number
): Shock
	local k = Vfx.kling
	local scale = KlingPlan.audienceScale(audience, distance)
	local rings = 1
	if perfect then
		rings = k.perfectRings
	end
	local sparks = 0
	if perfect and not reducedFlashes then
		sparks = if tier == "low" then k.sparksLow else k.sparksFull
	end
	return {
		rings = KlingPlan.applyScale(rings, scale),
		sparks = KlingPlan.applyScale(sparks, scale),
		lifeSec = lerp(seed, 3, k.ringLifeMin, k.ringLifeMax),
		scaleStart = k.ringScaleStart,
		scaleEnd = k.ringScaleEnd,
		thinEnd = k.ringThinEnd,
		color = k.ringColor,
		thinColor = k.ringThinColor,
		fadeStart = k.ringFadeStart,
	}
end

-- Pebble, Mistwood, Glacier, or Blood Moon magenta.
function KlingPlan.lakeColor(lakeId: number, bloodMoon: boolean): string
	if bloodMoon then
		return Vfx.kling.blood
	end
	local hex = Vfx.kling.lakes[math.floor(finite(lakeId, 1))]
	if hex == nil then
		return Vfx.kling.lakes[1]
	end
	return hex
end

-- Two pooled parts on full, one on low. One light, and none when flashes are reduced.
function KlingPlan.circle(
	tier: string,
	lakeId: number,
	bloodMoon: boolean,
	reducedFlashes: boolean,
	seed: number
): Circle
	local k = Vfx.kling
	local low = tier == "low"
	local lights = 0
	if not low and not reducedFlashes then
		lights = k.circleLights
	end
	return {
		parts = if low then k.circlePartsLow else k.circlePartsFull,
		lights = lights,
		flareSec = k.flareSec,
		spinDeg = lerp(seed, 4, k.spinDegMin, k.spinDegMax),
		fadeSec = k.fadeAfterRiseSec,
		color = KlingPlan.lakeColor(lakeId, bloodMoon),
		beams = false,
		trails = false,
	}
end

-- Flares in, holds until the rise, then fades. 0 means the ring is gone.
function KlingPlan.circleAlpha(ageSec: number, riseSec: number, flareSec: number, fadeSec: number): number
	local age = finite(ageSec, 0)
	local flare = finite(flareSec, 0)
	local rise = finite(riseSec, 0)
	local fade = finite(fadeSec, 0)
	if age <= 0 then
		return 0
	end
	if flare > 0 and age < flare then
		return age / flare
	end
	if age < rise then
		return 1
	end
	if fade <= 0 then
		return 0
	end
	local t = age - rise
	if t >= fade then
		return 0
	end
	return 1 - t / fade
end

-- Spiralling column that rides the existing rise. Skip clears it. Low drops beams and trails.
function KlingPlan.column(tier: string, skipped: boolean, audience: string, distance: number): Column
	local k = Vfx.kling
	local low = tier == "low"
	if skipped then
		return {
			segments = 0,
			particles = 0,
			beams = false,
			trails = false,
		}
	end
	local scale = KlingPlan.audienceScale(audience, distance)
	local segments = if low then k.segmentsLow else k.segmentsFull
	local particles = if low then k.columnLow else k.columnFull
	return {
		segments = KlingPlan.applyScale(segments, scale),
		particles = KlingPlan.applyScale(particles, scale),
		beams = not low,
		trails = not low,
	}
end

-- 6–10 degrees, halved under reduced motion, zero when the rise is skipped.
function KlingPlan.tiltPeak(seed: number, reducedMotion: boolean, skipped: boolean): number
	if skipped then
		return 0
	end
	local deg = lerp(seed, 8, Vfx.kling.tiltDegMin, Vfx.kling.tiltDegMax)
	if reducedMotion then
		return deg * 0.5
	end
	return deg
end

-- Quad Out up to the peak across tiltSec, then it holds. Skip passes a zero peak.
function KlingPlan.tiltAt(ageSec: number, peak: number, riseSec: number): number
	local height = finite(peak, 0)
	local span = finite(riseSec, 0)
	local age = finite(ageSec, 0)
	if height <= 0 or span <= 0 or age <= 0 then
		return 0
	end
	if age >= span then
		return height
	end
	local u = age / span
	local eased = 1 - (1 - u) * (1 - u)
	return height * eased
end

-- 0 at the telegraph start, 1 once the eyes have opened.
function KlingPlan.eyeOpen(ageSec: number): number
	local span = Vfx.kling.eyeOpenSec
	local age = finite(ageSec, 0)
	if span <= 0 or age <= 0 then
		return 0
	end
	if age >= span then
		return 1
	end
	return age / span
end

-- Impact flash and the radial lines. Reduced flashes turns both off.
function KlingPlan.clash(seed: number, reducedFlashes: boolean): Clash
	local k = Vfx.kling
	if reducedFlashes then
		return {
			flashMs = 0,
			lineMs = 0,
			opacity = 0,
			lines = 0,
			color = k.flashColor,
		}
	end
	return {
		flashMs = lerp(seed, 9, k.flashMinMs, k.flashMaxMs),
		lineMs = lerp(seed, 10, k.lineMinMs, k.lineMaxMs),
		opacity = k.lineOpacity,
		lines = k.lineCount,
		color = k.flashColor,
	}
end

-- Purple arcs, or teal bubbles in Mild. Count is clipped to the gore cap and the live cap.
function KlingPlan.goo(
	tier: string,
	mild: boolean,
	audience: string,
	distance: number,
	goreAlive: number,
	worldAlive: number,
	seed: number
): Goo
	local k = Vfx.kling
	local g = Vfx.gore
	local scale = if audience == "local" then KlingPlan.audienceScale(audience, distance) else 0
	local want = if tier == "low" then k.gooLow else k.gooFull
	want = KlingPlan.applyScale(want, scale)
	local goreRoom = g.particleCap - math.floor(finite(goreAlive, 0))
	local worldRoom = Vfx.liveCap - math.floor(finite(worldAlive, 0))
	local count = clip(want, math.min(goreRoom, worldRoom))
	local life = lerp(seed, 12, g.ichorLifeMin, k.gooLifeMax)
	if life > k.gooLifeMax then
		life = k.gooLifeMax
	end
	if mild then
		return {
			count = count,
			lifeSec = life,
			core = g.mild,
			highlight = g.mild,
			gravity = k.mildGravity,
			neon = k.mildNeon,
		}
	end
	return {
		count = count,
		lifeSec = life,
		core = k.gooCore,
		highlight = k.gooHighlight,
		gravity = k.gooGravity,
		neon = k.gooNeon,
	}
end

-- Summon column plus a true-form snap and a grab, clipped to 60 gore and 150 total.
function KlingPlan.overlap(tier: string, reducedFlashes: boolean, mild: boolean): Stack
	local column = KlingPlan.column(tier, false, "local", 0)
	local water = column.particles
	local snap = KlingPlan.goo(tier, mild, "local", 0, 0, water, 1)
	local grab = KlingPlan.goo(tier, mild, "local", 0, snap.count, water + snap.count, 2)
	local gore = snap.count + grab.count
	if gore > Vfx.gore.particleCap then
		gore = Vfx.gore.particleCap
	end
	local total = gore + water
	if total > Vfx.liveCap then
		water = math.max(0, Vfx.liveCap - gore)
		total = gore + water
	end
	local lights = 0
	if tier ~= "low" and not reducedFlashes then
		local burst = if gore > 0 then 1 else 0
		lights = math.min(Vfx.kling.circleLights + burst, Vfx.gore.lightCap)
	end
	return {
		gore = gore,
		total = total,
		lights = lights,
		water = water,
	}
end

-- Every swatch the effects paint. Tests reject a red-dominant channel.
function KlingPlan.swatches(mild: boolean): { string }
	local k = Vfx.kling
	local list = {
		k.ringColor,
		k.ringThinColor,
		k.lakes[1],
		k.lakes[2],
		k.lakes[3],
		k.blood,
		k.eyeColor,
		k.flashColor,
		k.gooCore,
		k.gooHighlight,
	}
	if mild then
		table.insert(list, Vfx.gore.mild)
	end
	return list
end

-- Ledger sized to Vfx.kling.pool. Later checkouts reuse those ids.
function KlingPlan.warm(): Ledger
	local cap: { [string]: number } = {}
	local made: { [string]: number } = {}
	local free: { [string]: number } = {}
	local busy: { [string]: number } = {}
	for kind, count in Vfx.kling.pool do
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

function KlingPlan.madeCount(ledger: Ledger): number
	local total = 0
	for _, count in ledger.made do
		total += count
	end
	return total
end

-- False when the warm-up already covers this checkout, including a recycle at the cap.
function KlingPlan.checkout(ledger: Ledger, kind: string): boolean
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

return KlingPlan
