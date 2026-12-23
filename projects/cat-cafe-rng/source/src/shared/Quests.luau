--!strict
-- Görevler: günlük (3), haftalık (3), başlangıç zinciri (5 adım), 7 günlük giriş zinciri ve kalıcı
-- başarımlar. Seçim kullanıcı kimliği + gün/hafta ile DETERMİNİSTİK; ilerleme olay tabanlı ve yan
-- etkisiz (her fonksiyon kopya döner). Ödül asla Cash değil. Gün UTC gece yarısı, hafta Pazartesi (UTC).
-- Tasarım: docs/tasarim/Quests.md, denetim Q1–Q3: docs/DENETIM.md. Metinler Strings'te
-- (quest_*, starter_*, achievement_*, reward_*). Saf modül: Roblox API'si ve require yok.

local Quests = {}

Quests.DAILY_COUNT = 3
Quests.WEEKLY_COUNT = 3
Quests.DAILY_REROLLS = 1
Quests.WEEKLY_MULTIPLIER = 5
Quests.MAX_BUFF_SECONDS = 3600
Quests.FOOD_LUCK_CAP = 2.0 -- Boxes.LUCK_CAPS.food ile aynı

-- ── Kimlikler (altın liste: silinmez, yeniden adlandırılmaz, sadece sona eklenir) ─────────────────
Quests.EVENTS = {
	"box_opened", "tier_obtained", "new_species", "cat_fused", "customer_served", "tip_earned",
	"cat_petted", "decor_bought", "wish_opened", "regular_heart", "play_minute", "upgrade_bought",
}

-- Basamak sırası (CatCatalog.TIERS ile aynı; QuestsSpec kontrol eder — require yok).
Quests.TIER_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Unique" }
local TIER_RANK: { [string]: number } = {}
for i, id in Quests.TIER_ORDER do
	TIER_RANK[id] = i
end
local COZY_PLUS = { cozy = true, fancy = true, royal = true, cosmic = true }

export type Profile = { star: number, cozyUnlocked: boolean?, catCount: number?, sawEpic: boolean? }
export type Template = {
	id: string,
	event: string,
	targets: { number }, -- küçük / orta / büyük
	weekly: boolean?, -- yalnızca haftalıkta
	daily: boolean?, -- false: haftalıkta yok
	filter: ((detail: any) -> boolean)?,
	eligible: ((profile: Profile) -> boolean)?,
}

Quests.TEMPLATES = {
	{ id = "open_boxes", event = "box_opened", targets = { 30, 60, 120 } },
	{
		id = "open_cozy",
		event = "box_opened",
		targets = { 5, 10, 20 },
		filter = function(detail)
			return COZY_PLUS[detail] == true
		end,
		eligible = function(p)
			return p.cozyUnlocked == true
		end,
	},
	{ id = "serve_customers", event = "customer_served", targets = { 10, 20, 40 } },
	{ id = "pet_cats", event = "cat_petted", targets = { 10, 20, 30 } },
	{
		id = "fuse_cats",
		event = "cat_fused",
		targets = { 1, 2, 4 },
		eligible = function(p)
			return (p.catCount or 0) >= 3
		end,
	},
	{ id = "collect_tips", event = "tip_earned", targets = { 8, 15, 30 } },
	{
		id = "get_rare",
		event = "tier_obtained",
		targets = { 2, 4, 8 },
		filter = function(detail)
			return (TIER_RANK[detail] or 0) >= TIER_RANK.Rare
		end,
	},
	{
		id = "get_epic",
		event = "tier_obtained",
		targets = { 1, 1, 2 },
		filter = function(detail)
			return (TIER_RANK[detail] or 0) >= TIER_RANK.Epic
		end,
		eligible = function(p)
			return p.sawEpic == true
		end,
	},
	{
		id = "earn_hearts",
		event = "regular_heart",
		targets = { 2, 4, 6 },
		eligible = function(p)
			return p.star >= 3
		end,
	},
	{ id = "play_minutes", event = "play_minute", targets = { 10, 20, 30 } },
	{ id = "open_wish", event = "wish_opened", targets = { 1, 1, 1 }, weekly = true },
	{ id = "new_species", event = "new_species", targets = { 5, 10, 15 }, weekly = true },
} :: { Template }

