--!strict

-- Meter position from the server token. Client and server share this so a tap has one quality.
-- Full cycle is a ping-pong (0 → max → 0). Phase comes from the token seed.

local Pipeline = require(script.Parent.Parent.Config.Pipeline)

local params = Pipeline.Skip.params

export type ZoneBand = {
	name: string,
	min: number,
	max: number,
	minInclusive: boolean?,
	maxInclusive: boolean?,
}

local POWER_ZONES: { ZoneBand } = {
	{ name = "Weak", min = params.powerZones.weak.min, max = params.powerZones.weak.max },
	{ name = "Good", min = params.powerZones.good.min, max = params.powerZones.good.max },
	{ name = "Perfect", min = params.powerZones.perfect.min, max = params.powerZones.perfect.max },
	{ name = "Overcharge", min = params.powerZones.overcharge.min, max = params.powerZones.overcharge.max },
}

-- Continuous partition of 0°..45°. Perfect is closed at 16° and 24°.
-- The bands beside it are open on that side, so 15.99° and 24.01° are Good and 24.5° is Good.
local function angleBand(name: string, min: number, max: number, minInclusive: boolean, maxInclusive: boolean): ZoneBand
	return {
		name = name,
		min = min,
		max = max,
		minInclusive = minInclusive,
		maxInclusive = maxInclusive,
	}
end

local perfect = params.angleZones.perfect
local lowGood = params.angleZones.good[1]
local lowBad = params.angleZones.bad[1]
local highBad = params.angleZones.bad[2]
local lowPlunk = params.angleZones.plunk[1]
local highPlunk = params.angleZones.plunk[2]

local ANGLE_ZONES: { ZoneBand } = {
	angleBand("Plunk", lowPlunk.min, lowBad.min, true, false),
	angleBand("Bad", lowBad.min, lowGood.min, true, false),
	angleBand("Good", lowGood.min, perfect.min, true, false),
	angleBand("Perfect", perfect.min, perfect.max, true, true),
	angleBand("Good", perfect.max, highBad.min, false, false),
	angleBand("Bad", highBad.min, highPlunk.min, true, false),
	angleBand("Plunk", highPlunk.min, highPlunk.max, true, true),
}

local Meter = {}

-- Unit phase in [0, 1). Salt 1 is the power bar and salt 2 is the angle needle, from one seed.
local function phase(seed: number, salt: number): number
	local mixed = (math.floor(seed) * 17 + salt * 4099) % 10000
	return mixed / 10000
end

-- 0 at the start of the cycle, 1 at the half-cycle, 0 at the end.
local function triangle(unit: number): number
	local x = unit % 1
	if x < 0 then
		x += 1
	end
	if x < 0.5 then
		return x * 2
	end
	return (1 - x) * 2
end

-- Power in 0–100. `periodSec` already includes launcher steadiness.
function Meter.power(seed: number, periodSec: number, tMs: number): number
	local unit = (tMs / 1000) / periodSec + phase(seed, 1)
	return triangle(unit) * 100
end

-- Angle in 0–45 degrees. `periodSec` already includes launcher steadiness.
function Meter.angle(seed: number, periodSec: number, tMs: number): number
	local unit = (tMs / 1000) / periodSec + phase(seed, 2)
	return triangle(unit) * params.angleRange
end

local function contains(value: number, zone: ZoneBand): boolean
	local minInclusive = if zone.minInclusive == nil then true else zone.minInclusive
	local maxInclusive = if zone.maxInclusive == nil then true else zone.maxInclusive
	local aboveMin = if minInclusive then value >= zone.min else value > zone.min
	local belowMax = if maxInclusive then value <= zone.max else value < zone.max
	return aboveMin and belowMax
end

-- Continuous bands. Inclusive ends default to closed when a band omits the flags.
function Meter.zoneOf(value: number, zones: { ZoneBand }): string
	for _, zone in zones do
		if contains(value, zone) then
			return zone.name
		end
	end
	error("meter value outside zones")
end

-- Power zones are the integer bands. 75 through 94 is the 20-unit Perfect window.
function Meter.powerZone(value: number): string
	return Meter.zoneOf(math.floor(value + 1e-9), POWER_ZONES)
end

-- Angle bands partition 0°..45°. Perfect is the closed interval 16°..24°.
-- 15.99° and 24.01° are Good. 24.5° is Good. zoneOf on angleZones uses the same cuts.
function Meter.angleZone(value: number): string
	if value < 0 or value > params.angleRange then
		error("meter value outside zones")
	end
	return Meter.zoneOf(value, ANGLE_ZONES)
end

local function powerQuality(zone: string): number
	if zone == "Perfect" then
		return params.qualityPerfect
	end
	if zone == "Good" then
		return params.qualityGood
	end
	return params.qualityMiss
end

local function angleQuality(zone: string): number
	if zone == "Perfect" then
		return params.qualityPerfect
	end
	if zone == "Good" then
		return params.qualityGood
	end
	return params.qualityMiss
end

-- pQ, aQ, power zone, angle zone. Auto-lock never counts as Perfect (GDD §2.2).
function Meter.qualities(power: number, angle: number, autoLock: boolean): (number, number, string, string)
	local powerName = Meter.powerZone(power)
	local angleName = Meter.angleZone(angle)
	local pQ = powerQuality(powerName)
	local aQ = angleQuality(angleName)
	if autoLock then
		if pQ >= params.qualityPerfect then
			pQ = params.qualityGood
		end
		if aQ >= params.qualityPerfect then
			aQ = params.qualityGood
		end
	end
	return pQ, aQ, powerName, angleName
end

Meter.powerZones = POWER_ZONES
Meter.angleZones = ANGLE_ZONES

return Meter
