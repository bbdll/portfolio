--!strict
-- S4.4 Rozetler ve başarımlar: GameActions olaylarından sonra kayıt istatistiklerinden tetiklenir.
-- Karar: Quests.ACHIEVEMENTS kimlikleri kayıtlarda saklı olduğu için aynen korunur (liste başı);
-- S4 ile gelenler sona eklenir: 10 kutu, ilk Mythic+ basamakları, Index %25/50/75/100, rebirth,
-- kafe basamağı. Tek kaynak bu modül; GameActions bunu kullanır. badge = gerçek Roblox rozeti adayı
-- (ID eşlemesi Mac'te). Birleştirici modül: Quests ve CatCatalog'u require eder.

local CatCatalog = require("./CatCatalog")
local Quests = require("./Quests")

local Achievements = {}

export type Achievement = { id: string, stat: string, threshold: number, reward: { string }?, badge: boolean? }

-- Altın liste: önce Quests.ACHIEVEMENTS (sıra korunur), sonra S4 ekleri.
Achievements.LIST = {} :: { Achievement }
for _, a in Quests.ACHIEVEMENTS do
	table.insert(Achievements.LIST, a)
end
local ADDED: { Achievement } = {
	{ id = "boxes_10", stat = "boxesOpened", threshold = 10 },
	{ id = "first_divine", stat = "bestTierRank", threshold = 8, reward = { "star_treats_1000" }, badge = true },
	{ id = "first_celestial", stat = "bestTierRank", threshold = 9, reward = { "star_treats_1000", "decor_piece" }, badge = true },
	{ id = "index_25", stat = "indexPct", threshold = 25, reward = { "star_treats_100" } },
	{ id = "index_50", stat = "indexPct", threshold = 50, reward = { "star_treats_250" }, badge = true },
	{ id = "index_75", stat = "indexPct", threshold = 75, reward = { "star_treats_1000" } },
	{ id = "index_100", stat = "indexPct", threshold = 100, reward = { "star_treats_1000", "decor_piece" }, badge = true },
	{ id = "first_rebirth", stat = "rebirths", threshold = 1, reward = { "star_treats_250" }, badge = true },
	{ id = "rebirth_5", stat = "rebirths", threshold = 5, reward = { "star_treats_1000" }, badge = true },
	{ id = "tier_3", stat = "cafeTier", threshold = 3 },
	{ id = "tier_5", stat = "cafeTier", threshold = 5, reward = { "star_treats_250" } },
	{ id = "tier_7", stat = "cafeTier", threshold = 7, reward = { "star_treats_1000" }, badge = true },
	{ id = "tier_10", stat = "cafeTier", threshold = 10, reward = { "star_treats_1000", "decor_piece" }, badge = true },
}
for _, a in ADDED do
	table.insert(Achievements.LIST, a)
end
local BADGES = { first_box = true, first_legendary = true, first_mythic = true, first_secret = true, species_310 = true }
for _, a in Achievements.LIST do
	if BADGES[a.id] then
		a.badge = true
	end
end

local BY_ID: { [string]: Achievement } = {}
for _, a in Achievements.LIST do
	BY_ID[a.id] = a
end

-- Index yüzdesi Unique hariç katalogla (Unique küresel tek kopya: %100 herkes için ulaşılabilir olsun).
local INDEX_TOTAL = 0
for _, cat in CatCatalog.CATS do
	if cat.tier ~= "Unique" then
		INDEX_TOTAL += 1
	end
end
Achievements.INDEX_TOTAL = INDEX_TOTAL

function Achievements.get(id: string): Achievement?
	return BY_ID[id]
end

-- Kayıttan istatistikler (Quests.achievements girdisi + S4 ekleri).
function Achievements.stats(data: any): { [string]: number }
	local stats: { [string]: number } = table.clone(data.stats)
	stats.bestTierRank = data.onboarding.bestRank
	stats.species = #data.index
	local counted = 0
	for _, id in data.index do
		local cat = CatCatalog.get(id)
		if cat and cat.tier ~= "Unique" then
			counted += 1
		end
	end
	stats.indexPct = math.floor(counted / INDEX_TOTAL * 100)
	stats.rebirths = data.progression.rebirths
	stats.cafeTier = data.cafe.tier
	return stats
end

-- Yeni açılanlar (liste sırasıyla). unlocked: { [id] = true }.
function Achievements.check(stats: { [string]: number }, unlocked: { [string]: boolean }): { Achievement }
	local result = {}
	for _, a in Achievements.LIST do
		local value = stats[a.stat]
		if not unlocked[a.id] and type(value) == "number" and value >= a.threshold then
			table.insert(result, a)
		end
	end
	return result
end

return Achievements
