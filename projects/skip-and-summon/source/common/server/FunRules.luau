--!strict

-- Fun Pack rules on the profile (data.Fun): target streaks, personal bests, secret claims,
-- the three-row challenge board and titles. Pure apart from EconomyService.creditCoins, so Lune tests
-- drive it directly. FunService owns timing, targets in flight and the world props.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local PetRules = require(script.Parent.PetRules)
local FunPack = require(ReplicatedStorage.Shared.Config.FunPack)
local Formulas = require(ReplicatedStorage.Shared.Util.Formulas)
local EconomyService = require(script.Parent.Services.EconomyService)

local FunRules = {}

export type Row = { id: string, p: number, c: boolean }

export type FunBox = {
	Seeded: boolean,
	Streak: number,
	BestStreak: number,
	TargetHits: number,
	SecretsFound: number,
	ChallengesDone: number,
	NightCatches: number,
	BestBounces: number,
	BestStuds: { [string]: number },
	Burst: number,
	Found: { [string]: number },
	Kinds: { [string]: number },
	Titles: { [string]: boolean },
	Title: string,
	Board: { At: number, Rows: { Row } },
	PayDay: number,
	PaidToday: number,
}

export type Contact = { targetId: number, impact: number }
export type Event = { code: string, key: string?, n: number, delay: number?, contact: Contact? }

export type Ctx = {
	now: number,
	rate: number,
	night: boolean,
	roll: () -> number,
}

export type ThrowFact = {
	auto: boolean,
	steps: number,
	chain: number,
	zone: string,
	perfect: boolean,
	landingStuds: number,
	laneLength: number,
	lakeId: number,
	tierIndex: number,
	mutated: boolean,
	shiny: boolean,
	huge: boolean,
	happening: boolean,
	pet: boolean,
	-- Target kind keys hit by this throw (server computed), with the bounce delay in seconds per hit.
	hits: { string },
	hitDelays: { number }?,
	contacts: { Contact }?,
	-- True when at least one target was on the lane when the stone flew.
	hadTargets: boolean,
}

type Profile = any

local COUNTERS = {
	"Streak",
	"BestStreak",
	"TargetHits",
	"SecretsFound",
	"ChallengesDone",
	"NightCatches",
	"BestBounces",
	"Burst",
	"PayDay",
	"PaidToday",
}

function FunRules.template(): FunBox
	return {
		Seeded = false,
		Streak = 0,
		BestStreak = 0,
		TargetHits = 0,
		SecretsFound = 0,
		ChallengesDone = 0,
		NightCatches = 0,
		BestBounces = 0,
		BestStuds = {},
		Burst = 0,
		Found = {},
		Kinds = {},
		Titles = {},
		Title = "",
		Board = { At = 0, Rows = {} },
		PayDay = 0,
		PaidToday = 0,
	}
end

local function whole(n: unknown, cap: number): number
	if type(n) ~= "number" or n ~= n or n < 0 then
		return 0
	end
	if n > cap then
		return cap
	end
	return math.floor(n)
end

local function safeRate(rate: number): number
	if rate ~= rate or rate < 0 or rate == math.huge then
		return 0
	end
	return rate
end

-- Fills and clamps data.Fun. Unknown titles, secrets, spots and challenge ids are dropped.
-- First run copies the existing best bounce so old saves do not get a free "new best".
function FunRules.sanitize(data: Profile): FunBox
	local box = data.Fun
	if type(box) ~= "table" then
		box = FunRules.template()
		data.Fun = box
	end
	local fresh = FunRules.template() :: any
	for key, value in fresh do
		if type(box[key]) ~= type(value) then
			box[key] = value
		end
	end
	for _, key in COUNTERS do
		box[key] = whole(box[key], 2 ^ 40)
	end
	box.Streak = math.min(box.Streak, FunPack.streakCap)
	box.Burst = math.min(box.Burst, FunPack.burstCap)
	for key, value in box.Found do
		if FunPack.spotByKey[key] == nil or type(value) ~= "number" then
			box.Found[key] = nil
		end
	end
	for key in box.Kinds do
		if FunPack.secretByKey[key] == nil then
			box.Kinds[key] = nil
		end
	end
	for key in box.Titles do
		if FunPack.titleByKey[key] == nil then
			box.Titles[key] = nil
		end
	end
	if box.Title ~= "" and box.Titles[box.Title] ~= true then
		box.Title = ""
	end
	local rows: { Row } = {}
	for _, row in box.Board.Rows do
		if type(row) == "table" and FunPack.challengeById[row.id] ~= nil and #rows < FunPack.active then
			table.insert(rows, { id = row.id, p = whole(row.p, 65535), c = row.c == true })
		end
	end
	box.Board.Rows = rows
	box.Board.At = whole(box.Board.At, 2 ^ 40)
	if #rows == 0 then
		box.Board.At = 0
	end
	if not box.Seeded then
		local stats = data.Stats
		if type(stats) == "table" and type(stats.BestBounces) == "number" then
			box.BestBounces = math.max(box.BestBounces, whole(stats.BestBounces, 65535))
		end
		box.Seeded = true
	end
	return box
