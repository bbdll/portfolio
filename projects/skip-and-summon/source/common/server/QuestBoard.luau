--!strict

-- Daily and weekly quests. The day rolls at 00:00 UTC and the week at Saturday 15:00 UTC (GDD §8.3).
-- Rewards are coins, earned items, and cosmetics. Nothing here checks likes, favorites, or follows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Formulas = require(ReplicatedStorage.Shared.Util.Formulas)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Snapshot = require(script.Parent.Util.Snapshot)

type Profile = ProfileSchema.ProfileData
type QuestDef = Quests.QuestDef
type Row = ProfileSchema.QuestProgress

export type ThrowFact = {
	chain: number,
	zone: string,
	tier: string,
	perfect: boolean,
	mutated: boolean,
	shiny: boolean,
	huge: boolean,
}

local ITEM_CAP = 99
local PROGRESS_CAP = 65535
local MOD = 2147483647

local byId: { [string]: QuestDef } = {}
for _, def in Quests.daily do
	byId[def.id] = def
end
for _, def in Quests.weekly do
	byId[def.id] = def
end
byId[Quests.dailyAllClear.id] = Quests.dailyAllClear
byId[Quests.weeklyAllClear.id] = Quests.weeklyAllClear

local QuestBoard = {}

local function finiteNow(now: number): number
	if now ~= now or now < 0 or now == math.huge then
		return 0
	end
	return now
end

local function mix(n: number): number
	local x = n % MOD
	if x < 0 then
		x += MOD
	end
	x = (x * 48271) % MOD
	if x < 0 then
		x += MOD
	end
	return x
end

local function row(id: string): Row
	return { id = id, p = 0, c = false }
end

local function pickDaily(dayId: number): { Row }
	local bag: { string } = {}
	for _, def in Quests.daily do
		table.insert(bag, def.id)
	end
	local state = mix(dayId + 17)
	for index = #bag, 2, -1 do
		state = mix(state + index)
		local swap = (state % index) + 1
		local hold = bag[index]
		bag[index] = bag[swap]
		bag[swap] = hold
	end
	local picked: { Row } = {}
	for index = 1, Quests.dailyPick do
		picked[index] = row(bag[index])
	end
	return picked
end

local function pickWeekly(): { Row }
	local picked: { Row } = {}
	for _, def in Quests.weekly do
		table.insert(picked, row(def.id))
	end
	return picked
end

-- Chain lengths are Pebble 6, Mistwood 9, Glacier 12. Other quests use the config target.
function QuestBoard.target(id: string, lakeId: number): number
	local def = byId[id]
	if def == nil then
		return 0
	end
	local chain = def.chainTargets
	if chain == nil then
		return def.target
	end
	local index = lakeId
	if index < 1 then
		index = 1
	elseif index > #chain then
		index = #chain
	end
	return chain[index]
end

function QuestBoard.definition(id: string): QuestDef?
	return byId[id]
end

-- Replaces the daily or weekly list when the clock crosses its boundary. Same period keeps progress.
function QuestBoard.sync(data: Profile, now: number)
	local unix = finiteNow(now)
	local day = TimeUtil.dayId(unix)
	local week = TimeUtil.weekId(unix)
	if data.Quests.DayId ~= day then
		data.Quests.DayId = day
		data.Quests.Daily = pickDaily(day)
	end
	-- Older active quests may have no saved goal yet.
	for _, entry in data.Quests.Daily do
		if entry.goal == nil then
			entry.goal = QuestBoard.target(entry.id, data.Lakes.Current)
		end
	end
	if data.Quests.WeekId ~= week then
		data.Quests.WeekId = week
		data.Quests.Weekly = pickWeekly()
	end
end

-- Adds `amount`, or stores the best chain when the quest is "Reach a chain".
function QuestBoard.progress(data: Profile, key: string, amount: number, now: number)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	local whole = math.floor(amount)
	if whole < 1 then
		return
	end
	local def = byId[key]
	if def == nil then
		return
	end
	QuestBoard.sync(data, now)
	local chain = def.chainTargets ~= nil
	local function bump(entry: Row)
		if entry.id ~= key or entry.c then
			return
		end
		if chain then
			if whole > entry.p then
				entry.p = whole
			end
		else
			entry.p += whole
			if entry.p > def.target then
				entry.p = def.target
			end
		end
		if entry.p > PROGRESS_CAP then
			entry.p = PROGRESS_CAP
		end
	end
	for _, entry in data.Quests.Daily do
		bump(entry)
	end
	for _, entry in data.Quests.Weekly do
		bump(entry)
	end
end

local function visitProgress(data: Profile): number?
	for _, entry in data.Quests.Daily do
		if entry.id == "Visit aquariums" then
			return entry.p
		end
	end
	return nil
end

-- Counts one other player's tank toward the visit quest. A missing pose adds nothing.
-- The same plot counts once per UTC day.
function QuestBoard.visit(data: Profile, plot: number, now: number, posed: boolean): boolean
	if posed ~= true then
		return false
	end
	if plot ~= plot or plot < 1 or plot > 8 or plot % 1 ~= 0 then
		return false
	end
	if now ~= now or now < 0 or now == math.huge then
		return false
	end
	local day = TimeUtil.dayId(now)
	if data.Social.VisitDay ~= day then
		data.Social.VisitDay = day
		data.Social.Visited = {}
	end
	local key = tostring(plot)
	if data.Social.Visited[key] == true then
		return false
	end
	local before = visitProgress(data)
	QuestBoard.progress(data, "Visit aquariums", 1, now)
	local after = visitProgress(data)
	if before == nil or after == nil or after <= before then
		return false
	end
	data.Social.Visited[key] = true
	return true
