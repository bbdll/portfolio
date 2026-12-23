--!strict
-- S5.3 Aksesuarlar: yalnızca elmasla alınır (Cash ve Robux YOK), giyen kedinin gelirini × (1 + bonus)
-- yapar (ayrı katman, kedi başına tavan MAX_CAT_BONUS; gelir tavanı Income.MAX_MULTIPLIER aynı).
-- Kedi başına her yuvaya bir aksesuar; kediden kediye taşınır, satılmaz; kedi satılınca/birleşince
-- aksesuar envantere döner (worn kaydı düşer, owned aynı kalır). Bazılarında kafede giyilirken luck
-- ya da bahşiş (tavanlı). Görsel tarif Mac için: style + color (CatRig.attach).
-- Saf modül: Roblox API'si ve require yok.

local Accessories = {}

Accessories.SLOTS = { "head", "face", "neck", "back" } -- CafeSave.ACCESSORY_SLOTS ile aynı
Accessories.MAX_CAT_BONUS = 1.0 -- kedi başına gelir bonusu tavanı (×2)
Accessories.MAX_LUCK = 0.25 -- kafedeki aksesuarların toplam luck'ı (yetenek kategorisine eklenir, ×25 tavanı aynı)
Accessories.MAX_TIP = 0.25
Accessories.MAX_OWNED = 99 -- aynı aksesuardan en fazla
Accessories.RARITY = {
	Common = { bonus = 0.05, cost = 8 },
	Uncommon = { bonus = 0.10, cost = 20 },
	Rare = { bonus = 0.15, cost = 40 },
	Epic = { bonus = 0.25, cost = 80 },
	Legendary = { bonus = 0.40, cost = 150 },
}

export type Item = { id: string, slot: string, rarity: string, style: string, color: string, luck: number?, tip: number? }

-- Kimlikler altın liste (silinmez, yeniden adlandırılmaz, sadece sona eklenir). Adlar Strings'te (acc_<id>).
Accessories.ITEMS = {
	{ id = "strawberry_beret", slot = "head", rarity = "Common", style = "beret", color = "#E8505B" },
	{ id = "paper_crown", slot = "head", rarity = "Common", style = "crown_paper", color = "#F4D35E" },
	{ id = "chef_hat", slot = "head", rarity = "Uncommon", style = "chef_hat", color = "#FFFFFF" },
	{ id = "flower_crown", slot = "head", rarity = "Uncommon", style = "flower_crown", color = "#F7A1C4", luck = 0.02 },
	{ id = "witch_hat", slot = "head", rarity = "Rare", style = "witch_hat", color = "#5B3A8C" },
	{ id = "top_hat", slot = "head", rarity = "Rare", style = "top_hat", color = "#222222", tip = 0.03 },
	{ id = "halo", slot = "head", rarity = "Epic", style = "halo", color = "#FFE680", luck = 0.04 },
	{ id = "royal_crown", slot = "head", rarity = "Legendary", style = "crown_royal", color = "#FFC23D", luck = 0.05 },
	{ id = "round_glasses", slot = "face", rarity = "Common", style = "glasses_round", color = "#6B4F3A" },
	{ id = "blush_stickers", slot = "face", rarity = "Common", style = "blush", color = "#FF9EB5" },
	{ id = "star_glasses", slot = "face", rarity = "Uncommon", style = "star_glasses", color = "#FFD23F" },
	{ id = "monocle", slot = "face", rarity = "Uncommon", style = "monocle", color = "#C9A227", tip = 0.02 },
	{ id = "heart_shades", slot = "face", rarity = "Rare", style = "heart_glasses", color = "#FF4F79" },
	{ id = "masquerade_mask", slot = "face", rarity = "Rare", style = "mask", color = "#7A3E9D", luck = 0.02 },
	{ id = "cyber_visor", slot = "face", rarity = "Epic", style = "visor", color = "#3DF5FF", tip = 0.05 },
	{ id = "galaxy_eyepatch", slot = "face", rarity = "Legendary", style = "eyepatch_galaxy", color = "#2B1B5E", luck = 0.05 },
	{ id = "bell_collar", slot = "neck", rarity = "Common", style = "bell_collar", color = "#D7263D" },
	{ id = "polka_bandana", slot = "neck", rarity = "Common", style = "bandana", color = "#3A86FF" },
	{ id = "bow_tie", slot = "neck", rarity = "Uncommon", style = "bow_tie", color = "#222222", tip = 0.02 },
	{ id = "cozy_scarf", slot = "neck", rarity = "Uncommon", style = "scarf", color = "#F28C28" },
	{ id = "pearl_necklace", slot = "neck", rarity = "Rare", style = "pearls", color = "#F5F1E6", tip = 0.03 },
	{ id = "clover_pendant", slot = "neck", rarity = "Rare", style = "pendant_clover", color = "#3BB273", luck = 0.03 },
	{ id = "gold_chain", slot = "neck", rarity = "Epic", style = "chain_gold", color = "#FFB000" },
	{ id = "rainbow_ruff", slot = "neck", rarity = "Legendary", style = "ruff_rainbow", color = "#FF6FD8", tip = 0.05 },
	{ id = "tiny_backpack", slot = "back", rarity = "Common", style = "backpack", color = "#8AC926" },
	{ id = "bee_wings", slot = "back", rarity = "Common", style = "wings_bee", color = "#FFF3B0" },
	{ id = "hero_cape", slot = "back", rarity = "Uncommon", style = "cape", color = "#C1121F" },
	{ id = "butterfly_wings", slot = "back", rarity = "Uncommon", style = "wings_butterfly", color = "#9B5DE5", luck = 0.02 },
	{ id = "bat_wings", slot = "back", rarity = "Rare", style = "wings_bat", color = "#3C1642" },
	{ id = "jetpack", slot = "back", rarity = "Rare", style = "jetpack", color = "#9E9E9E" },
	{ id = "angel_wings", slot = "back", rarity = "Epic", style = "wings_angel", color = "#FFFFFF", luck = 0.04 },
	{ id = "phoenix_wings", slot = "back", rarity = "Legendary", style = "wings_phoenix", color = "#FF5400", tip = 0.05 },
} :: { Item }

