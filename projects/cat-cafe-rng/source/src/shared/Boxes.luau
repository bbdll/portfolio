--!strict
-- Kutu açma kuralları (tek yer): kutu türleri, fiyatlar, etkin luck ve tavanı, pity, Star Treat,
-- her 10. kutu Lucky, mutasyon zarı, Unique talep kancası, cezbetme hızı.
-- Sunucu ve simülasyon AYNI fonksiyonları çağırır; arayüzdeki oran tablosu Boxes.chances'ten gelir
-- (pity dahil gerçek olasılık, DENETIM şart 2). Tasarım: docs/tasarim/Boxes.md, denetim H1–H3.
-- Saf modül: Roblox API'si ve require yok. Basamak tablosu (CatCatalog.TIERS) ve zar
-- (sunucuda Random:NextNumber, [0,1) double) çağırandan gelir; kedi seçimi ve boy zarı da çağıranda.

local Boxes = {}

-- Kutu fiyatları: tipik oyuncu kilometre taşlarına göre simülasyonla kalibre (EconomySimSpec "ilk alım"):
-- Cozy 10–20. dk, Fancy 1–2. sa, Royal 3–6. sa; Cosmic rebirth ≥ 1 ile, R1'den sonraki ~30 dk içinde.
-- S1.7'de (gerçek yükseltmeler, 20 yuva, yetenekler, rebirth) yeniden kalibre edildi.
-- H2: basic ≤ 5 sn'lik en küçük başlangıç geliri.
Boxes.PRICES = {
	basic = 12,
	cozy = 6000, -- ödüller açıkken ilk Cozy 9.8 dk → ≥ 10 dk
	fancy = 26000,
	royal = 120000, -- S3: dekor geliriyle ilk Royal 2.7 sa → ≥ 3 sa (110K → 120K)
	cosmic = 125000,
}
Boxes.MAX_STAR_TREATS = 10000 -- puan kasası: en fazla 2 bekleyen Wish, fazlası yanar
Boxes.MAX_LUCK = 25
Boxes.WISH_LUCK_MULTIPLIER = 2 -- H3: Wish açılışında etkin luck ×2 …
Boxes.WISH_MAX_LUCK = 50 -- … ve bu açılışta tavan ×50
Boxes.WISH_THRESHOLD = 5000 -- H3: tipik oyuncu ilk Wish'i ~3 saat içinde alır (simülasyon)
Boxes.WISH_COOLDOWN = 300 -- tavan hızda (32 puan/sn) eşik tek başına 5 dk'yı sağlayamıyor: iki Wish arası ≥ 5 dk
Boxes.LUCKY_EVERY = 10
Boxes.LUCKY_MULTIPLIER = 2
Boxes.LUCK_FROM = 3 -- luck Rare ve üstünün N'sini böler
Boxes.LUCK_CAPS = { skill = 1.0, food = 2.0, event = 2.0, rebirth = 0.5, pass = 0.75 } -- pass: S3.3 (Starter + Lucky Paws)
Boxes.MUTATION_SOURCE_CAP = 3
-- Başlangıç şansı yalnızca bu basamakların N'sini böler (denetim S1.6 cevabı 2); Mythic+ normal luck.
Boxes.BEGINNER_TIERS = { Rare = true, Epic = true, Legendary = true }
Boxes.LURE_SLOWEST = 4 -- sn
Boxes.LURE_FASTEST = 1.5 -- yalnızca zoomies kapstone'u ile (S1.7 P2)
Boxes.LURE_FASTEST_NO_ZOOMIES = 2.0 -- yükseltme + hız dalı en fazla
Boxes.LURE_LEVELS = 6 -- lure_speed yükseltmesi (S1.7c: en üst seviye ulaşılabilir)
-- Yükseltme adımları (S1.7c): 4 → 3.6 → 3.3 (dopamin kuralı 5) → 3.0 → 2.7 → 2.35 → 2.0 sn (en üst seviye).
-- quick_lure düğümleri (3) en üst seviyeden önce her biri 1/6 sn kazandırır; taban yine 2.0 sn.
Boxes.LURE_UPGRADE_STEPS = { 0.4, 0.3, 0.3, 0.3, 0.35, 0.35 }
Boxes.LURE_NODE_STEP = 0.5 / 3
Boxes.MAX_SPOTS = 3

-- Kimlikler sabit (BoxesSpec altın liste): silinmez, yeniden adlandırılmaz, sadece sona eklenir.
export type Box = { id: string, luck: number, treats: number, minRebirth: number?, wish: boolean? }
Boxes.BOXES = {
	{ id = "basic", luck = 1, treats = 1 },
	{ id = "cozy", luck = 1.5, treats = 2 },
	{ id = "fancy", luck = 2.5, treats = 4 },
	{ id = "royal", luck = 4, treats = 8 },
	{ id = "cosmic", luck = 7, treats = 16, minRebirth = 1 },
	{ id = "wish", luck = 0, treats = 0, wish = true }, -- Star Treat ile açılır, satılmaz, puan vermez
} :: { Box }