-- Başlangıç zinciri (Q2): sıralı gösterilir ve sırayla alınır; olaylar her adıma sayılır, böylece
-- erken yapılan adım (ör. 3. kutudaki ilk Fuse) boşa gitmez.
Quests.STARTER = {
	{ id = "first_box", event = "box_opened", target = 1, reward = { "star_treats_50" } },
	{ id = "first_serve", event = "customer_served", target = 1, reward = { "mini_snack" } },
	{ id = "first_fuse", event = "cat_fused", target = 1, reward = { "star_treats_100" } },
	{ id = "first_upgrade", event = "upgrade_bought", target = 1, reward = { "mini_snack" } },
	{ id = "first_pet", event = "cat_petted", target = 1, reward = { "lucky_sip" } },
}

-- Ödüller (hiçbiri Cash değil). food: Boxes luck "food" kategorisi (tavan +2.0).
export type Reward = { id: string, kind: string, luck: number?, seconds: number?, amount: number? }
Quests.REWARDS = {
	{ id = "treat_snack", kind = "food", luck = 0.5, seconds = 600 },
	{ id = "luck_potion", kind = "food", luck = 1.0, seconds = 900 },
	{ id = "star_treats_50", kind = "star_treats", amount = 50 },
	{ id = "star_treats_100", kind = "star_treats", amount = 100 },
	{ id = "star_treats_250", kind = "star_treats", amount = 250 },
	{ id = "star_treats_1000", kind = "star_treats", amount = 1000 },
	{ id = "decor_piece", kind = "decor" },
	-- Bedava ödül mamaları (Mac ayarı, 2026-09-27): ödüller açıkken 1. sa Legendary ve R1 hedefleri tutsun.
	-- Paralı ürünler (Passes treat_snack/treat_potion) yukarıdaki güçlü mamaları kullanmaya devam eder.
	{ id = "mini_snack", kind = "food", luck = 0.1, seconds = 600 },
	{ id = "lucky_sip", kind = "food", luck = 0.2, seconds = 900 },
} :: { Reward }

Quests.DAILY_REWARD = { "mini_snack" }
Quests.DAILY_BONUS = { "star_treats_250", "lucky_sip" }
Quests.WEEKLY_REWARD = { "lucky_sip" }
Quests.WEEKLY_BONUS = { "star_treats_1000", "decor_piece" }

-- 7 günlük giriş zinciri (Q1): artan ödüller; 8. günden itibaren döngü yeniden başlar.
Quests.LOGIN_REWARDS = {
	{ "star_treats_50" },
	{ "mini_snack" },
	{ "star_treats_100" },
	{ "lucky_sip" },
	{ "star_treats_250" },
	{ "lucky_sip", "star_treats_250" },
	{ "star_treats_1000", "decor_piece" },
}

