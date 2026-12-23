--!strict

-- Free-player day model (GDD §5.8, §5.9). Pure function of Config and a scenario id.
-- Clear weather, no potions, no friends, no group, no Golden Tide, no Surging (weight 1).
-- One throw every 8s of active time. Skill mix 45/45/10. Jitter on. Greedy buyer
-- includes Night Light and runs after every credit.
-- Each claim is a 3 h absence. Night Light raises the payable cap only; the full-cap
-- probe is separate and is not the hand budget.
-- Bucket policy: when full, sell one lowest unlocked Common or Uncommon. If that
-- cannot free a slot, one manual sale of the lowest unlocked creature below Mythic.
-- Locked and Mythic+ stay. A protected full bucket refuses the throw before any RNG.
-- Auto-place keeps a better catch and moves the displaced creature into the bucket.

local Aquarium = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Aquarium)
local Creatures = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Creatures)
local Formulas = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Formulas)
local Income = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Income)
local Lakes = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Lakes)
local Launchers = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Launchers)
local Login = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Login)
local Luck = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Luck)
local Quests = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Quests)
local Rarities = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Rarities)
local RNG = require(script.Parent.Parent.Parent.Parent.common.shared.Util.RNG)
local Roll = require(script.Parent.Parent.Parent.Parent.common.shared.Util.Roll)
local SkipSim = require(script.Parent.Parent.Parent.Parent.common.shared.Util.SkipSim)
local Stones = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Stones)
local Variants = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Variants)

local NightRewards = require(script.Parent.Parent.Parent.Parent.common.server.NightRewards)
local PetRules = require(script.Parent.Parent.Parent.Parent.common.server.PetRules)
local FunPack = require(script.Parent.Parent.Parent.Parent.common.shared.Config.FunPack)
local Mutations = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Mutations)
local Night = require(script.Parent.Parent.Parent.Parent.common.shared.Config.Night)
local THROW_SEC = 8
local HAND_ABSENCE = 3 * 60 * 60
local START_COINS = 150
local DAY1_HALF = 30 * 60
local LATER_HALF = 1125 -- 18.75 min
local ACTIVE_DAY1 = DAY1_HALF * 2
local CHECK_MINUTE1 = 60
local CHECK_MINUTE5 = 5 * 60
local CHECK_MINUTE30 = 30 * 60
local CHECK_DAY3 = ACTIVE_DAY1 + 2 * (LATER_HALF * 2)
local CHECK_DAY7 = ACTIVE_DAY1 + 6 * (LATER_HALF * 2)
local MISTWOOD_BY = 35 * 60
local DAY25 = ACTIVE_DAY1 + (LATER_HALF * 2) + LATER_HALF
local DAY4_END = ACTIVE_DAY1 + 3 * (LATER_HALF * 2)

local CHECK_AT: { [number]: boolean } = {
	[CHECK_MINUTE1] = true,
	[CHECK_MINUTE5] = true,
	[CHECK_MINUTE30] = true,
	[ACTIVE_DAY1] = true,
	[CHECK_DAY3] = true,
	[CHECK_DAY7] = true,
}

local TARGETS = {
	{ name = "Minute 1", sec = CHECK_MINUTE1, income = 32 },
	{ name = "Minute 5", sec = CHECK_MINUTE5, income = 370 },
	{ name = "Minute 30", sec = CHECK_MINUTE30, income = 7200 },
	{ name = "Day 1 end", sec = ACTIVE_DAY1, income = 45600 },
	{ name = "Day 3", sec = CHECK_DAY3, income = 445000 },
	{ name = "Day 7", sec = CHECK_DAY7, income = 2600000 },
}

local POWER = { Perfect = 88, Good = 60, Bad = 20 }
local ANGLE = { Perfect = 20, Good = 12, Bad = 7 }
local QUALITY = { Perfect = 1, Good = 0.5, Bad = 0 }

local NO_BOOST = {
	earnedPotion = 1,
	paidPotion = 1,
	paidEligible = true,
	luckyBait = false,
	goldenTide = false,
	serverLuck = false,
	canReceivePaidLuck = true,
	friendMult = 1,
	groupMult = 1,
	eventMult = 1,
}

local CLEAR = { windMult = 1, jitter = true }

local RARE_INDEX = Rarities.byTier.Rare.index
local MYTHIC_INDEX = Rarities.byTier.Mythic.index

type DayCoins = {
	online: number,
	offline: number,
	quest: number,
	login: number,
	sales: number,
	pickups: number,
}

type Rec = {
	id: number,
	m: { number },
	s: boolean,
	h: boolean,
	lake: number,
	ownRate: number,
	locked: boolean?,
}

type Loadout = {
	slots: number,
	filter: number,
	night: number,
	stone: number,
	launcher: number,
	lake: number,
	species1: number,
	species2: number,
	species3: number,
	income: number,
	intake: number,
	balance: number,
	earnings: number,
	spend: number,
}

type SeedRow = {
	seed: number,
	income: { [number]: number },
	snap: { [number]: Loadout },
	intake30: number,
	earnings30: number,
	balance30: number,
	spend30: number,
	mistwoodAt: number?,
	glacierAt: number?,
	glacierDay: number?,
	glacierSession: string?,
	day3: DayCoins,
}

type GlacierMark = {
	glacierAt: number?,
	glacierDay: number?,
	glacierSession: string?,
}

export type StackOpts = {
	petCoinMult: number?,
	petLuckMult: number?,
	petNightLuckAdd: number?,
	petExtraThrows: number?,
	funStreak: boolean?,
	giltMinutes: number?,
	nightEvents: boolean?,
	legacyDuskMinutes: number?,
}

local NIGHT_BOOST = table.clone(NO_BOOST)
NIGHT_BOOST.eventMult = 1.35
local GILT_MINUTES = assert(FunPack.targetByKey.giltRipple.reward.minutes, "missing Gilt Ripple minutes")