-- Pity: en naditen kontrol edilir. Soft bölgede o basamak+ olasılığı doğrusal artar, hard'da garanti.
Boxes.PITY = {
	{ tier = "Legendary", soft = 1100, hard = 1500, counter = "sinceLegendary" },
	{ tier = "Epic", soft = 110, hard = 150, counter = "sinceEpic" },
}

-- Mutasyonlar en naditen (kimlikler Income.MUTATIONS ile aynı; BoxesSpec kontrol eder).
Boxes.MUTATION_ODDS = {
	{ id = "galaxy", oneIn = 2000 },
	{ id = "rainbow", oneIn = 200 },
	{ id = "golden", oneIn = 20 },
}

local BOX_BY_ID: { [string]: Box } = {}
for _, box in Boxes.BOXES do
	BOX_BY_ID[box.id] = box
end

export type Tier = { id: string, oneIn: number?, unique: boolean? }
export type BoxState = {
	opened: number, -- satın alınan kutu sayısı (Lucky sayacı)
	sinceEpic: number,
	sinceLegendary: number,
	starTreats: number,
	lastBox: string?, -- Wish açılışı bu kutunun luck'ını kullanır
	lastWishAt: number?, -- son Wish'in sunucu zamanı (bekleme süresi)
}
-- beginner: S1.6 "Yeni Kedi Sever" çarpanı (Onboarding.beginnerLuck); yalnızca BEGINNER_TIERS'e uygulanır.
-- luckyEvery: her kaçıncı kutu Lucky (varsayılan 10; lucky_tenth düğümüyle 8).
export type LuckInput = { skill: number?, food: number?, event: number?, rebirth: number?, pass: number?, beginner: number?, luckyEvery: number? }
-- S1.6 başlangıç garantileri: minTier = en az bu basamak (pity gibi), exactTier = tam bu basamak.
export type OpenOptions = { minTier: string?, exactTier: string? }
export type Result = { tier: string, mutation: string, needsClaim: boolean, luck: number, box: string }

function Boxes.newState(): BoxState
	return { opened = 0, sinceEpic = 0, sinceLegendary = 0, starTreats = 0, lastBox = nil }
end