end

local function giveItem(data: Profile, key: "LuckyBait" | "LuckPotionEarned" | "SuperLuckEarned", count: number?)
	if count == nil or count <= 0 then
		return
	end
	local have = data.Items[key]
	local nextCount = have + count
	if nextCount > ITEM_CAP then
		nextCount = ITEM_CAP
	end
	data.Items[key] = nextCount
end

type Purse = {
	coins: number,
	life: number,
	bait: number,
	potion: number,
	super: number,
	owned: { [string]: boolean },
}

local function purse(data: Profile): Purse
	return {
		coins = data.Coins,
		life = data.LifetimeCoins,
		bait = data.Items.LuckyBait,
		potion = data.Items.LuckPotionEarned,
		super = data.Items.SuperLuckEarned,
		owned = Snapshot.clone(data.Cosmetics.Owned),
	}
end

local function restore(data: Profile, saved: Purse)
	data.Coins = saved.coins
	data.LifetimeCoins = saved.life
	data.Items.LuckyBait = saved.bait
	data.Items.LuckPotionEarned = saved.potion
	data.Items.SuperLuckEarned = saved.super
	data.Cosmetics.Owned = saved.owned
end

local function safeRate(rate: number): number
	if rate ~= rate or rate < 0 or rate == math.huge then
		return 0
	end
	return rate
end

local function grant(data: Profile, def: QuestDef, rate: number): boolean
	giveItem(data, "LuckyBait", def.luckyBait)
	giveItem(data, "LuckPotionEarned", def.luckPotion)
	giveItem(data, "SuperLuckEarned", def.superLuck)
	if def.trail ~= nil then
		data.Cosmetics.Owned[def.trail] = true
	end
	local minutes = def.minutes
	if minutes == nil or minutes <= 0 then
		return true
	end
	local coins = Formulas.incomeMinutes(safeRate(rate), minutes, Quests.incomeFloor)
	return EconomyService.creditCoins(data, coins, "Quest", def.id)
end

local function allClaimed(list: { Row }, except: Row): boolean
	for _, entry in list do
		if entry ~= except and entry.c ~= true then
			return false
		end
	end
	return true
end

-- Claims one completed row. The all-clear reward is granted with the claim that finishes the list.
function QuestBoard.claim(data: Profile, index: number, weekly: boolean, now: number, rate: number): boolean
	if index ~= index or index % 1 ~= 0 or index < 1 then
		return false
	end
	QuestBoard.sync(data, now)
	local list = if weekly then data.Quests.Weekly else data.Quests.Daily
	local entry = list[index]
	if entry == nil or entry.c then
		return false
	end
	local def = byId[entry.id]
	if def == nil then
		return false
	end
	local need = QuestBoard.target(entry.id, data.Lakes.Current)
	if def.chainTargets ~= nil then
		local stamped = entry.goal
		if type(stamped) == "number" and stamped == stamped and stamped > 0 and stamped < math.huge then
			need = stamped
		end
	end
	if entry.p < need then
		return false
	end
	local saved = purse(data)
	if not grant(data, def, rate) then
		restore(data, saved)
		return false
	end
	if allClaimed(list, entry) then
		local bonus = if weekly then Quests.weeklyAllClear else Quests.dailyAllClear
		if not grant(data, bonus, rate) then
			restore(data, saved)
			return false
		end
	end
	entry.c = true
	return true
end

-- One throw updates every matching daily and weekly row. Quests the player was not dealt stay at 0.
function QuestBoard.onThrow(data: Profile, fact: ThrowFact, now: number)
	QuestBoard.progress(data, "Skip stones", 1, now)
	QuestBoard.progress(data, "400 throws", 1, now)
	QuestBoard.progress(data, "Feed the Golden Tide", 1, now)
	if fact.perfect then
		QuestBoard.progress(data, "Perfect throws", 1, now)
		QuestBoard.progress(data, "50 Perfect throws", 1, now)
	end
	if fact.chain > 0 then
		QuestBoard.progress(data, "Reach a chain", fact.chain, now)
	end
	if fact.zone == "Shore" then
		QuestBoard.progress(data, "Hit the Shore", 1, now)
	end
	local rarity = Rarities.byTier[fact.tier]
	if rarity ~= nil and rarity.index >= Rarities.byTier.Rare.index then
		QuestBoard.progress(data, "Catch Rare or better", 1, now)
	end
	if fact.mutated then
		QuestBoard.progress(data, "Catch a mutated creature", 1, now)
	end
	if rarity ~= nil and rarity.index >= Rarities.byTier.Legendary.index then
		QuestBoard.progress(data, "catch 3 Legendary+", 1, now)
	end
	if fact.shiny or fact.huge then
		QuestBoard.progress(data, "catch 1 Shiny or Huge", 1, now)
	end
end

return QuestBoard