type State = {
	opts: StackOpts,
	secretMisses: number,
	streak: number,
	burst: number,
	discovered: number,
	coins: number,
	intake: number,
	spent: number,
	active: number,
	stoneId: number,
	launcherId: number,
	slots: number,
	filter: number,
	night: number,
	lake: number,
	unlocked: { [number]: boolean },
	species: { [number]: number },
	index: { [number]: boolean },
	tank: { Rec },
	bucket: { Rec },
	ownSum: number,
	logoutRate: number,
	day: DayCoins,
	qThrows: number,
	qPerfect: number,
	qRare: number,
	paidThrow: boolean,
	paidPerfect: boolean,
	paidRare: boolean,
	earnings: number,
	calendarDay: number,
	session: string,
	mistwoodAt: number?,
	glacierAt: number?,
	glacierDay: number?,
	glacierSession: string?,
	snap: { [number]: Loadout },
	incomeAt: { [number]: number },
}

local function questById(id: string)
	for _, quest in Quests.daily do
		if quest.id == id then
			return quest
		end
	end
	error("missing quest " .. id)
end

local throwQuest = questById("Skip stones")
local perfectQuest = questById("Perfect throws")
local rareQuest = questById("Catch Rare or better")

local function questMinutes(quest: { minutes: number? }): number
	local minutes = quest.minutes
	if minutes == nil then
		error("quest has no coin minutes")
	end
	return minutes
end

local THROW_MINUTES = questMinutes(throwQuest)
local PERFECT_MINUTES = questMinutes(perfectQuest)
local RARE_MINUTES = questMinutes(rareQuest)

local loginMinutes: { [number]: number } = {}
for _, reward in Login.days do
	if reward.minutes ~= nil then
		loginMinutes[reward.day] = reward.minutes
	end
end

local function newDay(): DayCoins
	return { online = 0, offline = 0, quest = 0, login = 0, sales = 0, pickups = 0 }
end

local function rateOf(state: State): number
	return state.ownSum * (1 + Aquarium.filter.incomePerLevel * state.filter) * (state.opts.petCoinMult or 1)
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

local function isMythicPlus(creatureId: number): boolean
	local def = Creatures.byId[creatureId]
	return Rarities.byTier[def.tier].index >= MYTHIC_INDEX
end

local function nextStone(state: State)
	for _, def in Stones.list do
		if def.id > state.stoneId then
			if def.gateLakeId == nil or state.unlocked[def.gateLakeId] == true then
				return def
			end
			return nil
		end
	end
	return nil
end

local function nextLauncher(state: State)
	for _, def in Launchers.list do
		if def.id > state.launcherId then
			if def.gateLakeId == nil or state.unlocked[def.gateLakeId] == true then
				return def
			end
			return nil
		end
	end
	return nil
end

local function nextLake(state: State)
	for _, lake in Lakes.list do
		if state.unlocked[lake.id] ~= true then
			return lake
		end
	end
	return nil
end

local function cheapest(state: State): (string?, number)
	local bestKind: string? = nil
	local bestCost = math.huge
	local order = { stone = 1, launcher = 2, slot = 3, filter = 4, night = 5, lake = 6 }
	local function consider(kind: string, cost: number)
		local better = cost < bestCost - 1e-6
		local tie = math.abs(cost - bestCost) <= 1e-6 and (bestKind == nil or order[kind] < order[bestKind :: string])
		if better or tie then
			bestKind = kind
			bestCost = cost
		end
	end

	local stone = nextStone(state)
	if stone ~= nil then
		consider("stone", stone.cost)
	end
	local launcher = nextLauncher(state)
	if launcher ~= nil then
		consider("launcher", launcher.cost)
	end
	if state.slots < Aquarium.coinSlotCap then
		local level = (state.slots + 1) - (Aquarium.slot.first - 1)
		consider("slot", Formulas.stepCost(Aquarium.slot.base, Aquarium.slot.growth, level))
	end
	if state.filter < Aquarium.filter.maxLevel then
		consider("filter", Formulas.stepCost(Aquarium.filter.base, Aquarium.filter.growth, state.filter + 1))
	end
	if state.night < Aquarium.nightLightMax then
		consider("night", Aquarium.nightLightCosts[state.night + 1])
	end
	local lake = nextLake(state)
	if lake ~= nil and lake.unlockCost ~= nil then
		local have = if lake.gateLakeId ~= nil then (state.species[lake.gateLakeId] or 0) else 0
		if have >= lake.indexGate then
			consider("lake", lake.unlockCost)
		end
	end
	if bestKind == nil then
		return nil, 0
	end
	return bestKind, bestCost
end

local function fillSlots(state: State)
	while #state.tank < state.slots and #state.bucket > 0 do
		local bestIndex = 1
		for index = 2, #state.bucket do
			if state.bucket[index].ownRate > state.bucket[bestIndex].ownRate then
				bestIndex = index
			end
		end
		local best = state.bucket[bestIndex]
		table.remove(state.bucket, bestIndex)
		table.insert(state.tank, best)
		state.ownSum += best.ownRate
	end
end

local function applyPurchase(state: State, kind: string)
	if kind == "stone" then
		local stone = nextStone(state)
		if stone == nil then
			error("stone purchase without a tier")
		end
		state.stoneId = stone.id
	elseif kind == "launcher" then
		local launcher = nextLauncher(state)
		if launcher == nil then
			error("launcher purchase without a tier")
		end
		state.launcherId = launcher.id
	elseif kind == "slot" then
		state.slots += 1
	elseif kind == "filter" then
		state.filter += 1
	elseif kind == "night" then
		state.night += 1
	elseif kind == "lake" then
		local lake = nextLake(state)
		if lake == nil then
			error("lake purchase without a lake")
		end
		state.unlocked[lake.id] = true
		state.lake = lake.id
		if lake.id == 2 and state.mistwoodAt == nil then
			state.mistwoodAt = state.active
		end
		if lake.id == 3 and state.glacierAt == nil then
			state.glacierAt = state.active
			state.glacierDay = state.calendarDay
			state.glacierSession = state.session
		end
	end
end

local function buy(state: State)
	while true do
		local kind, cost = cheapest(state)
		if kind == nil or state.coins + 1e-6 < cost then
			break
		end
		state.coins -= cost
		state.spent += cost
		applyPurchase(state, kind)
	end
	fillSlots(state)
