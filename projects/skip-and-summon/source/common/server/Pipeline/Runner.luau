--!strict

-- Runs the pipeline named in Config/Pipeline: Throw → Chain → Roll → Reward (GDD §2.8).

local PipelineConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)
local Luck = require(game:GetService("ReplicatedStorage").Shared.Util.Luck)
local Assist = require(script.Parent.Assist)
local BounceChain = require(script.Parent.BounceChain)
local CatchToAquarium = require(script.Parent.CatchToAquarium)
local LuckRoll = require(script.Parent.LuckRoll)
local MeterThrow = require(script.Parent.MeterThrow)

export type RunContext = {
	meter: MeterThrow.Context,
	intent: MeterThrow.Intent,
	stone: BounceChain.StoneGear & { luck: number },
	launcher: BounceChain.LauncherGear & { luck: number },
	lake: BounceChain.LakeGear & { id: number, luckCap: number },
	weather: BounceChain.WeatherGear?,
	rain: boolean,
	shinyMult: number,
	hugeMult: number,
	mutationMult: number?,
	nightMutationChance: number?,
	night: boolean?,
	secretPity: boolean?,
	surgingId: number?,
	eventId: number?,
	boosts: Luck.BoostInput?,
	catch: CatchToAquarium.CatchContext,
	rng: Random,
}

export type PipelineResult = {
	throwState: MeterThrow.ThrowState,
	chain: BounceChain.ChainResult,
	roll: LuckRoll.RollResult,
	catchInfo: CatchToAquarium.CatchInfo,
}

type Spec = {
	throw: string,
	chain: string,
	roll: string,
	reward: string,
}

-- any: each stage's resolve has its own argument list. Config names index this table.
local stages: { [string]: any } = {
	MeterThrow = MeterThrow,
	BounceChain = BounceChain,
	LuckRoll = LuckRoll,
	CatchToAquarium = CatchToAquarium,
}

local defaults: { [string]: any } = {
	MeterThrow = MeterThrow,
	BounceChain = BounceChain,
	LuckRoll = LuckRoll,
	CatchToAquarium = CatchToAquarium,
}

local Runner = {}

-- Swaps the module a config stage name runs. Nil removes it. reset puts the built-in back.
function Runner.install(name: string, stage: any?)
	stages[name] = stage
end

function Runner.reset(name: string)
	stages[name] = defaults[name]
end

-- `player` is unused. The service owns profile locks; this function only computes and writes `ctx.catch.data`.
function Runner.run(_player: unknown, pipelineId: string, ctx: RunContext): PipelineResult?
	if pipelineId ~= "Skip" then
		return nil
	end
	local spec: Spec = PipelineConfig.Skip
	local throwStage = stages[spec.throw]
	local chainStage = stages[spec.chain]
	local rollStage = stages[spec.roll]
	local rewardStage = stages[spec.reward]
	if throwStage == nil or chainStage == nil or rollStage == nil or rewardStage == nil then
		return nil
	end

	local throwState = throwStage.resolve(ctx.meter, ctx.intent)
	if throwState == nil then
		return nil
	end

	local assist = Assist.forIndex(ctx.catch.throwIndex)
	local minBounces = if assist ~= nil then assist.minBounces else nil
	local chain = chainStage.resolve({
		stone = ctx.stone,
		launcher = ctx.launcher,
		lake = ctx.lake,
		weather = ctx.weather,
		minBounces = minBounces,
	}, throwState, ctx.rng)

	local forceCreatureId = if assist ~= nil then assist.creatureId else nil
	local forceSlowMo = assist ~= nil and assist.slowMo == true
	local roll = rollStage.resolve({
		stoneLuck = ctx.stone.luck,
		launcherLuck = ctx.launcher.luck,
		luckCap = ctx.lake.luckCap,
		boosts = ctx.boosts,
		lakeId = ctx.lake.id,
		surgingId = ctx.surgingId,
		eventId = ctx.eventId,
		rain = ctx.rain,
		shinyMult = ctx.shinyMult,
		hugeMult = ctx.hugeMult,
		mutationMult = ctx.mutationMult,
		nightMutationChance = ctx.nightMutationChance,
		night = ctx.night,
		secretPity = ctx.secretPity,
		forceCreatureId = forceCreatureId,
		forceSlowMo = forceSlowMo,
	}, chain, ctx.rng)

	ctx.catch.chain = {
		steps = chain.steps,
		bestChain = chain.bestChain,
	}
	ctx.catch.rng = ctx.rng
	local catchInfo = rewardStage.resolve(ctx.catch, roll)
	if catchInfo == nil then
		return nil
	end
	return {
		throwState = throwState,
		chain = chain,
		roll = roll,
		catchInfo = catchInfo,
	}
end

return Runner