-- Başarımlar (kalıcı). stat: sayaç alanı; badge: gerçek Roblox rozeti adayı (isteğe bağlı, Q3).
export type Achievement = { id: string, stat: string, threshold: number, reward: { string }?, badge: boolean? }
Quests.ACHIEVEMENTS = {
	{ id = "first_box", stat = "boxesOpened", threshold = 1 },
	{ id = "boxes_100", stat = "boxesOpened", threshold = 100, reward = { "star_treats_100" } },
	{ id = "boxes_1000", stat = "boxesOpened", threshold = 1000, reward = { "star_treats_250" } },
	{ id = "boxes_10000", stat = "boxesOpened", threshold = 10000, reward = { "star_treats_1000" } },
	{ id = "first_rare", stat = "bestTierRank", threshold = 3 },
	{ id = "first_epic", stat = "bestTierRank", threshold = 4 },
	{ id = "first_legendary", stat = "bestTierRank", threshold = 5, reward = { "star_treats_250" } },
	{ id = "first_mythic", stat = "bestTierRank", threshold = 6, reward = { "star_treats_1000" } },
	{ id = "first_secret", stat = "bestTierRank", threshold = 7, reward = { "star_treats_1000", "decor_piece" } },
	{ id = "species_10", stat = "species", threshold = 10 },
	{ id = "species_50", stat = "species", threshold = 50, reward = { "star_treats_250" } },
	{ id = "species_150", stat = "species", threshold = 150, reward = { "star_treats_1000" } },
	{ id = "species_310", stat = "species", threshold = 310, reward = { "star_treats_1000", "decor_piece" } },
	{ id = "first_fuse", stat = "fuses", threshold = 1 },
	{ id = "fuse_level5", stat = "maxFuseLevel", threshold = 5, reward = { "star_treats_250" } },
	{ id = "customers_100", stat = "customersServed", threshold = 100 },
	{ id = "customers_1000", stat = "customersServed", threshold = 1000, reward = { "star_treats_250" } },
	{ id = "regular_5hearts", stat = "regularMaxHearts", threshold = 5, reward = { "decor_piece" } },
	{ id = "first_wish", stat = "wishes", threshold = 1 },
	{ id = "star_5", stat = "star", threshold = 5, reward = { "star_treats_250" } },
	{ id = "star_10", stat = "star", threshold = 10, reward = { "star_treats_1000", "decor_piece" } },
} :: { Achievement }

local TEMPLATE_BY_ID: { [string]: Template } = {}
for _, template in Quests.TEMPLATES do
	TEMPLATE_BY_ID[template.id] = template
end
local REWARD_BY_ID: { [string]: Reward } = {}
for _, reward in Quests.REWARDS do
	REWARD_BY_ID[reward.id] = reward
end

-- ── Hash / rastgelelik (diğer modüllerle aynı FNV-1a + xorshift; require yok) ──────────────────
local TWO32 = 4294967296

local function fnvByte(h: number, byte: number): number
	h = bit32.bxor(h, byte)
	return ((h % 256) * 16777216 + h * 403) % TWO32
end

local function hashString(h: number, text: string): number
	for i = 1, #text do
		h = fnvByte(h, string.byte(text, i))
	end
	return fnvByte(h, 0)
end

local function hashInt(h: number, n: number): number
	n = math.floor(n)
	local lo = n % TWO32
	local hi = math.floor(n / TWO32) % TWO32
	for _, word in { lo, hi } do
		for _ = 1, 4 do
			h = fnvByte(h, word % 256)
			word = math.floor(word / 256)
		end
	end
	return h
end

