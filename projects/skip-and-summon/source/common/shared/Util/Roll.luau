--!strict

-- Weighted picks walk a fixed array. Mutations use the bounded second draw (GDD §2.7, §3.4, §3.5).

local Creatures = require(script.Parent.Parent.Config.Creatures)
local Events = require(script.Parent.Parent.Config.Events)
local Luck = require(script.Parent.Luck)
local Mutations = require(script.Parent.Parent.Config.Mutations)
local Night = require(script.Parent.Parent.Config.Night)
local Rarities = require(script.Parent.Parent.Config.Rarities)
local Variants = require(script.Parent.Parent.Config.Variants)
local World = require(script.Parent.Parent.Config.World)

local bloodMoon = Events.byId[1]
local frostival = Events.byId[3]

local Roll = {}

-- Only completed, unforced night throws in a lake with a night Secret count.
function Roll.nextSecretMisses(misses: number, lakeId: number, night: boolean, id: number): number
	local pool = Creatures.nightPoolByLakeTier[lakeId]
	if not pool or not pool.Secret then
		return misses
	end
	if table.find(pool.Secret, id) then
		return 0
	end
	return if night then math.min(Night.secretMisses, misses + 1) else misses
end

-- Configured event id → that event's mutation. Golden Tide and any event without one resolve to nil.
local function eventMutation(eventId: number?): number?
	if eventId == bloodMoon.id then
		return bloodMoon.mutationId
	end
	if eventId == frostival.id then
		return frostival.mutationId
	end
	return nil
end

-- Night multiplier for the slot-1 chance: finite and at least 1, else 1.
local function boostOf(value: number?): number
	if type(value) ~= "number" or value ~= value or value < 1 or value == math.huge then
		return 1
	end
	return value
end

-- Night (Tidebell) occupancy, clamped to Mutations.nightChanceCap. 0 when off.
local function nightOccupancy(value: number?): number
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return 0
	end
	return math.min(value, Mutations.nightChanceCap)
end

-- The event-slot mutation and its occupancy chance. A weekend event mutation wins over the night one.
local function activeSlot(eventId: number?, nightChance: number?): (number?, number)
	local id = eventMutation(eventId)
	if id ~= nil then
		return id, Mutations.eventChance
	end
	local p = nightOccupancy(nightChance)
	if p > 0 then
		return Mutations.nightMutationId, p
	end
	return nil, 0
end

