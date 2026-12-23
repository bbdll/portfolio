--!strict

-- Commit a roll into the bucket or the tank. Auto-sell runs only to free a full bucket (GDD §2.7, §4.1).

local Aquarium = require(game:GetService("ReplicatedStorage").Shared.Config.Aquarium)
local Creatures = require(game:GetService("ReplicatedStorage").Shared.Config.Creatures)
local Gore = require(game:GetService("ReplicatedStorage").Shared.Config.Gore)
local Onboarding = require(game:GetService("ReplicatedStorage").Shared.Config.Onboarding)
local Rarities = require(game:GetService("ReplicatedStorage").Shared.Config.Rarities)
local Income = require(game:GetService("ReplicatedStorage").Shared.Util.Income)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local Settings = require(script.Parent.Parent.Settings)
local Snapshot = require(script.Parent.Parent.Util.Snapshot)
local Assist = require(script.Parent.Assist)
local EconomyService = require(script.Parent.Parent.Services.EconomyService)
local GoreRules = require(script.Parent.Parent.GoreRules)

type Profile = ProfileSchema.ProfileData
type Creature = ProfileSchema.CreatureRecord

export type TierName = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type ChainBoards = {
	steps: number,
	bestChain: number,
}

export type RollGrant = {
	tier: TierName,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
}

export type CatchContext = {
	data: Profile,
	lakeId: number,
	throwIndex: number,
	chain: ChainBoards,
	weekId: number,
	bigBucket: boolean,
	now: number,
	oneInXLog: number?,
	eventId: number?,
	-- Night gore-surge happening (Lake Rift, Ash Storm, Night Howl): turns use the Blood Moon chance.
	goreSurge: boolean?,
	-- any: Roblox Random and the Lune stand-in. Nil skips a fractional turn roll.
	rng: any?,
}

export type CatchInfo = {
	uid: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	sold: boolean,
	turned: boolean,
}

export type Sale = {
	uid: number,
	creatureId: number,
	coins: number,
}

local UID_MAX = 4294967295

local FIRST_PLACE = 5
for index, name in Assist.steps do
	if name == "FirstPlace" then
		FIRST_PLACE = index
	end
end

local CatchToAquarium = {}

local function roundCoins(n: number): number
	if n ~= n or n < 0 or n == math.huge then
		return 0
	end
	return math.floor(n + 0.5)
end

local function placedSet(data: Profile): { [number]: boolean }
	local set: { [number]: boolean } = {}
	for _, uid in data.Aquarium.Placed do
		if uid > 0 then
			set[uid] = true
		end
	end
	return set
end

local function sortedUids(data: Profile): { number }
	local ids: { number } = {}
	for key in data.Creatures do
		local uid = tonumber(key)
		if uid ~= nil then
			table.insert(ids, uid)
		end
	end
	table.sort(ids)
	return ids
end

-- Unplaced creatures. Placed ones live in the tank, not the bucket.
function CatchToAquarium.unplacedCount(data: Profile): number
	local placed = placedSet(data)
	local count = 0
	for _, uid in sortedUids(data) do
		if placed[uid] ~= true then
			count += 1
		end
	end
	return count
end

-- 50, or 150 with the Big Bucket pass.
function CatchToAquarium.capacity(bigBucket: boolean): number
	if bigBucket then
		return Aquarium.bigBucket
	end
	return Aquarium.bucket
end

-- `held` is the live-token reservation. It is not a creature.
function CatchToAquarium.freeSlots(data: Profile, bigBucket: boolean, held: number?): number
	local reserve = held or 0
	if reserve < 0 then
		reserve = 0
	end
	return CatchToAquarium.capacity(bigBucket) - CatchToAquarium.unplacedCount(data) - reserve
end

local function pay(data: Profile, amount: number, reason: string, sku: string): boolean
	local coins = roundCoins(amount)
	if coins < 0 then
		return false
	end
	return EconomyService.creditCoins(data, coins, reason, sku)
end

