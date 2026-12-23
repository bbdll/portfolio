--!strict
-- Kedi Kafe v1 oyuncu kaydı (S2.1): şema, varsayılan, onarım (reconcile), askı ve boyut.
-- Tasarım: docs/tasarim/CafeSave.md; denetim: docs/DENETIM.md (S2.1 şartlı ONAY + B1).
-- Eski PlayerDataSchema (Uzay Kaçakçıları v3) yerine geçer; eski store okunmaz (göç yok).
-- Saf modül: Roblox API'si ve require yok. Katalog ve kurallar Rules ile dışarıdan gelir.
-- Kimlik sabitliği: bilinmeyen kimlik asla silinmez. Kediler askıya ("Cat Spa") alınır; öbür
-- kümelerde olduğu gibi tutulur (etkisiz sayılır). Katalog geri gelince kendiliğinden döner.
-- JSON uyumu: kümeler sıralı string dizisi; sayısal anahtarlı sözlük yok.

local CafeSave = {}

-- Otomatik satışa açık nadirlikler (Mythic ve üstü hiçbir zaman otomatik satılmaz).
CafeSave.ACCESSORY_SLOTS = { "head", "face", "neck", "back" } -- Accessories.SLOTS ile aynı (S5.3)
CafeSave.MAX_ACCESSORY_OWNED = 99
CafeSave.AUTO_SELL_TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
CafeSave.THEME_COUNT = 10 -- kafe görünüm temaları (CafeTier basamak sayısı; Café Themes pass'i)
CafeSave.DEVICES = { phone = true, pc = true } :: { [string]: boolean } -- oyun başı cihaz seçimi

CafeSave.VERSION = 1
CafeSave.STORE_NAME = "KediKafesi_Oyuncu_v1"
CafeSave.MAX_INT = 2 ^ 53 - 1 -- sayaçlar, uid
CafeSave.MAX_MONEY = 1e300 -- B1: Economy.MAX_MONEY ile aynı (EconomySpec/CafeSaveSpec kontrol eder)
CafeSave.EXACT_LIMIT = 2 ^ 53
CafeSave.STORAGE_HARD_CAP = 200 -- denetim S2.1 cevap 1: oyuncuya göre kapasite, mutlak tavan
CafeSave.SIZE_MIN, CafeSave.SIZE_MAX = 0.8, 1.6
CafeSave.SATISFACTION_MIN, CafeSave.SATISFACTION_MAX, CafeSave.SATISFACTION_DEFAULT = 0.4, 1.2, 0.8
CafeSave.FOOD_LUCK_MAX = 2
CafeSave.FOOD_MAX_SECONDS = 3600

-- Şemanın üst düzey alanları (altın liste: silinmez, yeniden adlandırılmaz, sadece sona eklenir).
CafeSave.FIELDS = {
	"version", "cash", "carry", "firstJoin", "lastSeen", "playSeconds", "nextUid", "cats", "quarantine",
	"index", "boxState", "onboarding", "progression", "quests", "achievements", "cafe", "regulars",
	"buffs", "settings", "stats", "claims", "giftBoxes", "daily", "cosmetics", "weekly", "tutorial",
	"diamonds", "accessories", -- S5.1 / S5.3
	"pets", -- S5.4 kutudan çıkan petler
	"social", -- S5.5 vitrin, kafe ziyareti, sunucu hedefi
	"playtime", -- oynama süresi ödülleri: günün (UTC) alınan basamakları (yeniden girişle tekrar alınmaz)
	"receipts", -- son geliştirici ürünü makbuzları (teslim ve kayıt aynı yazımda; iki sunucuda çift teslim yok)
}
CafeSave.MAX_RECEIPTS = 100
-- Başarım sayaçları (S3.1; Quests.achievements girdisi). Sadece sona eklenir.
CafeSave.STAT_FIELDS = { "boxesOpened", "fuses", "maxFuseLevel", "customersServed", "regularMaxHearts", "wishes", "tips" }
CafeSave.CAT_FIELDS = { "uid", "catId", "size", "mutation", "fuseLevel", "friendshipXp", "slot" }
CafeSave.QUARANTINE_REASONS = { "unknown_cat", "unknown_mutation", "overflow", "invalid" }

export type Cat = {
	uid: string,
	catId: string,
	size: number,
	mutation: string,
	fuseLevel: number,
	friendshipXp: number,
	slot: number?, -- 1..maxCafeSlots; nil = depo
}
export type QuarantineEntry = { raw: any, reason: string, at: number }
export type BoxState = { opened: number, sinceEpic: number, sinceLegendary: number, starTreats: number, lastBox: string?, lastWishAt: number? }
export type OnboardingSave = { boxes: number, consumed: { string }, firstCatId: string?, firstTier: string?, bestRank: number }
export type ProgressionSave = { xp: number, nodes: { string }, upgrades: { [string]: number }, rebirths: number, respecs: number }
export type QuestsSave = { daily: any?, weekly: any?, starter: any?, streak: number, lastLoginDay: number? }
export type LayoutItem = { item: string, x: number, z: number, rot: number }
-- stored: satın alınmış ama yerleştirilmemiş dekor parçaları (tekrar olabilir; S2.2). counterLevel 0–3.
-- tier: S2.5 kafe basamağı (1–10). Üçü de sona eklendi (denetim S2.2 cevap 2).
export type CafeState = { satisfactionAvg: number, satisfactionCount: number, layout: { LayoutItem }, stored: { string }, counterLevel: number, tier: number }
export type Regular = { points: number, giftClaimed: boolean }
export type Buffs = { food: { luck: number, expiresAt: number }? }
export type Stats = { [string]: number }
-- cafeTheme: Café Themes pass'i ile seçilen görünüm (1–THEME_COUNT basamak teması); 0 = basamağın kendi teması.
-- device: oyun başında seçilen cihaz profili ("phone" hafif grafik, "pc" tam grafik); "" = henüz seçilmedi (seçim ekranı).
export type Settings = { reducedMotion: boolean, musicVolume: number, sfxVolume: number, showTips: boolean, autoPlace: boolean, autoSell: { string }, cafeTheme: number, device: string, tipsSeen: { string } }

export type Data = {
	version: number,
	cash: number,
	carry: number, -- Income.payout kesri [0, 1)
	firstJoin: number,
	lastSeen: number,
	playSeconds: number,
	nextUid: number,
	cats: { Cat },
	quarantine: { QuarantineEntry },
	index: { string },
	boxState: BoxState,
	onboarding: OnboardingSave,
	progression: ProgressionSave,
	quests: QuestsSave,
	achievements: { string },
	cafe: CafeState,
	regulars: { [string]: Regular },
	buffs: Buffs,
	settings: Settings,
	stats: Stats,
	claims: { string }, -- bir kerelik talepler (ör. "group_gift"; S3.3)
	giftBoxes: { [string]: number }, -- hediye kutuları: kutu kimliği → adet (bedava açılır)
	daily: { streak: number, lastDay: number?, graceUsed: boolean }, -- S4.3 DailyReward
	cosmetics: { string }, -- kalıcı süsler (ör. "daily_crown")
	weekly: { week: number, points: number, hour: number, hourPoints: number }, -- S4.6 Café Points
	tutorial: { step: number, since: number, skipped: boolean }, -- S4.7
	diamonds: number, -- S5.1 elmas (tam sayı ≥ 0; satılmaz)
	accessories: { owned: { [string]: number }, worn: { [string]: { [string]: string } } }, -- S5.3
	pets: { owned: { string }, equipped: string? }, -- S5.4 (Pets.PETS sırasıyla çıkar)
	social: { showcase: { string }, visitDay: number, visited: { number }, goalHour: number, goalTiers: { number } }, -- S5.5
	playtime: { day: number, steps: { number } },
	receipts: { string },
}

-- Onarımın bağlı olduğu oyun kuralları (katalog require edilmesin diye dışarıdan).
export type Rules = {
	startingCash: number,
	maxCafeSlots: number, -- 24
	storageCapacity: (progression: ProgressionSave) -> number, -- oyuncuya göre (yükseltme + cozy_storage); ≤ 200
	maxFuse: number, -- 5
	maxStarTreats: number,
	isKnownCat: (any) -> boolean,
	isKnownMutation: (any) -> boolean,
	upgradeMax: (string) -> number?, -- nil = bilinmeyen yükseltme (seviyesi olduğu gibi tutulur)
	validateQuestSet: (any) -> boolean,
	validateLayout: ((layout: { LayoutItem }) -> ({ LayoutItem }, { string }, { string }?))?, -- Decor.validate; 3.: depoya alınanlar
	maxCounterLevel: number?, -- Decor.COUNTER_LEVELS sayısı (3)
	maxCafeTier: number?, -- CafeTier basamak sayısı (10)
	catValue: ((cat: Cat) -> number)?, -- taşmada önce en düşük değerliler askıya (yoksa fuse, boy)
}

-- Sürüm yükseltme kancası: MIGRATIONS[v](raw) → v+1 biçiminde raw. v1'de boş.
CafeSave.MIGRATIONS = {} :: { [number]: (any) -> any }

-- Sayı yardımcıları ------------------------------------------------------------------------------

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- Tam sayı alan: sonlu, [min, max], floor. Geçersizse nil.
local function cleanInt(value: any, min: number, max: number): number?
	if not isFiniteNumber(value) then
		return nil
	end
	return math.clamp(math.floor(value), min, max)
end

-- Ondalık alan: sonlu, [min, max]. Geçersizse nil.
local function cleanNumber(value: any, min: number, max: number): number?
	if not isFiniteNumber(value) then
		return nil
	end
	return math.clamp(value, min, max)
end

-- B1: Cash 0..MAX_MONEY; 2^53 altında tam sayı, üstünde double.
local function cleanCash(value: any): number?
	if not isFiniteNumber(value) then
		return nil
	end
	local clamped = math.clamp(value, 0, CafeSave.MAX_MONEY)
	return if clamped < CafeSave.EXACT_LIMIT then math.floor(clamped) else clamped
end

-- Sıralı, tekrarsız string kümesi.
local function cleanSet(value: any, label: string, fixes: { string }): { string }
	local result: { string } = {}
	if value == nil then
		return result
	end
	if type(value) ~= "table" then
		table.insert(fixes, label .. " tablo değil, boşaltıldı")
		return result
	end
	local seen: { [string]: boolean } = {}
	local dropped, dup = 0, 0
	for _, item in value do
		if type(item) ~= "string" or item == "" then
			dropped += 1
		elseif seen[item] then
			dup += 1
		else
			seen[item] = true
			table.insert(result, item)
		end
	end
	table.sort(result)
	if dropped > 0 then
		table.insert(fixes, ("%s: %d geçersiz öğe atıldı"):format(label, dropped))
	end
	if dup > 0 then
		table.insert(fixes, ("%s: %d tekrar silindi"):format(label, dup))
	end
	return result
end

local function uidNumber(uid: any): number?
	if type(uid) ~= "string" then
		return nil
	end
	local digits = string.match(uid, "^c(%d+)$")
	return if digits then tonumber(digits) else nil
end

function CafeSave.defaultStats(): Stats
	local stats = {}
	for _, key in CafeSave.STAT_FIELDS do
		stats[key] = 0
	end
	return stats
end

-- Varsayılan -------------------------------------------------------------------------------------

function CafeSave.default(now: number, rules: Rules): Data
	return {
		version = CafeSave.VERSION,
		cash = cleanCash(rules.startingCash) or 0,
		carry = 0,
		firstJoin = now,
		lastSeen = now,
		playSeconds = 0,
		nextUid = 1,
		cats = {},
		quarantine = {},
		index = {},
		boxState = { opened = 0, sinceEpic = 0, sinceLegendary = 0, starTreats = 0 },
		onboarding = { boxes = 0, consumed = {}, bestRank = 0 },
		progression = { xp = 0, nodes = {}, upgrades = {}, rebirths = 0, respecs = 0 },
		quests = { streak = 0 },
		achievements = {},
		cafe = { satisfactionAvg = CafeSave.SATISFACTION_DEFAULT, satisfactionCount = 0, layout = {}, stored = {}, counterLevel = 0, tier = 1 },
		regulars = {},
		buffs = {},
		settings = { reducedMotion = false, musicVolume = 0.6, sfxVolume = 0.8, showTips = true, autoPlace = true, autoSell = {}, cafeTheme = 0, device = "", tipsSeen = {} },
		stats = CafeSave.defaultStats(),
		claims = {},
		giftBoxes = {},
		daily = { streak = 0, graceUsed = false },
		cosmetics = {},
		weekly = { week = 0, points = 0, hour = 0, hourPoints = 0 },
		tutorial = { step = 1, since = now, skipped = false },
		diamonds = 0,
		accessories = { owned = {}, worn = {} },
		pets = { owned = {} },
		social = { showcase = {}, visitDay = 0, visited = {}, goalHour = 0, goalTiers = {} },
		playtime = { day = 0, steps = {} },
		receipts = {},
	}
end

-- Okunamayan kayıt: tablo değil, sürümü geçersiz ya da yükseltme zinciri eksik. reconcile bunu varsayılana
-- sıfırlar; yükleyici bu durumda kaydı YÜKLEMEZ ve üzerine yazmaz (oyuncunun gerçek verisi silinmesin).
function CafeSave.isUnreadable(raw: any): boolean
	if raw == nil then
		return false
	end
	if type(raw) ~= "table" then
		return true
	end
	if type(raw.version) ~= "number" or raw.version < 1 or raw.version ~= raw.version then
		return true
	end
	local version = math.floor(raw.version)
	while version < CafeSave.VERSION do
		if not CafeSave.MIGRATIONS[version] then
			return true
		end
		version += 1
	end
	return false
end

-- Kayıt bu koddan daha yeni bir sürümle yazılmışsa (ör. geri alınan güncelleme) üzerine yazılmamalı.
function CafeSave.isFromFuture(raw: any): boolean
	return type(raw) == "table" and type(raw.version) == "number" and raw.version > CafeSave.VERSION
end

function CafeSave.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = CafeSave.copy(item)
	end
	return result
end

-- Kümeler için dönüşüm (Onboarding.consumed gibi { [id] = true } sözlükleriyle).
function CafeSave.toMap(list: { string }): { [string]: boolean }
	local map = {}
	for _, id in list do
		map[id] = true
	end
	return map
end

function CafeSave.toList(map: { [string]: boolean }): { string }
	local list = {}
	for id, on in map do
		if on then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

-- Kediler ----------------------------------------------------------------------------------------

local function storageCapacity(rules: Rules, progression: ProgressionSave): number
	local ok, value = pcall(rules.storageCapacity, progression)
	local capacity = if ok then cleanInt(value, 0, CafeSave.STORAGE_HARD_CAP) else nil
	return capacity or 0
end

local function catValue(rules: Rules, cat: Cat): number
	if rules.catValue then
		local ok, value = pcall(rules.catValue, cat)
		if ok and isFiniteNumber(value) then
			return value
		end
	end
	return cat.fuseLevel * 10 + cat.size
end

-- Tek bir ham kediyi doğrular. Dönüş: (kedi, askı nedeni?) — kimlik bilinmiyorsa askı.
-- uid ve yuva burada değil, liste düzeyinde çözülür.
local function cleanCat(entry: any, rules: Rules, fixes: { string }): (Cat?, string?)
	if type(entry) ~= "table" or type(entry.catId) ~= "string" then
		return nil, "invalid"
	end
	if not rules.isKnownCat(entry.catId) then
		return nil, "unknown_cat"
	end
	local mutation = if entry.mutation == nil then "none" else entry.mutation
	if not rules.isKnownMutation(mutation) then
		return nil, "unknown_mutation"
	end
	local size = cleanNumber(entry.size, CafeSave.SIZE_MIN, CafeSave.SIZE_MAX)
	local fuse = cleanInt(entry.fuseLevel, 1, rules.maxFuse)
	local xp = cleanNumber(entry.friendshipXp, 0, CafeSave.MAX_INT)
	local cat: Cat = {
		uid = entry.uid,
		catId = entry.catId,
		size = math.floor((size or 1) * 100 + 0.5) / 100,
		mutation = mutation,
		fuseLevel = fuse or 1,
		friendshipXp = xp or 0,
		slot = entry.slot,
	}
	if (entry.size ~= nil and cat.size ~= entry.size) or (entry.fuseLevel ~= nil and cat.fuseLevel ~= entry.fuseLevel) or (entry.friendshipXp ~= nil and cat.friendshipXp ~= entry.friendshipXp) then
		table.insert(fixes, "kedi alanları düzeltildi: " .. tostring(entry.uid))
	end
	return cat, nil
end

-- Kedi listesi + askı yeniden denemesi. data.nextUid günceller.
local function reconcileCats(data: Data, rawCats: any, rawQuarantine: any, now: number, rules: Rules, fixes: { string })
	local candidates: { any } = {}
	local fromQuarantine: { [any]: QuarantineEntry } = {}
	if rawCats ~= nil and type(rawCats) ~= "table" then
		table.insert(fixes, "cats tablo değil, boşaltıldı")
	elseif rawCats then
		for _, entry in rawCats do
			table.insert(candidates, entry)
		end
	end
	-- Askıdakiler en sona: mevcut kediler yuvalarını ve depo yerlerini önce alır.
	local keptQuarantine: { QuarantineEntry } = {}
	if rawQuarantine ~= nil and type(rawQuarantine) ~= "table" then
		table.insert(fixes, "quarantine tablo değil, boşaltıldı")
	elseif rawQuarantine then
		for _, q in rawQuarantine do
			if type(q) == "table" and q.raw ~= nil then
				local entry = { raw = q.raw, reason = if type(q.reason) == "string" then q.reason else "invalid", at = cleanInt(q.at, 0, now) or now }
				fromQuarantine[q.raw] = entry
				table.insert(candidates, q.raw)
			else
				table.insert(fixes, "askıdaki bozuk kayıt korunamadı: " .. tostring(q))
			end
		end
	end

	local function park(raw: any, reason: string)
		local previous = fromQuarantine[raw]
		table.insert(keptQuarantine, { raw = raw, reason = reason, at = if previous then previous.at else now })
		if not previous then
			table.insert(fixes, ("kedi askıya alındı (%s): %s"):format(reason, tostring(type(raw) == "table" and raw.catId or raw)))
		end
	end

	-- 1) Doğrulama
	local valid: { Cat } = {}
	local rawOf: { [Cat]: any } = {}
	-- askıdakiler dahil tüm uid'ler: katalog dönünce çakışma olmasın
	local maxUid = 0
	for _, raw in candidates do
		local n = if type(raw) == "table" then uidNumber(raw.uid) else nil
		if n then
			maxUid = math.max(maxUid, n)
		end
	end
	for _, raw in candidates do
		local cat, reason = cleanCat(raw, rules, fixes)
		if cat then
			table.insert(valid, cat)
			rawOf[cat] = raw
		else
			park(raw, reason or "invalid")
		end
	end
	local nextUid = math.max(cleanInt(data.nextUid, 1, CafeSave.MAX_INT) or 1, maxUid + 1)

	-- 2) uid benzersizliği (ilk gelen korur)
	local usedUid: { [string]: boolean } = {}
	for _, cat in valid do
		if uidNumber(cat.uid) == nil or usedUid[cat.uid] then
			local old = cat.uid
			cat.uid = "c" .. nextUid
			nextUid += 1
			table.insert(fixes, ("uid yenilendi: %s → %s"):format(tostring(old), cat.uid))
		end
		usedUid[cat.uid] = true
	end

	-- 3) Yuvalar: geçersiz / tekrar / tavan üstü → depo. Askıdan dönenler depoya girer.
	local usedSlot: { [number]: boolean } = {}
	for _, cat in valid do
		local slot = cat.slot
		if fromQuarantine[rawOf[cat]] then
			cat.slot = nil
		elseif slot ~= nil then
			local ok = type(slot) == "number" and slot == slot and math.floor(slot) == slot and slot >= 1 and slot <= rules.maxCafeSlots and not usedSlot[slot]
			if ok then
				usedSlot[slot] = true
			else
				cat.slot = nil
				table.insert(fixes, ("yuva geçersiz, depoya: %s (yuva %s)"):format(cat.uid, tostring(slot)))
			end
		end
	end

	-- 4) Depo kapasitesi: taşanlar askıya (en düşük değerli önce). Askıdan dönenler en son sırada.
	local capacity = storageCapacity(rules, data.progression)
	local stored: { Cat } = {}
	for _, cat in valid do
		if cat.slot == nil then
			table.insert(stored, cat)
		end
	end
	local overflow: { [Cat]: boolean } = {}
	if #stored > capacity then
		table.sort(stored, function(a, b)
			-- önce mevcutlar (askıdan dönmeyenler), sonra değer yüksekten düşüğe, sonra uid
			local qa, qb = fromQuarantine[rawOf[a]] ~= nil, fromQuarantine[rawOf[b]] ~= nil
			if qa ~= qb then
				return not qa
			end
			local va, vb = catValue(rules, a), catValue(rules, b)
			if va ~= vb then
				return va > vb
			end
			return (uidNumber(a.uid) or 0) < (uidNumber(b.uid) or 0)
		end)
		for i = capacity + 1, #stored do
			overflow[stored[i]] = true
		end
	end

	local cats: { Cat } = {}
	for _, cat in valid do
		if overflow[cat] then
			local previous = fromQuarantine[rawOf[cat]]
			-- askıya temizlenmiş hâli (uid atanmış) yazılır; geri dönüşte uid korunur
			table.insert(keptQuarantine, { raw = cat, reason = "overflow", at = if previous then previous.at else now })
			if not previous then
				table.insert(fixes, "depo taştı, askıya: " .. cat.uid)
			end
		else
			if fromQuarantine[rawOf[cat]] then
				table.insert(fixes, "askıdan döndü: " .. cat.uid)
			end
			table.insert(cats, cat)
		end
	end
	table.sort(cats, function(a, b)
		return (uidNumber(a.uid) or 0) < (uidNumber(b.uid) or 0)
	end)
	data.cats = cats
	data.quarantine = keptQuarantine
	data.nextUid = nextUid