local function walk(rng: Random, weights: { number }, ids: { number }?): number
	local total = 0
	for _, weight in weights do
		total += weight
	end
	if total <= 0 then
		error("weighted pick has no weight")
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for index, weight in weights do
		acc += weight
		if roll < acc then
			if ids ~= nil then
				return ids[index]
			end
			return index
		end
	end
	if ids ~= nil then
		return ids[#ids]
	end
	return #weights
end

-- Index into the odds array (rarity list order).
function Roll.pickTier(odds: { number }, rng: Random): number
	return walk(rng, odds, nil)
end

-- Throw lake, then Surging ×3, then night species at phase weight, then Blood Moon entries
-- at ×0.5. Quote and pick share this list. `eventId` is the configured event. Only Blood Moon's
-- resolved mutation adds event creatures. `night` true raises the weight of the lake's night species.
local function creatureWeights(
	lakeId: number,
	tier: string,
	surgingId: number?,
	eventId: number?,
	night: boolean?,
	secretPity: boolean?
): ({ number }, { number })
	local weights: { number } = {}
	local ids: { number } = {}
	local lakePool = Creatures.poolByLakeTier[lakeId]
	local tierPool = if lakePool ~= nil then lakePool[tier] else nil
	if tierPool ~= nil then
		for _, creatureId in tierPool do
			table.insert(ids, creatureId)
			local weight = if creatureId == surgingId then World.surgingWeight else 1
			table.insert(weights, weight)
		end
	end
	local nightWeight = if night == true then 1 else Night.daySpeciesWeight
	if night and secretPity and tier == "Secret" then
		nightWeight = Night.secretWeight
	end
	if nightWeight > 0 then
		local nightLake = Creatures.nightPoolByLakeTier[lakeId]
		local nightTier = if nightLake ~= nil then nightLake[tier] else nil
		if nightTier ~= nil then
			for _, creatureId in nightTier do
				table.insert(ids, creatureId)
				table.insert(weights, nightWeight)
			end
		end
	end
	local mutationId = eventMutation(eventId)
	if mutationId == bloodMoon.mutationId then
		for _, creatureId in bloodMoon.creatures do
			local def = Creatures.byId[creatureId]
			if def.tier == tier then
				table.insert(ids, creatureId)
				local weight = bloodMoon.creatureWeight
				if creatureId == surgingId then
					weight *= World.surgingWeight
				end
				table.insert(weights, weight)
			end
		end
	end
	return weights, ids
end

-- Equal weights inside the tier, except the Surging id at ×3. `eventId` is the configured event.
-- `night` true raises the weight of the lake's night species in the tier pool.
function Roll.pickCreature(
	lakeId: number,
	tier: string,
	surgingId: number?,
	rng: Random,
	eventId: number?,
	night: boolean?,
	secretPity: boolean?
): number
	local weights, ids = creatureWeights(lakeId, tier, surgingId, eventId, night, secretPity)
	return walk(rng, weights, ids)
end

local function ordinaryWeights(skipId: number?): ({ number }, { number })
	local weights: { number } = {}
	local ids: { number } = {}
	for _, def in Mutations.ordinary do
		if def.id ~= skipId then
			table.insert(weights, def.share)
			table.insert(ids, def.id)
		end
	end
	return weights, ids
end

-- Slot-1 fill chance after chain and rain, capped at 35%. A night event's mutationMult scales the
-- chance and the cap together (cap ceiling Mutations.slot1BoostCap).
function Roll.mutationChance(chain: number, rain: boolean, mult: number?): number
	local rainMult = if rain then Mutations.rainMult else 1
	local boost = boostOf(mult)
	local chance = Mutations.slot1Base * (1 + Mutations.slot1PerChain * chain) * rainMult * boost
	local cap = math.min(Mutations.slot1Cap * boost, Mutations.slot1BoostCap)
	return math.min(cap, chance)
end

-- Mutation ids in slot order. A resolved event mutation nil skips the occupancy roll.
-- nightChance: Tidebell occupancy while it is night (nil or 0 by day).
function Roll.rollMutations(chance: number, rng: Random, eventId: number?, nightChance: number?): { number }
	local mutationId, occupancy = activeSlot(eventId, nightChance)
	if mutationId ~= nil then
		if rng:NextNumber(0, 1) < occupancy then
			local slotRoll = rng:NextNumber(0, Mutations.eventSlot1Weight + Mutations.eventSlot2Weight)
			local onSlot1 = slotRoll < Mutations.eventSlot1Weight
			if onSlot1 then
				local muts = { mutationId }
				if rng:NextNumber(0, 1) < Mutations.slot2Chance then
					local weights, ids = ordinaryWeights(nil)
					table.insert(muts, walk(rng, weights, ids))
				end
				return muts
			end
			local weights, ids = ordinaryWeights(nil)
			return { walk(rng, weights, ids), mutationId }
		end
	end

	if rng:NextNumber(0, 1) >= chance then
		return {}
	end
	local firstWeights, firstIds = ordinaryWeights(nil)
	local first = walk(rng, firstWeights, firstIds)
	local muts = { first }
	if rng:NextNumber(0, 1) < Mutations.slot2Chance then
		local secondWeights, secondIds = ordinaryWeights(first)
		if #secondIds > 0 then
			table.insert(muts, walk(rng, secondWeights, secondIds))
		end
	end
	return muts
end

export type VariantMods = {
	shinyMult: number,
	hugeMult: number,
}

-- Independent Shiny and Huge rolls. Multipliers stack (Shore × Fog, Sunshower).
function Roll.rollVariants(mods: VariantMods, rng: Random): (boolean, boolean)
	local shinyP = math.min(1, mods.shinyMult / Variants.shiny.oneIn)
	local hugeP = math.min(1, mods.hugeMult / Variants.huge.oneIn)
	local shiny = rng:NextNumber(0, 1) < shinyP
	local huge = rng:NextNumber(0, 1) < hugeP
	return shiny, huge
end

local function shareOf(mutationId: number): number
	local def = Mutations.byId[mutationId]
	return def.share
end

-- Probability of this mutation list. `eventId` nil, or an event with no mutation, is Clear.
-- Ordinary paths take the event-miss weight. Only the active event's legal paths are admitted.
function Roll.mutationPath(
	muts: { number },
	chain: number,
	rain: boolean,
	eventId: number?,
	nightChance: number?,
	mutationMult: number?
): number
	if #muts > 2 then
		return 0
	end
	if #muts == 2 and muts[1] == muts[2] then
		return 0
	end

	local p1 = Roll.mutationChance(chain, rain, mutationMult)
	local p2 = Mutations.slot2Chance
	local active, pEvent = activeSlot(eventId, nightChance)
	local pMiss = 1 - pEvent
	local slotTotal = Mutations.eventSlot1Weight + Mutations.eventSlot2Weight
	local slot1Share = Mutations.eventSlot1Weight / slotTotal
	local slot2Share = Mutations.eventSlot2Weight / slotTotal

	local function isActiveEvent(mutationId: number): boolean
		if active == nil or mutationId ~= active then
			return false
		end
		local def = Mutations.byId[mutationId]
		return def ~= nil and def.event
	end

	local function isOrdinary(mutationId: number): boolean
		local def = Mutations.byId[mutationId]
		return def ~= nil and not def.event
	end

	if #muts == 0 then
		return pMiss * (1 - p1)
	end
	if #muts == 1 and isActiveEvent(muts[1]) then
		return pEvent * slot1Share * (1 - p2)
	end
	if #muts == 2 and isActiveEvent(muts[1]) and isOrdinary(muts[2]) then
		return pEvent * slot1Share * p2 * shareOf(muts[2])
	end
	if #muts == 2 and isOrdinary(muts[1]) and isActiveEvent(muts[2]) then
		return pEvent * slot2Share * shareOf(muts[1])
	end
	if #muts == 1 and isOrdinary(muts[1]) then
		return pMiss * p1 * shareOf(muts[1]) * (1 - p2)
	end
	if #muts == 2 and isOrdinary(muts[1]) and isOrdinary(muts[2]) then
		local first = shareOf(muts[1])
		local second = shareOf(muts[2])
		if first >= 1 then
			return 0
		end
		return pMiss * p1 * first * p2 * (second / (1 - first))
	end
	return 0
end

-- Expected income multiplier of the base mutation draw (C = 0, no rain, no event).
function Roll.baseMutationMean(): number
	local e1 = 0
	for _, def in Mutations.ordinary do
		e1 += def.share * def.mult
	end
	local e2 = 0
	for _, first in Mutations.ordinary do
		local inner = 0
		for _, second in Mutations.ordinary do
			if second.id ~= first.id then
				inner += (second.share / (1 - first.share)) * first.mult * second.mult
			end
		end
		e2 += first.share * inner
	end
	local pNone = 1 - Mutations.slot1Base
	local pOne = Mutations.slot1Base * (1 - Mutations.slot2Chance)
	local pTwo = Mutations.slot1Base * Mutations.slot2Chance
	return pNone * 1 + pOne * e1 + pTwo * e2
end

export type OutcomeQuery = {
	luck: number,
	lakeId: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	chain: number,
	rain: boolean,
	surgingId: number?,
	eventId: number?,
	shinyMult: number,
	hugeMult: number,
	mutationMult: number?,
	nightMutationChance: number?,
	night: boolean?,
	secretPity: boolean?,
}

export type OutcomeRow = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	probability: number,
}

