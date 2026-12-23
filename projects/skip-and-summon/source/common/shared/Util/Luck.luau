--!strict

-- Throw luck, the ×10 boost cap, and tier weights (GDD §2.5, §2.6, §5.6).

local Boosts = require(script.Parent.Parent.Config.Boosts)
local Pipeline = require(script.Parent.Parent.Config.Pipeline)
local Rarities = require(script.Parent.Parent.Config.Rarities)

local params = Pipeline.Skip.params

export type ChainLuck = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	zone: string,
}

export type StoneLuck = {
	luck: number,
}

export type LauncherLuck = {
	luck: number,
}

-- Multipliers already converted to factors. Potions are 1, 2, or 3.
-- Within a pool the highest potion wins. Across the earned and paid pools the
-- highest eligible potion is the one personalPotion factor (GDD §5.6).
export type BoostInput = {
	earnedPotion: number?,
	paidPotion: number?,
	paidEligible: boolean?,
	luckyBait: boolean?,
	goldenTide: boolean?,
	serverLuck: boolean?,
	canReceivePaidLuck: boolean?,
	friendMult: number?,
	groupMult: number?,
	eventMult: number?,
	-- §6.3 admin Golden Tide. Shares the §5.6 server/tide slot; it is not a second event row.
	adminServerLuck: number?,
	nightMult: number?,
}

local Luck = {}

local function withCommas(n: number): string
	local text = tostring(math.floor(n))
	local formatted = text
	while true do
		local replaced, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = replaced
		if count == 0 then
			break
		end
	end
	return formatted
end

local function formatFixed(n: number, decimals: number): string
	local sign = ""
	local abs = n
	if n < 0 then
		sign = "-"
		abs = -n
	end
	local scale = 10 ^ decimals
	local scaled = math.floor(abs * scale + 0.5 + 1e-7)
	local whole = math.floor(scaled / scale)
	if decimals <= 0 then
		return sign .. withCommas(whole)
	end
	local frac = scaled % scale
	local fracText = tostring(frac)
	while #fracText < decimals do
		fracText = "0" .. fracText
	end
	return sign .. tostring(whole) .. "." .. fracText
end

-- Luck before the lake cap and before boosts.
function Luck.throwLuck(chain: ChainLuck, stone: StoneLuck, launcher: LauncherLuck): number
	local zoneMult = params.zoneMult[chain.zone]
	if zoneMult == nil then
		zoneMult = 1
	end
	local bounce = 1 + params.bounceLuck * chain.steps
	local perfects = 1 + params.perfectLuck * chain.perfectSteps
	local chainMult = params.chainLuck ^ chain.bestChain
	return stone.luck * launcher.luck * zoneMult * bounce * perfects * chainMult
end

-- One thrower decision for both paid sources. Explicit true is required.
-- nil (policy unknown) and false (restricted) omit paid potions and Server Luck.
-- A false on either flag fails closed. Earned boosts and Golden Tide stay independent.
local function paidLuckAllowed(boosts: BoostInput): boolean
	if boosts.canReceivePaidLuck == false or boosts.paidEligible == false then
		return false
	end
	return boosts.canReceivePaidLuck == true or boosts.paidEligible == true
end

-- personalPotion × bait × server/tide × friend × group × event, then min(10, …).
-- The meter, Robux Server Luck, and admin Golden Tide share one slot: the higher one applies.
function Luck.boostMult(boosts: BoostInput?): number
	if boosts == nil then
		return 1
	end
	local earned = boosts.earnedPotion or 1
	local paid = if paidLuckAllowed(boosts) then (boosts.paidPotion or 1) else 1
	local personal = math.max(earned, paid)
	local bait = if boosts.luckyBait then Boosts.luckyBait.mult else 1
	local tide = if boosts.goldenTide then Boosts.goldenTide.mult else 1
	local server = if boosts.serverLuck and paidLuckAllowed(boosts) then Boosts.serverLuck.mult else 1
	local admin = boosts.adminServerLuck or 1
	if admin ~= admin or admin < 1 or admin == math.huge then
		admin = 1
	end
	local serverBoost = math.max(tide, server, admin)
	local friendCap = 1 + Boosts.friend.maxBonus
	local friend = math.min(boosts.friendMult or 1, friendCap)
	local group = boosts.groupMult or 1
	local eventMult = boosts.eventMult or 1
	local night = boosts.nightMult or 1
	if night ~= night or night < 1 or night == math.huge then
		night = 1
	end
	local total = personal * bait * serverBoost * friend * group * eventMult * night
	return math.min(Boosts.cap, total)
end

-- Lake luck cap applied after boosts.
function Luck.finalLuck(
	chain: ChainLuck,
	stone: StoneLuck,
	launcher: LauncherLuck,
	luckCap: number,
	boosts: BoostInput?
): number
	return math.min(luckCap, Luck.throwLuck(chain, stone, launcher) * Luck.boostMult(boosts))
end

-- Unnormalized w_t × L^e_t in rarity-list order.
function Luck.tierWeights(luck: number): { number }
	local weights: { number } = table.create(#Rarities.list, 0)
	for index, rarity in Rarities.list do
		weights[index] = rarity.weight * (luck ^ rarity.exponent)
	end
	return weights
end

-- p_t = w'_t / Σw' in the same order as Config/Rarities.list.
function Luck.tierOdds(luck: number): { number }
	local weights = Luck.tierWeights(luck)
	local sum = 0
	for _, weight in weights do
		sum += weight
	end
	local odds: { number } = table.create(#weights, 0)
	for index, weight in weights do
		odds[index] = weight / sum
	end
	return odds
end

-- Percent text at the cell's decimal count. Half away from zero (GDD §3.2).
function Luck.formatPercent(probability: number, decimals: number): string
	return formatFixed(probability * 100, decimals) .. "%"
end

-- "1 in X" number text. `decimals` nil rounds to the nearest integer.
function Luck.formatOneIn(probability: number, decimals: number?): string
	local places = decimals or 0
	if probability <= 0 then
		return "0"
	end
	return formatFixed(1 / probability, places)
end

return Luck
