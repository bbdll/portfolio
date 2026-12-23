--!strict
-- S2.4 Zamanlı etkinlikler (ARASTIRMA §3). Hepsi tüm sunucularda aynı anda: yalnızca UTC unix zamanına
-- bağlı deterministik fonksiyonlar. Etkinlik luck'ı Boxes'ın "event" kategorisine girer (tavan +2.0).
-- Catnip Rain: her 30 dk'da 3 dk (+0.5 luck, gökyüzü leylak). Cat Party: her Cumartesi 1 sa (luck ×2 =
-- +1.0, özel kutu). Kutu Arabası: 5 dk'da bir stok yenilenir, oyuncu başına sınırlı. Saf modül.

local Events = {}

Events.EVENT_CAP = 2.0 -- Boxes.LUCK_CAPS.event ile aynı (EventsSpec kontrol eder)

export type Def = { id: string, period: number, offset: number, duration: number, luck: number, specialBox: string? }
-- Kimlikler altın liste. offset: dönemin başından kayma (sn). 1 Ocak 1970 Perşembe → Cumartesi = +2 gün.
Events.DEFS = {
	{ id = "catnip_rain", period = 1800, offset = 0, duration = 180, luck = 0.5 },
	{ id = "cat_party", period = 7 * 86400, offset = 2 * 86400 + 18 * 3600, duration = 3600, luck = 1.0, specialBox = "party" },
	-- S5.5 Şanslı Saat: her saat :15–:25 luck ×2 (+1.0); ekranda geri sayım (Events.nextStart).
	{ id = "lucky_hour", period = 3600, offset = 900, duration = 600, luck = 1.0 },
} :: { Def }

Events.CART_PERIOD = 300
Events.CART_OFFERS = 3
Events.CART_POOL = { "cozy", "fancy", "royal" }
Events.CART_SPECIAL = "cosmic" -- R3 açılımı (Progression "cart_special_stock")
Events.CART_DISCOUNT = 0.8 -- araba fiyatı = kutu fiyatı × 0.8

local BY_ID: { [string]: Def } = {}
for _, def in Events.DEFS do
	BY_ID[def.id] = def
end

export type Active = { id: string, luck: number, startedAt: number, endsAt: number, specialBox: string? }

local function startOf(def: Def, t: number): number
	return math.floor((t - def.offset) / def.period) * def.period + def.offset
end

-- t anında süren etkinlikler.
function Events.activeAt(t: number): { Active }
	local list = {}
	for _, def in Events.DEFS do
		local s = startOf(def, t)
		if t >= s and t < s + def.duration then
			table.insert(list, { id = def.id, luck = def.luck, startedAt = s, endsAt = s + def.duration, specialBox = def.specialBox })
		end
	end
	return list
end

-- Boxes LuckInput.event: süren etkinliklerin toplamı (tavan +2.0).
function Events.luckAt(t: number): number
	local total = 0
	for _, e in Events.activeAt(t) do
		total += e.luck
	end
	return math.min(total, Events.EVENT_CAP)
end

-- GameActions ctx.event biçimi (HUD sayacı için endsAt): en geç biten etkinlik.
function Events.contextAt(t: number): { id: string, luck: number, endsAt: number }?
	local active = Events.activeAt(t)
	if #active == 0 then
		return nil
	end
	local last = active[1]
	for _, e in active do
		if e.endsAt > last.endsAt then
			last = e
		end
	end
	return { id = last.id, luck = Events.luckAt(t), endsAt = last.endsAt }
end

-- Bir sonraki başlangıç (t sürerken bile gelecekteki ilk başlangıç).
function Events.nextStart(id: string, t: number): number?
	local def = BY_ID[id]
	if not def then
		return nil
	end
	local s = startOf(def, t)
	return if s > t then s else s + def.period
end

-- FNV-1a benzeri tam sayı karıştırma (tohum + dilim).
local function mix(a: number, b: number): number
	local h = 2166136261
	for _, v in { a % 4294967296, b % 4294967296 } do
		for shift = 0, 24, 8 do
			h = bit32.bxor(h, bit32.band(bit32.rshift(v, shift), 255))
			h = (h * 16777619) % 4294967296
		end
	end
	h = bit32.bxor(h, bit32.rshift(h, 15))
	h = (h * 2246822519) % 4294967296
	return bit32.bxor(h, bit32.rshift(h, 13))
end

export type Offer = { index: number, box: string, limit: number, discount: number }

-- Kutu Arabası stoğu: 5 dk'lık dilim + tohum (sunucu/oyun tohumu; tüm sunucularda aynı olması için
-- sabit bir oyun tohumu verilmeli). special: R3+ oyuncu için Cosmic teklifi. limit: oyuncu başına adet.
function Events.cartStock(t: number, seed: number, special: boolean?): { slot: number, endsAt: number, offers: { Offer } }
	local slot = math.floor(t / Events.CART_PERIOD)
	local offers = {}
	for i = 1, Events.CART_OFFERS do
		local h = mix(seed, slot * 8 + i)
		local box = Events.CART_POOL[h % #Events.CART_POOL + 1]
		table.insert(offers, { index = i, box = box, limit = 1 + (h // 7) % 3, discount = Events.CART_DISCOUNT })
	end
	if special then
		table.insert(offers, { index = Events.CART_OFFERS + 1, box = Events.CART_SPECIAL, limit = 1, discount = Events.CART_DISCOUNT })
	end
	return { slot = slot, endsAt = (slot + 1) * Events.CART_PERIOD, offers = offers }
end

-- Uzun dönem ortalama etkinlik luck'ı (rapor): zaman ağırlıklı ortalama çarpan (1 + luck).
function Events.averageMultiplier(): number
	local extra = 0
	for _, def in Events.DEFS do
		extra += def.luck * def.duration / def.period
	end
	return 1 + extra
end

return Events
