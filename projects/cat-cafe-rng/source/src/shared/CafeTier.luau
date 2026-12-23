--!strict
-- S2.5 Kafe basamakları: nadirlik merdiveni gibi 10 basamak (SELAM S2.5, taslak arayuz-harita-v2 §2b).
-- Cash ile alınır, rebirth'te korunur; her basamak bir sonrakinin ön şartı, T7+ ayrıca rebirth ve
-- Index şartı. Basamak sabit gelir çarpanı vermez (B ≤ 3.0 korunur): etkisi koltuk, müşteri türü,
-- menü, VIP (CafeCustomers geçmişindeki tier) ve dekor kilitleri (Decor.canBuy) üzerinden.
-- Bedeller simülasyonla kalibre (EconomySimSpec "S2.5 kafe basamakları"): hedef süreler T2 ≤ 5 dk,
-- T3 ~20 dk, T4 ~1 sa, T5 ~2 sa, T6 ~5 sa (2026-09-28 brainrot temposu; önce 2.5 ve 7), T7 ~20 sa,
-- T8 ~40 sa, T9 ~80 sa, T10 100 sa ötesi.
-- Birleştirici modül (S3): CafeCustomers'ı require eder. Roblox API'si yok.

local CafeCustomers = require("./CafeCustomers")

local CafeTier = {}

export type Tier = { id: string, rarity: string, cost: number, rebirths: number?, index: number? }

-- Kimlikler altın liste (silinmez, yeniden adlandırılmaz, sadece sona eklenir). cost: bu basamağa
-- çıkış bedeli. Görünen adlar Strings'te (cafe_tier_<id>).
CafeTier.TIERS = {
	{ id = "corner", rarity = "Common", cost = 0 },
	{ id = "cozy", rarity = "Uncommon", cost = 1.5e4 },
	{ id = "garden", rarity = "Rare", cost = 5e5 },
	{ id = "lavender", rarity = "Epic", cost = 4e6 },
	{ id = "golden", rarity = "Legendary", cost = 2e7 },
	{ id = "sakura", rarity = "Mythic", cost = 3e8 },
	{ id = "moonlit", rarity = "Secret", cost = 2e11, rebirths = 2, index = 250 },
	{ id = "porcelain", rarity = "Divine", cost = 2e12, rebirths = 3, index = 280 },
	{ id = "aurora", rarity = "Celestial", cost = 1.2e13, rebirths = 4, index = 295 },
	{ id = "pawsocks_dream", rarity = "Unique", cost = 1e14, rebirths = 5, index = 300 },
} :: { Tier }
CafeTier.MAX = #CafeTier.TIERS

local function clampTier(tier: number): number
	if type(tier) ~= "number" or tier ~= tier then
		return 1
	end
	return math.clamp(math.floor(tier), 1, CafeTier.MAX)
end

function CafeTier.get(tier: number): Tier
	return CafeTier.TIERS[clampTier(tier)]
end

-- tier basamağına çıkış bedeli (1 → 0).
function CafeTier.cost(tier: number): number
	return CafeTier.get(tier).cost
end

-- Bir üst basamak alınabilir mi? reason: "max_tier" | "locked_rebirth" | "locked_index" | "not_enough_cash".
function CafeTier.canUpgrade(cash: number, tier: number, rebirths: number?, indexCount: number?): (boolean, string?)
	local current = clampTier(tier)
	if current >= CafeTier.MAX then
		return false, "max_tier"
	end
	local next = CafeTier.TIERS[current + 1]
	if next.rebirths and (rebirths or 0) < next.rebirths then
		return false, "locked_rebirth"
	end
	if next.index and (indexCount or 0) < next.index then
		return false, "locked_index"
	end
	if type(cash) ~= "number" or cash < next.cost then
		return false, "not_enough_cash"
	end
	return true, nil
end

-- Basamakta gelen müşteri türleri (CafeCustomers.SPECIES kimlikleri).
function CafeTier.species(tier: number): { string }
	return CafeCustomers.speciesForTier(clampTier(tier))
end

-- Bu basamakla yeni açılan türler (arayüz: "New customers").
function CafeTier.newSpecies(tier: number): { string }
	local t = clampTier(tier)
	local list = {}
	for _, s in CafeCustomers.SPECIES do
		if s.tier == t then
			table.insert(list, s.id)
		end
	end
	return list
end

function CafeTier.seats(tier: number): number
	return CafeCustomers.tierSeats(clampTier(tier))
end

function CafeTier.menu(tier: number): { string }
	return CafeCustomers.menu(clampTier(tier))
end

return CafeTier
