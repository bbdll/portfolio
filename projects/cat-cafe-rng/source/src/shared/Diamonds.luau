--!strict
-- S5.1 Elmas: Pati Ağacı ve aksesuarların para birimi (docs/tasarim/Elmas.md). Cash ya da Robux'la
-- SATILMAZ. Kaynaklar: Index'te yeni tür (nadirliğe göre), her rebirth, seviye atlamaları ve Index
-- kilometre taşları (S5.4) ve günlük giriş ödülü. Saf modül: Roblox API'si ve require yok.

local Diamonds = {}

Diamonds.MAX = 2 ^ 53 - 1
-- Yeni tür başına elmas (nadirlik kimliği → elmas). Rare ve altı 0: ilk saatte ~185 tür açılıyor
-- (simülasyon), tür başına 1 elmas ilk saati ~10 katına çıkarırdı; onlar kilometre taşlarından gelir.
-- Kalibrasyon (EconomySim): ilk elmas ≤ 2 dk, 1. saat ~25–40, R1 ~120, 1. hafta ~400.
Diamonds.SPECIES = {
	Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 1,
	Mythic = 3, Secret = 6, Divine = 12, Celestial = 20, Unique = 40,
}
-- S5.6: 1. hafta 617 → ~400 (Mac ölçümü; ağaç 40 sa'de bitiyordu): geç türler ve 30. seviye sonrası seyrek.
Diamonds.REBIRTH_BASE = 10
Diamonds.REBIRTH_STEP = 2
Diamonds.LEVEL_EVERY = 1 -- her seviyede elmas hediyesi (S5.4); LEVEL_SLOW_FROM sonrası her 3 seviyede bir
Diamonds.LEVEL_SLOW_FROM = 30
Diamonds.LEVEL_SLOW_EVERY = 3
Diamonds.LEVEL_GIFT = 1
Diamonds.INDEX_EVERY = 25 -- Index'te her 25 türde bir kilometre taşı (S5.4)
Diamonds.INDEX_GIFT = 2
-- Kaynak kimlikleri (olay alanı `source`; altın liste, sadece sona eklenir).
Diamonds.SOURCES = { "species", "rebirth", "level", "index", "legacy", "spend", "refund", "daily", "surprise", "server", "playtime" }

function Diamonds.forSpecies(tier: string): number
	return Diamonds.SPECIES[tier] or 0
end

-- count: yeni rebirth sayısı (1. rebirth → 12).
function Diamonds.forRebirth(count: number): number
	return Diamonds.REBIRTH_BASE + Diamonds.REBIRTH_STEP * math.max(0, math.floor(count))
end

-- fromLevel → toLevel atlayışında seviye hediyeleri.
function Diamonds.forLevels(fromLevel: number, toLevel: number): number
	local total = 0
	for level = math.max(0, math.floor(fromLevel)) + 1, math.floor(toLevel) do
		if level <= Diamonds.LEVEL_SLOW_FROM then
			total += if level % Diamonds.LEVEL_EVERY == 0 then Diamonds.LEVEL_GIFT else 0
		elseif level % Diamonds.LEVEL_SLOW_EVERY == 0 then
			total += Diamonds.LEVEL_GIFT
		end
	end
	return total
end

-- Index sayısı before → after geçişinde kilometre taşı hediyeleri.
function Diamonds.forIndex(before: number, after: number): number
	local n = math.floor(after / Diamonds.INDEX_EVERY) - math.floor(math.max(0, before) / Diamonds.INDEX_EVERY)
	return math.max(0, n) * Diamonds.INDEX_GIFT
end

-- Güvenli ekleme: tam sayı, 0..MAX.
function Diamonds.add(current: number, delta: number): number
	local value = math.floor((if type(current) == "number" and current == current then current else 0) + delta)
	return math.clamp(value, 0, Diamonds.MAX)
end

return Diamonds
