--!strict
-- Yeni oyuncu dopamin döngüsü (S1.6): bir kerelik açık başlangıç garantileri, "Yeni Kedi Sever"
-- başlangıç şansı, kayda değer olay sınıflaması ve basit seviye eğrisi (S1.7'de gerçek seviye gelir).
-- Kurallar: docs/ARASTIRMA.md "Yeni Oyuncu Dopamin Döngüsü"; tasarım docs/tasarim/Onboarding.md.
-- Garantiler Boxes.open'a options olarak girer (exactTier/minTier; gösterilen = gerçek oran için
-- Boxes.chances de aynı options'ı alır). Saf modül: Roblox API'si ve require yok.

local Onboarding = {}

Onboarding.BEGINNER_SECONDS = 1800 -- 30 dk: ×2 → ×1 doğrusal
Onboarding.BEGINNER_START = 2

-- Basamak sırası (CatCatalog.TIERS ile aynı; OnboardingSpec kontrol eder).
Onboarding.TIER_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Unique" }
local RANK: { [string]: number } = {}
for i, id in Onboarding.TIER_ORDER do
	RANK[id] = i
end

-- Kimlikler sabit (altın liste). box: kaçıncı kutu (1 = ücretsiz başlangıç kutusu).
-- consumable: bu kutudan önce doğal olarak o basamak+ çıkarsa garanti tüketilir.
export type Guarantee = { id: string, box: number, exactTier: string?, minTier: string?, sameCat: boolean?, consumable: boolean? }
Onboarding.GUARANTEES = {
	{ id = "first_uncommon", box = 1, exactTier = "Uncommon" },
	{ id = "second_same_cat", box = 2, sameCat = true },
	{ id = "third_same_cat", box = 3, sameCat = true }, -- 3 aynı kedi: ilk Fuse burada
	{ id = "fifth_rare", box = 5, minTier = "Rare", consumable = true },
	{ id = "epic_by_40", box = 40, minTier = "Epic", consumable = true },
	-- kullanıcı 2026-09-27: "oyunun başlarına Legendary ekle" → 10. kutu (~30. sn; doğal Legendary erken gelirse tüketilir)
	{ id = "legendary_by_10", box = 10, minTier = "Legendary", consumable = true },
} :: { Guarantee }

-- Kayda değer olaylar (altın liste).
Onboarding.NOTABLE_EVENTS = { "new_species", "rarity_record", "first_fuse", "level_up", "quest_complete", "tip", "first_upgrade", "badge" }
Onboarding.NOTABLE_TIP_LIMIT = 3 -- yalnızca ilk 3 bahşiş

-- Basit seviye eğrisi (denetim S1.6 cevabı 3): n. seviye için toplam 10 × n^1.5 XP.
Onboarding.XP = { box = 1, fuse = 5, serve = 2, new_species = 3 }

export type State = {
	boxes: number, -- açılan kutu sayısı (başlangıç kutusu dahil)
	consumed: { [string]: boolean },
	firstCatId: string?,
	firstTier: string?,
	bestRank: number,
}

function Onboarding.newState(): State
	return { boxes = 0, consumed = {}, firstCatId = nil, firstTier = nil, bestRank = 0 }
end

-- Bir sonraki (boxes + 1.) kutuya uygulanacak garanti; yoksa nil.
local function guaranteeFor(state: State, box: number): Guarantee?
	for _, g in Onboarding.GUARANTEES do
		if g.box == box and not state.consumed[g.id] then
			if g.sameCat and state.firstCatId == nil then
				return nil
			end
			return g
		end
	end
	return nil
end

-- Boxes.open options'ı + zorunlu kedi kimliği (aynı kedi garantisinde).
function Onboarding.boxOptions(state: State): { exactTier: string?, minTier: string?, forceCatId: string?, guarantee: string? }
	local g = guaranteeFor(state, state.boxes + 1)
	if not g then
		return {}
	end
	if g.sameCat then
		return { exactTier = state.firstTier, forceCatId = state.firstCatId, guarantee = g.id }
	end
	return { exactTier = g.exactTier, minTier = g.minTier, guarantee = g.id }
end

-- Arayüz ("Next box: guaranteed Rare!"): henüz uygulanmamış ilk garanti ve kaç kutu kaldığı.
function Onboarding.nextGuarantee(state: State): { id: string, box: number, boxesLeft: number, minTier: string?, exactTier: string? }?
	for _, g in Onboarding.GUARANTEES do
		if g.box > state.boxes and not state.consumed[g.id] then
			return { id = g.id, box = g.box, boxesLeft = g.box - state.boxes, minTier = g.minTier, exactTier = g.exactTier }
		end
	end
	return nil
end

-- Açılıştan sonra: sayaç, ilk kedi, doğal çıkışla tüketim, uygulanan garantinin tüketimi.
function Onboarding.afterOpen(state: State, tier: string, catId: string): State
	local copy = table.clone(state)
	copy.consumed = table.clone(state.consumed)
	copy.boxes += 1
	local rank = RANK[tier] or 0
	if copy.boxes == 1 then
		copy.firstCatId, copy.firstTier = catId, tier
	end
	for _, g in Onboarding.GUARANTEES do
		if not copy.consumed[g.id] then
			if g.box == copy.boxes then
				copy.consumed[g.id] = true -- uygulandı
			elseif g.consumable and g.box > copy.boxes and g.minTier and rank >= RANK[g.minTier] then
				copy.consumed[g.id] = true -- doğal olarak erken çıktı
			end
		end
	end
	copy.bestRank = math.max(copy.bestRank, rank)
	return copy
end

-- S5.4 ilk saatler ritmi (kullanıcı 2026-09-27: "ilk 3–6 saatte daha fazla kazansın, şanslı hissetsin,
-- oradan ivmelensin"): ilk RHYTHM_UNTIL sn oynamada her RHYTHM_EVERY. kutu en az Rare, her RHYTHM_EPIC_EVERY.
-- kutu en az Epic (simülasyon: 2–3. saatte Cozy'den art arda Common/Uncommon, 2 dk'ya varan boşluklar).
-- Kutu sayacı onboarding.boxes; yeni kayıt alanı yok.
Onboarding.RHYTHM_UNTIL = 6 * 3600
Onboarding.RHYTHM_EVERY = 12
Onboarding.RHYTHM_TIER = "Rare"
Onboarding.RHYTHM_EPIC_EVERY = 60
-- Şanslı Pati anları: oynama bu süreye ulaşınca açılan ilk kutu en az Legendary. Bir kez;
-- kimlik onboarding.consumed'a yazılır. 1. saat Legendary hedefi değişmesin diye 2. saatten başlar.
Onboarding.LUCKY_MOMENTS = {
	{ id = "lucky_2h", at = 2 * 3600 },
	{ id = "lucky_4h", at = 4 * 3600 },
	{ id = "lucky_6h", at = 6 * 3600 },
}
Onboarding.LUCKY_TIER = "Legendary"

-- Bir sonraki (boxes + 1.) kutu ritim kutusu mu? Dönüş: en az basamak ya da nil.
function Onboarding.rhythmTier(boxes: number, playSeconds: number): string?
	if type(boxes) ~= "number" or type(playSeconds) ~= "number" or playSeconds >= Onboarding.RHYTHM_UNTIL then
		return nil
	end
	local n = boxes + 1
	if n % Onboarding.RHYTHM_EPIC_EVERY == 0 then
		return "Epic"
	end
	return if n % Onboarding.RHYTHM_EVERY == 0 then Onboarding.RHYTHM_TIER else nil
end

-- Sırası gelmiş, kullanılmamış Şanslı Pati anı (kimlik) ya da nil.
function Onboarding.luckyMoment(consumed: { [string]: boolean }, playSeconds: number): string?
	if type(playSeconds) ~= "number" then
		return nil
	end
	for _, m in Onboarding.LUCKY_MOMENTS do
		if playSeconds >= m.at and not consumed[m.id] then
			return m.id
		end
	end
	return nil
end

-- "Yeni Kedi Sever": oynama süresine göre ×2 → ×1 (Boxes LuckInput.beginner).
function Onboarding.beginnerLuck(playSeconds: number): number
	local s = if type(playSeconds) == "number" and playSeconds == playSeconds then math.max(0, playSeconds) else Onboarding.BEGINNER_SECONDS
	return 1 + (Onboarding.BEGINNER_START - 1) * math.max(0, 1 - s / Onboarding.BEGINNER_SECONDS)
end

function Onboarding.beginnerRemaining(playSeconds: number): number
	return math.max(0, Onboarding.BEGINNER_SECONDS - math.max(0, playSeconds))
end

-- count: bu olayın oyuncuda kaçıncı kez olduğu (bu dahil).
function Onboarding.isNotable(eventId: string, count: number): boolean
	if eventId == "tip" then
		return count <= Onboarding.NOTABLE_TIP_LIMIT
	elseif eventId == "first_fuse" or eventId == "first_upgrade" then
		return count == 1
	end
	return table.find(Onboarding.NOTABLE_EVENTS, eventId) ~= nil
end

function Onboarding.xpForLevel(level: number): number
	return 10 * math.max(0, level) ^ 1.5
end

function Onboarding.levelFor(xp: number): number
	local level = math.floor((math.max(0, xp) / 10) ^ (2 / 3))
	-- kayan nokta düzeltmesi: eşik tam üstündeyse bir yukarı, altındaysa bir aşağı
	if Onboarding.xpForLevel(level + 1) <= xp then
		level += 1
	elseif level > 0 and Onboarding.xpForLevel(level) > xp then
		level -= 1
	end
	return level
end

return Onboarding
