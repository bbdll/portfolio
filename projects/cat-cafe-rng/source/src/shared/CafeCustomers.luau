--!strict
-- Kafe müşterileri (insan olmayan ziyaretçiler): kim, hangi koltuğa, ne zaman gelir. DETERMİNİSTİK:
-- sadece kafe tohumu + oturum başlangıcı + t (ve yıldız/koltuk geçmişi). Oyuncunun servisi yerleşimi
-- değiştirmez; sadece memnuniyeti, bahşişi ve o anki fazı etkiler.
-- Tasarım: docs/tasarim/CafeCustomers.md, denetim şartları E1–E3: docs/DENETIM.md.
--
-- Her koltuğun kendi çizelgesi var (boşluk → ziyaret → boşluk …), 600 sn'lik koltuk bloklarında;
-- ziyaret bloğu aşmaz, blok başlangıcı koltuğa göre kaydırılır. Ziyaret süresi varışta sabitlenir:
-- giriş 5 + sipariş penceresi 30 + yeme 20–40 + ödeme 3 + çıkış 5 = 63–83 sn. Erken servis edilen
-- müşteri kalan süreyi kedilerle oyalanarak geçirir; pencerede servis yoksa kafe servisi (0.4).
-- Saf modül: Roblox API'si ve require yok. Görünen adlar Strings'te (customer_*, regular_*, drink_*).

local CafeCustomers = {}

CafeCustomers.SEAT_BLOCK = 600
CafeCustomers.ENTER = 5
CafeCustomers.WINDOW = 30
CafeCustomers.PAY = 3
CafeCustomers.EXIT = 5
CafeCustomers.EAT_MIN = 20
CafeCustomers.EAT_MAX = 40
CafeCustomers.FIRST_ARRIVAL = 20 -- oturumun ilk koltuğuna garantili ilk müşteri (onboarding)
CafeCustomers.MIN_GAP = 5
CafeCustomers.REGULAR_CHANCE = 0.30
CafeCustomers.FAVORITE_DRINK_CHANCE = 0.70
CafeCustomers.CAFE_SERVICE_SATISFACTION = 0.4
CafeCustomers.MAX_SATISFACTION = 1.2
CafeCustomers.HEART_TIP_BONUS = 0.10
CafeCustomers.INTERACTION_MIN = 10
CafeCustomers.INTERACTION_MAX = 15
-- S1.2b: VIP gerçek zamana bağlı (çık-gir ile yeniden denenemez). 3 saatlik pencereler, sınırları
-- tohumla kaydırılır; her pencerede %30 olasılıkla tek VIP. Sahibi o an çevrimiçiyse ve 8★+ ise gelir.
CafeCustomers.VIP_WINDOW = 10800
CafeCustomers.VIP_WINDOW_CHANCE = 0.30
CafeCustomers.VIP_MIN_STAR = 8
CafeCustomers.HEART_THRESHOLDS = { 0, 5, 15, 30, 50 } -- 1♥ … 5♥ için gereken puan

local MAX_VISIT = CafeCustomers.ENTER + CafeCustomers.WINDOW + CafeCustomers.EAT_MAX + CafeCustomers.PAY + CafeCustomers.EXIT
local FIXED_PART = MAX_VISIT - CafeCustomers.EAT_MAX -- 43
CafeCustomers.MAX_VISIT = MAX_VISIT

-- ── Kimlikler (altın liste: silinmez, yeniden adlandırılmaz, sadece sona eklenir) ─────────────────
-- tier: S2.5 kafe basamağı (geçmişte tier varsa tür, menü, koltuk ve VIP basamağa bağlı; yoksa yıldıza).
-- Basamakla gelen yeni türlerin star'ı 11: yıldız düzeninde hiç çıkmaz (altın çizelgeler değişmez).
export type Species = { id: string, star: number, tipMultiplier: number, rare: boolean?, vip: boolean?, tier: number? }
CafeCustomers.SPECIES = {
	{ id = "bunny", star = 1, tipMultiplier = 1.0, tier = 1 },
	{ id = "hedgehog", star = 1, tipMultiplier = 1.0, tier = 1 },
	{ id = "duckling", star = 2, tipMultiplier = 0.9, tier = 2 },
	{ id = "frog", star = 3, tipMultiplier = 1.1, tier = 2 },
	{ id = "bearcub", star = 4, tipMultiplier = 1.2, tier = 3 },
	{ id = "penguin", star = 5, tipMultiplier = 1.3, tier = 3 },
	{ id = "cloudspirit", star = 6, tipMultiplier = 2.0, rare = true, tier = 5 },
	{ id = "mushroomfairy", star = 6, tipMultiplier = 2.0, rare = true, tier = 6 },
	{ id = "moonowl", star = 6, tipMultiplier = 2.5, rare = true, tier = 7 },
	{ id = "duchess_velvet", star = 8, tipMultiplier = 5.0, vip = true, tier = 10 },
	{ id = "koala", star = 11, tipMultiplier = 1.4, tier = 4 },
	{ id = "pandacub", star = 11, tipMultiplier = 1.4, tier = 4 },
	{ id = "starwhale", star = 11, tipMultiplier = 3.0, rare = true, tier = 8 },
	{ id = "auroradragon", star = 11, tipMultiplier = 3.5, rare = true, tier = 9 },
} :: { Species }

-- İçecekler ve açıldıkları yıldız (E2).
CafeCustomers.DRINKS = {
	{ id = "latte", star = 1 },
	{ id = "cocoa", star = 1 },
	{ id = "matcha", star = 3 },
	{ id = "berry_tea", star = 5 },
	{ id = "honey_milk", star = 7 },
	{ id = "caramel", star = 9 },
}

