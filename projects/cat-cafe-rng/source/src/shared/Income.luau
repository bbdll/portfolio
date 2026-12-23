--!strict
-- TEK GELİR FONKSİYONU: oyundaki bütün Cash/s hesapları buradan geçer (DENETIM şart 3).
--   kediGeliri = taban × birleştirme(L) × mutasyon × boy × (1 + B_kedi) × sevme, en fazla taban × 10 000
--   B_kedi = min(Index + yetenek + rebirth + dekor + arkadaş + kedi dostluğu, 3.0)
-- Bahşiş ayrı bir akış: CafeCustomers.tip, pasif geliri (Income.passive) girdi olarak alır.
-- Tasarım: docs/tasarim/Income.md, denetim G1–G3: docs/DENETIM.md. Saf modül: Roblox API'si ve
-- require yok; katalog tabanı ve boy çağırandan gelir.

local Income = {}

Income.MAX_BONUS = 3.0 -- ek bonus toplamı tavanı (+%300)
Income.MAX_MULTIPLIER = 10000 -- kediGeliri ≤ taban × bu (sevme dahil, en son uygulanır)
Income.PET_MULTIPLIER = 1.2
Income.MAX_PET_BONUS = 0.05 -- cozy_corner düğümü: sevme ×1.2 → ×1.25 (S1.7b)
Income.PET_SECONDS = 30
Income.MAX_PASS_BONUS = 0.1 -- Passes.MAX_INCOME_BONUS (Starter peti); B tavanının dışında, toplama eklenir
Income.MAX_ACCESSORY_BONUS = 1.0 -- S5.3 aksesuar katmanı (Accessories.MAX_CAT_BONUS): kedi geliri × (1 + bonus)
Income.MAX_FUSE_LEVEL = 5
Income.FUSE_BASE = 3.5 -- G3: 3.5^(L−1), L5'te ×150
Income.MIN_SIZE = 0.8 -- CatSize.MIN/MAX ile aynı (require yok)
Income.MAX_SIZE = 1.6
Income.FRIENDSHIP_PER_LEVEL = 0.02 -- G1: kedi dostluğu, seviye 0–10, sadece o kediye
Income.MAX_FRIENDSHIP = 10
Income.FRIEND_BONUS = 0.10 -- G1: sunucudaki Roblox arkadaşı başına
Income.MAX_FRIENDS_BONUS = 0.30
Income.MAX_DECOR_BONUS = 0.60
Income.MAX_INDEX_BONUS = 0.50
Income.REBIRTH_BONUS = 0.10
Income.OFFLINE_RATE = 0.5
Income.OFFLINE_HOURS = 2 -- yetenekle en fazla 4
Income.MAX_OFFLINE_HOURS = 4

-- Kimlikler sabit (IncomeSpec altın liste): silinmez, yeniden adlandırılmaz, sadece sona eklenir.
Income.MUTATIONS = {
	{ id = "none", multiplier = 1 },
	{ id = "golden", multiplier = 2 },
	{ id = "rainbow", multiplier = 5 },
	{ id = "galaxy", multiplier = 10 },
}
local MUTATION: { [string]: number } = {}
for _, m in Income.MUTATIONS do
	MUTATION[m.id] = m.multiplier
end