end

-- Alt yapılar ------------------------------------------------------------------------------------

local function sub(raw: any, key: string, fixes: { string }): { [any]: any }?
	local value = raw[key]
	if value == nil then
		return nil
	end
	if type(value) ~= "table" then
		table.insert(fixes, key .. " tablo değil, varsayılan kullanıldı")
		return nil
	end
	return value
end

-- target[key] = temizlenmiş değer; geçersizse düzeltme notu.
local function takeInt(target: any, source: any, key: string, min: number, max: number, label: string, fixes: { string })
	local value = source[key]
	if value == nil then
		return
	end
	local clean = cleanInt(value, min, max)
	if clean == nil then
		table.insert(fixes, label .. " geçersiz, varsayılan kullanıldı")
	else
		if clean ~= value then
			table.insert(fixes, label .. " düzeltildi")
		end
		target[key] = clean
	end
end

local function takeNumber(target: any, source: any, key: string, min: number, max: number, label: string, fixes: { string })
	local value = source[key]
	if value == nil then
		return
	end
	local clean = cleanNumber(value, min, max)
	if clean == nil then
		table.insert(fixes, label .. " geçersiz, varsayılan kullanıldı")
	else
		if clean ~= value then
			table.insert(fixes, label .. " düzeltildi")
		end
		target[key] = clean
	end