-- Etkileşimler (ağırlık = seçilme olasılığı). Kedi yoksa "photo" (kafenin fotoğrafı).
CafeCustomers.INTERACTIONS = {
	{ id = "pet", weight = 3 },
	{ id = "legRub", weight = 2 },
	{ id = "lapSleep", weight = 2 },
	{ id = "toyWand", weight = 2 },
	{ id = "photo", weight = 1 },
	{ id = "snack", weight = 2 },
}

export type Regular = { id: string, species: string, favoriteBreed: string, favoriteDrink: string, gift: string }
-- Her türde 2–3 isimli müdavim. Ad: Strings "regular_<id>". Hediye: 5♥'de bir kez verilen dekor parçası.
CafeCustomers.REGULARS = {
	{ id = "bunny_mochi", species = "bunny", favoriteBreed = "ScottishFold", favoriteDrink = "latte", gift = "gift_carrot_cushion" },
	{ id = "bunny_clover", species = "bunny", favoriteBreed = "Calico", favoriteDrink = "berry_tea", gift = "gift_clover_rug" },
	{ id = "bunny_pip", species = "bunny", favoriteBreed = "Munchkin", favoriteDrink = "cocoa", gift = "gift_tiny_teapot" },
	{ id = "hedgehog_bramble", species = "hedgehog", favoriteBreed = "Tabby", favoriteDrink = "cocoa", gift = "gift_acorn_lamp" },
	{ id = "hedgehog_hazel", species = "hedgehog", favoriteBreed = "NorwegianForest", favoriteDrink = "honey_milk", gift = "gift_leaf_garland" },
	{ id = "hedgehog_chestnut", species = "hedgehog", favoriteBreed = "Persian", favoriteDrink = "caramel", gift = "gift_chestnut_basket" },
	{ id = "duckling_puddle", species = "duckling", favoriteBreed = "TurkishVan", favoriteDrink = "matcha", gift = "gift_rain_boots" },
	{ id = "duckling_sunny", species = "duckling", favoriteBreed = "Tortie", favoriteDrink = "latte", gift = "gift_sun_pillow" },
	{ id = "duckling_button", species = "duckling", favoriteBreed = "Shorthair", favoriteDrink = "honey_milk", gift = "gift_button_quilt" },
	{ id = "frog_lily", species = "frog", favoriteBreed = "RussianBlue", favoriteDrink = "matcha", gift = "gift_lily_pad_mat" },
	{ id = "frog_moss", species = "frog", favoriteBreed = "MaineCoon", favoriteDrink = "berry_tea", gift = "gift_moss_planter" },
	{ id = "frog_fern", species = "frog", favoriteBreed = "Abyssinian", favoriteDrink = "latte", gift = "gift_fern_shelf" },
	{ id = "bearcub_honey", species = "bearcub", favoriteBreed = "Ragdoll", favoriteDrink = "honey_milk", gift = "gift_honey_jar_lamp" },
	{ id = "bearcub_bruno", species = "bearcub", favoriteBreed = "Bengal", favoriteDrink = "cocoa", gift = "gift_plaid_blanket" },
	{ id = "bearcub_maple", species = "bearcub", favoriteBreed = "Bicolor", favoriteDrink = "caramel", gift = "gift_maple_bench" },
	{ id = "penguin_pebble", species = "penguin", favoriteBreed = "Tuxedo", favoriteDrink = "cocoa", gift = "gift_pebble_path" },
	{ id = "penguin_frost", species = "penguin", favoriteBreed = "TurkishAngora", favoriteDrink = "matcha", gift = "gift_snow_globe" },
	{ id = "penguin_skipper", species = "penguin", favoriteBreed = "Siamese", favoriteDrink = "berry_tea", gift = "gift_tiny_boat" },
	{ id = "cloudspirit_nimbus", species = "cloudspirit", favoriteBreed = "Ragdoll", favoriteDrink = "honey_milk", gift = "gift_cloud_bed" },
	{ id = "cloudspirit_wisp", species = "cloudspirit", favoriteBreed = "Sphynx", favoriteDrink = "latte", gift = "gift_wisp_lantern" },
	{ id = "mushroomfairy_morel", species = "mushroomfairy", favoriteBreed = "Calico", favoriteDrink = "berry_tea", gift = "gift_toadstool_stool" },
	{ id = "mushroomfairy_truffle", species = "mushroomfairy", favoriteBreed = "Persian", favoriteDrink = "caramel", gift = "gift_glow_mushrooms" },
	{ id = "moonowl_luna", species = "moonowl", favoriteBreed = "RussianBlue", favoriteDrink = "matcha", gift = "gift_moon_mobile" },
	{ id = "moonowl_selene", species = "moonowl", favoriteBreed = "Siamese", favoriteDrink = "honey_milk", gift = "gift_star_window" },
	{ id = "koala_eucalyptus", species = "koala", favoriteBreed = "Ragdoll", favoriteDrink = "matcha", gift = "gift_eucalyptus_hammock" },
	{ id = "koala_nimble", species = "koala", favoriteBreed = "Sphynx", favoriteDrink = "cocoa", gift = "gift_gum_leaf_pillow" },
	{ id = "pandacub_bao", species = "pandacub", favoriteBreed = "Persian", favoriteDrink = "latte", gift = "gift_bamboo_screen" },
	{ id = "pandacub_dumpling", species = "pandacub", favoriteBreed = "ScottishFold", favoriteDrink = "honey_milk", gift = "gift_dumpling_lamp" },
	{ id = "starwhale_nova", species = "starwhale", favoriteBreed = "Siamese", favoriteDrink = "berry_tea", gift = "gift_nebula_rug" },
	{ id = "starwhale_comet", species = "starwhale", favoriteBreed = "MaineCoon", favoriteDrink = "caramel", gift = "gift_comet_mobile" },
	{ id = "auroradragon_ember", species = "auroradragon", favoriteBreed = "Bengal", favoriteDrink = "caramel", gift = "gift_aurora_lantern" },
	{ id = "auroradragon_frostfire", species = "auroradragon", favoriteBreed = "NorwegianForest", favoriteDrink = "honey_milk", gift = "gift_dragon_scale_rug" },
} :: { Regular }

