--!strict
-- S2.3 Kedi bakımı ve dostluk (SELAM S2.3; Windows araştırması A4). Kedilerin üstünde ara sıra istek
-- balonu çıkar (mama, fırçalama, oyuncak). Zorunlu değil: yapılmazsa ceza yok, balon sessizce kaybolur.
-- Deterministik: kedi uid'si + gerçek zaman penceresi (hash); sunucu doğrulaması requestAt/activeAt.
-- Yerine getirilen istek dostluk XP'si verir; seviye 0–10 → Income.friendshipBonus (%2/seviye, o kedi).
-- Saf modül: Roblox API'si ve require yok.

local CatCare = {}

CatCare.KINDS = { "food", "brush", "toy" } -- altın liste (sadece sona eklenir)
CatCare.WINDOW = 300 -- sn: her kedi için pencere başına en fazla bir istek
CatCare.CHANCE = 0.3 -- pencerede istek olasılığı
CatCare.DURATION = 60 -- balonun görünme süresi (sn)
CatCare.MAX_PER_CAFE = 3 -- kafede aynı anda en fazla 3 balon
CatCare.XP_PER_CARE = 10
CatCare.XP_PER_PET = 2 -- sevme (30 sn'de bir) de az miktar dostluk verir
-- Seviye n için gereken toplam XP (1..10). 10. seviye ~55 bakım.
CatCare.LEVEL_XP = { 10, 30, 60, 100, 150, 210, 280, 360, 450, 550 }
CatCare.MAX_LEVEL = 10

export type Request = { uid: string, kind: string, t0: number, t1: number, window: number }

-- FNV-1a (32 bit) + pencere karıştırma; trigonometri ve os.time yok.
local function hash(text: string, n: number): number
	local h = 2166136261
	for i = 1, #text do
		h = bit32.bxor(h, string.byte(text, i))
		h = (h * 16777619) % 4294967296
	end
	h = bit32.bxor(h, n % 4294967296)
	h = (h * 16777619) % 4294967296
	h = bit32.bxor(h, bit32.rshift(h, 15))
	h = (h * 2246822519) % 4294967296
	h = bit32.bxor(h, bit32.rshift(h, 13))
	return h
end

-- Bir kedinin pencere içindeki isteği (varsa). Kafe tavanı uygulanmaz (activeAt uygular).
function CatCare.requestIn(uid: string, window: number): Request?
	local h = hash(uid, window)
	if (h % 10000) / 10000 >= CatCare.CHANCE then
		return nil
	end
	local kind = CatCare.KINDS[(h // 10000) % #CatCare.KINDS + 1]
	local offset = (h // 30000) % (CatCare.WINDOW - CatCare.DURATION)
	local t0 = window * CatCare.WINDOW + offset
	return { uid = uid, kind = kind, t0 = t0, t1 = t0 + CatCare.DURATION, window = window }
end

-- t anında o kedinin açık isteği (tavansız).
function CatCare.requestAt(uid: string, t: number): Request?
	local r = CatCare.requestIn(uid, math.floor(t / CatCare.WINDOW))
	if r and t >= r.t0 and t < r.t1 then
		return r
	end
	return nil
end

-- Kafede t anında görünen balonlar (en fazla MAX_PER_CAFE): önce başlayan, eşitlikte uid sırası.
-- uids: kafedeki kedilerin uid'leri. Tavan, t anında başlamış tüm istekler üzerinden deterministik.
function CatCare.activeAt(uids: { string }, t: number): { Request }
	local open = {}
	for _, uid in uids do
		local r = CatCare.requestAt(uid, t)
		if r then
			table.insert(open, r)
		end
	end
	table.sort(open, function(a, b)
		if a.t0 ~= b.t0 then
			return a.t0 < b.t0
		end
		return a.uid < b.uid
	end)
	while #open > CatCare.MAX_PER_CAFE do
		table.remove(open)
	end
	return open
end

-- Dostluk seviyesi (0–10).
function CatCare.level(xp: number): number
	if type(xp) ~= "number" or xp ~= xp then
		return 0
	end
	local level = 0
	for i, need in CatCare.LEVEL_XP do
		if xp >= need then
			level = i
		end
	end
	return level
end

-- Sonraki seviyeye oran (arayüz çubuğu); tavanda 1.
function CatCare.progress(xp: number): number
	local level = CatCare.level(xp)
	if level >= CatCare.MAX_LEVEL then
		return 1
	end
	local low = if level > 0 then CatCare.LEVEL_XP[level] else 0
	local high = CatCare.LEVEL_XP[level + 1]
	return math.clamp((xp - low) / (high - low), 0, 1)
end

return CatCare