end

local function takeBool(target: any, source: any, key: string, label: string, fixes: { string })
	local value = source[key]
	if value == nil then
		return
	end
	if type(value) == "boolean" then
		target[key] = value
	else
		table.insert(fixes, label .. " geçersiz, varsayılan kullanıldı")
	end
end

local function takeString(target: any, source: any, key: string, label: string, fixes: { string })
	local value = source[key]
	if value == nil then
		return
	end
	if type(value) == "string" and value ~= "" then
		target[key] = value
	else
		table.insert(fixes, label .. " geçersiz, atıldı")
	end
end

local function reconcileProgression(data: Data, raw: any, rules: Rules, fixes: { string })
	local p = sub(raw, "progression", fixes)
	if not p then
		return
	end
	local target = data.progression
	takeNumber(target, p, "xp", 0, CafeSave.MAX_INT, "progression.xp", fixes)
	takeInt(target, p, "rebirths", 0, CafeSave.MAX_INT, "progression.rebirths", fixes)
	takeInt(target, p, "respecs", 0, CafeSave.MAX_INT, "progression.respecs", fixes)
	target.nodes = cleanSet(p.nodes, "progression.nodes", fixes)
	if p.upgrades ~= nil then
		if type(p.upgrades) ~= "table" then
			table.insert(fixes, "progression.upgrades tablo değil, sıfırlandı")
		else
			for id, level in p.upgrades do
				if type(id) ~= "string" then
					table.insert(fixes, "progression.upgrades: string olmayan anahtar atıldı")
					continue
				end
				local max = rules.upgradeMax(id) or CafeSave.MAX_INT -- bilinmeyen: tutulur
				local clean = cleanInt(level, 0, max)
				if clean == nil then
					table.insert(fixes, "progression.upgrades." .. id .. " geçersiz, 0")
					clean = 0
				elseif clean ~= level then
					table.insert(fixes, "progression.upgrades." .. id .. " düzeltildi")
				end
				target.upgrades[id] = clean
			end
		end
	end