end

local function credit(state: State, amount: number, kind: string)
	state.coins += amount
	state.intake += amount
	state.earnings += amount
	if kind == "online" then
		state.day.online += amount
	elseif kind == "offline" then
		state.day.offline += amount
	elseif kind == "quest" then
		state.day.quest += amount
	elseif kind == "login" then
		state.day.login += amount
	elseif kind == "pickup" then
		state.day.pickups += amount
	elseif kind == "sales" then
		state.day.sales += amount
	end
	buy(state)
end

local function addSale(state: State, rec: Rec)
	credit(state, Aquarium.sellSeconds * rec.ownRate, "sales")
end

local function autoSellEligible(rec: Rec): boolean
	if rec.locked == true or isMythicPlus(rec.id) then
		return false
	end
	local tier = Creatures.byId[rec.id].tier
	return tier == "Common" or tier == "Uncommon"
end

local function manualSellEligible(rec: Rec): boolean
	if rec.locked == true or isMythicPlus(rec.id) then
		return false
	end
	return true
end

local function lowestIndex(list: { Rec }, allow: (Rec) -> boolean): number?
	local best: number? = nil
	local bestRate = math.huge
	for index, held in list do
		if allow(held) and held.ownRate < bestRate then
			best = index
			bestRate = held.ownRate
		end
	end
	return best
end

-- One sale before a token when the bucket is full. Auto-sell first, then one manual sale.
local function freeBucketSlot(state: State): boolean
	if #state.bucket < Aquarium.bucket then
		return true
	end
	local autoIndex = lowestIndex(state.bucket, autoSellEligible)
	if autoIndex ~= nil then
		local removed = state.bucket[autoIndex]
		table.remove(state.bucket, autoIndex)
		addSale(state, removed)
		return true
	end
	local manualIndex = lowestIndex(state.bucket, manualSellEligible)
	if manualIndex ~= nil then
		local removed = state.bucket[manualIndex]
		table.remove(state.bucket, manualIndex)
		addSale(state, removed)
		return true
	end
	return false
end

local function placeCatch(state: State, rec: Rec)
	if #state.tank < state.slots then
		table.insert(state.tank, rec)
		state.ownSum += rec.ownRate
		return
	end
	local worstIndex = 1
	for index = 2, #state.tank do
		if state.tank[index].ownRate < state.tank[worstIndex].ownRate then
			worstIndex = index
		end
	end
	local worst = state.tank[worstIndex]
	if rec.ownRate <= worst.ownRate then
		table.insert(state.bucket, rec)
		return
	end
	state.ownSum += rec.ownRate - worst.ownRate
	state.tank[worstIndex] = rec
	table.insert(state.bucket, worst)
end

local function payMinutes(state: State, minutes: number, floorAmount: number, bucket: string): number
	local amount = Formulas.incomeMinutes(rateOf(state), minutes, floorAmount)
	credit(state, amount, bucket)
	return amount
end

local function rememberSpecies(state: State, creatureId: number)
	if state.index[creatureId] == true then
		return
	end
	local def = Creatures.byId[creatureId]
	state.index[creatureId] = true
	state.discovered += 1
	if def.lake ~= 0 and not def.night then
		state.species[def.lake] = (state.species[def.lake] or 0) + 1
	end
end

local function payReadyQuests(state: State): { number }
	local paid: { number } = {}
	if not state.paidThrow and state.qThrows >= throwQuest.target then
		state.paidThrow = true
		table.insert(paid, payMinutes(state, THROW_MINUTES, Quests.incomeFloor, "quest"))
	end
	if not state.paidPerfect and state.qPerfect >= perfectQuest.target then
		state.paidPerfect = true
		table.insert(paid, payMinutes(state, PERFECT_MINUTES, Quests.incomeFloor, "quest"))
	end
	if not state.paidRare and state.qRare >= rareQuest.target then
		state.paidRare = true
		table.insert(paid, payMinutes(state, RARE_MINUTES, Quests.incomeFloor, "quest"))
	end
	return paid
end

local function doThrow(state: State, rng: Random)
	if not freeBucketSlot(state) then
		return
	end
	local powerName = sampleMeter(rng)
	local angleName = sampleMeter(rng)
	local chain = SkipSim.simulate({
		power = POWER[powerName],
		angle = ANGLE[angleName],
		pQ = QUALITY[powerName],
		aQ = QUALITY[angleName],
	}, Stones.byId[state.stoneId], Launchers.byId[state.launcherId], Lakes.byId[state.lake], CLEAR, rng)

	local opts = state.opts
	local night = opts.nightEvents == true and state.active % Night.cycleSec >= Night.daySec
	local petLuck = (opts.petLuckMult or 1) + (if night then opts.petNightLuckAdd or 0 else 0)
	local burst = if state.burst > 0 then FunPack.luckBurstMult else 1
	local luck = Luck.finalLuck(
		chain,
		{ luck = Stones.byId[state.stoneId].luck * petLuck * burst },
		Launchers.byId[state.launcherId],
		Lakes.byId[state.lake].luckCap,
		if night then NIGHT_BOOST else NO_BOOST
	)
	local tierIndex = Roll.pickTier(Luck.tierOdds(luck), rng)
	local tierName = Rarities.list[tierIndex].tier
	local creatureId =
		Roll.pickCreature(state.lake, tierName, nil, rng, nil, night, state.secretMisses >= Night.secretMisses)
	state.secretMisses = Roll.nextSecretMisses(state.secretMisses, state.lake, night, creatureId)
	local muts = Roll.rollMutations(
		Roll.mutationChance(chain.bestChain, false),
		rng,
		nil,
		if night then Mutations.nightChance else nil
	)
	local hugeMult = if chain.zone == "Shore" then Variants.huge.shoreMult else 1
	local shiny, huge = Roll.rollVariants({ shinyMult = 1, hugeMult = hugeMult }, rng)

	local rec: Rec = {
		id = creatureId,
		m = muts,
		s = shiny,
		h = huge,
		lake = state.lake,
		ownRate = 0,
	}
	rec.ownRate = Income.creatureIncome(rec)
	rememberSpecies(state, creatureId)
	if opts.funStreak then
		-- Hit a target every throw until the streak cap, then miss once to start over.
		-- Spend the current charge before awarding the next throw's luck, just like FunRules.
		local previous = state.streak
		state.streak = if previous == FunPack.streakCap then 0 else previous + 1
		local extra = opts.petExtraThrows or 0
		local gained = FunPack.streakReward(previous, state.streak, PetRules.indexThrows(extra, state.discovered))
		if night and state.streak > 0 then
			gained += (FunPack.targetByKey.spoolFloat.reward.throws or 1) + extra
		end
		state.burst = math.min(FunPack.burstCap, math.max(0, state.burst - 1) + gained)
	end
	placeCatch(state, rec)

	state.qThrows += 1
	if powerName == "Perfect" and angleName == "Perfect" then
		state.qPerfect += 1
	end
	if Rarities.byTier[tierName].index >= RARE_INDEX then
		state.qRare += 1
	end
	payReadyQuests(state)