local function mythicPlus(creatureId: number): boolean
	local def = Creatures.byId[creatureId]
	if def == nil then
		return true
	end
	local rarity = Rarities.byTier[def.tier]
	local mythic = Rarities.byTier.Mythic
	if rarity == nil or mythic == nil then
		return true
	end
	return rarity.index >= mythic.index
end

local function autoSellTiers(data: Profile): { [string]: boolean }?
	local mode = Settings.read(data.Settings, "AutoSell")
	if mode <= 0 then
		return nil
	end
	local allow: { [string]: boolean } = { Common = true }
	if mode >= 2 then
		allow.Uncommon = true
	end
	return allow
end

local function eligible(rec: Creature, allow: { [string]: boolean }): boolean
	if rec.l == true or rec.reserve ~= nil then
		return false
	end
	if mythicPlus(rec.id) then
		return false
	end
	local def = Creatures.byId[rec.id]
	if def == nil or allow[def.tier] ~= true then
		return false
	end
	return true
end

-- Sells the lowest-income unlocked unplaced Common (and Uncommon when that setting is on).
function CatchToAquarium.tryAutoSell(data: Profile, bigBucket: boolean): Sale?
	if CatchToAquarium.freeSlots(data, bigBucket) > 0 then
		return nil
	end
	local allow = autoSellTiers(data)
	if allow == nil then
		return nil
	end
	local placed = placedSet(data)
	local bestUid: number? = nil
	local bestIncome = math.huge
	for _, uid in sortedUids(data) do
		if placed[uid] == true then
			continue
		end
		local rec = data.Creatures[tostring(uid)]
		if rec == nil or not eligible(rec, allow) then
			continue
		end
		local income = Income.creatureIncome({
			id = rec.id,
			m = rec.m,
			s = rec.s,
			h = rec.h,
			lake = rec.lake,
		})
		if income < bestIncome or (income == bestIncome and (bestUid == nil or uid < bestUid)) then
			bestIncome = income
			bestUid = uid
		end
	end
	if bestUid == nil then
		return nil
	end
	local key = tostring(bestUid)
	local rec = data.Creatures[key]
	if rec == nil then
		return nil
	end
	local coins = roundCoins(Income.sellValue({
		id = rec.id,
		m = rec.m,
		s = rec.s,
		h = rec.h,
		lake = rec.lake,
	}))
	if not pay(data, coins, "Sell", tostring(bestUid)) then
		return nil
	end
	data.Creatures[key] = nil
	return {
		uid = bestUid,
		creatureId = rec.id,
		coins = coins,
	}
end

-- One auto-sell chance, staged until the hold still leaves a free slot.
-- A refused token does not delete a creature or pay coins.
function CatchToAquarium.prepareForToken(data: Profile, bigBucket: boolean, held: number?): (boolean, Sale?)
	if CatchToAquarium.freeSlots(data, bigBucket, held) > 0 then
		return true, nil
	end
	if CatchToAquarium.freeSlots(data, bigBucket, 0) > 0 then
		return false, nil
	end
	local draft = Snapshot.clone(data)
	local sale = CatchToAquarium.tryAutoSell(draft, bigBucket)
	if CatchToAquarium.freeSlots(draft, bigBucket, held) > 0 then
		-- any: restore copies the staged profile back onto the caller's table.
		Snapshot.restore(data :: any, draft :: any)
		return true, sale
	end
	return false, nil
end

