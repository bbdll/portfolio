--!strict

-- Cadence and coin rows for the frozen Day 1 stack (GDD §5.9).
-- Mist Agate + Reed Rod on Mistwood, filter 15, 8 Moonveil Manta + 8 Stagfin Sturgeon.
-- The tank does not change. A catch at or below the weakest placed rate is sold.
-- A stronger catch is kept and is not added to the frozen tank. The full-bucket row sells both.

local Events = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Events)
local Income = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Income)
local Lakes = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Lakes)
local Launchers = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Launchers)
local Luck = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Luck)
local Pipeline = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Pipeline)
local RNG = require(script.Parent.Parent.Parent.Parent.common.shared.Util.RNG)
local Rarities = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Rarities)
local Roll = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Roll)
local SkipSim = require(script.Parent.Parent.Parent.Parent.common.shared.Util.SkipSim)
local Stones = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Stones)
local Variants = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Variants)

local HOUR = 3600
local MANUAL_DT = 8
local SEEDS = 8

local POWER = { Perfect = 88, Good = 60, Bad = 20 }
local ANGLE = { Perfect = 20, Good = 12, Bad = 7 }
local QUALITY = { Perfect = 1, Good = 0.5, Bad = 0 }

-- Stack that reaches the ×10 boost cap: Super Luck × bait × Server Luck × 3 friends × group × event.
local PAID_BOOST = {
	earnedPotion = 3,
	paidPotion = 1,
	paidEligible = true,
	luckyBait = true,
	goldenTide = false,
	serverLuck = true,
	canReceivePaidLuck = true,
	friendMult = 1.3,
	groupMult = 1.05,
	eventMult = 1.5,
}

local Farm = {}

local function blank(id: number)
	return { id = id, m = {}, s = false, h = false, lake = 2 }
end

function Farm.stackRate(): number
	local placed = {}
	for _ = 1, 8 do
		table.insert(placed, blank(209))
	end
	for _ = 1, 8 do
		table.insert(placed, blank(208))
	end
	return Income.aquariumIncome({ placed = placed, filter = 15 }, nil)
end

function Farm.worstOwn(): number
	return Income.creatureIncome(blank(208))
end

-- N = 12 at free 1.5×, before any sampled bounce count.
function Farm.cadence(): {
	flight: number,
	sped: number,
	perHour: number,
	ratio: number,
	manualThrows: number,
	shards: number,
}
	local params = Pipeline.Skip.params
	local flight = params.flightBaseSec + params.flightPerBounceSec * 12
	local sped = flight / params.freeSpeed
	local perHour = HOUR / sped
	local manualThrows = HOUR / MANUAL_DT
	local shards = Farm.shardsForThrows(manualThrows, 6, 0)
	return {
		flight = flight,
		sped = sped,
		perHour = perHour,
		ratio = perHour / manualThrows,
		manualThrows = manualThrows,
		shards = shards,
	}
end

function Farm.paidBoostMult(): number
	return Luck.boostMult(PAID_BOOST)
end

-- Same per-throw shard count the sampled rows add. Blood procs are a separate argument.
function Farm.shardsForThrows(throws: number, bounces: number, bloodProcs: number): number
	local per = Events.byId[1].bouncesPerShard
	local bonus = Events.byId[1].shardPerBlood
	return (throws * (per + bounces)) / per + bloodProcs * bonus
end

export type Disposition = "sold" | "kept"

-- Frozen reference tank. `sellAll` is the explicit full-bucket row.
function Farm.disposition(ownRate: number, sellAll: boolean): Disposition
	if sellAll or ownRate <= Farm.worstOwn() then
		return "sold"
	end
	return "kept"
end

export type CatchAccount = {
	sales: number,
	sold: number,
	kept: number,
}

function Farm.account(
	records: { { id: number, m: { number }, s: boolean, h: boolean, lake: number } },
	sellAll: boolean
): CatchAccount
	local sales = 0
	local sold = 0
	local kept = 0
	for _, rec in records do
		local own = Income.creatureIncome(rec)
		if Farm.disposition(own, sellAll) == "sold" then
			sales += Income.sellValue(rec)
			sold += 1
		else
			kept += 1
		end
	end
	return { sales = sales, sold = sold, kept = kept }
end

local function sampleMeter(rng: Random): string
	local roll = rng:NextNumber(0, 1)
	if roll < 0.45 then
		return "Perfect"
	elseif roll < 0.90 then
		return "Good"
	end
	return "Bad"
end

export type HourResult = {
	throws: number,
	sales: number,
	sold: number,
	kept: number,
	shards: number,
	tank: number,
	active: number,
}