end

local function capture(state: State): Loadout
	return {
		slots = state.slots,
		filter = state.filter,
		night = state.night,
		stone = state.stoneId,
		launcher = state.launcherId,
		lake = state.lake,
		species1 = state.species[1] or 0,
		species2 = state.species[2] or 0,
		species3 = state.species[3] or 0,
		income = rateOf(state),
		intake = state.intake,
		balance = state.coins,
		earnings = state.earnings,
		spend = state.spent,
	}
end

local function play(state: State, rng: Random, seconds: number)
	for _ = 1, seconds do
		state.active += 1
		local gained = rateOf(state)
		credit(state, gained, "online")
		if state.active % THROW_SEC == 0 then
			doThrow(state, rng)
		end
		-- Stress case: hit every Gilt Ripple and claim every eye and lantern at dusk, even if both events do not run.
		if (state.opts.funStreak or state.opts.giltMinutes) and state.active % 60 == 0 then
			payMinutes(state, state.opts.giltMinutes or GILT_MINUTES, FunPack.coinFloor, "pickup")
		end
		if state.opts.nightEvents and state.active % Night.cycleSec == Night.daySec then
			if state.opts.legacyDuskMinutes then
				payMinutes(state, state.opts.legacyDuskMinutes, 0, "pickup")
			else
				local eyes = Night.byKey.EyesInTheTreeline
				local trail = Night.byKey.LanternTrail
				local chests = NightRewards.eyeCoins(eyes.id, state.lake) * (eyes.reward.claimsPerPlayer or 0)
				local lanterns = NightRewards.lanternCoins(trail.id, state.lake) * (trail.reward.claimsPerPlayer or 0)
				credit(state, chests + lanterns, "pickup")
			end
		end
		if CHECK_AT[state.active] == true then
			state.snap[state.active] = capture(state)
			state.incomeAt[state.active] = rateOf(state)
		end
	end
	state.logoutRate = rateOf(state)
end

local function offlineCap(night: number): number
	return Aquarium.offlineBaseSec + night * Aquarium.nightLightMinutes * 60
end

local function claim(state: State)
	local earned = Income.offlineEarned(state.logoutRate, HAND_ABSENCE, offlineCap(state.night))
	credit(state, earned, "offline")
end

local function login(state: State, day: number)
	local minutes = loginMinutes[day]
	if minutes == nil then
		return
	end
	payMinutes(state, minutes, Login.incomeFloor, "login")
end

local function resetQuests(state: State)
	state.qThrows = 0
	state.qPerfect = 0
	state.qRare = 0
	state.paidThrow = false
	state.paidPerfect = false
	state.paidRare = false
end

local function newState(opts: StackOpts?): State
	local unlocked: { [number]: boolean } = { [1] = true }
	local species: { [number]: number } = { [1] = 0, [2] = 0, [3] = 0 }
	return {
		opts = opts or {},
		streak = 0,
		secretMisses = 0,
		burst = 0,
		discovered = 0,
		coins = START_COINS,
		intake = START_COINS,
		earnings = 0,
		spent = 0,
		active = 0,
		stoneId = 1,
		launcherId = 1,
		slots = Aquarium.startSlots,
		filter = 0,
		night = 0,
		lake = 1,
		unlocked = unlocked,
		species = species,
		index = {},
		tank = {},
		bucket = {},
		ownSum = 0,
		logoutRate = 0,
		day = newDay(),
		qThrows = 0,
		qPerfect = 0,
		qRare = 0,
		paidThrow = false,
		paidPerfect = false,
		paidRare = false,
		calendarDay = 1,
		session = "play",
		mistwoodAt = nil,
		glacierAt = nil,
		glacierDay = nil,
		glacierSession = nil,
		snap = {},
		incomeAt = {},
	}
end

local function checkDrift(state: State)
	local expected = Income.aquariumIncome({ placed = state.tank, filter = state.filter }, nil)
		* (state.opts.petCoinMult or 1)
	local actual = rateOf(state)
	if math.abs(expected - actual) > 1e-3 then
		error(string.format("tank rate drift: Income %s, sum %s", tostring(expected), tostring(actual)))
	end
end

local function markSession(state: State, day: number, session: string)
	state.calendarDay = day
	state.session = session
end