export type OddsInput = {
	luck: number,
	lakeId: number,
	chain: number,
	rain: boolean,
	surgingId: number?,
	eventId: number?,
	shinyMult: number,
	hugeMult: number,
	mutationMult: number?,
	nightMutationChance: number?,
	night: boolean?,
	secretPity: boolean?,
}

-- One final outcome's probability along the roll path. Rows built from this sum to 1.
function Roll.outcomeProbability(query: OutcomeQuery): number
	local def = Creatures.byId[query.creatureId]
	local odds = Luck.tierOdds(query.luck)
	local pTier = 0
	for index, rarity in Rarities.list do
		if rarity.tier == def.tier then
			pTier = odds[index]
			break
		end
	end

	local weights, ids =
		creatureWeights(query.lakeId, def.tier, query.surgingId, query.eventId, query.night, query.secretPity)
	local total = 0
	local mine = 0
	for index, creatureId in ids do
		local weight = weights[index]
		total += weight
		if creatureId == query.creatureId then
			mine = weight
		end
	end
	local pCreature = if total > 0 then mine / total else 0

	local pMut = Roll.mutationPath(
		query.muts,
		query.chain,
		query.rain,
		query.eventId,
		query.nightMutationChance,
		query.mutationMult
	)
	local shinyP = math.min(1, query.shinyMult / Variants.shiny.oneIn)
	local hugeP = math.min(1, query.hugeMult / Variants.huge.oneIn)
	local pShiny = if query.shiny then shinyP else 1 - shinyP
	local pHuge = if query.huge then hugeP else 1 - hugeP
	return pTier * pCreature * pMut * pShiny * pHuge