local BY_ID: { [string]: Item } = {}
for _, item in Accessories.ITEMS do
	BY_ID[item.id] = item
end

function Accessories.item(id: any): Item?
	return if type(id) == "string" then BY_ID[id] else nil
end

function Accessories.cost(id: string): number?
	local item = BY_ID[id]
	return if item then Accessories.RARITY[item.rarity].cost else nil
end

function Accessories.bonus(id: string): number
	local item = BY_ID[id]
	return if item then Accessories.RARITY[item.rarity].bonus else 0
end

export type Save = { owned: { [string]: number }, worn: { [string]: { [string]: string } } }

-- Bir kedinin yuvalarındaki aksesuarların gelir bonusu (tavanlı).
function Accessories.catBonus(slots: { [string]: string }?): number
	if not slots then
		return 0
	end
	local total = 0
	for _, id in slots do
		total += Accessories.bonus(id)
	end
	return math.min(total, Accessories.MAX_CAT_BONUS)
end

-- Kaç tanesi giyiliyor (tüm kedilerde).
function Accessories.wornCount(save: Save, id: string): number
	local n = 0
	for _, slots in save.worn do
		for _, worn in slots do
			if worn == id then
				n += 1
			end
		end
	end
	return n
end

function Accessories.available(save: Save, id: string): number
	return math.max(0, (save.owned[id] or 0) - Accessories.wornCount(save, id))
end

-- Kafedeki kedilerin (cafeUids) aksesuarlarından luck ve bahşiş (tavanlı).
function Accessories.cafeBonuses(save: Save, cafeUids: { [string]: boolean }): (number, number)
	local luck, tip = 0, 0
	for uid, slots in save.worn do
		if cafeUids[uid] then
			for _, id in slots do
				local item = BY_ID[id]
				if item then
					luck += item.luck or 0
					tip += item.tip or 0
				end
			end
		end
	end
	return math.min(luck, Accessories.MAX_LUCK), math.min(tip, Accessories.MAX_TIP)
end

-- Artık var olmayan kedilerin kayıtlarını düşürür (aksesuar envantere döner). uids: mevcut kediler.
function Accessories.prune(save: Save, uids: { [string]: boolean })
	for uid in save.worn do
		if not uids[uid] then
			save.worn[uid] = nil
		end
	end
end

return Accessories
