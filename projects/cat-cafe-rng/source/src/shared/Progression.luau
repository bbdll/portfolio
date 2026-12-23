--!strict
-- Uzun vadeli ilerleme (S1.7): "Kedi Sevgisi" seviyesi, 28 düğümlü yetenek ağacı, Cash yükseltmeleri,
-- rebirth. Çıktılar mevcut modüllerin girdileridir (Boxes LuckInput/lureTime/spots, Income Bonuses,
-- CatSize boy zarı, offline saatleri); tavanlar o modüllerde uygulanır, burada sadece toplanır.
-- Tasarım: docs/tasarim/Progression.md, denetim P1–P4: docs/DENETIM.md. Saf modül: Roblox API'si ve
-- require yok. Kimlikler altın listede (ProgressionSpec).

local Progression = {}

-- ── Seviye (P1, S1.7b) ──────────────────────────────────────────────────────────────────────────
-- Sıçramasız eğri: seviye başına XP adımı, aşağıdaki (seviye, adım) noktaları arasında log-doğrusal
-- enterpolasyonla bulunur; son noktadan sonra son parçanın oranıyla devam eder. Noktalar, oyuncu
-- modelinin XP eğrisinden (çapa zamanları L5 ~3 dk, L10 ~12 dk, L15 ~1 sa, L20 ~4–5 sa, L30 ~10–11 sa,
-- L40 ~24 sa) her parçanın ortalama adımı olarak kalibre edildi. Ardışık adım oranı ≤ MAX_STEP_RATIO.
Progression.STEP_POINTS = {
	{ level = 3, step = 78 },
	{ level = 8, step = 122 },
	{ level = 13, step = 375 },
	{ level = 18, step = 1061 },
	{ level = 25.5, step = 2710 },
	{ level = 35.5, step = 7000 },
}
Progression.MAX_STEP_RATIO = 1.6
Progression.MAX_SKILL_LEVEL = 40 -- 40 puan = ağacın tamamı
Progression.STAR_TREATS_AFTER_MAX = 250 -- 40'tan sonraki her seviye

Progression.XP = { box = 1, fuse = 5, serve = 2, new_species = 3, quest = 10, achievement = 25 }