end

local function legalPatterns(eventId: number?, nightChance: number?): { { number } }
	local mutationId = activeSlot(eventId, nightChance)
	local patterns: { { number } } = { {} }
	for _, def in Mutations.ordinary do
		table.insert(patterns, { def.id })
	end
	for _, first in Mutations.ordinary do
		for _, second in Mutations.ordinary do
			if first.id ~= second.id then
				table.insert(patterns, { first.id, second.id })
			end
		end
	end
	if mutationId ~= nil then
		table.insert(patterns, { mutationId })
		for _, def in Mutations.ordinary do
			table.insert(patterns, { mutationId, def.id })
			table.insert(patterns, { def.id, mutationId })
		end
	end
	return patterns
end

-- Every legal final outcome for one stated throw. Rows are the roll's own path and sum to 1.
function Roll.outcomeOdds(input: OddsInput): { OutcomeRow }
	local rows: { OutcomeRow } = {}
	local patterns = legalPatterns(input.eventId, input.nightMutationChance)
	local variants = { false, true }
	for _, rarity in Rarities.list do
		local _, ids =
			creatureWeights(input.lakeId, rarity.tier, input.surgingId, input.eventId, input.night, input.secretPity)
		for _, creatureId in ids do
			for _, pattern in patterns do
				for _, shiny in variants do
					for _, huge in variants do
						local probability = Roll.outcomeProbability({
							luck = input.luck,
							lakeId = input.lakeId,
							creatureId = creatureId,
							muts = pattern,
							shiny = shiny,
							huge = huge,
							chain = input.chain,
							rain = input.rain,
							surgingId = input.surgingId,
							eventId = input.eventId,
							shinyMult = input.shinyMult,
							hugeMult = input.hugeMult,
							mutationMult = input.mutationMult,
							nightMutationChance = input.nightMutationChance,
							night = input.night,
							secretPity = input.secretPity,
						})
						if probability > 0 then
							table.insert(rows, {
								creatureId = creatureId,
								muts = pattern,
								shiny = shiny,
								huge = huge,
								probability = probability,
							})
						end
					end
				end
			end
		end
	end
	return rows
end

return Roll