local SPECIES_BY_ID: { [string]: Species } = {}
for _, s in CafeCustomers.SPECIES do
	SPECIES_BY_ID[s.id] = s
end
local REGULAR_BY_ID: { [string]: Regular } = {}
local REGULARS_OF: { [string]: { Regular } } = {}
for _, r in CafeCustomers.REGULARS do
	REGULAR_BY_ID[r.id] = r
	REGULARS_OF[r.species] = REGULARS_OF[r.species] or {}
	table.insert(REGULARS_OF[r.species], r)
end

export type Phase = "enter" | "waiting" | "eating" | "linger" | "pay" | "exit"
-- catX/catZ: kedinin masaya yaklaştığı nokta (engel dışında olmalı; yoksa koltuk x/z).
export type Seat = { id: string, x: number, z: number, catX: number?, catZ: number? }
export type HistoryEntry = { t: number, star: number, seatCount: number?, tier: number? }
export type Cafe = {
	seed: number,
	sessionStart: number,
	seats: { Seat },
	history: { HistoryEntry },
	menu: { string }?,
	catBreeds: { string }?,
}
export type Visit = {
	id: string,
	seatId: string,
	seatIndex: number,
	species: string,
	regularId: string?,
	candidateRegular: string?, -- çakışma kontrolünden önceki aday (iç kullanım)
	drink: string,
	favoriteDrink: boolean,
	star: number, -- varıştaki yıldız (bahşiş bununla hesaplanır)
	tier: number?, -- varıştaki kafe basamağı (S2.5; yoksa yıldız düzeni)
	arrive: number,
	windowStart: number,
	windowEnd: number,
	eat: number,
	payAt: number,
	leaveAt: number,
	endAt: number,
	interaction: { kind: string, offset: number, duration: number },
}

-- ── Hash / rastgelelik (CatBehavior ile aynı FNV-1a + xorshift; require yok) ────────────────────
local TWO32 = 4294967296
local FNV_OFFSET = 2166136261
local EPS = 1e-9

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

-- Kesirli zamanlar (oturum başlangıcı) için: milisaniyeye yuvarlanıp karıştırılır.
local function hashTime(h: number, t: number): number
	return hashInt(h, math.floor(t * 1000 + 0.5))
end

type Rng = { s: number }

local function rngFrom(h: number): Rng
	return { s = if h == 0 then 0x9E3779B9 else h }
end

local function nextUnit(rng: Rng): number
	local s = rng.s
	s = bit32.bxor(s, bit32.lshift(s, 13))
	s = bit32.bxor(s, bit32.rshift(s, 17))
	s = bit32.bxor(s, bit32.lshift(s, 5))
	rng.s = s
	return s / TWO32
end

local function uniform(rng: Rng, low: number, high: number): number
	return low + (high - low) * nextUnit(rng)
end