end

local function giveItem(data: Profile, key: string, count: number)
	if count <= 0 then
		return
	end
	data.Items[key] = math.min(FunPack.itemCap, (data.Items[key] or 0) + count)
end

local function credit(data: Profile, minutes: number, rate: number, sku: string): number
	if minutes <= 0 then
		return 0
	end
	local coins = Formulas.incomeMinutes(safeRate(rate), minutes, FunPack.coinFloor)
	if EconomyService.creditCoins(data, coins, "Fun", sku) then
		return coins
	end
	return 0
end

function FunRules.luckMult(data: Profile): number
	local box = data.Fun
	if type(box) == "table" and type(box.Burst) == "number" and box.Burst > 0 then
		return FunPack.luckBurstMult
	end
	return 1
end

-- Titles earned by the current counters. Returns newly unlocked keys in file order.
function FunRules.checkTitles(box: FunBox): { string }
	local kinds = 0
	for _, count in box.Kinds do
		if count > 0 then
			kinds += 1
		end
	end
	local value: { [string]: number } = {
		challengesDone = box.ChallengesDone,
		targetHits = box.TargetHits,
		bestStreak = box.BestStreak,
		secretsFound = box.SecretsFound,
		secretKinds = kinds,
		nightCatches = box.NightCatches,
		bestBounces = box.BestBounces,
	}
	local unlocked: { string } = {}
	for _, def in FunPack.titles do
		if box.Titles[def.key] ~= true and (value[def.earn.kind] or 0) >= def.earn.count then
			box.Titles[def.key] = true
			table.insert(unlocked, def.key)
		end
	end
	return unlocked
end

local function eligible(night: boolean, exclude: { [string]: boolean }): { FunPack.ChallengeDef }
	local list: { FunPack.ChallengeDef } = {}
	for _, def in FunPack.challenges do
		if exclude[def.id] ~= true and (night or not def.nightOnly) then
			table.insert(list, def)
		end
	end
	return list
end