local function runSeed(seed: number, opts: StackOpts?): SeedRow
	local state = newState(opts)
	local rng = RNG.new(RNG.scenarioSeed(seed))
	state.day = newDay()
	resetQuests(state)
	markSession(state, 1, "play")
	play(state, rng, DAY1_HALF)
	markSession(state, 1, "mid-claim")
	claim(state)
	markSession(state, 1, "play")
	play(state, rng, DAY1_HALF)

	local savedDay3 = newDay()
	for day = 2, 7 do
		state.day = newDay()
		resetQuests(state)
		markSession(state, day, "morning-claim")
		claim(state)
		markSession(state, day, "login")
		login(state, day)
		markSession(state, day, "play")
		play(state, rng, LATER_HALF)
		markSession(state, day, "mid-claim")
		claim(state)
		markSession(state, day, "play")
		play(state, rng, LATER_HALF)
		if day == 3 then
			savedDay3 = {
				online = state.day.online,
				offline = state.day.offline,
				quest = state.day.quest,
				login = state.day.login,
				sales = state.day.sales,
				pickups = state.day.pickups,
			}
		end
	end
	checkDrift(state)

	local snap30 = state.snap[CHECK_MINUTE30]
	return {
		seed = seed,
		income = state.incomeAt,
		snap = state.snap,
		intake30 = if snap30 ~= nil then snap30.intake else 0,
		earnings30 = if snap30 ~= nil then snap30.earnings else 0,
		balance30 = if snap30 ~= nil then snap30.balance else 0,
		spend30 = if snap30 ~= nil then snap30.spend else 0,
		mistwoodAt = state.mistwoodAt,
		glacierAt = state.glacierAt,
		glacierDay = state.glacierDay,
		glacierSession = state.glacierSession,
		day3 = savedDay3,
	}
end