end

local function reconcileQuests(data: Data, raw: any, now: number, rules: Rules, fixes: { string })
	local q = sub(raw, "quests", fixes)
	if not q then
		return
	end
	for _, kind in { "daily", "weekly", "starter" } do
		local set = q[kind]
		if set ~= nil then
			local ok, valid = pcall(rules.validateQuestSet, set)
			if ok and valid == true then
				(data.quests :: any)[kind] = CafeSave.copy(set)
			else
				table.insert(fixes, "quests." .. kind .. " geçersiz, yeniden üretilecek")
			end
		end
	end
	takeInt(data.quests, q, "streak", 0, CafeSave.MAX_INT, "quests.streak", fixes)
	takeInt(data.quests, q, "lastLoginDay", 0, CafeSave.MAX_INT, "quests.lastLoginDay", fixes)
end

local function reconcileCafe(data: Data, raw: any, rules: Rules, fixes: { string })
	local c = sub(raw, "cafe", fixes)
	if not c then
		return
	end
	takeNumber(data.cafe, c, "satisfactionAvg", CafeSave.SATISFACTION_MIN, CafeSave.SATISFACTION_MAX, "cafe.satisfactionAvg", fixes)
	takeInt(data.cafe, c, "satisfactionCount", 0, CafeSave.MAX_INT, "cafe.satisfactionCount", fixes)
	local layout: { LayoutItem } = {}
	if c.layout ~= nil then
		if type(c.layout) ~= "table" then
			table.insert(fixes, "cafe.layout tablo değil, boşaltıldı")
		else
			for _, item in c.layout do
				local ok = type(item) == "table" and type(item.item) == "string" and item.item ~= ""
					and isFiniteNumber(item.x) and isFiniteNumber(item.z)
				if ok then
					-- bilinmeyen dekor kimliği tutulur (etkisiz); konum tam sayı, yön 0–3
					table.insert(layout, { item = item.item, x = math.floor(item.x), z = math.floor(item.z), rot = (cleanInt(item.rot, -CafeSave.MAX_INT, CafeSave.MAX_INT) or 0) % 4 })
				else
					table.insert(fixes, "cafe.layout: bozuk parça atıldı")
				end
			end
		end
	end
	local stored: { string } = {}
	if c.stored ~= nil then
		if type(c.stored) ~= "table" then
			table.insert(fixes, "cafe.stored tablo değil, boşaltıldı")
		else
			for _, id in c.stored do
				if type(id) == "string" and id ~= "" then
					table.insert(stored, id) -- tekrar olabilir; bilinmeyen kimlik tutulur
				else
					table.insert(fixes, "cafe.stored: bozuk öğe atıldı")
				end
			end
		end
	end
	takeInt(data.cafe, c, "counterLevel", 0, rules.maxCounterLevel or 3, "cafe.counterLevel", fixes)
	takeInt(data.cafe, c, "tier", 1, rules.maxCafeTier or 10, "cafe.tier", fixes)
	if rules.validateLayout then
		local ok, cleaned, layoutFixes, removed = pcall(rules.validateLayout, layout)
		if ok and type(cleaned) == "table" then
			layout = cleaned
			for _, fix in (layoutFixes or {}) :: { string } do
				table.insert(fixes, "cafe.layout: " .. tostring(fix))
			end
			for _, id in (removed or {}) :: { string } do
				table.insert(stored, id) -- geçersiz parça silinmez, depoya
			end
		else
			table.insert(fixes, "cafe.layout doğrulanamadı, olduğu gibi tutuldu")
		end
	end
	data.cafe.layout = layout
	data.cafe.stored = stored
