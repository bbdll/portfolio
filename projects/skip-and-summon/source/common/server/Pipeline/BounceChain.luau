--!strict

-- ThrowState to a ChainResult via SkipSim. Pads a Shore that arrives before the assist floor.

local Pipeline = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)
local SkipSim = require(game:GetService("ReplicatedStorage").Shared.Util.SkipSim)

local params = Pipeline.Skip.params

export type ThrowState = {
	power: number,
	angle: number,
	pQ: number,
	aQ: number,
}

export type StoneGear = SkipSim.StoneInput
export type LauncherGear = SkipSim.LauncherInput
export type LakeGear = SkipSim.LakeInput
export type WeatherGear = SkipSim.WeatherInput

export type ChainContext = {
	stone: StoneGear,
	launcher: LauncherGear,
	lake: LakeGear,
	weather: WeatherGear?,
	minBounces: number?,
}

export type ChainEvent = {
	tMs: number,
	distStuds: number,
	perfect: boolean,
}

export type ZoneName = "Near" | "Mid" | "Far" | "Shore"

export type ChainResult = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	reachFrac: number,
	landingStuds: number,
	zone: ZoneName,
	events: { ChainEvent },
	durationSec: number,
}

local BounceChain = {}

local function roundHalfAway(n: number): number
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local function asZone(name: string): ZoneName
	if name == "Mid" or name == "Far" or name == "Shore" then
		return name
	end
	return "Near"
end

local function padToFloor(result: ChainResult, minBounces: number?)
	if minBounces == nil or minBounces <= result.steps then
		return
	end
	local last = result.events[result.steps]
	local dist = if last ~= nil then last.distStuds else 0
	while result.steps < minBounces and result.steps < params.bounceHardCap do
		result.steps += 1
		local tSec = params.flightBaseSec + params.flightPerBounceSec * result.steps
		result.events[result.steps] = {
			tMs = roundHalfAway(tSec * 1000),
			distStuds = dist,
			perfect = false,
		}
	end
	result.durationSec = params.flightBaseSec + params.flightPerBounceSec * result.steps
end

-- `rng` drives perfects and, unless weather.jitter is false, the ±1% speed jitter.
function BounceChain.resolve(ctx: ChainContext, throwState: ThrowState, rng: Random?): ChainResult
	local minBounces = ctx.minBounces
	if minBounces ~= nil and minBounces <= 0 then
		minBounces = nil
	end
	local sim = SkipSim.simulate(throwState, ctx.stone, ctx.launcher, ctx.lake, ctx.weather, rng, minBounces)
	local events: { ChainEvent } = table.create(#sim.events)
	for index, event in sim.events do
		events[index] = {
			tMs = event.tMs,
			distStuds = event.distStuds,
			perfect = event.perfect,
		}
	end
	local chain: ChainResult = {
		steps = sim.steps,
		perfectSteps = sim.perfectSteps,
		bestChain = sim.bestChain,
		reachFrac = sim.reachFrac,
		landingStuds = sim.landingStuds,
		zone = asZone(sim.zone),
		events = events,
		durationSec = sim.durationSec,
	}
	padToFloor(chain, minBounces)
	return chain
end

return BounceChain
