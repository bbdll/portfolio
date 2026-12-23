--!strict

-- Deterministic skip. No Roblox physics: distance, zone, and perfects are a pure function
-- of the throw, the gear, the lake, and the server Random (GDD §2.3, §2.4).

local Meter = require(script.Parent.Meter)
local Pipeline = require(script.Parent.Parent.Config.Pipeline)

local params = Pipeline.Skip.params

export type ThrowInput = {
	power: number,
	angle: number,
	pQ: number,
	aQ: number,
}

export type StoneInput = {
	retention: number,
	luck: number,
	grip: number,
}

export type LauncherInput = {
	power: number,
	luck: number,
}

export type LakeInput = {
	length: number,
}

export type WeatherInput = {
	windMult: number?,
	jitter: boolean?,
}

export type BounceEvent = {
	tMs: number,
	distStuds: number,
	perfect: boolean,
}

export type SkipResult = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	reachFrac: number,
	landingStuds: number,
	zone: string,
	events: { BounceEvent },
	durationSec: number,
	rawStuds: number,
	creditedStuds: number,
}

local SkipSim = {}

local function roundHalfAway(n: number): number
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local function zoneOf(frac: number): string
	if frac >= params.zoneCuts.shore then
		return "Shore"
	end
	if frac >= params.zoneCuts.far then
		return "Far"
	end
	if frac >= params.zoneCuts.mid then
		return "Mid"
	end
	return "Near"
end

-- One throw. `rng` nil, or weather.jitter false, leaves the ±1% speed jitter off.
-- Bounce 1 is Perfect whenever both meters were Perfect, and that bounce does not draw.
-- `minSteps` is the onboarding floor (§2.9). It keeps the stone going through a Plunk and past
-- the stop speed until that many bounces exist. The Shore and the hard cap still stop it.
function SkipSim.simulate(
	throwState: ThrowInput,
	stone: StoneInput,
	launcher: LauncherInput,
	lake: LakeInput,
	weather: WeatherInput?,
	rng: Random?,
	minSteps: number?
): SkipResult
	local wind = 1
	local useJitter = rng ~= nil
	if weather ~= nil then
		if weather.windMult ~= nil then
			wind = weather.windMult
		end
		if weather.jitter ~= nil then
			useJitter = weather.jitter
		end
	end
	if rng == nil then
		useJitter = false
	end

	local powerFrac = throwState.power / 100
	local angleFactor = params.angleFactor.Bad
	if throwState.aQ >= params.qualityPerfect then
		angleFactor = params.angleFactor.Perfect
	elseif throwState.aQ >= params.qualityGood then
		angleFactor = params.angleFactor.Good
	end

	local plunk = Meter.angleZone(throwState.angle) == "Plunk"
	local overcharge = Meter.powerZone(throwState.power) == "Overcharge"
	local v0 = params.v0Studs * launcher.power * (params.powerMin + params.powerSpan * powerFrac) * wind
	local retention = stone.retention * angleFactor
	if overcharge then
		retention *= params.overchargeRetention
	end

	local shoreAt = params.shoreFrac * lake.length
	local floorSteps = if minSteps ~= nil and minSteps > 0 then minSteps else 0
	local v = v0
	local distance = 0
	local steps = 0
	local chain = 0
	local bestChain = 0
	local perfectSteps = 0
	local shore = false
	local events: { BounceEvent } = {}
	local chance = params.perfectChance

	while steps < params.bounceHardCap do
		steps += 1
		local holdShort = floorSteps > 0 and steps < floorSteps
		distance += 2 * v
		local hitShore = distance >= shoreAt

		local perfect = false
		if steps == 1 and throwState.pQ >= params.qualityPerfect and throwState.aQ >= params.qualityPerfect then
			perfect = true
		else
			local p = chance.base
				+ chance.angle * throwState.aQ
				+ chance.power * throwState.pQ
				+ stone.grip
				- chance.perBounce * (steps - 1)
			p = math.clamp(p, chance.min, chance.max)
			if rng ~= nil then
				perfect = rng:NextNumber(0, 1) < p
			end
		end
		if perfect then
			perfectSteps += 1
			chain += 1
			if chain > bestChain then
				bestChain = chain
			end
		else
			chain = 0
		end

		local tSec = params.flightBaseSec + params.flightPerBounceSec * steps
		events[steps] = {
			tMs = roundHalfAway(tSec * 1000),
			distStuds = roundHalfAway(distance),
			perfect = perfect,
		}

		if hitShore or (plunk and not holdShort) then
			shore = hitShore
			break
		end

		if useJitter and rng ~= nil then
			v = v * retention * (1 + rng:NextNumber(-params.jitter, params.jitter))
		else
			v *= retention
		end
		if (v < params.stopSpeed and not holdShort) or steps >= params.bounceHardCap then
			break
		end
	end

	local rawStuds = distance
	local credited = if shore then lake.length else rawStuds
	local reach = if lake.length > 0 then credited / lake.length else 0
	local duration = params.flightBaseSec + params.flightPerBounceSec * steps

	return {
		steps = steps,
		perfectSteps = perfectSteps,
		bestChain = bestChain,
		reachFrac = reach,
		landingStuds = roundHalfAway(credited),
		zone = zoneOf(reach),
		events = events,
		durationSec = duration,
		rawStuds = rawStuds,
		creditedStuds = credited,
	}
end

return SkipSim