end

local function reconcileRegulars(data: Data, raw: any, fixes: { string })
	local r = sub(raw, "regulars", fixes)
	if not r then
		return
	end
	for id, entry in r do
		if type(id) ~= "string" or type(entry) ~= "table" then
			table.insert(fixes, "regulars: bozuk kayıt atıldı")
			continue
		end
		local clean: Regular = { points = 0, giftClaimed = false }
		takeNumber(clean, entry, "points", 0, CafeSave.MAX_INT, "regulars." .. id .. ".points", fixes)
		takeBool(clean, entry, "giftClaimed", "regulars." .. id .. ".giftClaimed", fixes)
		data.regulars[id] = clean
	end
end

local function reconcileBuffs(data: Data, raw: any, now: number, fixes: { string })
	local b = sub(raw, "buffs", fixes)
	if not b or b.food == nil then
		return
	end
	local food = b.food
	if type(food) ~= "table" or not isFiniteNumber(food.luck) or not isFiniteNumber(food.expiresAt) then
		table.insert(fixes, "buffs.food geçersiz, atıldı")
		return
	end
	if food.expiresAt <= now then
		return -- süresi dolmuş: sessizce düşer
	end
	local luck = math.clamp(food.luck, 0, CafeSave.FOOD_LUCK_MAX)
	local expiresAt = math.min(food.expiresAt, now + CafeSave.FOOD_MAX_SECONDS)
	if luck ~= food.luck or expiresAt ~= food.expiresAt then
		table.insert(fixes, "buffs.food kırpıldı")
	end
	data.buffs.food = { luck = luck, expiresAt = expiresAt }