local function pick<T>(rng: Rng, list: { T }): T
	return list[math.floor(nextUnit(rng) * #list) + 1]
end

-- ── Saf kurallar ────────────────────────────────────────────────────────────────────────────────

local function clampStar(star: number): number
	return math.clamp(math.floor(star), 1, 10)
end

function CafeCustomers.arrivalInterval(star: number): number
	return 20 - (clampStar(star) - 1) * 10 / 9
end

function CafeCustomers.maxSeats(star: number): number
	return 4 + math.floor((clampStar(star) - 1) * 8 / 9 + EPS)
end

-- S2.5 kafe basamağı → koltuk tavanı ve nadir tür olasılığı (T5 %2 → T10 %8). VIP yalnızca T10.
CafeCustomers.TIER_SEATS = { 4, 6, 8, 8, 10, 10, 12, 12, 12, 12 }
CafeCustomers.VIP_MIN_TIER = 10
function CafeCustomers.tierSeats(tier: number): number
	return CafeCustomers.TIER_SEATS[clampStar(tier)]
end

function CafeCustomers.rareChanceTier(tier: number): number
	local s = clampStar(tier)
	return if s < 5 then 0 else 0.02 + (s - 5) * 0.012
end

-- Basamakta açık türler (arayüz: "New customers: …").
function CafeCustomers.speciesForTier(tier: number): { string }
	local list = {}
	for _, s in CafeCustomers.SPECIES do
		if s.tier and s.tier <= clampStar(tier) then
			table.insert(list, s.id)
		end
	end
	return list
end

-- Nadir tür olasılığı (varış başına): 6★ %2 → 10★ %8.
function CafeCustomers.rareChance(star: number): number
	local s = clampStar(star)
	return if s < 6 then 0 else 0.02 + (s - 6) * 0.015
end

function CafeCustomers.menu(star: number): { string }
	local list = {}
	for _, drink in CafeCustomers.DRINKS do
		if clampStar(star) >= drink.star then
			table.insert(list, drink.id)
		end
	end
	return list
end

function CafeCustomers.star(input: { satisfactionAvg: number, decorScore: number, collectionCount: number }): number
	local points = 50 * math.clamp((input.satisfactionAvg - 0.4) / 0.8, 0, 1)
		+ math.clamp(input.decorScore, 0, 35)
		+ 15 * math.clamp(input.collectionCount / 150, 0, 1)
	return math.min(10, 1 + math.floor(points / 11 + EPS))
end

function CafeCustomers.heartsFor(points: number): number
	local hearts = 1
	for index, threshold in CafeCustomers.HEART_THRESHOLDS do
		if points >= threshold then
			hearts = index
		end
	end
	return hearts
end

-- Bahşiş hedef payı (tipik oyunda pasif gelire oranı): 1★ %17.5 → 10★ %18.5. Tavan senaryosu
-- (anında servis + 5♥ + favoriler) yaklaşık ×1.25 → ≤ %25; AFK (kafe servisi) yaklaşık %8.
local function targetShare(star: number): number
	return 0.175 + (clampStar(star) - 1) * 0.01 / 9
end

-- Tipik oyunda memnuniyet × kalp çarpanı ortalaması (servis gecikmesi 2–15 sn, müdavim kalpleri
-- karışık). CafeCustomersSpec bahşiş payı simülasyonu bunu doğrular.
CafeCustomers.TYPICAL_FACTOR = 0.93

local function expectedSpeciesMultiplier(star: number): number
	local s = clampStar(star)
	local common, commonCount, rare, rareCount = 0, 0, 0, 0
	for _, species in CafeCustomers.SPECIES do
		if not species.vip and s >= species.star then
			if species.rare then
				rare += species.tipMultiplier
				rareCount += 1
			else
				common += species.tipMultiplier
				commonCount += 1
			end
		end
	end
	local chance = CafeCustomers.rareChance(s)
	local rareMean = if rareCount > 0 then rare / rareCount else 0
	return (1 - chance) * common / commonCount + chance * rareMean
end

-- Bir birim memnuniyet ve 0♥ için bahşişin kaç saniyelik pasif gelir olduğu.
function CafeCustomers.tipSeconds(star: number): number
	return targetShare(star) * CafeCustomers.arrivalInterval(star)
		/ (expectedSpeciesMultiplier(star) * CafeCustomers.TYPICAL_FACTOR)
end

-- ── Zaman yardımcıları (ziyaret fazları) ─────────────────────────────────────────────────────────

-- Geçerli servis anı: pencere içindeyse o an; değilse (servis yok/geç) pencere sonu = kafe servisi.
local function effectiveService(visit: Visit, servedAt: number?): (number, boolean)
	if servedAt and servedAt >= visit.windowStart - EPS and servedAt <= visit.windowEnd + EPS then
		return servedAt, true
	end
	return visit.windowEnd, false
end

function CafeCustomers.phaseAt(visit: Visit, t: number, servedAt: number?): Phase?
	if t < visit.arrive or t >= visit.endAt then
		return nil
	end
	if t < visit.windowStart then
		return "enter"
	end
	local served: number
	local valid = servedAt ~= nil and servedAt >= visit.windowStart - EPS and servedAt <= visit.windowEnd + EPS
	if valid and (servedAt :: number) <= t then
		served = servedAt :: number
	elseif t >= visit.windowEnd then
		served = visit.windowEnd -- kafe servisi
	else
		return "waiting"
	end
	if t < served + visit.eat then
		return "eating"
	end
	if t < visit.payAt then
		return "linger"
	end
	if t < visit.leaveAt then
		return "pay"
	end
	return "exit"
end

-- Etkileşim penceresi: servis → ödeme aralığında (yeme + oyalanma).
-- Etkileşim penceresi, tablo ayırmadan (CatScene kare başı): (tür, t0, t1).
function CafeCustomers.interactionWindow(visit: Visit, servedAt: number?): (string, number, number)
	local served = effectiveService(visit, servedAt)
	local i = visit.interaction
	local t0 = served + i.offset * ((visit.payAt - served) - i.duration)
	return i.kind, t0, t0 + i.duration
end

function CafeCustomers.interactionAt(visit: Visit, t: number, servedAt: number?): { kind: string, t0: number, t1: number }?
	local served = effectiveService(visit, servedAt)
	local span = visit.payAt - served
	local i = visit.interaction
	local t0 = served + i.offset * (span - i.duration)
	local t1 = t0 + i.duration
	if t >= t0 and t < t1 then
		return { kind = i.kind, t0 = t0, t1 = t1 }
	end
	return nil
end

local function hasBreed(cafe: Cafe?, breed: string): boolean
	if cafe and cafe.catBreeds then
		for _, b in cafe.catBreeds do
			if b == breed then
				return true
			end
		end
	end
	return false
end

function CafeCustomers.satisfaction(visit: Visit, servedAt: number?, cafe: Cafe?): number
	local served, valid = effectiveService(visit, servedAt)
	local value = if valid
		then 1 - 0.5 * (served - visit.windowStart) / CafeCustomers.WINDOW
		else CafeCustomers.CAFE_SERVICE_SATISFACTION
	if visit.favoriteDrink then
		value += 0.1
	end
	local regular = visit.regularId and REGULAR_BY_ID[visit.regularId]
	if regular and hasBreed(cafe, regular.favoriteBreed) then
		value += 0.1
	end
	return math.min(value, CafeCustomers.MAX_SATISFACTION)
end

-- Bahşiş (tam sayı, pasif gelir > 0 iken en az 1). hearts: müdavimse kalbi, değilse 0.
-- Not: toplam çarpan tavanı S1.4 Income'da; şimdilik passiveIncome girdisi (denetim cevabı 2).
function CafeCustomers.tip(visit: Visit, servedAt: number?, cafe: Cafe?, passiveIncome: number, hearts: number): number
	if type(passiveIncome) ~= "number" or passiveIncome ~= passiveIncome or passiveIncome <= 0 then
		return 0
	end
	local species = SPECIES_BY_ID[visit.species]
	local heartCount = if visit.regularId then math.clamp(math.floor(hearts), 0, 5) else 0
	local amount = passiveIncome
		* CafeCustomers.tipSeconds(visit.star)
		* species.tipMultiplier
		* CafeCustomers.satisfaction(visit, servedAt, cafe)
		* (1 + heartCount * CafeCustomers.HEART_TIP_BONUS)
	return math.max(1, math.floor(amount))
end

-- Müdavim kalp puanı: servis +1 (kafe servisinde 0), favori içecek +1, etkileşim favori ırkla +1.
function CafeCustomers.heartPoints(visit: Visit, servedAt: number?, interactionBreed: string?): number
	local regular = visit.regularId and REGULAR_BY_ID[visit.regularId]
	if not regular then
		return 0
	end
	local _, valid = effectiveService(visit, servedAt)
	local points = if valid then 1 else 0
	if visit.favoriteDrink then
		points += 1
	end
	if interactionBreed and interactionBreed == regular.favoriteBreed then
		points += 1
	end
	return points
end

-- ── Çizelge ─────────────────────────────────────────────────────────────────────────────────────

type Context = {
	seed: number,
	sessionStart: number,
	seats: { Seat },
	seatIndex: { [string]: number },
	offsets: { [string]: number },
	history: { HistoryEntry },
	menu: { string }?,
	base: number, -- hash(tohum, oturum)
	blocks: { [string]: { Visit } }, -- çözülmüş (müdavim çakışması ayıklanmış)
	raw: { [string]: { Visit } },
	blockCount: number,
	vips: { [number]: any }, -- pencere → VipPlan ya da false
	maxDepth: number,
}

local function fmt(n: number?): string
	return if n == nil then "_" else string.format("%.17g", n)
end

local function cacheKey(cafe: Cafe): string
	local parts = { fmt(cafe.seed), fmt(cafe.sessionStart) }
	for _, seat in cafe.seats do
		table.insert(parts, seat.id)
	end
	table.insert(parts, "|")
	for _, h in cafe.history do
		table.insert(parts, fmt(h.t) .. ":" .. fmt(h.star) .. ":" .. fmt(h.seatCount) .. (if h.tier then ":T" .. fmt(h.tier) else ""))
	end
	table.insert(parts, "|")
	if cafe.menu then
		table.insert(parts, table.concat(cafe.menu, ","))
	end
	return table.concat(parts, ";")
end

local function historyAt(ctx: Context, t: number): HistoryEntry?
	local found: HistoryEntry? = nil
	for _, entry in ctx.history do
		if entry.t <= t then
			found = entry
		else
			break
		end
	end
	return found
end

local function starAt(ctx: Context, t: number): number
	local entry = historyAt(ctx, t)
	return if entry then clampStar(entry.star) else 1
end

local function tierAt(ctx: Context, t: number): number?
	local entry = historyAt(ctx, t)
	return if entry and entry.tier then clampStar(entry.tier) else nil
end

local function activeSeats(ctx: Context, t: number): number
	local entry = historyAt(ctx, t)
	local star = if entry then clampStar(entry.star) else 1
	local placed = if entry and entry.seatCount then entry.seatCount else #ctx.seats
	local cap = if entry and entry.tier then CafeCustomers.tierSeats(entry.tier) else CafeCustomers.maxSeats(star)
	return math.min(cap, placed, #ctx.seats)
end

-- VIP o an gelebilir mi? Basamak düzeninde T10, yıldız düzeninde 8★+.
local function vipAllowed(ctx: Context, t: number): boolean
	local tier = tierAt(ctx, t)
	if tier then
		return tier >= CafeCustomers.VIP_MIN_TIER
	end
	return starAt(ctx, t) >= CafeCustomers.VIP_MIN_STAR
end

local function nextHistoryTime(ctx: Context, t: number): number
	for _, entry in ctx.history do
		if entry.t > t then
			return entry.t
		end
	end
	return math.huge
end

-- Koltuğun blok kayması (koltuklar aynı anda boşalmasın).
local function seatOffset(ctx: Context, seatId: string): number
	local cached = ctx.offsets[seatId]
	if cached then
		return cached
	end
	local offset = hashString(hashInt(FNV_OFFSET, ctx.seed), seatId) / TWO32 * CafeCustomers.SEAT_BLOCK
	ctx.offsets[seatId] = offset
	return offset
end

-- Koltuk blokları gerçek zamana hizalı (oturum başlangıcından bağımsız); oturum sadece ilk bloğu keser.
local function blockIndex(ctx: Context, seatId: string, t: number): number
	return math.floor((t - seatOffset(ctx, seatId)) / CafeCustomers.SEAT_BLOCK)
end

local function blockStart(ctx: Context, seatId: string, k: number): number
	return seatOffset(ctx, seatId) + k * CafeCustomers.SEAT_BLOCK
end

-- VIP planı (S1.2b): sadece tohum + pencere numarasından; oturumdan bağımsız, O(1).
type VipPlan = { window: number, seatIndex: number, arrive: number, eat: number }

local function vipOffset(ctx: Context): number
	return hashString(hashInt(FNV_OFFSET, ctx.seed), "vipwindow") / TWO32 * CafeCustomers.VIP_WINDOW
end

local function vipPlan(ctx: Context, w: number): VipPlan?
	local cached = ctx.vips[w]
	if cached ~= nil then
		return if cached == false then nil else cached :: VipPlan
	end
	local rng = rngFrom(hashInt(hashString(hashInt(FNV_OFFSET, ctx.seed), "vip"), w))
	local plan: VipPlan? = nil
	if nextUnit(rng) < CafeCustomers.VIP_WINDOW_CHANCE and #ctx.seats > 0 then
		local raw = vipOffset(ctx) + w * CafeCustomers.VIP_WINDOW + uniform(rng, 0, CafeCustomers.VIP_WINDOW)
		local index = math.floor(nextUnit(rng) * math.min(4, #ctx.seats)) + 1
		local eat = uniform(rng, CafeCustomers.EAT_MIN, CafeCustomers.EAT_MAX)
		local seatId = ctx.seats[index].id
		local start = blockStart(ctx, seatId, blockIndex(ctx, seatId, raw))
		-- Ziyaret koltuk bloğuna sığsın (blok gerçek zamana hizalı: oturumdan bağımsız).
		local arrive = math.clamp(raw, start, start + CafeCustomers.SEAT_BLOCK - (FIXED_PART + eat))
		plan = { window = w, seatIndex = index, arrive = arrive, eat = eat }
	end
	ctx.vips[w] = if plan then plan else false
	return plan
end

local function buildContext(cafe: Cafe): Context
	local ctx: Context = {
		seed = cafe.seed,
		sessionStart = cafe.sessionStart,
		seats = cafe.seats,
		seatIndex = {},
		offsets = {},
		history = {},
		menu = cafe.menu,
		base = hashTime(hashInt(FNV_OFFSET, cafe.seed), cafe.sessionStart),
		blocks = {},
		raw = {},
		blockCount = 0,
		vips = {},
		maxDepth = 0,
	}
	for i, seat in cafe.seats do
		assert(ctx.seatIndex[seat.id] == nil, "CafeCustomers: koltuk kimliği tekrar ediyor " .. seat.id)
		ctx.seatIndex[seat.id] = i
	end
	local last = -math.huge
	for _, entry in cafe.history do
		assert(entry.t >= last, "CafeCustomers: history zaman sıralı olmalı")
		last = entry.t
		table.insert(ctx.history, entry)
	end
	return ctx
end

local function interactionFor(rng: Rng): { kind: string, offset: number, duration: number }
	local total = 0
	for _, i in CafeCustomers.INTERACTIONS do
		total += i.weight
	end
	local roll = nextUnit(rng) * total
	local kind = CafeCustomers.INTERACTIONS[#CafeCustomers.INTERACTIONS].id
	for _, i in CafeCustomers.INTERACTIONS do
		roll -= i.weight
		if roll < 0 then
			kind = i.id
			break
		end
	end
	return {
		kind = kind,
		offset = nextUnit(rng),
		duration = uniform(rng, CafeCustomers.INTERACTION_MIN, CafeCustomers.INTERACTION_MAX),
	}
end

local function makeVisit(ctx: Context, seatIndex: number, id: string, arrive: number, eat: number, rng: Rng, vip: boolean): Visit
	local star = starAt(ctx, arrive)
	local tier = tierAt(ctx, arrive)
	local species: string
	local candidate: Regular? = nil
	if vip then
		species = "duchess_velvet"
	else
		local rare = {}
		local common = {}
		for _, s in CafeCustomers.SPECIES do
			local eligible = if tier then (s.tier or 99) <= tier else star >= s.star
			if not s.vip and eligible then
				table.insert(if s.rare then rare else common, s.id)
			end
		end
		local rareRoll = nextUnit(rng)
		local chance = if tier then CafeCustomers.rareChanceTier(tier) else CafeCustomers.rareChance(star)
		species = if #rare > 0 and rareRoll < chance then pick(rng, rare) else pick(rng, common)
		local regularRoll = nextUnit(rng)
		local regularPick = nextUnit(rng)
		local list = REGULARS_OF[species]
		if list and regularRoll < CafeCustomers.REGULAR_CHANCE then
			candidate = list[math.floor(regularPick * #list) + 1]
		end
	end
	local menu = ctx.menu or CafeCustomers.menu(tier or star)
	local favoriteRoll = nextUnit(rng)
	local drinkPick = pick(rng, menu)
	local drink, favorite = drinkPick, false
	if candidate and table.find(menu, candidate.favoriteDrink) and favoriteRoll < CafeCustomers.FAVORITE_DRINK_CHANCE then
		drink, favorite = candidate.favoriteDrink, true
	end
	local windowStart = arrive + CafeCustomers.ENTER
	local windowEnd = windowStart + CafeCustomers.WINDOW
	local payAt = windowEnd + eat
	local leaveAt = payAt + CafeCustomers.PAY
	return {
		id = id,
		seatId = ctx.seats[seatIndex].id,
		seatIndex = seatIndex,
		species = species,
		regularId = if candidate then candidate.id else nil,
		candidateRegular = if candidate then candidate.id else nil,
		drink = drink,
		favoriteDrink = favorite,
		star = star,
		tier = tier,
		arrive = arrive,
		windowStart = windowStart,
		windowEnd = windowEnd,
		eat = eat,
		payAt = payAt,
		leaveAt = leaveAt,
		endAt = leaveAt + CafeCustomers.EXIT,
		interaction = interactionFor(rng),
	}
end

local rawBlock: (ctx: Context, seatIndex: number, k: number) -> { Visit }

-- E3: aynı müdavim aynı anda iki koltukta olmasın. Bir ziyaretin müdavimliği, zamanca çakışan
-- (±MAX_VISIT) ve DAHA ÖNCE gelen (eşitlikte düşük sıralı koltuk) ziyaretlerin HAM adaylarıyla
-- karşılaştırılır. Ham adaylar başka çözüme bakmadığı için özyineleme yok (derinlik 1) ve bir
-- ziyaretin sonucu yalnızca kendisinden önce gelenlere bağlı: değişiklik öncesi birebir aynı kalır.
local function resolveRegulars(ctx: Context, seatIndex: number, visits: { Visit })
	ctx.maxDepth = math.max(ctx.maxDepth, 1)
	for _, visit in visits do
		local regularId = visit.candidateRegular
		if regularId then
			local clash = false
			for other = 1, #ctx.seats do
				if other ~= seatIndex then
					local seatId = ctx.seats[other].id
					for k = blockIndex(ctx, seatId, visit.arrive - MAX_VISIT), blockIndex(ctx, seatId, visit.arrive) do
						for _, prior in rawBlock(ctx, other, k) do
							local earlier = prior.arrive < visit.arrive or (prior.arrive == visit.arrive and other < seatIndex)
							if prior.candidateRegular == regularId and earlier and visit.arrive < prior.endAt then
								clash = true
								break
							end
						end
						if clash then
							break
						end
					end
				end
				if clash then
					break
				end
			end
			if clash then
				visit.regularId = nil
				visit.favoriteDrink = false -- anonim müşteri: içeceği aynı kalır, favori bonusu yok
			end
		end
	end
end

local MAX_CACHED_BLOCKS = 4000

rawBlock = function(ctx: Context, seatIndex: number, k: number): { Visit }
	local key = seatIndex .. ":" .. k
	local cached = ctx.raw[key]
	if cached then
		return cached
	end
	local seat = ctx.seats[seatIndex]
	local startT = blockStart(ctx, seat.id, k)
	local endT = startT + CafeCustomers.SEAT_BLOCK
	local visits: { Visit } = {}
	if endT <= ctx.sessionStart then
		ctx.raw[key] = visits
		return visits
	end
	local rng = rngFrom(hashInt(hashString(ctx.base, seat.id), k))
	local vip: VipPlan? = nil
	local offset = vipOffset(ctx)
	for w = math.floor((startT - offset) / CafeCustomers.VIP_WINDOW) - 1, math.floor((endT - offset) / CafeCustomers.VIP_WINDOW) do
		local plan = vipPlan(ctx, w)
		if plan and plan.seatIndex == seatIndex and plan.arrive >= startT and plan.arrive < endT then
			vip = plan
		end
	end
	-- Sahibi o an çevrimiçi değilse (oturum VIP'den sonra başladıysa) VIP kaçırılmıştır.
	local vipHere = vip ~= nil and vip.arrive >= ctx.sessionStart
	-- VIP yeri blok başında ayrılır (8★+ ise); geliş anında yıldız 8'in altındaysa iptal, koltuk boş kalır.
	if vipHere and not vipAllowed(ctx, math.max(startT, ctx.sessionStart)) then
		vipHere = false
	end

	local cursor = math.max(startT, ctx.sessionStart)
	local n = 0
	-- Oturumun garantili ilk müşterisi (1. koltuk, oturum + 20 sn). Blok gerçek zamana hizalı olduğu
	-- için sınırı aşabilir: o zaman bir sonraki blok bu ziyaret bitince başlar.
	if seatIndex == 1 then
		local firstArrive = ctx.sessionStart + CafeCustomers.FIRST_ARRIVAL
		local firstEat = uniform(rngFrom(hashString(ctx.base, "first")), CafeCustomers.EAT_MIN, CafeCustomers.EAT_MAX)
		local firstEnd = firstArrive + FIXED_PART + firstEat
		if firstArrive >= startT and firstArrive < endT then
			n += 1
			local first = makeVisit(ctx, seatIndex, ("%s:%d:%d"):format(seat.id, k, n), firstArrive, firstEat, rng, false)
			table.insert(visits, first)
			cursor = first.endAt
		elseif firstArrive < startT and firstEnd > startT then
			cursor = math.max(cursor, firstEnd)
		end
	end
	if vipHere and (vip :: VipPlan).arrive < cursor then
		vipHere = false -- ilk müşteriyle çakışıyor: bu VIP gelmez
	end
	local vipStart = if vipHere then (vip :: any).arrive else math.huge
	local vipEnd = if vipHere then vipStart + FIXED_PART + (vip :: any).eat else math.huge
	local vipDone = not vipHere
	while cursor < endT do
		if seatIndex > activeSeats(ctx, cursor) then
			-- Koltuk kapalı: geçmişte bir sonraki değişikliğe kadar boş.
			cursor = nextHistoryTime(ctx, cursor)
			continue
		end
		local star = starAt(ctx, cursor)
		local seats = activeSeats(ctx, cursor)
		local mean = math.max(CafeCustomers.MIN_GAP, seats * CafeCustomers.arrivalInterval(star) * CafeCustomers.BLOCK_EFFICIENCY - (FIXED_PART + (CafeCustomers.EAT_MIN + CafeCustomers.EAT_MAX) / 2))
		local gap = mean * uniform(rng, 0.5, 1.5)
		local eat = uniform(rng, CafeCustomers.EAT_MIN, CafeCustomers.EAT_MAX)
		local arrive = cursor + gap
		-- Ayrılmış VIP yerine taşacak ziyaret yerine VIP gelir (yıldız o an 8+ ise; değilse koltuk boş).
		if not vipDone and arrive + FIXED_PART + eat > vipStart then
			vipDone = true
			if vipAllowed(ctx, vipStart) and seatIndex <= activeSeats(ctx, vipStart) then
				n += 1
				table.insert(visits, makeVisit(ctx, seatIndex, ("%s:%d:%d"):format(seat.id, k, n), vipStart, (vip :: any).eat, rng, true))
			end
			cursor = vipEnd
			continue
		end
		-- Blok sonuna sığmıyorsa yemek kısaltılarak sığdırılır (en az EAT_MIN); o da olmazsa blok biter.
		if arrive + FIXED_PART + eat > endT then
			eat = endT - arrive - FIXED_PART
			if eat < CafeCustomers.EAT_MIN then
				break
			end
		end
		if seatIndex > activeSeats(ctx, arrive) then
			cursor = arrive -- koltuk bu arada kapandı: müşteri gelmez, döngü açılmayı bekler
			continue
		end
		n += 1
		local visit = makeVisit(ctx, seatIndex, ("%s:%d:%d"):format(seat.id, k, n), arrive, eat, rng, false)
		table.insert(visits, visit)
		cursor = visit.endAt
	end
	ctx.raw[key] = visits
	ctx.blockCount += 1
	return visits
end

local function buildBlock(ctx: Context, seatIndex: number, k: number): { Visit }
	local key = seatIndex .. ":" .. k
	local cached = ctx.blocks[key]
	if cached then
		return cached
	end
	if ctx.blockCount > MAX_CACHED_BLOCKS then
		ctx.blocks, ctx.raw, ctx.blockCount = {}, {}, 0
	end
	local visits = {}
	for _, visit in rawBlock(ctx, seatIndex, k) do
		table.insert(visits, table.clone(visit))
	end
	resolveRegulars(ctx, seatIndex, visits)
	ctx.blocks[key] = visits
	return visits
end

-- Blok sonunda kaybolan süreyi dengelemek için boşluk hedefi bu oranla kısaltılır (testle ayarlı).
CafeCustomers.BLOCK_EFFICIENCY = 0.95

local contexts: { [string]: Context } = {}
local contextCount = 0

local function contextFor(cafe: Cafe): Context
	local key = cacheKey(cafe)
	local ctx = contexts[key]
	if not ctx then
		if contextCount >= 16 then
			contexts, contextCount = {}, 0
		end
		ctx = buildContext(cafe)
		contexts[key] = ctx
		contextCount += 1
	end
	return ctx :: Context
end

function CafeCustomers.clearCache()
	contexts, contextCount = {}, 0
end

local function seatVisits(ctx: Context, seatIndex: number, tFrom: number, tTo: number): { Visit }
	local seatId = ctx.seats[seatIndex].id
	local result = {}
	for k = blockIndex(ctx, seatId, tFrom - MAX_VISIT), blockIndex(ctx, seatId, tTo) do
		for _, visit in buildBlock(ctx, seatIndex, k) do
			table.insert(result, visit)
		end
	end
	return result
end

function CafeCustomers.visitAt(cafe: Cafe, seatId: string, t: number): Visit?
	local ctx = contextFor(cafe)
	local index = ctx.seatIndex[seatId]
	if not index then
		return nil
	end
	for _, visit in seatVisits(ctx, index, t, t) do
		if visit.arrive <= t and t < visit.endAt then
			return visit
		end
	end
	return nil
end

-- Sunucu servis doğrulaması: t sipariş penceresindeyse ziyaret, değilse nil.
function CafeCustomers.waitingAt(cafe: Cafe, seatId: string, t: number): Visit?
	local visit = CafeCustomers.visitAt(cafe, seatId, t)
	if visit and t >= visit.windowStart and t <= visit.windowEnd then
		return visit
	end
	return nil
end

-- Varışı [tFrom, tTo) aralığında olan ziyaretler (varış, sonra koltuk sırasıyla).
function CafeCustomers.visitsBetween(cafe: Cafe, tFrom: number, tTo: number): { Visit }
	local ctx = contextFor(cafe)
	local result = {}
	for index = 1, #ctx.seats do
		local seatId = ctx.seats[index].id
		for k = blockIndex(ctx, seatId, tFrom), blockIndex(ctx, seatId, tTo) do
			for _, visit in buildBlock(ctx, index, k) do
				if visit.arrive >= tFrom and visit.arrive < tTo then
					table.insert(result, visit)
				end
			end
		end
	end
	table.sort(result, function(a, b)
		if a.arrive ~= b.arrive then
			return a.arrive < b.arrive
		end
		return a.seatIndex < b.seatIndex
	end)
	return result
end

-- VIP penceresi ve planı (sunucu duyurusu/test için): t anının penceresi ve o pencerenin planı.
function CafeCustomers.vipWindow(cafe: Cafe, t: number): number
	local ctx = contextFor(cafe)
	return math.floor((t - vipOffset(ctx)) / CafeCustomers.VIP_WINDOW)
end

function CafeCustomers.vipPlan(cafe: Cafe, w: number): VipPlan?
	return vipPlan(contextFor(cafe), w)
end

-- S1.1c: müşterinin oturduğu süre (sipariş penceresi başı → ödeme) masada bir "lap" POI'si.
-- CatBehavior'a cafe.timedPois olarak verilir (modüller birbirini require etmez). Kapasite 1.
function CafeCustomers.lapPois(cafe: Cafe, tFrom: number, tTo: number): { { poi: any, t0: number, t1: number } }
	local ctx = contextFor(cafe)
	local result = {}
	for _, visit in CafeCustomers.visitsBetween(cafe, tFrom - MAX_VISIT, tTo) do
		if visit.payAt > tFrom and visit.windowStart < tTo then
			local seat = ctx.seats[visit.seatIndex]
			table.insert(result, {
				poi = {
					id = "lap:" .. visit.id,
					kind = "lap",
					x = seat.x,
					z = seat.z,
					capacity = 1,
					approachX = seat.catX,
					approachZ = seat.catZ,
				},
				t0 = visit.windowStart,
				t1 = visit.payAt,
			})
		end
	end
	return result
end

-- Tanı: müdavim çakışma kontrolünün derinliği (ham adaylara bakıldığı için en fazla 1).
function CafeCustomers.debugMaxDepth(cafe: Cafe): number
	return contextFor(cafe).maxDepth
end

function CafeCustomers.species(id: string): Species?
	return SPECIES_BY_ID[id]
end

function CafeCustomers.regular(id: string): Regular?
	return REGULAR_BY_ID[id]
end

return CafeCustomers
