--!strict

-- Paid Details rows. The reference throw is Good/Good at P = 0.60 and angleFactor 0.97.
-- A second quality uses the player's last completed throw. Both lists come from Roll.outcomeOdds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Roll = require(ReplicatedStorage.Shared.Util.Roll)
local SkipSim = require(ReplicatedStorage.Shared.Util.SkipSim)

type OutcomeRow = Roll.OutcomeRow

export type ChainOdds = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	zone: string,
}

export type StoneOdds = {
	retention: number,
	luck: number,
	grip: number,
}

export type LauncherOdds = {
	power: number,
	luck: number,
}

export type LakeOdds = {
	length: number,
}

local REFERENCE_POWER = 60
local REFERENCE_ANGLE = 12
local REFERENCE_PQ = 0.5
local REFERENCE_AQ = 0.5

local QuoteOdds = {
	referencePower = REFERENCE_POWER,
	referenceAngle = REFERENCE_ANGLE,
	referencePQ = REFERENCE_PQ,
	referenceAQ = REFERENCE_AQ,
}

-- Good/Good. Power 60 is P = 0.60. aQ 0.5 is angleFactor 0.97. Jitter stays off.
function QuoteOdds.referenceChain(
	stone: StoneOdds,
	launcher: LauncherOdds,
	lake: LakeOdds,
	windMult: number?
): ChainOdds
	local wind = windMult
	if wind == nil or wind ~= wind or wind <= 0 or wind == math.huge then
		wind = 1
	end
	local sim = SkipSim.simulate({
		power = REFERENCE_POWER,
		angle = REFERENCE_ANGLE,
		pQ = REFERENCE_PQ,
		aQ = REFERENCE_AQ,
	}, {
		retention = stone.retention,
		luck = stone.luck,
		grip = stone.grip,
	}, {
		power = launcher.power,
		luck = launcher.luck,
	}, {
		length = lake.length,
	}, {
		windMult = wind,
		jitter = false,
	}, nil)
	return {
		steps = sim.steps,
		perfectSteps = sim.perfectSteps,
		bestChain = sim.bestChain,
		zone = sim.zone,
	}
end

-- One quality's final outcomes. The probabilities are the roll path and sum to 1.
function QuoteOdds.rows(
	chain: ChainOdds,
	luck: number,
	lakeId: number,
	rain: boolean,
	surgingId: number?,
	eventId: number?,
	shinyMult: number,
	hugeMult: number,
	mutationMult: number?,
	nightMutationChance: number?,
	night: boolean?,
	secretPity: boolean?
): { OutcomeRow }
	return Roll.outcomeOdds({
		luck = luck,
		lakeId = lakeId,
		chain = chain.bestChain,
		rain = rain,
		surgingId = surgingId,
		eventId = eventId,
		shinyMult = shinyMult,
		hugeMult = hugeMult,
		mutationMult = mutationMult,
		nightMutationChance = nightMutationChance,
		night = night,
		secretPity = secretPity,
	})
end

function QuoteOdds.sum(rows: { OutcomeRow }): number
	local total = 0
	for _, row in rows do
		total += row.probability
	end
	return total
end

return QuoteOdds
