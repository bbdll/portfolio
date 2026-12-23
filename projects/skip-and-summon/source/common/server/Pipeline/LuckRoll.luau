--!strict

-- ChainResult to a creature roll. Onboarding may replace the tier and the creature (GDD §2.7, §2.9).

local Creatures = require(game:GetService("ReplicatedStorage").Shared.Config.Creatures)
local Pipeline = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)
local Rarities = require(game:GetService("ReplicatedStorage").Shared.Config.Rarities)
local Variants = require(game:GetService("ReplicatedStorage").Shared.Config.Variants)
local Luck = require(game:GetService("ReplicatedStorage").Shared.Util.Luck)
local Roll = require(game:GetService("ReplicatedStorage").Shared.Util.Roll)

local params = Pipeline.Skip.params

export type TierName = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type ChainLuck = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	zone: string,
}

export type RollContext = {
	stoneLuck: number,
	launcherLuck: number,
	luckCap: number,
	boosts: Luck.BoostInput?,
	lakeId: number,
	surgingId: number?,
	eventId: number?,
	rain: boolean,
	shinyMult: number,
	hugeMult: number,
	-- Night event multipliers (nil by day).
	mutationMult: number?,
	nightMutationChance: number?,
	-- Night species get full weight (nil or false by day).
	night: boolean?,
	secretPity: boolean?,
	forceCreatureId: number?,
	forceSlowMo: boolean,
}

export type RollResult = {
	tier: TierName,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	luck: number,
	slowMo: boolean,
	onboarding: boolean,
}

local LuckRoll = {}

local function asTier(name: string): TierName
	if Rarities.byTier[name] == nil then
		error(`unknown tier {name}`)
	end
	return name :: TierName
end

-- Luck, then tier, creature, mutations, and variants. A forced creature skips the two picks.
function LuckRoll.resolve(ctx: RollContext, chain: ChainLuck, rng: Random): RollResult
	local luck = Luck.finalLuck(chain, { luck = ctx.stoneLuck }, { luck = ctx.launcherLuck }, ctx.luckCap, ctx.boosts)
	local tier: TierName
	local creatureId: number
	local onboarding = false
	if ctx.forceCreatureId ~= nil then
		local def = Creatures.byId[ctx.forceCreatureId]
		if def == nil then
			error(`onboarding creature {ctx.forceCreatureId} is missing`)
		end
		creatureId = def.id
		tier = asTier(def.tier)
		onboarding = true
	else
		local odds = Luck.tierOdds(luck)
		local tierIndex = Roll.pickTier(odds, rng)
		local rarity = Rarities.list[tierIndex]
		tier = asTier(rarity.tier)
		creatureId = Roll.pickCreature(ctx.lakeId, tier, ctx.surgingId, rng, ctx.eventId, ctx.night, ctx.secretPity)
	end

	local chance = Roll.mutationChance(chain.bestChain, ctx.rain, ctx.mutationMult)
	local muts = Roll.rollMutations(chance, rng, ctx.eventId, ctx.nightMutationChance)
	local hugeMult = ctx.hugeMult
	if chain.zone == "Shore" then
		hugeMult *= Variants.huge.shoreMult
	end
	local shiny, huge = Roll.rollVariants({
		shinyMult = ctx.shinyMult,
		hugeMult = hugeMult,
	}, rng)
	local rarity = Rarities.byTier[tier]
	local slowMo = ctx.forceSlowMo
		or (rarity ~= nil and rarity.slowMo)
		or chain.bestChain >= params.slowMoChain
		or chain.steps >= params.slowMoBounces
	return {
		tier = tier,
		creatureId = creatureId,
		muts = muts,
		shiny = shiny,
		huge = huge,
		luck = luck,
		slowMo = slowMo,
		onboarding = onboarding,
	}
end

return LuckRoll