end

local function reconcileSettings(data: Data, raw: any, fixes: { string })
	local s = sub(raw, "settings", fixes)
	if not s then
		return
	end
	takeBool(data.settings, s, "reducedMotion", "settings.reducedMotion", fixes)
	takeBool(data.settings, s, "showTips", "settings.showTips", fixes)
	takeBool(data.settings, s, "autoPlace", "settings.autoPlace", fixes) -- S2.6 otomatik en iyi yerleşim
	takeNumber(data.settings, s, "musicVolume", 0, 1, "settings.musicVolume", fixes)
	takeNumber(data.settings, s, "sfxVolume", 0, 1, "settings.sfxVolume", fixes)
	takeInt(data.settings, s, "cafeTheme", 0, CafeSave.THEME_COUNT, "settings.cafeTheme", fixes) -- Café Themes pass'i
	if s.tipsSeen ~= nil then -- özellik ipuçları: görülenler (FeatureTips), en çok 32 kısa kimlik
		local clean = {}
		if type(s.tipsSeen) == "table" then
			for _, id in s.tipsSeen do
				if type(id) == "string" and #id <= 24 and #clean < 32 and not table.find(clean, id) then
					table.insert(clean, id)
				end
			end
		end
		if type(s.tipsSeen) ~= "table" or #clean ~= #s.tipsSeen then
			table.insert(fixes, "settings.tipsSeen düzeltildi")
		end
		data.settings.tipsSeen = clean
	end
	if s.device ~= nil then -- cihaz profili: yalnızca bilinen değerler
		if s.device == "" or CafeSave.DEVICES[s.device] then
			data.settings.device = s.device
		else
			table.insert(fixes, "settings.device geçersiz, atıldı")
		end
	end
	-- otomatik satış (Mac, kullanıcı 2026-09-27): yalnızca izinli nadirlikler, tekrarsız
	local list = s.autoSell
	if list ~= nil then
		local clean, seen = {}, {}
		if type(list) == "table" then
			for _, tier in list do
				if type(tier) == "string" and table.find(CafeSave.AUTO_SELL_TIERS, tier) and not seen[tier] then
					seen[tier] = true
					table.insert(clean, tier)
				end
			end
		end
		if type(list) ~= "table" or #clean ~= #list then
			table.insert(fixes, "settings.autoSell düzeltildi")
		end
		data.settings.autoSell = clean
	end
end

-- S5.3: owned tam sayı (bilinmeyen kimlik tutulur), worn yalnızca var olan kedi ve geçerli yuva; aynı
-- aksesuar sahip olunandan fazla giyilmez.
local function reconcileAccessories(data: Data, raw: any, fixes: { string })
	local a = sub(raw, "accessories", fixes)
	if not a then
		return
	end
	if a.owned ~= nil then
		if type(a.owned) ~= "table" then
			table.insert(fixes, "accessories.owned tablo değil, boşaltıldı")
		else
			for id, count in a.owned do
				local n = if type(id) == "string" and id ~= "" then cleanInt(count, 0, CafeSave.MAX_ACCESSORY_OWNED) else nil
				if n == nil then
					table.insert(fixes, "accessories.owned: bozuk öğe atıldı")
				elseif n > 0 then
					data.accessories.owned[id] = n
				end
			end
		end
	end
	if a.worn == nil then
		return
	end
	if type(a.worn) ~= "table" then
		table.insert(fixes, "accessories.worn tablo değil, boşaltıldı")
		return
	end
	local uids = {}
	for _, cat in data.cats do
		uids[cat.uid] = true
	end
	local used: { [string]: number } = {}
	local uidList = {}
	for uid in a.worn do
		if type(uid) == "string" then
			table.insert(uidList, uid)
		end
	end
	table.sort(uidList) -- deterministik: fazlalık hep aynı kediden düşer
	for _, uid in uidList do
		local slots = a.worn[uid]
		if not uids[uid] or type(slots) ~= "table" then
			table.insert(fixes, "accessories.worn." .. uid .. " atıldı")
			continue
		end
		local clean = {}
		for _, slot in CafeSave.ACCESSORY_SLOTS do
			local id = slots[slot]
			if id ~= nil then
				if type(id) == "string" and (used[id] or 0) < (data.accessories.owned[id] or 0) then
					used[id] = (used[id] or 0) + 1
					clean[slot] = id
				else
					table.insert(fixes, "accessories.worn." .. uid .. "." .. slot .. " atıldı")
				end
			end
		end
		if next(clean) then
			data.accessories.worn[uid] = clean
		end
	end
