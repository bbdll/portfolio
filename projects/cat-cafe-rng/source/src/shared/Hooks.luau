--!strict
-- S5.5 Bağlılık döngüleri (kullanıcı 2026-09-27: "dopamin için ne varsa ekle"; docs/tasarim/Elmas.md §S5.5).
-- Kombo (art arda kutu → kısa süreli luck), sunucu duyurusu eşikleri, sunucu hedefi (saatlik ortak kutu
-- sayısı → herkese hediye), çevrimdışı sürpriz, kafe ziyareti hediyesi, vitrin, sezon petleri.
-- Şanslı Saat Events.DEFS'te (lucky_hour). Takas sonraki güncellemede (kullanıcı kararı). Hepsi mevcut tavanlar içinde; Robux'la
-- rastgele ödül ve beğeni/favori ödülü YOK. Saf modül: Roblox API'si ve require yok.

local Hooks = {}

-- Kombo: bir önceki açılıştan en fazla lure + COMBO_GRACE sn sonra açılan kutu seriyi sürdürür.
-- Luck bonusu Boxes "event" kategorisine eklenir (tavan +2.0 aynı).
Hooks.COMBO_GRACE = 5
Hooks.COMBO_STEP = 0.01
Hooks.COMBO_MAX = 0.2 -- 20 kutuluk seride dolar

export type Combo = { count: number, lastAt: number }

function Hooks.comboAfter(combo: Combo?, now: number, lure: number): Combo
	if combo and now - combo.lastAt <= lure + Hooks.COMBO_GRACE then
		return { count = combo.count + 1, lastAt = now }
	end
	return { count = 1, lastAt = now }
end

function Hooks.comboLuck(count: number): number
	return math.min(math.max(0, count - 1) * Hooks.COMBO_STEP, Hooks.COMBO_MAX)
end

-- Sunucu duyurusu: bu nadirlik ve üstü kediler, bu nadirlik ve üstü petler (herkes görür).
Hooks.ANNOUNCE_CAT_TIER = "Mythic"
Hooks.ANNOUNCE_PET_TIER = "Legendary"

-- Sunucu hedefi: sunucudaki herkesin bu saat açtığı kutu toplamı (sunucu sayar) → oyuncu başına bir kez.
Hooks.SERVER_GOALS = {
	{ boxes = 500, gift = { cozy = 1 } },
	{ boxes = 2000, gift = { fancy = 1 } },
	{ boxes = 5000, gift = { royal = 1 }, diamonds = 5 },
}

-- Çevrimdışı sürpriz: en az OFFLINE_MIN sn yokluktan sonra girişte küçük rastgele hediye.
Hooks.OFFLINE_MIN = 3600

function Hooks.offlineSurprise(seconds: number, roll: number): { boxes: { [string]: number }?, diamonds: number? }?
	if type(seconds) ~= "number" or seconds < Hooks.OFFLINE_MIN then
		return nil
	end
	if roll < 0.5 then
		return { boxes = { cozy = 1 } }
	elseif roll < 0.8 then
		return { boxes = { fancy = 1 } }
	end
	return { diamonds = 3 }
end

-- Kafe ziyareti: arkadaşın kafesini ziyaret (sunucu doğrular) → günde en fazla VISITS_PER_DAY hediye.
Hooks.VISITS_PER_DAY = 5
Hooks.VISIT_GIFT = { cozy = 1 }

Hooks.SHOWCASE_MAX = 3 -- vitrinde sergilenen kedi sayısı (kafe ziyaretinde öne çıkar)

-- Sezon petleri: 14 günlük dönemler sırayla döner; sezon süresince her Wish dışı kutuda 1/SEASON_ONE_IN.
-- Kimlikler Pets.SEASONAL'da (altın liste).
Hooks.SEASON_LENGTH = 14 * 86400
Hooks.SEASON_ONE_IN = 3000

-- t anındaki sezon: (sıra 1..n, bitiş zamanı).
function Hooks.seasonAt(t: number, count: number): (number, number)
	local k = math.floor(t / Hooks.SEASON_LENGTH)
	return (k % count) + 1, (k + 1) * Hooks.SEASON_LENGTH
end

return Hooks