local function copyMuts(muts: { number }): { number }
	local copy: { number } = {}
	local count = math.min(#muts, 2)
	for index = 1, count do
		copy[index] = muts[index]
	end
	return copy
end

local function allocateUid(data: Profile): number?
	local count = 0
	for _ in data.Creatures do
		count += 1
	end
	if count >= UID_MAX then
		return nil
	end
	local uid = data.NextUid
	if type(uid) ~= "number" or uid ~= uid or uid < 1 or uid > UID_MAX or uid % 1 ~= 0 then
		uid = 1
	end
	local scanned = 0
	while data.Creatures[tostring(uid)] ~= nil do
		uid += 1
		if uid > UID_MAX then
			uid = 1
		end
		scanned += 1
		if scanned > count then
			return nil
		end
	end
	return uid
end

-- Writes the record under an unused u32 uid and counts the index. Nil leaves the profile unchanged.
function CatchToAquarium.insert(data: Profile, record: Creature): number?
	local uid = allocateUid(data)
	if uid == nil then
		return nil
	end
	local nextUid = uid + 1
	if nextUid > UID_MAX then
		nextUid = 1
	end
	data.NextUid = nextUid
	local stored: Creature = {
		id = record.id,
		m = copyMuts(record.m),
		s = record.s,
		h = record.h,
		t = record.t,
		lake = record.lake,
		ob = record.ob,
		g = record.g,
		gAt = record.gAt,
		by = record.by,
		l = record.l,
		reserve = record.reserve,
	}
	data.Creatures[tostring(uid)] = stored
	local indexKey = tostring(record.id)
	data.Index[indexKey] = (data.Index[indexKey] or 0) + 1
	return uid
end

-- Removes an unplaced, unreserved creature. The index keeps the catch count.
function CatchToAquarium.remove(data: Profile, uid: number): Creature?
	local key = tostring(uid)
	local rec = data.Creatures[key]
	if rec == nil or rec.reserve ~= nil then
		return nil
	end
	if placedSet(data)[uid] == true then
		return nil
	end
	data.Creatures[key] = nil
	return rec
end

local function ensureSlots(data: Profile)
	local slots = data.Aquarium.Slots
	if slots < 1 then
		slots = 1
	end
	if slots > Aquarium.passSlotCap then
		slots = Aquarium.passSlotCap
	end
	while #data.Aquarium.Placed < slots do
		table.insert(data.Aquarium.Placed, 0)
	end
end

local function incomeOf(rec: Creature): number
	return Income.creatureIncome({
		id = rec.id,
		m = rec.m,
		s = rec.s,
		h = rec.h,
		lake = rec.lake,
	})
end

-- Fills the first empty slot, or replaces the lowest earner when this catch earns more.
function CatchToAquarium.autoPlace(data: Profile, uid: number): boolean
	local rec = data.Creatures[tostring(uid)]
	if rec == nil or rec.reserve ~= nil then
		return false
	end
	if placedSet(data)[uid] == true then
		return false
	end
	ensureSlots(data)
	local slots = math.min(data.Aquarium.Slots, #data.Aquarium.Placed)
	local incoming = incomeOf(rec)
	local emptySlot: number? = nil
	local worstSlot: number? = nil
	local worstIncome = math.huge
	local worstUid = math.huge
	for slot = 1, slots do
		local placedUid = data.Aquarium.Placed[slot]
		if placedUid == 0 then
			if emptySlot == nil then
				emptySlot = slot
			end
		else
			local placedRec = data.Creatures[tostring(placedUid)]
			local placedIncome = if placedRec ~= nil then incomeOf(placedRec) else 0
			if placedIncome < worstIncome or (placedIncome == worstIncome and placedUid < worstUid) then
				worstIncome = placedIncome
				worstUid = placedUid
				worstSlot = slot
			end
		end
	end
	if emptySlot ~= nil then
		data.Aquarium.Placed[emptySlot] = uid
		return true
	end
	if worstSlot ~= nil and incoming > worstIncome then
		data.Aquarium.Placed[worstSlot] = uid
		return true
	end
	return false
end

local function sellUid(data: Profile, uid: number, rec: Creature): boolean
	local coins = roundCoins(Income.sellValue({
		id = rec.id,
		m = rec.m,
		s = rec.s,
		h = rec.h,
		lake = rec.lake,
	}))
	if not pay(data, coins, "Sell", tostring(uid)) then
		return false
	end
	data.Creatures[tostring(uid)] = nil
	return true
end

-- First manual placement pays the Welcome Splash once and records FirstPlace.
local function grantWelcome(data: Profile): boolean
	if data.OneTime.WelcomeSplash == true then
		return true
	end
	local nextStep = Assist.advance(data.Onboarding.Step, FIRST_PLACE)
	if nextStep == data.Onboarding.Step then
		return true
	end
	if not pay(data, Onboarding.welcomeSplash, "WelcomeSplash", "WelcomeSplash") then
		return false
	end
	data.OneTime.WelcomeSplash = true
	data.Onboarding.Step = nextStep
	return true
end

local function applyPlace(data: Profile, uid: number, slot: number, bigBucket: boolean): boolean
	local rec = data.Creatures[tostring(uid)]
	if rec == nil or rec.reserve ~= nil then
		return false
	end
	if slot < 1 or slot > data.Aquarium.Slots or slot > Aquarium.passSlotCap then
		return false
	end
	if placedSet(data)[uid] == true then
		return false
	end
	ensureSlots(data)
	if slot > #data.Aquarium.Placed then
		return false
	end
	local wasFull = CatchToAquarium.freeSlots(data, bigBucket, 0) <= 0
	local previous = data.Aquarium.Placed[slot]
	data.Aquarium.Placed[slot] = uid
	if previous ~= 0 and previous ~= uid and wasFull then
		local displaced = data.Creatures[tostring(previous)]
		local allow = autoSellTiers(data)
		if displaced ~= nil and allow ~= nil and eligible(displaced, allow) then
			sellUid(data, previous, displaced)
		end
	end
	return grantWelcome(data)
end

-- Manual place. A full-bucket swap may sell only the displaced creature, and only when that creature is eligible.
-- The placement, the first-place step, and the Welcome Splash commit together.
function CatchToAquarium.place(data: Profile, uid: number, slot: number, bigBucket: boolean): (boolean, boolean)
	local before = data.Onboarding.Step
	local draft = Snapshot.clone(data)
	if not applyPlace(draft, uid, slot, bigBucket) then
		return false, false
	end
	-- any: restore copies the staged profile back onto the caller's table.
	Snapshot.restore(data :: any, draft :: any)
	return true, before < FIRST_PLACE and data.Onboarding.Step == FIRST_PLACE
end

-- Tank to bucket. `held` keeps the live token's slot. Refuses when that would overflow the bucket.
function CatchToAquarium.unplace(data: Profile, slot: number, bigBucket: boolean, held: number?): boolean
	if slot < 1 or slot > #data.Aquarium.Placed then
		return false
	end
	if data.Aquarium.Placed[slot] == 0 then
		return false
	end
	if CatchToAquarium.freeSlots(data, bigBucket, held) <= 0 then
		return false
	end
	data.Aquarium.Placed[slot] = 0
	return true
end

function CatchToAquarium.lock(data: Profile, uid: number, locked: boolean): boolean
	local rec = data.Creatures[tostring(uid)]
	if rec == nil or rec.reserve ~= nil then
		return false
	end
	rec.l = locked
	return true
end

-- Sells every uid or none. Mythic+ stays unless includeMythic is set. Duplicates refuse the call.
function CatchToAquarium.sell(data: Profile, uids: { number }, includeMythic: boolean): (boolean, number)
	local seen: { [number]: boolean } = {}
	local records: { Creature } = {}
	local coins = 0
	for _, uid in uids do
		if seen[uid] then
			return false, 0
		end
		seen[uid] = true
		local rec = data.Creatures[tostring(uid)]
		if rec == nil or rec.l == true or rec.reserve ~= nil or placedSet(data)[uid] == true then
			return false, 0
		end
		if mythicPlus(rec.id) and not includeMythic then
			return false, 0
		end
		table.insert(records, rec)
		coins += roundCoins(Income.sellValue({
			id = rec.id,
			m = rec.m,
			s = rec.s,
			h = rec.h,
			lake = rec.lake,
		}))
	end
	if #records == 0 then
		return false, 0
	end
	if not pay(data, coins, "Sell", "bulk") then
		return false, 0
	end
	for _, uid in uids do
		data.Creatures[tostring(uid)] = nil
	end
	return true, coins
end

local function logOf(rec: Creature, eventId: number?): number
	local one = Income.oneInX({
		id = rec.id,
		m = rec.m,
		s = rec.s,
		h = rec.h,
		lake = rec.lake,
	}, eventId)
	if one <= 1 then
		return 0
	end
	local log = math.log(one, 10) * 1000
	if log ~= log or log < 0 or log == math.huge then
		return 0
	end
	return math.clamp(math.floor(log + 0.5), 0, 65535)
end

local function bump(current: number, value: number): number
	if value > current then
		return value
	end
	return current
end

-- Stages the catch on a copy. A throw during placement leaves `data` untouched.
local function resolveInto(data: Profile, ctx: CatchContext, roll: RollGrant): CatchInfo?
	if Creatures.byId[roll.creatureId] == nil then
		return nil
	end
	local record: Creature = {
		id = roll.creatureId,
		m = copyMuts(roll.muts),
		s = roll.shiny,
		h = roll.huge,
		t = ctx.now,
		lake = ctx.lakeId,
		ob = Assist.isOnboardingCatch(ctx.throwIndex),
	}
	local logged = if ctx.oneInXLog ~= nil then ctx.oneInXLog else logOf(record, ctx.eventId)
	local uid = CatchToAquarium.insert(data, record)
	if uid == nil then
		return nil
	end
	local autoPlaced = false
	if Settings.read(data.Settings, "AutoPlace") == 1 then
		autoPlaced = CatchToAquarium.autoPlace(data, uid)
	end
	data.Stats.Throws += 1
	data.Onboarding.ThrowsDone += 1
	if Assist.countsForBoards(ctx.throwIndex) then
		if data.Stats.WeekId ~= ctx.weekId then
			data.Stats.WeekId = ctx.weekId
			data.Stats.WeekBestChain = 0
			data.Stats.WeekBestBounces = 0
			data.Stats.WeekRarestLog = 0
		end
		data.Stats.BestChain = bump(data.Stats.BestChain, ctx.chain.bestChain)
		data.Stats.BestBounces = bump(data.Stats.BestBounces, ctx.chain.steps)
		data.Stats.RarestLog = bump(data.Stats.RarestLog, logged)
		data.Stats.WeekBestChain = bump(data.Stats.WeekBestChain, ctx.chain.bestChain)
		data.Stats.WeekBestBounces = bump(data.Stats.WeekBestBounces, ctx.chain.steps)
		data.Stats.WeekRarestLog = bump(data.Stats.WeekRarestLog, logged)
	end
	if ctx.throwIndex == Onboarding.autoPlaceAfterThrow and Settings.read(data.Settings, "AutoPlace") == 0 then
		data.Settings.AutoPlace = 1
	end
	local stored = data.Creatures[tostring(uid)]
	return {
		uid = uid,
		creatureId = roll.creatureId,
		muts = if stored ~= nil then stored.m else copyMuts(roll.muts),
		shiny = roll.shiny,
		huge = roll.huge,
		oneInXLog = logged,
		autoPlaced = autoPlaced,
		sold = false,
		turned = GoreRules.rollTurn(
			ctx.rng,
			roll.tier,
			ctx.eventId == 1 or ctx.goreSurge == true,
			ctx.throwIndex,
			GoreRules.turnsActive(Gore.flags.enabled, Gore.flags.turns)
		),
	}
end

-- Creates the creature, updates the index and the boards, then auto-places when that setting is on.
-- The profile changes only after the whole catch, including placement, succeeds.
function CatchToAquarium.resolve(ctx: CatchContext, roll: RollGrant): CatchInfo?
	local draft = Snapshot.clone(ctx.data)
	local ok, info = pcall(resolveInto, draft, ctx, roll)
	if not ok or info == nil then
		if not ok then
			warn(`catch commit failed: {info}`)
		end
		return nil
	end
	-- any: restore copies the staged profile back onto the caller's table.
	Snapshot.restore(ctx.data :: any, draft :: any)
	return info :: CatchInfo
end

return CatchToAquarium