local function makeRng(h: number): () -> number
	local s = if h == 0 then 0x9E3779B9 else h
	return function(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / TWO32
	end
end

-- ── Zaman ───────────────────────────────────────────────────────────────────────────────────────

function Quests.dayNumber(t: number): number
	return math.floor(t / 86400)
end

-- 1 Ocak 1970 Perşembe: gün + 3 → Pazartesi başlangıçlı hafta.
function Quests.weekNumber(t: number): number
	return math.floor((Quests.dayNumber(t) + 3) / 7)
end

-- ── Görev setleri ───────────────────────────────────────────────────────────────────────────────

export type Quest = { id: string, target: number, progress: number, claimed: boolean }
export type QuestSet = {
	kind: string, -- "daily" | "weekly" | "starter"
	period: number,
	quests: { Quest },
	pool: { string }, -- deterministik sıra (yenileme buradan devam eder)
	nextPool: number,
	rerollsLeft: number,
	bonusClaimed: boolean,
}

local function sizeIndex(star: number): number
	return if star >= 8 then 3 elseif star >= 4 then 2 else 1
end

local function makeSet(kind: string, period: number, userId: number, profile: Profile): QuestSet
	local pool = {}
	for _, template in Quests.TEMPLATES do
		local inKind = if kind == "weekly" then true else not template.weekly
		if inKind and (template.eligible == nil or (template.eligible :: any)(profile)) then
			table.insert(pool, template.id)
		end
	end
	-- Fisher–Yates, hash(userId, tür, dönem) ile
	local random = makeRng(hashInt(hashString(hashInt(2166136261, userId), kind), period))
	for i = #pool, 2, -1 do
		local j = math.floor(random() * i) + 1
		pool[i], pool[j] = pool[j], pool[i]
	end
	local count = if kind == "weekly" then Quests.WEEKLY_COUNT else Quests.DAILY_COUNT
	local size = sizeIndex(profile.star)
	local multiplier = if kind == "weekly" then Quests.WEEKLY_MULTIPLIER else 1
	local quests = {}
	for i = 1, math.min(count, #pool) do
		local template = TEMPLATE_BY_ID[pool[i]]
		local target = template.targets[size] * (if template.weekly then 1 else multiplier)
		table.insert(quests, { id = template.id, target = target, progress = 0, claimed = false })
	end
	return {
		kind = kind,
		period = period,
		quests = quests,
		pool = pool,
		nextPool = #quests + 1,
		rerollsLeft = if kind == "daily" then Quests.DAILY_REROLLS else 0,
		bonusClaimed = false,
		size = size,
		multiplier = multiplier,
	} :: any
end

function Quests.generateDaily(userId: number, day: number, profile: Profile): QuestSet
	return makeSet("daily", day, userId, profile)
end

function Quests.generateWeekly(userId: number, week: number, profile: Profile): QuestSet
	return makeSet("weekly", week, userId, profile)
end

function Quests.generateStarter(): QuestSet
	local quests = {}
	for _, step in Quests.STARTER do
		table.insert(quests, { id = step.id, target = step.target, progress = 0, claimed = false })
	end
	return { kind = "starter", period = 0, quests = quests, pool = {}, nextPool = 1, rerollsLeft = 0, bonusClaimed = false }
end

local function copySet(set: QuestSet): QuestSet
	local copy = table.clone(set)
	copy.quests = {}
	for i, q in set.quests do
		copy.quests[i] = table.clone(q)
	end
	return copy
end

local STARTER_BY_ID: { [string]: any } = {}
for _, step in Quests.STARTER do
	STARTER_BY_ID[step.id] = step
end

local function questEvent(set: QuestSet, quest: Quest): (string, ((any) -> boolean)?)
	if set.kind == "starter" then
		return STARTER_BY_ID[quest.id].event, nil
	end
	local template = TEMPLATE_BY_ID[quest.id]
	return template.event, template.filter
end

-- Olay bildirimi: ilgili görevlerin ilerlemesi (hedefte durur). Kopya döner.
function Quests.onEvent(set: QuestSet, eventId: string, amount: number?, detail: any?): QuestSet
	local n = amount or 1
	if type(n) ~= "number" or n ~= n or n <= 0 then
		return set
	end
	local copy = copySet(set)
	for _, quest in copy.quests do
		local event, filter = questEvent(copy, quest)
		if event == eventId and quest.progress < quest.target and (filter == nil or filter(detail)) then
			quest.progress = math.min(quest.target, quest.progress + math.floor(n))
		end
	end
	return copy
end

-- Tamamlanmış ve alınmamış görevin ödülü. Başlangıç zincirinde önceki adımlar alınmış olmalı.
function Quests.claim(set: QuestSet, index: number): (QuestSet?, { string }?)
	local quest = set.quests[index]
	if not quest or quest.claimed or quest.progress < quest.target then
		return nil, nil
	end
	if set.kind == "starter" then
		for i = 1, index - 1 do
			if not set.quests[i].claimed then
				return nil, nil
			end
		end
	end
	local copy = copySet(set)
	copy.quests[index].claimed = true
	local rewards = if set.kind == "starter"
		then STARTER_BY_ID[quest.id].reward
		elseif set.kind == "weekly" then Quests.WEEKLY_REWARD
		else Quests.DAILY_REWARD
	return copy, table.clone(rewards)
end

-- Başlangıç zincirinin sıradaki adımı (arayüz); hepsi bittiyse nil.
function Quests.starterCurrent(set: QuestSet): number?
	for i, quest in set.quests do
		if not quest.claimed then
			return i
		end
	end
	return nil
end

-- Günün/haftanın tüm görevleri alındıysa bir kerelik bonus.
function Quests.claimBonus(set: QuestSet): (QuestSet?, { string }?)
	if set.kind == "starter" or set.bonusClaimed then
		return nil, nil
	end
	for _, quest in set.quests do
		if not quest.claimed then
			return nil, nil
		end
	end
	local copy = copySet(set)
	copy.bonusClaimed = true
	return copy, table.clone(if set.kind == "weekly" then Quests.WEEKLY_BONUS else Quests.DAILY_BONUS)
end

-- Günlük değiştirme (günde 1): alınmamış görevin yerine havuzdan sıradaki uygun şablon.
function Quests.reroll(set: QuestSet, index: number): QuestSet?
	local quest = set.quests[index]
	if set.kind ~= "daily" or set.rerollsLeft <= 0 or not quest or quest.claimed or set.nextPool > #set.pool then
		return nil
	end
	local copy = copySet(set)
	local template = TEMPLATE_BY_ID[copy.pool[copy.nextPool]]
	copy.nextPool += 1
	copy.rerollsLeft -= 1
	copy.quests[index] = { id = template.id, target = template.targets[(set :: any).size], progress = 0, claimed = false }
	return copy
end

-- ── Giriş zinciri (Q1) ──────────────────────────────────────────────────────────────────────────

-- lastDay: son ödül alınan gün (nil: hiç). Aynı gün: değişmez. Sonraki herhangi bir gün: +1
-- (cozy kural: kaçırılan gün zinciri sıfırlamaz). Dönüş: (yeni zincir günü, bugün ödül var mı).
function Quests.nextStreak(lastDay: number?, today: number, streak: number): (number, boolean)
	if lastDay == nil then
		return 1, true
	end
	if today <= lastDay then
		return streak, false
	end
	return streak + 1, true
end

function Quests.loginReward(streakDay: number): { string }
	local index = ((math.max(1, math.floor(streakDay)) - 1) % #Quests.LOGIN_REWARDS) + 1
	return table.clone(Quests.LOGIN_REWARDS[index])
end

-- Yarınki ödülün önizlemesi (ilk oturumda "2. gün" gösterimi).
function Quests.loginPreview(streakDay: number): { string }
	return Quests.loginReward(streakDay + 1)
end

-- ── Ödül etkileri ───────────────────────────────────────────────────────────────────────────────

function Quests.reward(id: string): Reward?
	return REWARD_BY_ID[id]
end

export type Buffs = { food: { luck: number, expiresAt: number }? }

-- Mama ödülü: aynı kategoride en yüksek etki geçerli, süreler eklenir, en fazla 60 dk.
function Quests.applyBuff(buffs: Buffs, rewardId: string, now: number): Buffs
	local reward = REWARD_BY_ID[rewardId]
	if not reward or reward.kind ~= "food" then
		return buffs
	end
	local copy = table.clone(buffs)
	local current = buffs.food
	local active = current ~= nil and current.expiresAt > now
	local remaining = if active then (current :: any).expiresAt - now else 0
	local luck = math.max(if active then (current :: any).luck else 0, reward.luck :: number)
	copy.food = { luck = luck, expiresAt = now + math.min(remaining + (reward.seconds :: number), Quests.MAX_BUFF_SECONDS) }
	return copy
end

-- Boxes LuckInput.food için etkin değer.
function Quests.foodLuck(buffs: Buffs, now: number): number
	local food = buffs.food
	if food and food.expiresAt > now then
		return math.min(food.luck, Quests.FOOD_LUCK_CAP)
	end
	return 0
end

-- ── Başarımlar ──────────────────────────────────────────────────────────────────────────────────

-- stats: { boxesOpened, bestTierRank, species, fuses, maxFuseLevel, customersServed,
--          regularMaxHearts, wishes, star }. unlocked: { [id] = true }. Dönüş: yeni açılanlar.
function Quests.achievements(stats: { [string]: number }, unlocked: { [string]: boolean }): { string }
	local result = {}
	for _, a in Quests.ACHIEVEMENTS do
		local value = stats[a.stat]
		if not unlocked[a.id] and type(value) == "number" and value >= a.threshold then
			table.insert(result, a.id)
		end
	end
	return result
end

return Quests