local function copyNumbers(values: { number }): { number }
	local out: { number } = table.create(#values, 0)
	for index, value in values do
		out[index] = value
	end
	table.sort(out)
	return out
end

local function quantile(sorted: { number }, p: number): number
	local n = #sorted
	if n == 0 then
		return 0
	end
	local pos = 1 + (n - 1) * p
	local lo = math.floor(pos)
	local hi = math.ceil(pos)
	if lo < 1 then
		lo = 1
	end
	if hi > n then
		hi = n
	end
	if lo == hi then
		return sorted[lo]
	end
	local frac = pos - lo
	return sorted[lo] * (1 - frac) + sorted[hi] * frac
end

local function commas(n: number): string
	local rounded = math.floor(math.abs(n) + 0.5)
	local text = tostring(rounded)
	local formatted = text
	while true do
		local replaced, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
		formatted = replaced
		if count == 0 then
			break
		end
	end
	if n < 0 then
		return "-" .. formatted
	end
	return formatted
end

local function fmtIncome(n: number): string
	if n ~= n or n > 1e12 then
		return "never"
	end
	if math.abs(n) >= 100 then
		return commas(n)
	end
	return string.format("%.2f", n)
end

local function fmtWhen(sec: number): string
	if sec > 1e11 then
		return "never"
	end
	local label = "after Day 7"
	if sec <= ACTIVE_DAY1 then
		label = "Day 1"
	elseif sec <= ACTIVE_DAY1 + LATER_HALF * 2 then
		label = "Day 2"
	elseif sec <= DAY25 then
		label = "through Day 2.5"
	elseif sec <= CHECK_DAY3 then
		label = "Day 3"
	elseif sec <= DAY4_END then
		label = "Day 4"
	elseif sec <= CHECK_DAY7 then
		label = "Day 5-7"
	end
	return string.format("%.2f min (%s)", sec / 60, label)
end

-- One predicate for the Day 3 logout share. The report and the boundary fixture both call it.
-- `glacierAt` stays on the mark so a time-only cutoff would count the Day 4 morning claim.
local function day3Flags(marks: { GlacierMark }): { boolean }
	local flags: { boolean } = table.create(#marks, false)
	for index, mark in marks do
		flags[index] = mark.glacierDay ~= nil and mark.glacierDay <= 3
	end
	return flags
end

local function glacierStamp(row: SeedRow): string
	if row.glacierDay == nil or row.glacierSession == nil then
		return "never"
	end
	return string.format("Day %d %s", row.glacierDay, row.glacierSession)
end

-- Percentile label uses the rows the quantile is drawn from, not the active-second bucket.
local function glacierQuantile(sorted: { SeedRow }, p: number): (number, string)
	local n = #sorted
	local pos = 1 + (n - 1) * p
	local lo = math.floor(pos)
	local hi = math.ceil(pos)
	if lo < 1 then
		lo = 1
	end
	if hi > n then
		hi = n
	end
	local function at(row: SeedRow): number
		return row.glacierAt or 1e12
	end
	local sec = at(sorted[lo])
	if lo ~= hi then
		local frac = pos - lo
		sec = at(sorted[lo]) * (1 - frac) + at(sorted[hi]) * frac
	end
	if sec > 1e11 then
		return sec, "never"
	end
	local left = glacierStamp(sorted[lo])
	local right = glacierStamp(sorted[hi])
	local minutes = string.format("%.2f min", sec / 60)
	if left == right then
		return sec, string.format("%s (%s)", minutes, left)
	end
	return sec, string.format("%s (%s / %s)", minutes, left, right)
end

local function gearLine(snap: Loadout?): string
	if snap == nil then
		return "no snapshot"
	end
	local stone = Stones.byId[snap.stone]
	local launcher = Launchers.byId[snap.launcher]
	local lake = Lakes.byId[snap.lake]
	return string.format(
		"lake %s, %s, %s, slots %d, filter %d, Night Light %d, index %d/%d/%d, income %s",
		lake.name,
		stone.name,
		launcher.name,
		snap.slots,
		snap.filter,
		snap.night,
		snap.species1,
		snap.species2,
		snap.species3,
		fmtIncome(snap.income)
	)
end

export type Check = {
	name: string,
	ok: boolean,
	expected: string,
	actual: string,
}

export type Summary = {
	checks: { Check },
	lines: { string },
	day3ActiveShare: number,
	day3SaleShare: number,
	seeds: number,
	incomeP50: { [string]: number },
	lake2Sec: number,
	lake3Sec: number,
}

local cached: Summary? = nil

local function build(opts: StackOpts?): Summary
	if not opts then
		print("econ sim: seeds 1..200")
	end
	local rows: { SeedRow } = {}
	for seed = 1, 200 do
		rows[seed] = runSeed(seed, opts)
	end

	local lines: { string } = {}
	local checks: { Check } = {}
	local function add(name: string, ok: boolean, expected: string, actual: string)
		table.insert(checks, { name = name, ok = ok, expected = expected, actual = actual })
	end

	table.insert(
		lines,
		"checkpoint     target        band              p10           p50           p90           status"
	)
	local incomeP50 = {}
	for _, target in TARGETS do
		local values: { number } = table.create(#rows, 0)
		for index, row in rows do
			values[index] = row.income[target.sec] or 0
		end
		local sorted = copyNumbers(values)
		local p10 = quantile(sorted, 0.10)
		local p50 = quantile(sorted, 0.50)
		local p90 = quantile(sorted, 0.90)
		incomeP50[target.name] = p50
		local low = target.income * 0.75
		local high = target.income * 1.25
		local ok = p50 >= low and p50 <= high
		local status = if ok then "PASS" else "FAIL"
		table.insert(
			lines,
			string.format(
				"%-14s %12s  %s..%s  %12s  %12s  %12s  %s",
				target.name,
				fmtIncome(target.income),
				fmtIncome(low),
				fmtIncome(high),
				fmtIncome(p10),
				fmtIncome(p50),
				fmtIncome(p90),
				status
			)
		)
		add(
			target.name .. " income/s p50",
			ok,
			string.format("%s .. %s (±25%% of %s)", fmtIncome(low), fmtIncome(high), fmtIncome(target.income)),
			fmtIncome(p50)
		)

		local ordered = table.clone(rows)
		table.sort(ordered, function(a: SeedRow, b: SeedRow)
			return (a.income[target.sec] or 0) < (b.income[target.sec] or 0)
		end)
		local medianRow = ordered[math.floor(#ordered / 2)]
		table.insert(
			lines,
			"  median seed " .. tostring(medianRow.seed) .. "  " .. gearLine(medianRow.snap[target.sec])
		)
	end

	local mistTimes: { number } = table.create(#rows, 0)
	local glacMarks: { GlacierMark } = table.create(#rows)
	local mistBy = 0
	for index, row in rows do
		mistTimes[index] = row.mistwoodAt or 1e12
		glacMarks[index] = {
			glacierAt = row.glacierAt,
			glacierDay = row.glacierDay,
			glacierSession = row.glacierSession,
		}
		if row.mistwoodAt ~= nil and row.mistwoodAt <= MISTWOOD_BY then
			mistBy += 1
		end
	end
	local ownedFlags = day3Flags(glacMarks)
	local glacBy = 0
	for _, owned in ownedFlags do
		if owned then
			glacBy += 1
		end
	end
	local mistSorted = copyNumbers(mistTimes)
	local glacRows = table.clone(rows)
	table.sort(glacRows, function(a: SeedRow, b: SeedRow): boolean
		local aAt = a.glacierAt or 1e12
		local bAt = b.glacierAt or 1e12
		if aAt ~= bAt then
			return aAt < bAt
		end
		local aDay = a.glacierDay or 999
		local bDay = b.glacierDay or 999
		if aDay ~= bDay then
			return aDay < bDay
		end
		local aSession = a.glacierSession or ""
		local bSession = b.glacierSession or ""
		if aSession ~= bSession then
			return aSession < bSession
		end
		return a.seed < b.seed
	end)
	local mistP50 = quantile(mistSorted, 0.50)
	local _glacP10, glacP10Label = glacierQuantile(glacRows, 0.10)
	local glacP50, glacP50Label = glacierQuantile(glacRows, 0.50)
	local _glacP90, glacP90Label = glacierQuantile(glacRows, 0.90)
	local mistShare = mistBy / #rows
	local glacShare = glacBy / #rows
	local mistOk = mistP50 >= 22 * 60 and mistP50 <= 45 * 60
	local glacOk = glacP50 >= DAY25 and glacP50 <= DAY4_END
	local mistShareOk = mistShare >= 0.5
	local glacShareOk = glacShare >= 0.5

	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"Mistwood unlock   p10 %s   p50 %s   p90 %s   by 35 min %.1f%%",
			fmtWhen(quantile(mistSorted, 0.10)),
			fmtWhen(mistP50),
			fmtWhen(quantile(mistSorted, 0.90)),
			mistShare * 100
		)
	)
	table.insert(
		lines,
		string.format(
			"Glacier unlock    p10 %s   p50 %s   p90 %s   by Day 3 %.1f%%",
			glacP10Label,
			glacP50Label,
			glacP90Label,
			glacShare * 100
		)
	)
	add("Mistwood median unlock", mistOk, "22 .. 45 min", fmtWhen(mistP50))
	add("Glacier median unlock", glacOk, "Day 2.5 .. Day 4", glacP50Label)
	add("Mistwood share by 35 min", mistShareOk, ">= 50%", string.format("%.1f%%", mistShare * 100))
	add("Glacier share by end of Day 3", glacShareOk, ">= 50%", string.format("%.1f%%", glacShare * 100))

	local earnings: { number } = table.create(#rows, 0)
	local balanceOk = true
	local worstGap = 0
	for index, row in rows do
		earnings[index] = row.earnings30
		for _, snap in row.snap do
			local gap = math.abs(snap.balance - (START_COINS + snap.earnings - snap.spend))
			if gap > worstGap then
				worstGap = gap
			end
			if gap > 1 then
				balanceOk = false
			end
		end
	end
	local earnSorted = copyNumbers(earnings)
	local earnP50 = quantile(earnSorted, 0.50)
	local earnOk = earnP50 >= 988884
	table.insert(
		lines,
		string.format(
			"Earnings by minute 30   p10 %s   p50 %s   p90 %s   target >= 988,884",
			fmtIncome(quantile(earnSorted, 0.10)),
			fmtIncome(earnP50),
			fmtIncome(quantile(earnSorted, 0.90))
		)
	)
	add("Earnings by minute 30", earnOk, ">= 988,884", fmtIncome(earnP50))
	add(
		"Minute 30 balance identity",
		balanceOk,
		"balance = 150 + earnings - spend",
		if balanceOk then "holds" else string.format("gap %s", fmtIncome(worstGap))
	)

	local byDay3 = table.clone(rows)
	table.sort(byDay3, function(a: SeedRow, b: SeedRow)
		return (a.income[CHECK_DAY3] or 0) < (b.income[CHECK_DAY3] or 0)
	end)
	local lower = byDay3[math.floor(#byDay3 / 2)]
	local upper = byDay3[math.floor(#byDay3 / 2) + 1]
	local function shares(day: DayCoins): (number, number, number)
		local gross = day.online + day.offline + day.quest + day.login + day.sales + day.pickups
		if gross <= 0 then
			return 0, 0, 0
		end
		return day.online / gross, day.sales / gross, gross
	end
	local piles: { number } = table.create(#rows, 0)
	for index, row in rows do
		local snap = row.snap[CHECK_DAY3]
		piles[index] = if snap ~= nil then snap.balance + snap.spend else 0
	end
	local pileSorted = copyNumbers(piles)
	table.insert(
		lines,
		string.format(
			"Day 3 lifetime coins   p10 %s   p50 %s   p90 %s",
			fmtIncome(quantile(pileSorted, 0.10)),
			fmtIncome(quantile(pileSorted, 0.50)),
			fmtIncome(quantile(pileSorted, 0.90))
		)
	)
	local activeShare, saleShare, gross = shares(lower.day3)
	local activeOk = activeShare >= 0.20
	local saleOk = saleShare <= 0.03
	local upperActive, upperSale = shares(upper.day3)
	local snap3 = lower.snap[CHECK_DAY3]
	local pile = if snap3 ~= nil then snap3.balance + snap3.spend else 0
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"Day 3 lower-median seed %d  income %s  active %.1f%%  sales %.2f%%  gross %s",
			lower.seed,
			fmtIncome(lower.income[CHECK_DAY3] or 0),
			activeShare * 100,
			saleShare * 100,
			fmtIncome(gross)
		)
	)
	if snap3 ~= nil then
		table.insert(
			lines,
			string.format(
				"  balance %s  earnings %s  spend %s  lifetime %s",
				fmtIncome(snap3.balance),
				fmtIncome(snap3.earnings),
				fmtIncome(snap3.spend),
				fmtIncome(pile)
			)
		)
	end
	table.insert(
		lines,
		string.format(
			"  online %s  offline %s  quest %s  login %s  sales %s",
			fmtIncome(lower.day3.online),
			fmtIncome(lower.day3.offline),
			fmtIncome(lower.day3.quest),
			fmtIncome(lower.day3.login),
			fmtIncome(lower.day3.sales)
		)
	)
	table.insert(
		lines,
		string.format(
			"Day 3 upper-median seed %d  active %.1f%%  sales %.2f%%",
			upper.seed,
			upperActive * 100,
			upperSale * 100
		)
	)
	add(
		"Day 3 median seed active aquarium share",
		activeOk,
		">= 20% of that day's gross",
		string.format("%.2f%%", activeShare * 100)
	)
	add("Day 3 median seed sale share", saleOk, "<= 3% of that day's gross", string.format("%.2f%%", saleShare * 100))

	local failCount = 0
	for _, check in checks do
		local mark = if check.ok then "PASS" else "FAIL"
		if not check.ok then
			failCount += 1
		end
		table.insert(
			lines,
			string.format("[%s] %s  expected %s  actual %s", mark, check.name, check.expected, check.actual)
		)
	end
	table.insert(lines, string.format("seeds 200, failed checks %d", failCount))

	return {
		checks = checks,
		lines = lines,
		day3ActiveShare = activeShare,
		day3SaleShare = saleShare,
		seeds = #rows,
		incomeP50 = incomeP50,
		lake2Sec = mistP50,
		lake3Sec = glacP50,
	}
end

local Simulate = {}

function Simulate.summary(): Summary
	if cached == nil then
		cached = build()
	end
	return cached
end

function Simulate.summaryWith(opts: StackOpts): Summary
	return build(opts)
end

function Simulate.printReport(summary: Summary)
	print("§5.9 day model")
	for _, line in summary.lines do
		print(line)
	end
end

export type ReviewFixtures = {
	day4Day: number,
	day4Active: number,
	day4Session: string,
	day4Counted: boolean,
	day4Offline: number,
	day3Counted: boolean,
	day3Active: number,
	handNight0: number,
	handNight1: number,
	handNight4: number,
	fullNight1: number,
	fullNight4: number,
	loginPaid: number,
	loginAtPreRate: number,
	loginAtPostRate: number,
	questFirst: number,
	questSecond: number,
	questIfBatched: number,
	protectedDraws: number,
	protectedThrows: number,
	protectedSales: number,
	mixedSales: number,
	mixedLegendaries: number,
	mixedDraws: number,
	displacedSales: number,
	displacedKept: number,
	fullDisplaceSales: number,
	fullDisplaceKept: number,
	gateAtFive: boolean,
	gateAfterNight: boolean,
	gateAfterDuplicate: boolean,
	gateAtSix: boolean,
}

function Simulate.offlineCoins(rate: number, night: number, fullCap: boolean): number
	local cap = offlineCap(night)
	local away = if fullCap then cap else HAND_ABSENCE
	return Income.offlineEarned(rate, away, cap)
end

function Simulate.reviewFixtures(): ReviewFixtures
	local glacierCost = Lakes.byId[3].unlockCost
	if glacierCost == nil then
		error("Glacier has no unlock cost")
	end

	local function maxId(list: { { id: number } }): number
		local best = 0
		for _, def in list do
			if def.id > best then
				best = def.id
			end
		end
		return best
	end

	local function blockSinks(state: State, fillFilter: boolean)
		state.stoneId = maxId(Stones.list)
		state.launcherId = maxId(Launchers.list)
		state.slots = Aquarium.coinSlotCap
		state.night = Aquarium.nightLightMax
		if fillFilter then
			state.filter = Aquarium.filter.maxLevel
		end
	end

	local day4 = newState()
	blockSinks(day4, true)
	day4.unlocked[2] = true
	day4.lake = 2
	day4.species[2] = Lakes.byId[3].indexGate
	day4.coins = glacierCost - 1
	day4.active = CHECK_DAY3
	day4.logoutRate = 1
	markSession(day4, 4, "morning-claim")
	claim(day4)

	local day3 = newState()
	blockSinks(day3, true)
	day3.unlocked[2] = true
	day3.lake = 2
	day3.species[2] = Lakes.byId[3].indexGate
	day3.coins = glacierCost
	day3.active = CHECK_DAY3
	markSession(day3, 3, "play")
	buy(day3)

	local loginState = newState()
	blockSinks(loginState, false)
	loginState.ownSum = 1000
	loginState.logoutRate = 1000
	loginState.coins = 0
	local preRate = rateOf(loginState)
	markSession(loginState, 2, "morning-claim")
	claim(loginState)
	local postRate = rateOf(loginState)
	markSession(loginState, 2, "login")
	login(loginState, 2)

	local questState = newState()
	blockSinks(questState, false)
	questState.ownSum = 1000
	questState.coins = 0
	questState.qThrows = throwQuest.target
	questState.qPerfect = perfectQuest.target
	local batched = Formulas.incomeMinutes(rateOf(questState), PERFECT_MINUTES, Quests.incomeFloor)
	local questPaid = payReadyQuests(questState)

	local function makeRec(id: number, ownRate: number, locked: boolean?): Rec
		return {
			id = id,
			m = {},
			s = false,
			h = false,
			lake = 1,
			ownRate = ownRate,
			locked = locked,
		}
	end

	local function countId(state: State, id: number): number
		local total = 0
		for _, held in state.tank do
			if held.id == id then
				total += 1
			end
		end
		for _, held in state.bucket do
			if held.id == id then
				total += 1
			end
		end
		return total
	end

	type DrawCounter = {
		draws: number,
		NextNumber: (self: DrawCounter, min: number, max: number) -> number,
	}
	local function drawCounter(): DrawCounter
		local rng: DrawCounter = {
			draws = 0,
			NextNumber = function(self: DrawCounter, min: number, _max: number): number
				self.draws += 1
				return min
			end,
		}
		return rng
	end

	local protected = newState()
	for _ = 1, Aquarium.bucket do
		table.insert(protected.bucket, makeRec(107, 12, true))
	end
	local protectedRng = drawCounter()
	-- any: fixture counts NextNumber calls. Only that method is used.
	doThrow(protected, protectedRng :: any)

	local mixed = newState()
	for _ = 1, Aquarium.bucket - 1 do
		table.insert(mixed.bucket, makeRec(108, 40, false))
	end
	table.insert(mixed.bucket, makeRec(101, 1, false))
	local mixedRng = drawCounter()
	doThrow(mixed, mixedRng :: any)

	local displaced = newState()
	for _ = 1, displaced.slots do
		local held = makeRec(102, 10, false)
		table.insert(displaced.tank, held)
		displaced.ownSum += held.ownRate
	end
	for _ = 1, 3 do
		table.insert(displaced.bucket, makeRec(101, 1, false))
	end
	placeCatch(displaced, makeRec(209, 1800, false))

	local crowded = newState()
	for _ = 1, crowded.slots do
		local held = makeRec(102, 10, false)
		table.insert(crowded.tank, held)
		crowded.ownSum += held.ownRate
	end
	for _ = 1, Aquarium.bucket do
		table.insert(crowded.bucket, makeRec(101, 1, false))
	end
	freeBucketSlot(crowded)
	placeCatch(crowded, makeRec(108, 500, false))

	local gate = newState()
	blockSinks(gate, true)
	gate.coins = Lakes.byId[2].unlockCost or 0
	for _, creatureId in { 101, 102, 103, 104, 105 } do
		rememberSpecies(gate, creatureId)
	end
	buy(gate)
	local atFive = gate.unlocked[2] == true
	rememberSpecies(gate, 101)
	buy(gate)
	local afterDuplicate = gate.unlocked[2] == true
	rememberSpecies(gate, 151)
	buy(gate)
	local afterNight = gate.unlocked[2] == true
	rememberSpecies(gate, 106)
	gate.coins = Lakes.byId[2].unlockCost or 0
	buy(gate)
	local atSix = gate.unlocked[2] == true

	local rate = 1600
	local boundary = day3Flags({
		{
			glacierAt = day4.glacierAt,
			glacierDay = day4.glacierDay,
			glacierSession = day4.glacierSession,
		},
		{
			glacierAt = day3.glacierAt,
			glacierDay = day3.glacierDay,
			glacierSession = day3.glacierSession,
		},
	})
	return {
		day4Day = day4.glacierDay or 0,
		day4Active = day4.glacierAt or 0,
		day4Session = day4.glacierSession or "",
		day4Counted = boundary[1],
		day4Offline = day4.day.offline,
		day3Counted = boundary[2],
		day3Active = day3.glacierAt or 0,
		handNight0 = Simulate.offlineCoins(rate, 0, false),
		handNight1 = Simulate.offlineCoins(rate, 1, false),
		handNight4 = Simulate.offlineCoins(rate, 4, false),
		fullNight1 = Simulate.offlineCoins(rate, 1, true),
		fullNight4 = Simulate.offlineCoins(rate, 4, true),
		loginPaid = loginState.day.login,
		loginAtPreRate = Formulas.incomeMinutes(preRate, loginMinutes[2], Login.incomeFloor),
		loginAtPostRate = Formulas.incomeMinutes(postRate, loginMinutes[2], Login.incomeFloor),
		questFirst = questPaid[1] or 0,
		questSecond = questPaid[2] or 0,
		questIfBatched = batched,
		protectedDraws = protectedRng.draws,
		protectedThrows = protected.qThrows,
		protectedSales = protected.day.sales,
		mixedSales = mixed.day.sales,
		mixedLegendaries = countId(mixed, 108),
		mixedDraws = mixedRng.draws,
		displacedSales = displaced.day.sales,
		displacedKept = countId(displaced, 102),
		fullDisplaceSales = crowded.day.sales,
		fullDisplaceKept = countId(crowded, 102),
		gateAtFive = atFive,
		gateAfterNight = afterNight,
		gateAfterDuplicate = afterDuplicate,
		gateAtSix = atSix,
	}
end

return Simulate