local function pickRow(night: boolean, exclude: { [string]: boolean }, roll: () -> number): Row?
	local pool = eligible(night, exclude)
	local total = 0
	for _, def in pool do
		total += def.weight
	end
	if total <= 0 then
		return nil
	end
	local at = math.clamp(roll(), 0, 0.999999) * total
	for _, def in pool do
		at -= def.weight
		if at < 0 then
			return { id = def.id, p = 0, c = false }
		end
	end
	local last = pool[#pool]
	return { id = last.id, p = 0, c = false }
end

-- Keeps the board current: a full reroll every rerollSec, and at day an unfinished night-only row
-- is swapped for a day row (same timer). Returns true when rows changed.
function FunRules.syncBoard(box: FunBox, ctx: Ctx): boolean
	local board = box.Board
	local changed = false
	if board.At <= 0 or ctx.now - board.At >= FunPack.rerollSec or ctx.now < board.At - 60 then
		local rows: { Row } = {}
		local taken: { [string]: boolean } = {}
		for _ = 1, FunPack.active do
			local row = pickRow(ctx.night, taken, ctx.roll)
			if row == nil then
				break
			end
			taken[row.id] = true
			table.insert(rows, row)
		end
		board.Rows = rows
		board.At = ctx.now
		changed = true
	end
	if not ctx.night then
		local taken: { [string]: boolean } = {}
		for _, row in board.Rows do
			taken[row.id] = true
		end
		for i, row in board.Rows do
			local def = FunPack.challengeById[row.id]
			if def ~= nil and def.nightOnly and not row.c then
				local swap = pickRow(false, taken, ctx.roll)
				if swap ~= nil then
					taken[swap.id] = true
					board.Rows[i] = swap
					changed = true
				end
			end
		end
	end
	return changed
end

function FunRules.boardEndsAt(box: FunBox): number
	return box.Board.At + FunPack.rerollSec
end

local function payChallenge(data: Profile, box: FunBox, def: FunPack.ChallengeDef, ctx: Ctx): number
	local day = math.floor(ctx.now / 86400)
	if box.PayDay ~= day then
		box.PayDay = day
		box.PaidToday = 0
	end
	box.PaidToday += 1
	local minutes = def.reward.minutes
	if box.PaidToday > FunPack.dailyFullPay then
		minutes *= FunPack.overCapMult
	end
	giveItem(data, "LuckyBait", def.reward.bait)
	giveItem(data, "LuckPotionEarned", def.reward.potion)
	return credit(data, minutes, ctx.rate, def.id)
end

-- Adds progress of one counter kind to every open row. amountOf(def) returns the step for that row
-- (rows with a param read it there). Night-only rows move only at night.
local function advance(
	data: Profile,
	box: FunBox,
	ctx: Ctx,
	amountOf: (FunPack.ChallengeDef) -> number,
	events: { Event }
)
	for _, row in box.Board.Rows do
		if row.c then
			continue
		end
		local def = FunPack.challengeById[row.id]
		if def == nil or (def.nightOnly and not ctx.night) then
			continue
		end
		local step = amountOf(def)
		if def.kind == "targetStreak" then
			-- Progress is the best streak reached while the row is open.
			if step > row.p then
				row.p = math.min(step, 65535)
			end
		elseif step > 0 then
			row.p = math.min(row.p + step, 65535)
		end
		if row.p >= def.target then
			row.p = def.target
			row.c = true
			box.ChallengesDone += 1
			local coins = payChallenge(data, box, def, ctx)
			table.insert(events, { code = "Challenge", key = def.id, n = coins })
		end
	end
end

local function titles(box: FunBox, events: { Event })
	for _, key in FunRules.checkTitles(box) do
		table.insert(events, { code = "Title", key = key, n = 0 })
	end
end

local function addBurst(box: FunBox, throws: number): number
	local added = math.min(FunPack.burstCap - box.Burst, throws)
	box.Burst += added
	return added
end

local function indexBonus(data: Profile): number
	local extra = PetRules.sum(data).extraThrows
	if extra == 0 then
		return 0
	end
	local species = 0
	for _, def in Creatures.list do
		if (data.Index[tostring(def.id)] or 0) > 0 then
			species += 1
		end
	end
	return PetRules.indexThrows(extra, species)
end

local function grantTargetReward(
	data: Profile,
	box: FunBox,
	def: FunPack.TargetDef,
	ctx: Ctx,
	delay: number,
	contact: Contact?,
	events: { Event }
)
	local reward = def.reward
	local n = 0
	if reward.kind == "coins" then
		n = credit(data, reward.minutes or 0, ctx.rate, def.key)
	elseif reward.kind == "luckBurst" then
		n = addBurst(box, (reward.throws or 1) + PetRules.sum(data).extraThrows)
	elseif reward.kind == "bait" then
		n = reward.count or 1
		giveItem(data, "LuckyBait", n)
	elseif reward.kind == "streakBoost" then
		n = reward.steps or 1
		box.Streak = math.min(FunPack.streakCap, box.Streak + n)
	end
	table.insert(events, { code = "Hit", key = def.key, n = n, delay = delay, contact = contact })
end

-- One committed throw. Returns the events FunService turns into pings.
function FunRules.applyThrow(data: Profile, fact: ThrowFact, ctx: Ctx): { Event }
	local box = FunRules.sanitize(data)
	local events: { Event } = {}
	FunRules.syncBoard(box, ctx)
	if box.Burst > 0 then
		box.Burst -= 1
	end

	local hitCount = 0
	if not fact.auto then
		local valid: { { def: FunPack.TargetDef, delay: number, contact: Contact? } } = {}
		for i, key in fact.hits do
			local def = FunPack.targetByKey[key]
			if def ~= nil and #valid < FunPack.maxPerLane then
				local d = if fact.hitDelays ~= nil then fact.hitDelays[i] else nil
				table.insert(valid, {
					def = def,
					delay = if type(d) == "number" and d == d then math.max(0, d) else 0,
					contact = if fact.contacts then fact.contacts[i] else nil,
				})
			end
		end
		hitCount = #valid
		if hitCount > 0 then
			local previous = box.Streak
			box.Streak = math.min(FunPack.streakCap, box.Streak + 1)
			for _, hit in valid do
				box.TargetHits += 1
				grantTargetReward(data, box, hit.def, ctx, hit.delay, hit.contact, events)
			end
			local throws = FunPack.streakReward(previous, box.Streak, indexBonus(data))
			if throws > 0 then
				table.insert(events, { code = "Streak", n = addBurst(box, throws) })
			end
		elseif fact.hadTargets and box.Streak > 0 then
			if box.Streak >= 2 then
				table.insert(events, { code = "Break", n = box.Streak })
			end
			box.Streak = 0
		end
		box.BestStreak = math.max(box.BestStreak, box.Streak)
	end

	local pbMinutes = FunPack.personalBest.minutesReward
	local steps = whole(fact.steps, 65535)
	if steps > box.BestBounces then
		local had = box.BestBounces
		box.BestBounces = steps
		if had > 0 then
			local coins = credit(data, pbMinutes, ctx.rate, "bestBounce")
			table.insert(events, { code = "BestBounce", n = steps, key = tostring(coins) })
		end
	end
	local lakeKey = tostring(fact.lakeId)
	local studs = whole(fact.landingStuds, 1e6)
	local prior = box.BestStuds[lakeKey] or 0
	if studs > prior then
		box.BestStuds[lakeKey] = studs
		if prior > 0 then
			local coins = credit(data, pbMinutes, ctx.rate, "bestDistance")
			table.insert(events, { code = "BestDist", n = studs, key = tostring(coins) })
		end
	end

	if ctx.night then
		box.NightCatches += 1
	end

	local length = if fact.laneLength > 0 then fact.laneLength else 1
	advance(data, box, ctx, function(def)
		local kind = def.kind
		local param = def.param or 0
		if kind == "throws" then
			return 1
		elseif kind == "bounces" then
			return steps
		elseif kind == "perfect" then
			return if fact.perfect then 1 else 0
		elseif kind == "chainAtLeast" then
			return if fact.chain >= param then 1 else 0
		elseif kind == "shoreLanding" then
			return if fact.zone == "Shore" then 1 else 0
		elseif kind == "distanceAtLeast" then
			return if fact.landingStuds >= param * length then 1 else 0
		elseif kind == "targetHits" then
			return hitCount
		elseif kind == "targetStreak" then
			return if fact.auto then 0 else box.Streak
		elseif kind == "nightCatches" then
			return if ctx.night then 1 else 0
		elseif kind == "tierAtLeast" then
			return if fact.tierIndex >= param then 1 else 0
		elseif kind == "mutatedCatches" then
			return if fact.mutated then 1 else 0
		elseif kind == "shinyOrHuge" then
			return if fact.shiny or fact.huge then 1 else 0
		elseif kind == "petCatch" then
			return if fact.pet then 1 else 0
		elseif kind == "happeningCatches" then
			return if fact.happening then 1 else 0
		end
		return 0
	end, events)
	titles(box, events)
	return events
end

-- Seconds until a spot can be claimed again by this player (0 when ready).
function FunRules.waitFor(box: FunBox, spotKey: string, now: number): number
	local spot = FunPack.spotByKey[spotKey]
	if spot == nil then
		return math.huge
	end
	local def = FunPack.secretByKey[spot.secret]
	local last = box.Found[spotKey]
	if def == nil or last == nil then
		return 0
	end
	return math.max(0, last + def.respawnSec - now)
end

-- One secret pickup. Rejects unknown spots, night-only finds by day and spots still on their timer.
-- Returns ok, reason ("unknown" | "night" | "wait"), events.
function FunRules.claimSecret(data: Profile, spotKey: string, ctx: Ctx): (boolean, string?, { Event })
	local box = FunRules.sanitize(data)
	local events: { Event } = {}
	local spot = FunPack.spotByKey[spotKey]
	local def = if spot ~= nil then FunPack.secretByKey[spot.secret] else nil
	if spot == nil or def == nil then
		return false, "unknown", events
	end
	if def.nightOnly and not ctx.night then
		return false, "night", events
	end
	local wait = FunRules.waitFor(box, spotKey, ctx.now)
	if wait > 0 then
		table.insert(events, { code = "Wait", key = def.key, n = math.ceil(wait) })
		return false, "wait", events
	end
	FunRules.syncBoard(box, ctx)
	box.Found[spotKey] = math.floor(ctx.now)
	box.SecretsFound += 1
	box.Kinds[def.key] = (box.Kinds[def.key] or 0) + 1
	local rare = ctx.roll() < def.rareChance
	local mult = if rare then 2 else 1
	local reward = def.reward
	local n = 0
	if reward.kind == "coins" then
		n = credit(data, (reward.minutes or 0) * mult, ctx.rate, def.key)
	elseif reward.kind == "bait" then
		n = (reward.count or 1) * mult
		giveItem(data, "LuckyBait", n)
	elseif reward.kind == "potion" then
		n = (reward.count or 1) * mult
		giveItem(data, "LuckPotionEarned", n)
	elseif reward.kind == "luckBurst" then
		n = addBurst(box, (reward.throws or 1) * mult + PetRules.sum(data).extraThrows)
	end
	table.insert(events, { code = if rare then "SecretRare" else "Secret", key = def.key, n = n })
	advance(data, box, ctx, function(row)
		return if row.kind == "secretsFound" then 1 else 0
	end, events)
	titles(box, events)
	return true, nil, events
end

-- Wear an earned title, or clear with "".
function FunRules.wear(data: Profile, key: string): boolean
	local box = FunRules.sanitize(data)
	if key == "" then
		box.Title = ""
		return true
	end
	if box.Titles[key] ~= true then
		return false
	end
	box.Title = key
	return true
end

return FunRules