export type CatIncomeInput = {
	base: number, -- katalog geliri (1. seviye, mutasyonsuz)
	fuseLevel: number?, -- 1–5 (yoksa 1)
	mutation: string?, -- Income.MUTATIONS kimliği (yoksa "none")
	size: number?, -- 0.8–1.6 (yoksa 1)
	friendship: number?, -- 0–10 (yoksa 0)
	petted: boolean?, -- son PET_SECONDS içinde sevildi mi (başkası sevdiyse de)
	accessory: number?, -- S5.3 giydiği aksesuarların gelir bonusu (ayrı katman, tavanlı)
}
-- Ortak bonuslar kesir olarak (0.25 = +%25). Yardımcılar aşağıda.
export type Bonuses = {
	index: number?,
	skill: number?,
	rebirth: number?,
	decor: number?,
	friends: number?,
	petBonus: number?, -- sevme çarpanına eklenir (en fazla +0.05)
	pass: number?, -- gamepass gelir bonusu (Starter +0.10): B tavanının dışında, toplama eklenir (2× Cash IncomeTick'te son çarpan)
}

-- Sonlu, negatif olmayan sayı; değilse 0 (NaN, sonsuz, yanlış tür bozuk kayıttan gelebilir).
local function safe(value: any): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return value
end

function Income.fuseMultiplier(level: number?): number
	local l = math.clamp(math.floor(safe(level or 1)), 1, Income.MAX_FUSE_LEVEL)
	return Income.FUSE_BASE ^ (l - 1)
end

function Income.mutationMultiplier(id: string?): number
	return MUTATION[id or "none"] or 1
end

function Income.friendBonus(friendCount: number): number
	return math.min(math.floor(safe(friendCount)) * Income.FRIEND_BONUS, Income.MAX_FRIENDS_BONUS)
end

-- cap: index_scholar düğümüyle 0.75 (S1.7); varsayılan 0.5.
function Income.indexBonus(owned: number, total: number, cap: number?): number
	if safe(total) <= 0 then
		return 0
	end
	return math.clamp(safe(cap or Income.MAX_INDEX_BONUS), 0, 0.75) * math.clamp(safe(owned) / total, 0, 1)
end

function Income.rebirthBonus(count: number): number
	return math.floor(safe(count)) * Income.REBIRTH_BONUS
end

function Income.friendshipBonus(level: number?): number
	return math.clamp(math.floor(safe(level or 0)), 0, Income.MAX_FRIENDSHIP) * Income.FRIENDSHIP_PER_LEVEL
end

-- B_kedi: ortak bonuslar + kedi dostluğu, tavan 3.0. Dekor ve arkadaş kendi tavanlarıyla girer.
function Income.bonusSum(b: Bonuses, friendshipLevel: number?): number
	local total = safe(b.index)
		+ safe(b.skill)
		+ safe(b.rebirth)
		+ math.min(safe(b.decor), Income.MAX_DECOR_BONUS)
		+ math.min(safe(b.friends), Income.MAX_FRIENDS_BONUS)
		+ Income.friendshipBonus(friendshipLevel)
	return math.min(total, Income.MAX_BONUS)
end

-- Tek kedinin Cash/s geliri (kesirli). Geçersiz tabanda 0.
function Income.catIncome(cat: CatIncomeInput, b: Bonuses): number
	local base = safe(cat.base)
	if base <= 0 then
		return 0
	end
	local size = math.clamp(if cat.size ~= nil then safe(cat.size) else 1, Income.MIN_SIZE, Income.MAX_SIZE)
	local value = base
		* Income.fuseMultiplier(cat.fuseLevel)
		* Income.mutationMultiplier(cat.mutation)
		* size
		* (1 + Income.bonusSum(b, cat.friendship) + math.min(safe(b.pass), Income.MAX_PASS_BONUS))
		* (1 + math.min(safe(cat.accessory), Income.MAX_ACCESSORY_BONUS))
		* (if cat.petted then Income.PET_MULTIPLIER + math.min(safe(b.petBonus), Income.MAX_PET_BONUS) else 1)
	return math.min(value, base * Income.MAX_MULTIPLIER)
end

-- Kafenin toplam pasif geliri (Cash/s).
function Income.passive(cats: { CatIncomeInput }, b: Bonuses): number
	local total = 0
	for _, cat in cats do
		total += Income.catIncome(cat, b)
	end
	return total
end

-- Tam sayı ödeme: rate × dt + önceki kesir; kesir bir sonraki ödemeye taşınır (kayıp yok).
-- Dönüş: (ödenecek tam sayı, yeni kesir ∈ [0, 1)). Bakiyeye Economy.add ile eklenir.
-- B1: rate × dt ≥ 2^53 ise kesir anlamsız; doğrudan ödenir, kesir 0 (double hassasiyeti).
Income.EXACT_LIMIT = 2 ^ 53
function Income.payout(rate: number, dt: number, carry: number?): (number, number)
	local raw = safe(rate) * safe(dt)
	if raw >= Income.EXACT_LIMIT then
		return math.min(raw, 1e300), 0 -- Economy.MAX_MONEY
	end
	local exact = raw + math.clamp(safe(carry or 0), 0, 1)
	local amount = math.floor(exact)
	return amount, exact - amount
end

-- Çevrimdışı kazanç: gelirin %50'si, en fazla hoursCap saat (varsayılan 2, yetenekle 4).
function Income.offline(rate: number, seconds: number, hoursCap: number?): number
	local hours = math.clamp(safe(hoursCap or Income.OFFLINE_HOURS), 0, Income.MAX_OFFLINE_HOURS)
	local counted = math.min(safe(seconds), hours * 3600)
	return math.floor(safe(rate) * counted * Income.OFFLINE_RATE)
end

return Income