-- n. seviyeye çıkmak için gereken XP adımı.
function Progression.levelStep(n: number): number
	local pts = Progression.STEP_POINTS
	if n <= pts[1].level then
		return pts[1].step
	end
	local last = pts[#pts]
	if n >= last.level then
		local before = pts[#pts - 1]
		local r = (last.step / before.step) ^ (1 / (last.level - before.level))
		return last.step * r ^ (n - last.level)
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if n >= a.level and n <= b.level then
			return a.step * (b.step / a.step) ^ ((n - a.level) / (b.level - a.level))
		end
	end
	return last.step
end

local CUMULATIVE: { number } = { [0] = 0 }

function Progression.xpForLevel(n: number): number
	n = math.max(0, math.floor(n))
	for k = #CUMULATIVE + 1, n do
		CUMULATIVE[k] = CUMULATIVE[k - 1] + Progression.levelStep(k)
	end
	return CUMULATIVE[n]
end

-- Ardışık adım oranı (test ve rapor için).
function Progression.stepRatio(n: number): number
	return (Progression.xpForLevel(n) - Progression.xpForLevel(n - 1)) / (Progression.xpForLevel(n - 1) - Progression.xpForLevel(n - 2))
end

function Progression.levelFor(xp: number): number
	if type(xp) ~= "number" or xp ~= xp or xp <= 0 then
		return 0
	end
	local level = 0
	-- Üstel arama + ikili arama (eğri monoton).
	local high = 1
	while Progression.xpForLevel(high) <= xp and high < 100000 do
		high *= 2
	end
	local low = 0
	while low < high do
		local mid = math.ceil((low + high) / 2)
		if Progression.xpForLevel(mid) <= xp then
			low = mid
		else
			high = mid - 1
		end
	end
	level = low
	return level
end

-- Seviye başına 1 yetenek puanı (40'ta ağaç tamam).
function Progression.skillPoints(level: number): number
	return math.clamp(math.floor(level), 0, Progression.MAX_SKILL_LEVEL)
end

-- fromLevel → toLevel atlayışında verilecek Star Treat (yalnızca 40'ın üstündeki seviyeler).
function Progression.levelUpStarTreats(fromLevel: number, toLevel: number): number
	local counted = math.max(0, toLevel - math.max(fromLevel, Progression.MAX_SKILL_LEVEL))
	return counted * Progression.STAR_TREATS_AFTER_MAX
end

-- ── Yetenek ağacı ───────────────────────────────────────────────────────────────────────────────
Progression.BRANCHES = { "luck", "wealth", "speed", "care" }

-- minLevel (S1.7b): Şans dalı seviye kapıları; ilk saatte luck skill olmasın.
export type Skill = { id: string, branch: string, order: number, cost: number, minLevel: number?, capstone: boolean?, effect: { [string]: number } }
-- order: dal içi sıra (1–6 düğüm, 7 kapstone). Bir düğüm için önceki sıradakiler alınmış olmalı.
Progression.SKILLS = {
	{ id = "lucky_paws_1", branch = "luck", order = 1, cost = 1, minLevel = 15, effect = { luckSkill = 0.10 } },
	{ id = "lucky_paws_2", branch = "luck", order = 2, cost = 1, minLevel = 20, effect = { luckSkill = 0.15 } },
	{ id = "lucky_paws_3", branch = "luck", order = 3, cost = 1, minLevel = 25, effect = { luckSkill = 0.25 } },
	{ id = "mutation_nose_1", branch = "luck", order = 4, cost = 1, minLevel = 18, effect = { mutationSource = 0.5 } },
	{ id = "mutation_nose_2", branch = "luck", order = 5, cost = 1, minLevel = 28, effect = { mutationSource = 0.5 } },
	{ id = "lucky_tenth", branch = "luck", order = 6, cost = 1, minLevel = 30, effect = { luckyEvery = 8 } },
	{ id = "four_leaf_whisker", branch = "luck", order = 7, cost = 4, capstone = true, effect = { luckSkill = 0.50 } },
	{ id = "purr_profits_1", branch = "wealth", order = 1, cost = 1, effect = { incomeSkill = 0.10 } },
	{ id = "purr_profits_2", branch = "wealth", order = 2, cost = 1, effect = { incomeSkill = 0.15 } },
	{ id = "purr_profits_3", branch = "wealth", order = 3, cost = 1, effect = { incomeSkill = 0.25 } },
	{ id = "cozy_nap_1", branch = "wealth", order = 4, cost = 1, effect = { offlineHours = 1 } },
	{ id = "cozy_nap_2", branch = "wealth", order = 5, cost = 1, effect = { offlineHours = 1 } },
	{ id = "index_scholar", branch = "wealth", order = 6, cost = 1, effect = { indexCap = 0.25 } },
	{ id = "golden_bowl", branch = "wealth", order = 7, cost = 4, capstone = true, effect = { incomeSkill = 0.50 } },
	{ id = "quick_lure_1", branch = "speed", order = 1, cost = 1, minLevel = 16, effect = { lureNodes = 1 } },
	{ id = "quick_lure_2", branch = "speed", order = 2, cost = 1, minLevel = 19, effect = { lureNodes = 1 } },
	{ id = "quick_lure_3", branch = "speed", order = 3, cost = 1, minLevel = 22, effect = { lureNodes = 1 } },
	{ id = "extra_box_spot", branch = "speed", order = 4, cost = 1, minLevel = 24, effect = { extraSpots = 1 } },
	{ id = "speedy_paws", branch = "speed", order = 5, cost = 1, effect = { walkSpeed = 0.15 } },
	{ id = "auto_tuner", branch = "speed", order = 6, cost = 1, effect = { autoBoxFaster = 0.25 } },
	{ id = "zoomies", branch = "speed", order = 7, cost = 4, capstone = true, effect = { zoomies = 1 } }, -- P2: yer değil, en hızlı cezbetme 1.5 sn
	{ id = "growth_treats_1", branch = "care", order = 1, cost = 1, effect = { sizeBoost = 1.25 } },
	{ id = "growth_treats_2", branch = "care", order = 2, cost = 1, effect = { sizeBoost = 1.5 } },
	{ id = "cozy_storage_1", branch = "care", order = 3, cost = 1, effect = { storage = 25 } },
	{ id = "cozy_storage_2", branch = "care", order = 4, cost = 1, effect = { storage = 25 } },
	{ id = "fuse_master", branch = "care", order = 5, cost = 1, effect = { fuseBonusChance = 0.10 } },
	-- ARASTIRMA Bakım dalında 5 düğüm sayıyordu; "4 × 6 + 4 = 28" için 6. düğüm (öneri): sevme ×1.2 → ×1.25.
	{ id = "cozy_corner", branch = "care", order = 6, cost = 1, effect = { petBonus = 0.05 } },
	{ id = "chonky_love", branch = "care", order = 7, cost = 4, capstone = true, effect = { slots = 4 } },
} :: { Skill }

local SKILL_BY_ID: { [string]: Skill } = {}
for _, skill in Progression.SKILLS do
	SKILL_BY_ID[skill.id] = skill
end

-- En büyüğü alınanlar (toplanmaz).
local MAX_EFFECTS = { luckyEvery = true, sizeBoost = true }

export type Effects = {
	luckSkill: number,
	incomeSkill: number,
	mutationSource: number,
	luckyEvery: number,
	offlineHours: number,
	indexCap: number,
	lureNodes: number,
	extraSpots: number,
	walkSpeed: number,
	autoBoxFaster: number,
	zoomies: boolean,
	sizeBoost: number,
	storage: number,
	fuseBonusChance: number,
	slots: number,
	petBonus: number,
	tipBonus: number, -- S5.2 Pati Ağacı müşteri kümesi (bahşiş; PawTree.MAX_TIP_BONUS)
}

function Progression.spent(nodes: { [string]: boolean }): number
	local total = 0
	for id in nodes do
		local skill = SKILL_BY_ID[id]
		if skill then
			total += skill.cost
		end
	end
	return total
end

-- points: seviyeden gelen toplam puan; level: oyuncu seviyesi (seviye kapıları; yoksa points).
function Progression.canLearn(nodes: { [string]: boolean }, id: string, points: number, level: number?): boolean
	local skill = SKILL_BY_ID[id]
	if not skill or nodes[id] then
		return false
	end
	if skill.minLevel and (level or points) < skill.minLevel then
		return false
	end
	if Progression.spent(nodes) + skill.cost > points then
		return false
	end
	for _, other in Progression.SKILLS do
		if other.branch == skill.branch and other.order < skill.order and not nodes[other.id] then
			return false
		end
	end
	return true
end

function Progression.learn(nodes: { [string]: boolean }, id: string, points: number, level: number?): { [string]: boolean }?
	if not Progression.canLearn(nodes, id, points, level) then
		return nil
	end
	local copy = table.clone(nodes)
	copy[id] = true
	return copy
end

-- Sıfırlama bedeli: o anki gelirin 10 dakikası; ilk sıfırlama ücretsiz.
function Progression.respecCost(incomePerSecond: number, respecCount: number): number
	if respecCount <= 0 then
		return 0
	end
	return math.floor(math.max(0, incomePerSecond) * 600)
end

function Progression.skillEffects(nodes: { [string]: boolean }): Effects
	local e: { [string]: any } = {
		luckSkill = 0, incomeSkill = 0, mutationSource = 1, luckyEvery = 10, offlineHours = 2, indexCap = 0.5,
		lureNodes = 0, extraSpots = 0, walkSpeed = 0, autoBoxFaster = 0, zoomies = false, sizeBoost = 1,
		storage = 0, fuseBonusChance = 0, slots = 0, petBonus = 0, tipBonus = 0,
	}
	for id in nodes do
		local skill = SKILL_BY_ID[id]
		if skill then
			for key, value in skill.effect do
				if key == "zoomies" then
					e.zoomies = true
				elseif key == "luckyEvery" then
					e.luckyEvery = math.min(e.luckyEvery, value)
				elseif MAX_EFFECTS[key] then
					e[key] = math.max(e[key], value)
				else
					e[key] += value
				end
			end
		end
	end
	return e :: any
end

-- Birleştirme sonucu seviyesi (fuse_master): %chance ile bir seviye fazla, L5'i aşmaz (cevap 3).
function Progression.fuseResultLevel(level: number, roll: number, chance: number): number
	local result = level + 1 + (if roll < chance then 1 else 0)
	return math.min(result, 5)
end

-- ── Cash yükseltmeleri (P2–P4) ──────────────────────────────────────────────────────────────────
-- Maliyet = taban × 1.15^seviye. İlk 3 yükseltme (lure 1, lure 2, yuva 1) ≤ 30 sn'lik başlangıç geliri.
-- costs: seviye başına bedel tablosu (varsa taban/çarpan yerine; S1.7c lure_speed).
export type Upgrade = { id: string, base: number, max: number, growth: number?, costs: { number }?, minLevel: number? }
Progression.UPGRADE_GROWTH = 1.15
Progression.UPGRADES = {
	-- S1.7c: seviye tablosu; 1–2 alındığı anda ≤ 30 sn gelir, 3 ~1.5–2 sa, 4 ~4 sa, 5 R1'den önce,
	-- 6 R1'den sonraki ilk saatlerde (EconomySim uzun koşu raporu). En üst seviye 2.0 sn.
	{ id = "lure_speed", base = 30, max = 6, costs = { 5000, 75000, 9000000, 45000000, 120000000, 800000000 } },
	{ id = "cat_slots", base = 25000, max = 7, growth = 3.3 }, -- 8 → 15, birer (kullanıcı 2026-09-30: en fazla 15 kedi)
	-- minLevel: erken şanslı kedi (Secret/Mythic) ilk saatte ikinci kutu yerini alıp kutu ve Legendary'i
	-- ikiye katlıyordu (ödüller açıkken 1 sa Legendary 2.97); seviye kapısı bunu ~2–3. saate iter.
	{ id = "box_spots", base = 60000000, max = 1, minLevel = 18 }, -- 1 → 2 (P2; extra_box_spot ile 3)
	{ id = "storage", base = 50000, max = 10, growth = 2.4 }, -- 50 → 130, sekizer (2026-09-30 zayıfladı)
} :: { Upgrade }
local UPGRADE_BY_ID: { [string]: Upgrade } = {}
for _, u in Progression.UPGRADES do
	UPGRADE_BY_ID[u.id] = u
end

-- level: şu anki seviye; dönen: bir sonraki seviyenin bedeli (en üstteyse nil).
-- Yükseltmenin seviye kapısı (yoksa 0).
function Progression.upgradeMinLevel(id: string): number
	local u = UPGRADE_BY_ID[id]
	return if u and u.minLevel then u.minLevel else 0
end

function Progression.upgradeCost(id: string, level: number): number?
	local u = UPGRADE_BY_ID[id]
	if not u or level >= u.max then
		return nil
	end
	if u.costs then
		return u.costs[level + 1]
	end
	return math.floor(u.base * (u.growth or Progression.UPGRADE_GROWTH) ^ level + 0.5)
end

Progression.BASE_SLOTS = 8
Progression.MAX_CAT_SLOTS = 15 -- kafe başına takılı kedi tavanı (kullanıcı 2026-09-30)

function Progression.catSlots(slotLevel: number, effects: Effects?): number
	local slots = Progression.BASE_SLOTS + math.clamp(math.floor(slotLevel), 0, 7) + (if effects then effects.slots else 0)
	return math.min(slots, Progression.MAX_CAT_SLOTS)
end

function Progression.storageSlots(storageLevel: number, effects: Effects?): number
	return 50 + 8 * math.clamp(math.floor(storageLevel), 0, 10) + (if effects then effects.storage else 0)
end

-- Kutu yeri: taban 1 + box_spots (0–1) + extra_box_spot (0–1); en fazla 3 (P2). Boxes.spots'a verilir.
function Progression.boxSpotLevel(spotUpgrade: number, effects: Effects?): number
	return math.clamp(math.floor(spotUpgrade), 0, 1) + (if effects then math.min(effects.extraSpots, 1) else 0)
end

-- ── Rebirth (cevap 2) ───────────────────────────────────────────────────────────────────────────
Progression.REBIRTH_FIRST_COST = 1.5e8 -- 2026-09-28 brainrot temposu: R1 ~3.5 sa (önce 5.5e8, ~6 sa)
Progression.REBIRTH_BASE = 5.5e8 -- R2 ve sonrası eski eğride: BASE × GROWTH^n (geç oyun, T7–T10 süreleri korunur)
Progression.REBIRTH_GROWTH = 30 -- kalibre: R2 R1'den +3–5 sa (S5 hızlanmasıyla 15 → +1.9 sa kalmıştı)
Progression.REBIRTH_INCOME = 0.10 -- Income.rebirthBonus ile aynı
Progression.REBIRTH_LUCK = 0.05 -- Boxes rebirth kategorisi (tavan +0.5)

-- count: şimdiye kadarki rebirth sayısı; dönen: bir sonrakinin bedeli.
function Progression.rebirthCost(count: number): number
	local n = math.max(0, math.floor(count))
	if n == 0 then
		return Progression.REBIRTH_FIRST_COST
	end
	return Progression.REBIRTH_BASE * Progression.REBIRTH_GROWTH ^ n
end

function Progression.canRebirth(cash: number, count: number): boolean
	return type(cash) == "number" and cash >= Progression.rebirthCost(count)
end

-- Kimlikler sabit. R3 = Kutu Arabası özel stoğu (P2: kutu yeri değil).
Progression.REBIRTH_UNLOCKS = {
	{ id = "cosmic_box", rebirth = 1 },
	{ id = "auto_box", rebirth = 2 },
	{ id = "cart_special_stock", rebirth = 3 },
	{ id = "cafe_theme", rebirth = 5 },
}

function Progression.unlocks(count: number): { [string]: boolean }
	local result = {}
	for _, u in Progression.REBIRTH_UNLOCKS do
		result[u.id] = count >= u.rebirth
	end
	return result
end

-- Rebirth'ün gelir ve luck katkısı (Income.Bonuses.rebirth, Boxes.LuckInput.rebirth).
function Progression.rebirthBonuses(count: number): { income: number, luck: number }
	local n = math.max(0, math.floor(count))
	return { income = n * Progression.REBIRTH_INCOME, luck = n * Progression.REBIRTH_LUCK }
end

export type RebirthState = { cash: number, rebirths: number, upgrades: { [string]: number } }

-- Sıfırlanan: Cash ve Cash yükseltmeleri. Kalan (bu tabloda yok): kediler, Index, yetenekler, seviye, görevler.
function Progression.rebirth(state: RebirthState): RebirthState?
	if not Progression.canRebirth(state.cash, state.rebirths) then
		return nil
	end
	return { cash = 0, rebirths = state.rebirths + 1, upgrades = {} }
end

return Progression
