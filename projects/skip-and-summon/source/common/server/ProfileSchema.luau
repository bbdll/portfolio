--!strict

-- v3 persists night claims and paid balances. Products were disabled in v2, so existing coins remain earned.
-- ProfileStore template v3. Store `SkipSummon_PlayerData`, key `Player_<UserId>` (GDD §14.4).
-- Only the exact retired TD layouts (v1 currency map, v2 order log) are imported.
-- Any other version above the latest is rejected before conversion, even if it still has old field names.
-- FirstJoin is seconds since the Unix epoch for this experience, stamped once on the server.
-- v1 player profiles gain Gore and Settings.Spooky. HookSeen is true when onboarding already finished.

local GoreRules = require(script.Parent.GoreRules)

local LATEST_VERSION = 3

export type CreatureRecord = {
	id: number,
	m: { number },
	s: boolean,
	h: boolean,
	t: number,
	lake: number,
	ob: boolean,
	g: boolean?,
	gAt: number?,
	by: string?,
	l: boolean?,
	reserve: string?,
}

export type QuestProgress = {
	id: string,
	p: number,
	c: boolean,
	-- Chain quests store the target from the lake of the throw that set `p`.
	goal: number?,
}

export type ProfileData = {
	Version: number,
	PaidCoins: number,
	NightClaims: { [string]: { [string]: boolean } },
	Coins: number,
	LifetimeCoins: number,
	Gear: {
		Stones: { [string]: boolean },
		Launchers: { [string]: boolean },
		Stone: number,
		Launcher: number,
	},
	Aquarium: {
		Slots: number,
		Filter: number,
		NightLight: number,
		Placed: { number },
		Decor: { number },
	},
	Creatures: { [string]: CreatureRecord },
	NextUid: number,
	Index: { [string]: number },
	Lakes: {
		Unlocked: { [string]: boolean },
		Current: number,
	},
	Items: {
		LuckyBait: number,
		LuckPotionEarned: number,
		LuckPotionPaid: number,
		SuperLuckEarned: number,
		SuperLuckPaid: number,
	},
	Boosts: {
		Earned: { [string]: number },
		Paid: { [string]: number },
	},
	Stats: {
		Throws: number,
		BestChain: number,
		BestBounces: number,
		RarestLog: number,
		WeekId: number,
		WeekBestChain: number,
		WeekBestBounces: number,
		WeekRarestLog: number,
		ShellsGiven: number,
		ShellsReceived: number,
		ShellsWeek: number,
		ShellsWeekId: number,
	},
	Login: {
		Streak: number,
		Best: number,
		LastDay: number,
		GraceUsedCycle: boolean,
	},
	Quests: {
		DayId: number,
		Daily: { QuestProgress },
		WeekId: number,
		Weekly: { QuestProgress },
	},
	Social: {
		ShellDay: number,
		ShellsToday: { [string]: boolean },
		-- Counted aquarium votes received today. These are not game likes or favorites.
		CountedToday: number,
		GiftDay: number,
		GiftsSent: number,
		GiftsReceived: number,
		Outbox: { { id: string, uid: number, to: number, state: string, expiresAt: number? } },
		Inbox: { [string]: number },
		ReferralDone: boolean,
		Referrer: number,
		ReferralSent: boolean,
		ReferredPlayers: { [string]: boolean },
		ReferralsRewarded: number,
		VisitDay: number,
		Visited: { [string]: boolean },
	},
	Offline: {
		PaidThrough: number,
		Rate: number,
		NightLight: number,
		DoubleOffline: boolean,
		CoinsPass: boolean,
		Pending: number,
		BalanceAtPaidThrough: number,
	},
	Onboarding: {
		Step: number,
		ThrowsDone: number,
	},
	Gore: {
		HookSeen: boolean,
		Jawbeads: number,
		LifetimeJawbeads: number,
		JawbeadsDay: number,
		JawbeadsToday: number,
		Grabs: number,
		Fends: number,
		FendRewardsHour: number,
		FendHourStart: number,
	},
	Pets: {
		Owned: { [string]: { id: number } },
		Equipped: { string },
		NextUid: number,
		Seen: { [string]: number },
		Unlocks: { [string]: boolean },
	},
	Fun: {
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
		Board: { At: number, Rows: { { id: string, p: number, c: boolean } } },
		PayDay: number,
		PaidToday: number,
	},
	Cosmetics: {
		Owned: { [string]: boolean },
		Trail: string,
		Splash: string,
		Theme: string,
	},
	Event: {
		Id: string,
		Shards: number,
		Claimed: { [string]: boolean },
	},
	Codes: { [string]: boolean },
	Settings: { [string]: number },
	Purchases: {
		Ring: { string },
		Head: number,
		Set: { [string]: boolean },
	},
	ServerLuck: { [string]: { state: string, activatedAt: number, endsAt: number } },
	OneTime: { [string]: boolean },
	-- Repeat coin compensation for an owned one-time product. At most once per key.
	OneTimeComp: { [string]: boolean },
	PlaytimeSec: number,
	FirstJoin: number,
}

