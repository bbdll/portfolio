--!strict
-- S4.5 Koleksiyon kilometre taşları: bir nadirlik basamağının tüm kedileri Index'e girince kalıcı
-- gelir bonusu (IncomeTick'te Index bonusuna eklenir; toplam Income index tavanı içinde: 0.50, yetenekle
-- 0.75). Yüzde kilometre taşları (%25/50/75/100) Achievements'ta (index_*). Unique ödülsüz (küresel tek
-- kopya). HudModel.index ile uyumlu: tierProgress aynı katalog basamaklarını kullanır.

local CafeSave = require("./CafeSave")
local CatCatalog = require("./CatCatalog")

local IndexRewards = {}

-- Basamak tamamlama bonusu (kesir). Kimlikler CatCatalog.TIERS; toplam 0.21 (küçük tutuldu: ekonomi).
IndexRewards.TIER_BONUS = {
	Common = 0.01, Uncommon = 0.01, Rare = 0.02, Epic = 0.02, Legendary = 0.03,
	Mythic = 0.03, Secret = 0.03, Divine = 0.03, Celestial = 0.03,
} :: { [string]: number }
IndexRewards.MILESTONES = { 25, 50, 75, 100 } -- Achievements index_<n>

export type TierProgress = { tier: string, owned: number, total: number, complete: boolean, bonus: number }

-- Önbellek: Index listesi yalnızca büyür (Roster sıralı ekler); liste kimliği + uzunluk anahtar.
local cache: { [any]: { n: number, list: { TierProgress }, bonus: number } } = setmetatable({}, { __mode = "k" }) :: any

local function compute(index: { string }): ({ TierProgress }, number)
	local seen = CafeSave.toMap(index)
	local list: { TierProgress } = {}
	local bonus = 0
	for _, tier in CatCatalog.TIERS do
		local reward = IndexRewards.TIER_BONUS[tier.id]
		if reward then
			local cats = CatCatalog.ofTier(tier.id)
			local owned = 0
			for _, cat in cats do
				if seen[cat.id] then
					owned += 1
				end
			end
			local complete = #cats > 0 and owned == #cats
			if complete then
				bonus += reward
			end
			table.insert(list, { tier = tier.id, owned = owned, total = #cats, complete = complete, bonus = reward })
		end
	end
	return list, bonus
end

local function get(index: { string }): { n: number, list: { TierProgress }, bonus: number }
	local entry = cache[index]
	if not entry or entry.n ~= #index then
		local list, bonus = compute(index)
		entry = { n = #index, list = list, bonus = bonus }
		cache[index] = entry
	end
	return entry
end

-- Basamak başına ilerleme (arayüz: "Commons 38/40").
function IndexRewards.tierProgress(data: { index: { string } }): { TierProgress }
	return get(data.index).list
end

-- Tamamlanan basamakların toplam gelir bonusu (IncomeTick tavanla birleştirir).
function IndexRewards.bonus(data: { index: { string } }): number
	return get(data.index).bonus
end

return IndexRewards