end

-- reconcile ---------------------------------------------------------------------------------------

-- Eksik alanları varsayılanla doldurur, bozukları düzeltir; girdiyi değiştirmez.
-- İkinci dönüş: loglanacak düzeltmeler ([UK:Kayit]); eksik alan düzeltme sayılmaz.
-- Not: isFromFuture bundan ÖNCE kontrol edilmeli (sunucu yazmadan oyuncuyu atar).
function CafeSave.reconcile(raw: any, now: number, rules: Rules): (Data, { string })
	local data = CafeSave.default(now, rules)
	local fixes: { string } = {}
	if raw == nil then
		return data, fixes
	end
	if type(raw) ~= "table" then
		table.insert(fixes, "kayıt tablo değil, sıfırlandı")
		return data, fixes
	end
	if type(raw.version) ~= "number" or raw.version < 1 or raw.version ~= raw.version then
		table.insert(fixes, "kayıt sürümü yok ya da geçersiz, sıfırlandı")
		return data, fixes
	end
	-- sürüm yükseltme zinciri (v1'de boş)
	local version = math.floor(raw.version)
	while version < CafeSave.VERSION do
		local migrate = CafeSave.MIGRATIONS[version]
		if not migrate then
			table.insert(fixes, ("v%d → v%d yükseltmesi yok, sıfırlandı"):format(version, CafeSave.VERSION))
			return data, fixes
		end
		raw = migrate(raw)
		version += 1
	end

	-- Sayılar
	if raw.cash ~= nil then
		local cash = cleanCash(raw.cash)
		if cash == nil then
			table.insert(fixes, "cash geçersiz, varsayılan kullanıldı")
		else
			if cash ~= raw.cash then
				table.insert(fixes, "cash düzeltildi")
			end
			data.cash = cash
		end
	end
	if raw.carry ~= nil then
		local carry = cleanNumber(raw.carry, 0, 1)
		if carry == nil or carry >= 1 then
			table.insert(fixes, "carry geçersiz, 0")
		else
			if carry ~= raw.carry then
				table.insert(fixes, "carry düzeltildi")
			end
			data.carry = carry
		end
	end
	takeInt(data, raw, "firstJoin", 0, now, "firstJoin", fixes)
	takeInt(data, raw, "lastSeen", 0, now, "lastSeen", fixes) -- saat kayması: gelecek → now
	takeInt(data, raw, "playSeconds", 0, CafeSave.MAX_INT, "playSeconds", fixes)
	takeInt(data, raw, "nextUid", 1, CafeSave.MAX_INT, "nextUid", fixes)

	-- Kümeler
	data.index = cleanSet(raw.index, "index", fixes)
	data.achievements = cleanSet(raw.achievements, "achievements", fixes)

	-- Kutu durumu
	local box = sub(raw, "boxState", fixes)
	if box then
		takeInt(data.boxState, box, "opened", 0, CafeSave.MAX_INT, "boxState.opened", fixes)
		takeInt(data.boxState, box, "sinceEpic", 0, CafeSave.MAX_INT, "boxState.sinceEpic", fixes)
		takeInt(data.boxState, box, "sinceLegendary", 0, CafeSave.MAX_INT, "boxState.sinceLegendary", fixes)
		takeInt(data.boxState, box, "starTreats", 0, rules.maxStarTreats, "boxState.starTreats", fixes)
		takeString(data.boxState, box, "lastBox", "boxState.lastBox", fixes)
		takeNumber(data.boxState, box, "lastWishAt", 0, now, "boxState.lastWishAt", fixes)
	end

	-- Onboarding
	local ob = sub(raw, "onboarding", fixes)
	if ob then
		takeInt(data.onboarding, ob, "boxes", 0, CafeSave.MAX_INT, "onboarding.boxes", fixes)
		takeInt(data.onboarding, ob, "bestRank", 0, 100, "onboarding.bestRank", fixes)
		takeString(data.onboarding, ob, "firstCatId", "onboarding.firstCatId", fixes)
		takeString(data.onboarding, ob, "firstTier", "onboarding.firstTier", fixes)
		data.onboarding.consumed = cleanSet(ob.consumed, "onboarding.consumed", fixes)
	end

	reconcileProgression(data, raw, rules, fixes)
	reconcileQuests(data, raw, now, rules, fixes)
	reconcileCafe(data, raw, rules, fixes)
	reconcileRegulars(data, raw, fixes)
	reconcileBuffs(data, raw, now, fixes)
	reconcileSettings(data, raw, fixes)
	data.claims = cleanSet(raw.claims, "claims", fixes)
	data.cosmetics = cleanSet(raw.cosmetics, "cosmetics", fixes)
	local pt = sub(raw, "playtime", fixes)
	if pt then
		takeInt(data.playtime, pt, "day", 0, CafeSave.MAX_INT, "playtime.day", fixes)
		if type(pt.steps) == "table" then
			local seen = {}
			for _, step in pt.steps do
				if type(step) == "number" and step == math.floor(step) and step >= 1 and step <= 1000 and not seen[step] then
					seen[step] = true
					table.insert(data.playtime.steps, step)
				end
			end
		end
	end
	-- makbuzlar: sıra korunur (en eski başta), yalnızca son MAX_RECEIPTS
	if type(raw.receipts) == "table" then
		local seen = {}
		for _, key in raw.receipts do
			if type(key) == "string" and key ~= "" and #key <= 80 and not seen[key] then
				seen[key] = true
				table.insert(data.receipts, key)
			end
		end
		while #data.receipts > CafeSave.MAX_RECEIPTS do
			table.remove(data.receipts, 1)
		end
	end
	local tut = sub(raw, "tutorial", fixes)
	if tut then
		takeInt(data.tutorial, tut, "step", 1, 100, "tutorial.step", fixes)
		takeInt(data.tutorial, tut, "since", 0, now, "tutorial.since", fixes)
		takeBool(data.tutorial, tut, "skipped", "tutorial.skipped", fixes)
	end
	local weekly = sub(raw, "weekly", fixes)
	if weekly then
		for _, key in { "week", "points", "hour", "hourPoints" } do
			takeInt(data.weekly, weekly, key, 0, CafeSave.MAX_INT, "weekly." .. key, fixes)
		end
	end
	local daily = sub(raw, "daily", fixes)
	if daily then
		takeInt(data.daily, daily, "streak", 0, CafeSave.MAX_INT, "daily.streak", fixes)
		takeInt(data.daily, daily, "lastDay", 0, math.floor(now / 86400), "daily.lastDay", fixes)
		takeBool(data.daily, daily, "graceUsed", "daily.graceUsed", fixes)
	end
	local gifts = sub(raw, "giftBoxes", fixes)
	if gifts then
		for box, count in gifts do
			local n = if type(box) == "string" then cleanInt(count, 0, 1000) else nil
			if n and n > 0 then
				data.giftBoxes[box] = n
			else
				table.insert(fixes, "giftBoxes: bozuk öğe atıldı")
			end
		end
	end
	local st = sub(raw, "stats", fixes)
	if st then
		for _, key in CafeSave.STAT_FIELDS do
			takeInt(data.stats, st, key, 0, CafeSave.MAX_INT, "stats." .. key, fixes)
		end
	end

	takeInt(data, raw, "diamonds", 0, CafeSave.MAX_INT, "diamonds", fixes)

	-- Kediler en son: depo kapasitesi progression'a bağlı
	reconcileCats(data, raw.cats, raw.quarantine, now, rules, fixes)
	reconcileAccessories(data, raw, fixes) -- kedilerden sonra: olmayan kedinin aksesuarı envantere döner
	local social = sub(raw, "social", fixes)
	if social then
		local uids = {}
		for _, cat in data.cats do
			uids[cat.uid] = true
		end
		for _, uid in (if type(social.showcase) == "table" then social.showcase else {}) :: { any } do
			if type(uid) == "string" and uids[uid] and #data.social.showcase < 3 and not table.find(data.social.showcase, uid) then
				table.insert(data.social.showcase, uid)
			end
		end
		takeInt(data.social, social, "visitDay", 0, CafeSave.MAX_INT, "social.visitDay", fixes)
		takeInt(data.social, social, "goalHour", 0, CafeSave.MAX_INT, "social.goalHour", fixes)
		for _, key in { "visited", "goalTiers" } do
			for _, v in (if type(social[key]) == "table" then social[key] else {}) :: { any } do
				local n = cleanInt(v, 0, CafeSave.MAX_INT)
				if n and #(data.social :: any)[key] < 50 then
					table.insert((data.social :: any)[key], n)
				end
			end
		end
	end
	local pets = sub(raw, "pets", fixes)
	if pets then
		data.pets.owned = cleanSet(pets.owned, "pets.owned", fixes)
		if pets.equipped ~= nil then
			if type(pets.equipped) == "string" and table.find(data.pets.owned, pets.equipped) then
				data.pets.equipped = pets.equipped
			else
				table.insert(fixes, "pets.equipped geçersiz, çıkarıldı")
			end
		end
	end
	return data, fixes
end

-- Yardımcılar ------------------------------------------------------------------------------------

function CafeSave.cafeCats(data: Data): { Cat }
	local list = {}
	for _, cat in data.cats do
		if cat.slot ~= nil then
			table.insert(list, cat)
		end
	end
	table.sort(list, function(a, b)
		return (a.slot :: number) < (b.slot :: number)
	end)
	return list
end

function CafeSave.storageCats(data: Data): { Cat }
	local list = {}
	for _, cat in data.cats do
		if cat.slot == nil then
			table.insert(list, cat)
		end
	end
	return list
end

-- Depo kapasitesi mevcut depo kedilerini alıyor mu? Sunucu, depoyu taşıracak yetenek sıfırlamasını
-- bununla reddeder (denetim S2.1 cevap 1).
function CafeSave.fitsStorage(data: Data, capacity: number): boolean
	return #CafeSave.storageCats(data) <= math.min(capacity, CafeSave.STORAGE_HARD_CAP)
end

-- Askıdaki kedi sayısı (arayüz: "N cats are napping at the Cat Spa"; Strings.cat_spa_napping).
function CafeSave.quarantineCount(data: Data): number
	return #data.quarantine
end

-- Yeni kedi: uid atar; boş kafe yuvasına (1..slots), yoksa depoya, depo doluysa askıya ("overflow").
-- data yerinde değişir. Dönüş: (kedi, yer = "cafe" | "storage" | "quarantine").
function CafeSave.newCat(data: Data, catId: string, size: number, mutation: string, slots: number, capacity: number, now: number): (Cat, string)
	local cat: Cat = {
		uid = "c" .. data.nextUid,
		catId = catId,
		size = math.floor(math.clamp(size, CafeSave.SIZE_MIN, CafeSave.SIZE_MAX) * 100 + 0.5) / 100,
		mutation = mutation,
		fuseLevel = 1,
		friendshipXp = 0,
		slot = nil,
	}
	data.nextUid += 1
	local used: { [number]: boolean } = {}
	for _, other in data.cats do
		if other.slot then
			used[other.slot] = true
		end
	end
	for slot = 1, slots do
		if not used[slot] then
			cat.slot = slot
			table.insert(data.cats, cat)
			return cat, "cafe"
		end
	end
	if #CafeSave.storageCats(data) < math.min(capacity, CafeSave.STORAGE_HARD_CAP) then
		table.insert(data.cats, cat)
		return cat, "storage"
	end
	table.insert(data.quarantine, { raw = cat, reason = "overflow", at = now })
	return cat, "quarantine"
end

return CafeSave