local function zeros(count: number): { number }
	local list: { number } = {}
	for index = 1, count do
		list[index] = 0
	end
	return list
end

local TEMPLATE: ProfileData = {
	Version = LATEST_VERSION,
	Coins = 0,
	PaidCoins = 0,
	NightClaims = {},
	LifetimeCoins = 0,
	Gear = {
		Stones = { Pebble = true },
		Launchers = { Hand = true },
		Stone = 1,
		Launcher = 1,
	},
	Aquarium = {
		Slots = 6,
		Filter = 0,
		NightLight = 0,
		Placed = zeros(6),
		Decor = zeros(6),
	},
	Creatures = {},
	NextUid = 1,
	Index = {},
	Lakes = {
		Unlocked = { ["1"] = true },
		Current = 1,
	},
	Items = {
		LuckyBait = 0,
		LuckPotionEarned = 0,
		LuckPotionPaid = 0,
		SuperLuckEarned = 0,
		SuperLuckPaid = 0,
	},
	Boosts = {
		Earned = {},
		Paid = {},
	},
	Stats = {
		Throws = 0,
		BestChain = 0,
		BestBounces = 0,
		RarestLog = 0,
		WeekId = 0,
		WeekBestChain = 0,
		WeekBestBounces = 0,
		WeekRarestLog = 0,
		ShellsGiven = 0,
		ShellsReceived = 0,
		ShellsWeek = 0,
		ShellsWeekId = 0,
	},
	Login = {
		Streak = 0,
		Best = 0,
		LastDay = 0,
		GraceUsedCycle = false,
	},
	Quests = {
		DayId = 0,
		Daily = {},
		WeekId = 0,
		Weekly = {},
	},
	Social = {
		ShellDay = 0,
		ShellsToday = {},
		CountedToday = 0,
		GiftDay = 0,
		GiftsSent = 0,
		GiftsReceived = 0,
		Outbox = {},
		Inbox = {},
		ReferralDone = false,
		Referrer = 0,
		ReferralSent = false,
		ReferredPlayers = {},
		ReferralsRewarded = 0,
		VisitDay = 0,
		Visited = {},
	},
	Offline = {
		PaidThrough = 0,
		Rate = 0,
		NightLight = 0,
		DoubleOffline = false,
		CoinsPass = false,
		Pending = 0,
		BalanceAtPaidThrough = 0,
	},
	Onboarding = {
		Step = 0,
		ThrowsDone = 0,
	},
	Gore = {
		HookSeen = false,
		Jawbeads = 0,
		LifetimeJawbeads = 0,
		JawbeadsDay = 0,
		JawbeadsToday = 0,
		Grabs = 0,
		Fends = 0,
		FendRewardsHour = 0,
		FendHourStart = 0,
	},
	Pets = {
		Owned = {},
		Equipped = {},
		NextUid = 1,
		Seen = {},
		Unlocks = {},
	},
	Fun = {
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
	},
	Cosmetics = {
		Owned = {},
		Trail = "",
		Splash = "",
		Theme = "",
	},
	Event = {
		Id = "",
		Shards = 0,
		Claimed = {},
	},
	Codes = {},
	Settings = {
		Shake = 60,
		Music = 60,
		SFX = 80,
		UI = 70,
		Flashes = 0,
		Numbers = 1,
		ClipCam = 1,
		SkipSpeed = 1,
		AutoPlace = 0,
		AutoSell = 1,
		AutoSkip = 0,
		ShowStones = 1,
		Announcements = 1,
		Spooky = 0,
	},
	Purchases = {
		Ring = {},
		Head = 0,
		Set = {},
	},
	ServerLuck = {},
	OneTime = {},
	-- Missing on older saves. migrate fills {} so compensation has not been paid.
	OneTimeComp = {},
	PlaytimeSec = 0,
	FirstJoin = 0,
}

