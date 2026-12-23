--!strict

-- Creature rate, tank rate, offline claim, sell value, and base "1 in X" (GDD §3.4, §3.5, §4.2, §4.3).

local Aquarium = require(script.Parent.Parent.Config.Aquarium)
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Lakes = require(script.Parent.Parent.Config.Lakes)
local Mutations = require(script.Parent.Parent.Config.Mutations)
local Rarities = require(script.Parent.Parent.Config.Rarities)
local Roll = require(script.Parent.Roll)
local Variants = require(script.Parent.Parent.Config.Variants)

export type IncomeRec = {
	id: number,
	m: { number },
	s: boolean,
	h: boolean,
	lake: number,
}

export type AquariumQuery = {
	placed: { IncomeRec },
	filter: number,
}

export type IncomeOpts = {
	coinsPass: boolean?,
	eventIncomeMult: number?,
}

local Income = {}

local function roundHalfAway(n: number): number
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

-- ownRate. Excludes the filter, the 2× Coins pass, and eventIncomeMult.
function Income.creatureIncome(rec: IncomeRec): number
	local def = Creatures.byId[rec.id]
	local tier = Rarities.byTier[def.tier]
	local lake = Lakes.byId[rec.lake]
	local mutation = 1
	for _, mutationId in rec.m do
		local mut = Mutations.byId[mutationId]
		mutation *= mut.mult
	end
	local shiny = if rec.s then Variants.shiny.incomeMult else 1
	local huge = if rec.h then Variants.huge.incomeMult else 1
	-- Night-only species pay a premium for the short window they can be caught in.
	local night = if def.night then Creatures.nightIncomeMult else 1
	return tier.income * lake.incomeMult * mutation * shiny * huge * night
end

-- Σ ownRate × (1 + 0.10 × filter) × (2× Coins ? 2 : 1) × eventIncomeMult.
function Income.aquariumIncome(data: AquariumQuery, opts: IncomeOpts?): number
	local sum = 0
	for _, rec in data.placed do
		sum += Income.creatureIncome(rec)
	end
	local filterMult = 1 + Aquarium.filter.incomePerLevel * data.filter
	local coins = if opts ~= nil and opts.coinsPass then 2 else 1
	local eventMult = if opts ~= nil and opts.eventIncomeMult ~= nil then opts.eventIncomeMult else 1
	return sum * filterMult * coins * eventMult
end

-- 30% of the logout rate, paid once per away interval, after the 60s minimum. `capSec` is the logout cap.
function Income.offlineEarned(incomePerSec: number, awaySec: number, capSec: number): number
	if awaySec < Aquarium.offlineMinAwaySec then
		return 0
	end
	local credited = math.min(awaySec, capSec)
	-- 0.30 is not a binary integer. The epsilon keeps an exact coin total on the floor.
	return math.floor(incomePerSec * credited * Aquarium.offlineRate + 1e-6)
end

-- 30 × ownRate.
function Income.sellValue(rec: IncomeRec): number
	return Aquarium.sellSeconds * Income.creatureIncome(rec)
end

-- P(exact outcome) at L = 1, C = 0, non-Shore. `eventId` prices an event pool; nil is the ordinary pool.
function Income.baseProbability(rec: IncomeRec, eventId: number?): number
	return Roll.outcomeProbability({
		luck = 1,
		lakeId = rec.lake,
		creatureId = rec.id,
		muts = rec.m,
		shiny = rec.s,
		huge = rec.h,
		chain = 0,
		rain = false,
		surgingId = nil,
		eventId = eventId,
		shinyMult = 1,
		hugeMult = 1,
	})
end

-- Nearest integer to 1/P, half away from zero. Event catches pass their originating event.
function Income.oneInX(rec: IncomeRec, eventId: number?): number
	local probability = Income.baseProbability(rec, eventId)
	if probability <= 0 then
		return 0
	end
	return roundHalfAway(1 / probability)
end

return Income