local function safe(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return value
end

function Boxes.box(id: string): Box?
	return BOX_BY_ID[id]
end

function Boxes.price(id: string): number?
	local box = BOX_BY_ID[id]
	if not box or box.wish then
		return nil
	end
	return Boxes.PRICES[id]
end

-- Bir sonraki satın alınan kutu Lucky mi (her 10.)?
function Boxes.isLucky(state: BoxState, every: number?): boolean
	local n = math.max(2, math.floor(every or Boxes.LUCKY_EVERY))
	return (state.opened + 1) % n == 0
end

local function categoryProduct(input: LuckInput): number
	local caps = Boxes.LUCK_CAPS
	-- pass luck'ı yetenek luck'ıyla aynı toplamda (tabana eklenir, ayrı çarpan değil; kullanıcı kararı)
	return (1 + math.min(safe(input.skill), caps.skill) + math.min(safe(input.pass), caps.pass))
		* (1 + math.min(safe(input.food), caps.food))
		* (1 + math.min(safe(input.event), caps.event))
		* (1 + math.min(safe(input.rebirth), caps.rebirth))
end

-- Etkin luck: kutu × kategoriler (× Lucky); tavan ×25. Wish: son kutunun luck'ı × kategoriler × 2,
-- tavan ×50 (Wish, Lucky sayacını ilerletmez).
function Boxes.effectiveLuck(id: string, input: LuckInput, state: BoxState): number
	local box = BOX_BY_ID[id]
	assert(box ~= nil, "Boxes: bilinmeyen kutu " .. tostring(id))
	if box.wish then
		local base = BOX_BY_ID[state.lastBox or "basic"] or BOX_BY_ID.basic
		return math.min(base.luck * categoryProduct(input) * Boxes.WISH_LUCK_MULTIPLIER, Boxes.WISH_MAX_LUCK)
	end
	local luck = box.luck * categoryProduct(input)
	if Boxes.isLucky(state, input.luckyEvery) then
		luck *= Boxes.LUCKY_MULTIPLIER
	end
	return math.min(luck, Boxes.MAX_LUCK)
end

local function beginnerOf(input: LuckInput): number
	return math.max(1, safe(input.beginner))
end

local function capOf(id: string): number
	local box = BOX_BY_ID[id]
	return if box and box.wish then Boxes.WISH_MAX_LUCK else Boxes.MAX_LUCK
end

function Boxes.canOpenWish(state: BoxState, now: number): boolean
	return state.starTreats >= Boxes.WISH_THRESHOLD and now - (state.lastWishAt or -math.huge) >= Boxes.WISH_COOLDOWN
end

-- ── Olasılıklar ─────────────────────────────────────────────────────────────────────────────────

local function tierRank(tiers: { Tier }): { [string]: number }
	local rank = {}
	for i, tier in tiers do
		rank[tier.id] = i
	end
	return rank
end

-- Pity yükseltme olasılığı: n = bu açılış dahil sayaç.
local function pityChance(rule, state: BoxState): number
	local n = safe((state :: any)[rule.counter]) + 1
	if n >= rule.hard then
		return 1
	elseif n > rule.soft then
		return (n - rule.soft) / (rule.hard - rule.soft)
	end
	return 0
end

-- Sıralı model (Odds.rollTier ile aynı), luck Rare+'ya, Unique hariç.
-- Basamağa uygulanan luck: başlangıç çarpanı yalnızca BEGINNER_TIERS'te ve açılışın tavanı içinde.
local function tierLuck(tier: Tier, luck: number, beginner: number, cap: number): number
	if beginner > 1 and Boxes.BEGINNER_TIERS[tier.id] then
		return math.min(luck * beginner, cap)
	end
	return luck
end

local function baseChances(tiers: { Tier }, luck: number, beginner: number, cap: number): { [string]: number }
	local result: { [string]: number } = {}
	local remaining = 1
	for index = #tiers, 2, -1 do
		local tier = tiers[index]
		if tier.unique or tier.oneIn == nil then
			result[tier.id] = 0
		else
			local n = if index >= Boxes.LUCK_FROM then math.max(1, tier.oneIn / tierLuck(tier, luck, beginner, cap)) else tier.oneIn
			result[tier.id] = remaining / n
			remaining *= 1 - 1 / n
		end
	end
	result[tiers[1].id] = remaining
	return result
end

local function uniqueTier(tiers: { Tier }): Tier?
	for _, tier in tiers do
		if tier.unique then
			return tier
		end
	end
	return nil
end

-- Gösterilen = gerçek: bu açılışın basamak olasılıkları (pity ve Unique dahil, toplam 1).
function Boxes.chances(id: string, input: LuckInput, state: BoxState, tiers: { Tier }, noUnique: boolean?, options: OpenOptions?): { [string]: number }
	local luck = Boxes.effectiveLuck(id, input, state)
	local rank = tierRank(tiers)
	if options and options.exactTier then
		local exact: { [string]: number } = {}
		for _, tier in tiers do
			exact[tier.id] = if tier.id == options.exactTier then 1 else 0
		end
		return exact
	end
	local p = baseChances(tiers, luck, beginnerOf(input), capOf(id))
	for _, rule in Boxes.PITY do
		local q = pityChance(rule, state)
		if q > 0 then
			local target = rank[rule.tier]
			local moved = 0
			for tierId, value in p do
				if rank[tierId] < target then
					moved += value * q
					p[tierId] = value * (1 - q)
				end
			end
			p[rule.tier] += moved
		end
	end
	if options and options.minTier then
		local target = rank[options.minTier]
		local moved = 0
		for tierId, value in p do
			if rank[tierId] < target then
				moved += value
				p[tierId] = 0
			end
		end
		p[options.minTier] += moved
	end
	local unique = uniqueTier(tiers)
	if unique and not noUnique then
		local u = 1 / (unique.oneIn :: number)
		for tierId, value in p do
			p[tierId] = value * (1 - u)
		end
		p[unique.id] = u
	end
	return p
end

function Boxes.rollMutation(random: () -> number, sourceMultiplier: number?): string
	local m = math.clamp(if sourceMultiplier ~= nil then safe(sourceMultiplier) else 1, 1, Boxes.MUTATION_SOURCE_CAP)
	for _, mutation in Boxes.MUTATION_ODDS do
		if random() < m / mutation.oneIn then
			return mutation.id
		end
	end
	return "none"
end

-- ── Açılış ──────────────────────────────────────────────────────────────────────────────────────

local function rollTier(tiers: { Tier }, luck: number, beginner: number, cap: number, random: () -> number): string
	for index = #tiers, 2, -1 do
		local tier = tiers[index]
		if not tier.unique and tier.oneIn ~= nil then
			local n = if index >= Boxes.LUCK_FROM then math.max(1, tier.oneIn / tierLuck(tier, luck, beginner, cap)) else tier.oneIn
			if random() < 1 / n then
				return tier.id
			end
		end
	end
	return tiers[1].id
end

local function openInternal(
	id: string,
	input: LuckInput,
	state: BoxState,
	tiers: { Tier },
	random: () -> number,
	mutationSource: number?,
	now: number?,
	noUnique: boolean,
	options: OpenOptions?
): (Result, BoxState)
	local box = BOX_BY_ID[id]
	assert(box ~= nil, "Boxes: bilinmeyen kutu " .. tostring(id))
	assert(not box.wish or (now ~= nil and Boxes.canOpenWish(state, now)), "Boxes: Wish açılamaz (puan ya da bekleme)")
	local luck = Boxes.effectiveLuck(id, input, state)
	local rank = tierRank(tiers)
	local tier: string
	local unique = uniqueTier(tiers)
	-- Unique önce, luck'tan bağımsız sabit olasılıkla (H1).
	local beginner, cap = beginnerOf(input), capOf(id)
	if options and options.exactTier then
		tier = options.exactTier -- başlangıç garantisi (ör. 2. ve 3. kutu: 1. kutudaki kedi)
	elseif unique and not noUnique and random() < 1 / (unique.oneIn :: number) then
		tier = unique.id
	else
		tier = rollTier(tiers, luck, beginner, cap, random)
		for _, rule in Boxes.PITY do
			if rank[tier] < rank[rule.tier] then
				local q = pityChance(rule, state)
				if q >= 1 or (q > 0 and random() < q) then
					tier = rule.tier
				end
			end
		end
		if options and options.minTier and rank[tier] < rank[options.minTier] then
			tier = options.minTier -- başlangıç garantisi; pity sayaçları nihai basamakla güncellenir
		end
	end

	local nextState = table.clone(state)
	if rank[tier] >= rank.Legendary then
		nextState.sinceLegendary, nextState.sinceEpic = 0, 0
	elseif rank[tier] >= rank.Epic then
		nextState.sinceEpic = 0
		nextState.sinceLegendary += 1
	else
		nextState.sinceEpic += 1
		nextState.sinceLegendary += 1
	end
	if box.wish then
		nextState.starTreats -= Boxes.WISH_THRESHOLD
		nextState.lastWishAt = now
	else
		nextState.opened += 1
		nextState.starTreats = math.min(nextState.starTreats + box.treats, Boxes.MAX_STAR_TREATS)
		nextState.lastBox = id
	end
	local result: Result = {
		tier = tier,
		mutation = Boxes.rollMutation(random, mutationSource),
		needsClaim = unique ~= nil and tier == unique.id,
		luck = if beginner > 1 then math.min(luck * beginner, cap) else luck, -- en yüksek uygulanan luck
		box = id,
	}
	return result, nextState
end

-- Kutuyu açar. state kopyalanır (yan etkisiz). Unique çıkarsa needsClaim: sunucu küresel store'dan
-- talep eder; başarısızsa AYNI eski state ile rerollWithoutUnique çağrılır. now: sunucu zamanı
-- (Wish için zorunlu; bekleme süresi kontrolü).
function Boxes.open(id: string, input: LuckInput, state: BoxState, tiers: { Tier }, random: () -> number, mutationSource: number?, now: number?, options: OpenOptions?): (Result, BoxState)
	return openInternal(id, input, state, tiers, random, mutationSource, now, false, options)
end

function Boxes.rerollWithoutUnique(id: string, input: LuckInput, state: BoxState, tiers: { Tier }, random: () -> number, mutationSource: number?, now: number?, options: OpenOptions?): (Result, BoxState)
	return openInternal(id, input, state, tiers, random, mutationSource, now, true, options)
end

-- Cezbetme süresi (S1.7 P2, S1.7c): lure_speed yükseltmesi (0–6) + quick_lure düğümleri (0–3) → en fazla
-- 2.0 sn; zoomies kapstone'u (yükseltme en üstte + 3 quick_lure) en hızlıyı 1.5 sn'ye indirir. Kutu yeri: 1 + seviye (0–2) → en fazla 3.
function Boxes.lureTime(upgradeLevel: number, lureNodes: number?, zoomies: boolean?): number
	local l = math.clamp(math.floor(safe(upgradeLevel)), 0, Boxes.LURE_LEVELS)
	local time = Boxes.LURE_SLOWEST
	for i = 1, l do
		time -= Boxes.LURE_UPGRADE_STEPS[i]
	end
	time -= math.clamp(math.floor(safe(lureNodes or 0)), 0, 3) * Boxes.LURE_NODE_STEP
	if zoomies and l >= Boxes.LURE_LEVELS and (lureNodes or 0) >= 3 then
		return Boxes.LURE_FASTEST
	end
	return math.max(time, Boxes.LURE_FASTEST_NO_ZOOMIES)
end

function Boxes.spots(level: number): number
	return math.clamp(1 + math.floor(safe(level)), 1, Boxes.MAX_SPOTS)
end

return Boxes