local function hour(seed: number, mode: string, sellAll: boolean): HourResult
	local rng = RNG.new(seed)
	local stone = Stones.byId[5]
	local launcher = Launchers.byId[3]
	local lake = Lakes.byId[2]
	local speed = if mode == "paid" then Pipeline.Skip.params.turboSpeed else Pipeline.Skip.params.freeSpeed
	local coinsPass = mode == "paid"
	local boosts = if mode == "paid" then PAID_BOOST else nil
	local t = 0
	local throws = 0
	local sales = 0
	local sold = 0
	local kept = 0
	local shardSum = 0

	while true do
		local powerName: string
		local angleName: string
		if mode == "perfect" then
			powerName = "Perfect"
			angleName = "Perfect"
		elseif mode == "paid" then
			powerName = "Good"
			angleName = "Good"
		else
			powerName = sampleMeter(rng)
			angleName = sampleMeter(rng)
		end
		local chain = SkipSim.simulate({
			power = POWER[powerName],
			angle = ANGLE[angleName],
			pQ = QUALITY[powerName],
			aQ = QUALITY[angleName],
		}, stone, launcher, lake, { windMult = 1, jitter = true }, rng)
		local dt = if mode == "manual" then MANUAL_DT else chain.durationSec / speed
		if t + dt > HOUR + 1e-9 then
			break
		end
		t += dt
		throws += 1

		local luck = Luck.finalLuck(chain, stone, launcher, lake.luckCap, boosts)
		local tierIndex = Roll.pickTier(Luck.tierOdds(luck), rng)
		local tierName = Rarities.list[tierIndex].tier
		local creatureId = Roll.pickCreature(lake.id, tierName, nil, rng)
		local muts = Roll.rollMutations(Roll.mutationChance(chain.bestChain, false), rng, nil)
		local hugeMult = if chain.zone == "Shore" then Variants.huge.shoreMult else 1
		local shiny, huge = Roll.rollVariants({ shinyMult = 1, hugeMult = hugeMult }, rng)
		local rec = {
			id = creatureId,
			m = muts,
			s = shiny,
			h = huge,
			lake = lake.id,
		}
		local own = Income.creatureIncome(rec)
		if Farm.disposition(own, sellAll) == "sold" then
			sales += Income.sellValue(rec)
			sold += 1
		else
			kept += 1
		end
		shardSum += Farm.shardsForThrows(1, chain.steps, 0)
	end

	local tank = Farm.stackRate() * (if coinsPass then 2 else 1) * HOUR
	local blood = Events.byId[1]
	return {
		throws = throws,
		sales = sales,
		sold = sold,
		kept = kept,
		shards = shardSum + throws * blood.mutationChance * blood.shardPerBlood,
		tank = tank,
		active = tank + sales,
	}
end

export type Row = {
	name: string,
	perHour: number,
	perDay: number,
	catches: number,
	shards: number,
	sales: number,
	sold: number,
	kept: number,
	tank: number,
}

local function average(mode: string, sellAll: boolean): HourResult
	local total: HourResult = { throws = 0, sales = 0, sold = 0, kept = 0, shards = 0, tank = 0, active = 0 }
	for seed = 1, SEEDS do
		local sample = hour(RNG.scenarioSeed(seed), mode, sellAll)
		total.throws += sample.throws
		total.sales += sample.sales
		total.sold += sample.sold
		total.kept += sample.kept
		total.shards += sample.shards
		total.tank += sample.tank
		total.active += sample.active
	end
	total.throws /= SEEDS
	total.sales /= SEEDS
	total.sold /= SEEDS
	total.kept /= SEEDS
	total.shards /= SEEDS
	total.tank /= SEEDS
	total.active /= SEEDS
	return total
end

local function rowFrom(name: string, sample: HourResult): Row
	return {
		name = name,
		perHour = sample.active,
		perDay = sample.active * 24,
		catches = sample.throws,
		shards = sample.shards,
		sales = sample.sales,
		sold = sample.sold,
		kept = sample.kept,
		tank = sample.tank,
	}
end

function Farm.rows(): { Row }
	local manual = average("manual", false)
	local perfect = average("perfect", false)
	local paid = average("paid", false)
	local bucket = average("manual", true)
	local tankOnly = Farm.stackRate() * HOUR
	return {
		rowFrom("Free manual", manual),
		rowFrom("Free perfect", perfect),
		rowFrom("Paid Auto/Turbo", paid),
		rowFrom("Full-bucket sale", bucket),
		{
			name = "Matched-gear tank",
			perHour = tankOnly,
			perDay = tankOnly * 24,
			catches = 0,
			shards = 0,
			sales = 0,
			sold = 0,
			kept = 0,
			tank = tankOnly,
		},
	}
end

function Farm.paidOverFree(): number
	local manual = average("manual", false)
	local paid = average("paid", false)
	return paid.active / manual.active
end

function Farm.printRows(rows: { Row }, ratio: number)
	print("§5.9 farming (8-seed mean, shards include expected Blood +5 at 5%)")
	print(string.format("%-18s %16s %16s %10s %12s", "row", "coins/hour", "coins/day", "catches/h", "shards/h"))
	for _, row in rows do
		print(
			string.format(
				"%-18s %16.0f %16.0f %10.1f %12.1f",
				row.name,
				row.perHour,
				row.perDay,
				row.catches,
				row.shards
			)
		)
	end
	print(string.format("paid active / free manual active = %.3f (limit 6)", ratio))
end

return Farm