local ProfileSchema = {
	Version = LATEST_VERSION,
}

local function deepCopy(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local copy: { [unknown]: unknown } = {}
	for key, child in value :: { [unknown]: unknown } do
		copy[key] = deepCopy(child)
	end
	return copy
end

function ProfileSchema.template(): ProfileData
	return deepCopy(TEMPLATE) :: ProfileData
end

local function isSafeCoin(value: unknown): boolean
	if type(value) ~= "number" then
		return false
	end
	return value == value and value ~= math.huge and value ~= -math.huge and value % 1 == 0 and value >= 0
end

local function stringList(value: unknown): { string }
	local list: { string } = {}
	if type(value) ~= "table" then
		return list
	end
	for _, id in value :: { unknown } do
		if type(id) == "string" then
			table.insert(list, id)
		end
	end
	return list
end

-- Legacy `{ [purchaseId]: true }` maps have no insertion order. Sort so the ring is stable.
local function toOrder(value: unknown): { string }
	if type(value) ~= "table" then
		return {}
	end
	local record = value :: { [unknown]: unknown }
	if type(record.Order) == "table" then
		return stringList(record.Order)
	end
	if type(record.Ring) == "table" then
		return stringList(record.Ring)
	end
	local order: { string } = {}
	for key, present in record do
		if present == true and type(key) == "string" then
			table.insert(order, key)
		end
	end
	table.sort(order)
	return order
end

local MAX_SAFE_INT = 9007199254740991
local ITEM_CAP = 99
local CREATURE_CAP = 180
local RING_CAP = 300

local function isSafeInt(value: unknown, minValue: number, maxValue: number): boolean
	if type(value) ~= "number" then
		return false
	end
	return value == value
		and value ~= math.huge
		and value ~= -math.huge
		and value % 1 == 0
		and value >= minValue
		and value <= maxValue
end

local function hasPlayerShape(data: { [string]: unknown }): boolean
	return type(data.Creatures) == "table"
		or type(data.Gear) == "table"
		or type(data.Aquarium) == "table"
		or type(data.Lakes) == "table"
end

-- Retired TD saves only. A newer profile that still mentions Currency is not this layout.
local function isExactLegacy(data: { [string]: unknown }): boolean
	local version = data.Version
	if version ~= 1 and version ~= 2 then
		return false
	end
	if hasPlayerShape(data) then
		return false
	end
	if version == 2 then
		local purchases = data.Purchases
		if type(purchases) ~= "table" then
			return false
		end
		local record = purchases :: { [string]: unknown }
		return type(record.Order) == "table" and type(data.Currency) == "table"
	end
	if
		type(data.Currency) ~= "table"
		and type(data.Pity) ~= "table"
		and data.RewardedMatches == nil
		and data.Inventory == nil
	then
		return false
	end
	local purchases = data.Purchases
	if type(purchases) == "table" then
		local record = purchases :: { [string]: unknown }
		if record.Ring ~= nil or record.Set ~= nil then
			return false
		end
	end
	return true
end

local function validNumberList(value: unknown, maxLen: number, minValue: number, maxValue: number): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key, child in value :: { [unknown]: unknown } do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
			return false
		end
		count += 1
		if count > maxLen or not isSafeInt(child, minValue, maxValue) then
			return false
		end
	end
	return true
end

local function validBoolMap(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	for key, child in value :: { [unknown]: unknown } do
		if type(key) ~= "string" or type(child) ~= "boolean" then
			return false
		end
	end
	return true
end

local function validNumberMap(value: unknown, minValue: number, maxValue: number): boolean
	if type(value) ~= "table" then
		return false
	end
	for key, child in value :: { [unknown]: unknown } do
		if type(key) ~= "string" or not isSafeInt(child, minValue, maxValue) then
			return false
		end
	end
	return true
end

local function validCreature(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local row = value :: { [string]: unknown }
	if not isSafeInt(row.id, 1, 100000) then
		return false
	end
	if not validNumberList(row.m, 2, 0, 255) then
		return false
	end
	if type(row.s) ~= "boolean" or type(row.h) ~= "boolean" or type(row.ob) ~= "boolean" then
		return false
	end
	if not isSafeInt(row.t, 0, MAX_SAFE_INT) or not isSafeInt(row.lake, 0, 6) then
		return false
	end
	if row.l ~= nil and type(row.l) ~= "boolean" then
		return false
	end
	if row.g ~= nil and type(row.g) ~= "boolean" then
		return false
	end
	if row.gAt ~= nil and not isSafeInt(row.gAt, 0, MAX_SAFE_INT) then
		return false
	end
	if row.by ~= nil and type(row.by) ~= "string" then
		return false
	end
	if row.reserve ~= nil and type(row.reserve) ~= "string" then
		return false
	end
	return true
end

local function validCreatures(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key, child in value :: { [unknown]: unknown } do
		if type(key) ~= "string" or not validCreature(child) then
			return false
		end
		count += 1
		if count > CREATURE_CAP then
			return false
		end
	end
	return true
end

local function validPurchases(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local row = value :: { [string]: unknown }
	local ring = row.Ring
	if type(ring) ~= "table" then
		return false
	end
	local count = 0
	for key, id in ring :: { [unknown]: unknown } do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or type(id) ~= "string" or id == "" or #id > 128 then
			return false
		end
		count += 1
		if count > RING_CAP then
			return false
		end
	end
	if not isSafeInt(row.Head, 0, RING_CAP) then
		return false
	end
	return validBoolMap(row.Set)
end

local function validGore(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local row = value :: { [string]: unknown }
	if type(row.HookSeen) ~= "boolean" then
		return false
	end
	for _, key in
		{
			"Jawbeads",
			"LifetimeJawbeads",
			"JawbeadsDay",
			"JawbeadsToday",
			"Grabs",
			"Fends",
			"FendRewardsHour",
			"FendHourStart",
		}
	do
		if not isSafeInt(row[key], 0, MAX_SAFE_INT) then
			return false
		end
	end
	return true
end

-- Types and bounds of a filled current record. A wrong type is rejected; missing keys are filled first.
-- Pets box (Config/Pets ids are checked by PetRules.sanitize, not here).
local function validPets(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local row = value :: { [string]: unknown }
	if not isSafeInt(row.NextUid, 1, MAX_SAFE_INT) then
		return false
	end
	if type(row.Owned) ~= "table" or type(row.Equipped) ~= "table" then
		return false
	end
	local count = 0
	for key, rec in row.Owned :: { [unknown]: unknown } do
		count += 1
		if type(key) ~= "string" or type(rec) ~= "table" or count > 200 then
			return false
		end
		if not isSafeInt((rec :: { [string]: unknown }).id, 1, 65535) then
			return false
		end
	end
	for _, uid in row.Equipped :: { unknown } do
		if type(uid) ~= "string" then
			return false
		end
	end
	if #(row.Equipped :: { unknown }) > 8 then
		return false
	end
	return validNumberMap(row.Seen, 0, MAX_SAFE_INT) and validBoolMap(row.Unlocks)
end

-- Fun Pack box (ids are checked by FunRules.sanitize, not here). Old saves get it from the template fill.
local function validFun(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local row = value :: { [string]: unknown }
	for _, key in
		{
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
	do
		if not isSafeInt(row[key], 0, MAX_SAFE_INT) then
			return false
		end
	end
	if type(row.Seeded) ~= "boolean" or type(row.Title) ~= "string" or #(row.Title :: string) > 64 then
		return false
	end
	if not validNumberMap(row.BestStuds, 0, MAX_SAFE_INT) or not validNumberMap(row.Found, 0, MAX_SAFE_INT) then
		return false
	end
	if not validNumberMap(row.Kinds, 0, MAX_SAFE_INT) or not validBoolMap(row.Titles) then
		return false
	end
	local board = row.Board
	if type(board) ~= "table" then
		return false
	end
	local b = board :: { [string]: unknown }
	if not isSafeInt(b.At, 0, MAX_SAFE_INT) or type(b.Rows) ~= "table" then
		return false
	end
	local count = 0
	for _, entry in b.Rows :: { unknown } do
		count += 1
		if type(entry) ~= "table" or count > 6 then
			return false
		end
		local e = entry :: { [string]: unknown }
		if type(e.id) ~= "string" or type(e.c) ~= "boolean" or not isSafeInt(e.p, 0, 65535) then
			return false
		end
	end
	return true
end

local function validateV1(data: { [string]: unknown }): string?
	if data.Version ~= LATEST_VERSION then
		return "malformed"
	end
	if not isSafeInt(data.Coins, 0, MAX_SAFE_INT) or not isSafeInt(data.LifetimeCoins, 0, MAX_SAFE_INT) then
		return "malformed"
	end
	if not isSafeInt(data.PaidCoins, 0, data.Coins :: number) or type(data.NightClaims) ~= "table" then
		return "malformed"
	end
	local slots = 0
	for slot, targets in data.NightClaims :: { [string]: unknown } do
		slots += 1
		if slots > 1 or type(slot) ~= "string" or not validBoolMap(targets) then
			return "malformed"
		end
	end
	if not isSafeInt(data.NextUid, 1, MAX_SAFE_INT) then
		return "malformed"
	end
	if not isSafeInt(data.PlaytimeSec, 0, MAX_SAFE_INT) or not isSafeInt(data.FirstJoin, 0, MAX_SAFE_INT) then
		return "malformed"
	end
	local items = data.Items
	if type(items) ~= "table" then
		return "malformed"
	end
	local itemRow = items :: { [string]: unknown }
	for _, key in { "LuckyBait", "LuckPotionEarned", "LuckPotionPaid", "SuperLuckEarned", "SuperLuckPaid" } do
		if not isSafeInt(itemRow[key], 0, ITEM_CAP) then
			return "malformed"
		end
	end
	local gear = data.Gear
	if type(gear) ~= "table" then
		return "malformed"
	end
	local gearRow = gear :: { [string]: unknown }
	if not validBoolMap(gearRow.Stones) or not validBoolMap(gearRow.Launchers) then
		return "malformed"
	end
	if not isSafeInt(gearRow.Stone, 1, 16) or not isSafeInt(gearRow.Launcher, 1, 16) then
		return "malformed"
	end
	local aquarium = data.Aquarium
	if type(aquarium) ~= "table" then
		return "malformed"
	end
	local tank = aquarium :: { [string]: unknown }
	if
		not isSafeInt(tank.Slots, 6, 30)
		or not isSafeInt(tank.Filter, 0, 50)
		or not isSafeInt(tank.NightLight, 0, 4)
	then
		return "malformed"
	end
	if not validNumberList(tank.Placed, 30, 0, MAX_SAFE_INT) or not validNumberList(tank.Decor, 6, 0, 255) then
		return "malformed"
	end
	if not validCreatures(data.Creatures) or not validNumberMap(data.Index, 0, MAX_SAFE_INT) then
		return "malformed"
	end
	local lakes = data.Lakes
	if type(lakes) ~= "table" then
		return "malformed"
	end
	local lakeRow = lakes :: { [string]: unknown }
	if not validBoolMap(lakeRow.Unlocked) or not isSafeInt(lakeRow.Current, 1, 6) then
		return "malformed"
	end
	if not validPurchases(data.Purchases) or not validNumberMap(data.Settings, 0, 100) then
		return "malformed"
	end
	local spooky = (data.Settings :: { [string]: unknown }).Spooky
	if spooky ~= 0 and spooky ~= 1 then
		return "malformed"
	end
	if not validGore(data.Gore) then
		return "malformed"
	end
	local boosts = data.Boosts
	if type(boosts) ~= "table" then
		return "malformed"
	end
	local boostRow = boosts :: { [string]: unknown }
	if not validNumberMap(boostRow.Earned, 0, MAX_SAFE_INT) or not validNumberMap(boostRow.Paid, 0, MAX_SAFE_INT) then
		return "malformed"
	end
	local offline = data.Offline
	if type(offline) ~= "table" then
		return "malformed"
	end
	local offlineRow = offline :: { [string]: unknown }
	if
		not isSafeInt(offlineRow.PaidThrough, 0, MAX_SAFE_INT)
		or not isSafeInt(offlineRow.Rate, 0, MAX_SAFE_INT)
		or not isSafeInt(offlineRow.NightLight, 0, 4)
		or type(offlineRow.DoubleOffline) ~= "boolean"
		or type(offlineRow.CoinsPass) ~= "boolean"
		or not isSafeInt(offlineRow.Pending, 0, MAX_SAFE_INT)
		or not isSafeInt(offlineRow.BalanceAtPaidThrough, 0, MAX_SAFE_INT)
	then
		return "malformed"
	end
	local login = data.Login
	if type(login) ~= "table" then
		return "malformed"
	end
	local loginRow = login :: { [string]: unknown }
	-- Streak is the current run, which continues past 7. The reward day is `(Streak - 1) % 7 + 1`.
	if
		not isSafeInt(loginRow.Streak, 0, MAX_SAFE_INT)
		or not isSafeInt(loginRow.Best, 0, MAX_SAFE_INT)
		or not isSafeInt(loginRow.LastDay, 0, MAX_SAFE_INT)
		or type(loginRow.GraceUsedCycle) ~= "boolean"
	then
		return "malformed"
	end
	local onboarding = data.Onboarding
	if type(onboarding) ~= "table" then
		return "malformed"
	end
	local onboardingRow = onboarding :: { [string]: unknown }
	if not isSafeInt(onboardingRow.Step, 0, 13) or not isSafeInt(onboardingRow.ThrowsDone, 0, MAX_SAFE_INT) then
		return "malformed"
	end
	local cosmetics = data.Cosmetics
	if type(cosmetics) ~= "table" then
		return "malformed"
	end
	local cosmeticRow = cosmetics :: { [string]: unknown }
	if
		not validBoolMap(cosmeticRow.Owned)
		or type(cosmeticRow.Trail) ~= "string"
		or type(cosmeticRow.Splash) ~= "string"
		or type(cosmeticRow.Theme) ~= "string"
	then
		return "malformed"
	end
	if not validPets(data.Pets) then
		return "malformed"
	end
	if not validFun(data.Fun) then
		return "malformed"
	end
	if not validBoolMap(data.Codes) or not validBoolMap(data.OneTime) or not validBoolMap(data.OneTimeComp) then
		return "malformed"
	end
	local quests = data.Quests
	local social = data.Social
	local eventState = data.Event
	if type(quests) ~= "table" or type(social) ~= "table" or type(eventState) ~= "table" then
		return "malformed"
	end
	local questRow = quests :: { [string]: unknown }
	if
		not isSafeInt(questRow.DayId, 0, MAX_SAFE_INT)
		or not isSafeInt(questRow.WeekId, 0, MAX_SAFE_INT)
		or type(questRow.Daily) ~= "table"
		or type(questRow.Weekly) ~= "table"
	then
		return "malformed"
	end
	local socialRow = social :: { [string]: unknown }
	if
		type(socialRow.ShellsToday) ~= "table"
		or not isSafeInt(socialRow.CountedToday, 0, MAX_SAFE_INT)
		or type(socialRow.Outbox) ~= "table"
		or type(socialRow.Inbox) ~= "table"
		or type(socialRow.ReferralDone) ~= "boolean"
		or not isSafeInt(socialRow.Referrer, 0, MAX_SAFE_INT)
		or type(socialRow.ReferralSent) ~= "boolean"
		or type(socialRow.ReferredPlayers) ~= "table"
		or not isSafeInt(socialRow.ReferralsRewarded, 0, MAX_SAFE_INT)
		or not isSafeInt(socialRow.GiftsSent, 0, MAX_SAFE_INT)
		or not isSafeInt(socialRow.GiftsReceived, 0, MAX_SAFE_INT)
	then
		return "malformed"
	end
	local eventRow = eventState :: { [string]: unknown }
	if
		type(eventRow.Id) ~= "string"
		or not isSafeInt(eventRow.Shards, 0, MAX_SAFE_INT)
		or not validBoolMap(eventRow.Claimed)
	then
		return "malformed"
	end
	local stats = data.Stats
	if type(stats) ~= "table" then
		return "malformed"
	end
	for _, key in
		{
			"Throws",
			"BestChain",
			"BestBounces",
			"RarestLog",
			"WeekId",
			"WeekBestChain",
			"WeekBestBounces",
			"WeekRarestLog",
			"ShellsGiven",
			"ShellsReceived",
			"ShellsWeek",
			"ShellsWeekId",
		}
	do
		if not isSafeInt((stats :: { [string]: unknown })[key], 0, MAX_SAFE_INT) then
			return "malformed"
		end
	end
	local serverLuck = data.ServerLuck
	if type(serverLuck) ~= "table" then
		return "malformed"
	end
	for key, child in serverLuck :: { [unknown]: unknown } do
		if type(key) ~= "string" or type(child) ~= "table" then
			return "malformed"
		end
		local luck = child :: { [string]: unknown }
		if
			type(luck.state) ~= "string"
			or not isSafeInt(luck.activatedAt, 0, MAX_SAFE_INT)
			or not isSafeInt(luck.endsAt, 0, MAX_SAFE_INT)
		then
			return "malformed"
		end
	end
	return nil
end

local function fillMissing(target: { [string]: unknown }, templateValue: { [string]: unknown })
	for key, value in templateValue do
		local current = target[key]
		if current == nil then
			target[key] = deepCopy(value)
		elseif type(current) == "table" and type(value) == "table" then
			fillMissing(current :: { [string]: unknown }, value :: { [string]: unknown })
		end
	end
end

local function convertOld(data: { [string]: unknown }): ProfileData
	local nextData = ProfileSchema.template()
	local currency = data.Currency
	if type(currency) == "table" then
		local coins = (currency :: { [string]: unknown }).Coins
		if isSafeCoin(coins) then
			nextData.Coins = coins :: number
			nextData.LifetimeCoins = coins :: number
		end
	end
	local settings = data.Settings
	if type(settings) == "table" then
		for key, value in settings :: { [string]: unknown } do
			if type(key) == "string" and isSafeInt(value, 0, 100) then
				nextData.Settings[key] = value :: number
			end
		end
	end
	local ring = toOrder(data.Purchases)
	local set: { [string]: boolean } = {}
	for _, id in ring do
		set[id] = true
	end
	nextData.Purchases = {
		Ring = ring,
		Head = #ring,
		Set = set,
	}
	nextData.Version = LATEST_VERSION
	return nextData
end

-- Writes the server clock the first time this profile is accepted. Later calls leave it.
function ProfileSchema.stampFirstJoin(data: ProfileData, now: number): boolean
	if data.FirstJoin ~= 0 then
		return false
	end
	if not isSafeInt(now, 1, MAX_SAFE_INT) then
		return false
	end
	data.FirstJoin = now
	return true
end

local function renameIchorTrail(row: { [string]: unknown })
	local cosmetics = row.Cosmetics
	if type(cosmetics) ~= "table" then
		return
	end
	local cosmeticRow = cosmetics :: { [string]: unknown }
	local owned = cosmeticRow.Owned
	if type(owned) == "table" then
		local ownedMap = owned :: { [string]: unknown }
		if ownedMap["Blood Trail"] == true then
			ownedMap["Blood Trail"] = nil
			ownedMap["Ichor Trail"] = true
		end
	end
	if cosmeticRow.Trail == "Blood Trail" then
		cosmeticRow.Trail = "Ichor Trail"
	end
end

-- v1 player profile → v2. HookSeen stays false until the assisted throws or the funnel are done.
local function upgradeV1(row: { [string]: unknown })
	local throwsDone = 0
	local step = 0
	local onboarding = row.Onboarding
	if type(onboarding) == "table" then
		local record = onboarding :: { [string]: unknown }
		if type(record.ThrowsDone) == "number" then
			throwsDone = record.ThrowsDone
		end
		if type(record.Step) == "number" then
			step = record.Step
		end
	end
	local gore = row.Gore
	if type(gore) ~= "table" then
		gore = {}
		row.Gore = gore
	end
	local goreRow = gore :: { [string]: unknown }
	goreRow.HookSeen = GoreRules.legacyHookSeen(throwsDone, step)
	renameIchorTrail(row)
	row.Version = LATEST_VERSION
end

-- Returns a new table. `nil` leaves the caller's data untouched.
-- Exact TD layouts become the current player profile. Every other version above latest is `future`.
function ProfileSchema.migrate(data: { [string]: unknown }): (ProfileData?, string?)
	local version = data.Version
	if type(version) ~= "number" or version ~= version or version % 1 ~= 0 or version < 1 then
		return nil, "invalid_version"
	end
	if version > LATEST_VERSION and not isExactLegacy(data) then
		return nil, "future"
	end
	if isExactLegacy(data) then
		local converted = convertOld(data)
		local legacyReason = validateV1(converted :: { [string]: unknown })
		if legacyReason ~= nil then
			return nil, legacyReason
		end
		return converted, nil
	end
	if version > LATEST_VERSION then
		return nil, "future"
	end
	if version == LATEST_VERSION and (data.PaidCoins == nil or data.NightClaims == nil) then
		return nil, "malformed"
	end
	local copy = deepCopy(data) :: { [string]: unknown }
	fillMissing(copy, TEMPLATE :: { [string]: unknown })
	if version == 1 then
		upgradeV1(copy)
	elseif version == 2 then
		copy.Version = LATEST_VERSION
	end
	if copy.Version ~= LATEST_VERSION then
		return nil, "unsupported"
	end
	local reason = validateV1(copy)
	if reason ~= nil then
		return nil, reason
	end
	return copy :: ProfileData, nil
end

return ProfileSchema
