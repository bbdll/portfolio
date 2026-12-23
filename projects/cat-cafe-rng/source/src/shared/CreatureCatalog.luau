--!strict
-- Yaratık kataloğu: nadirlikler (bant olasılıkları) ve türler. Saf veri, Roblox API'si yok.
-- Görünen adlar Strings modülündedir (species_<id>, rarity_<id>). Burada sadece değişmez kimlikler var.
-- Olasılık gösterimi ve bant çekilişi AYNI tablodan (RARITIES.weight) hesaplanır.
-- KURAL: Tür kimlikleri (id) oyuncu kayıtlarında saklanır. Bir türü asla silme ya da yeniden adlandırma,
-- sadece yenisini ekle. Bilinmeyen kimlik bozuk kayıt sayılır ve atılır.

export type Rarity = {
	id: string,
	weight: number, -- bantta çıkma ağırlığı (toplamı 1000: 620 -> %62)
	color: { number }, -- RGB
	size: number, -- yaratık çapı (stud)
}

export type Species = {
	id: string,
	rarity: string,
	price: number,
	income: number, -- 1. seviyede saniyelik gelir
	color: { number },
}

local Catalog = {}

Catalog.MAX_LEVEL = 5

Catalog.RARITIES = {
	{ id = "Toz", weight = 620, color = { 190, 190, 205 }, size = 3 },
	{ id = "Nebula", weight = 250, color = { 90, 170, 255 }, size = 3.5 },
	{ id = "Kuasar", weight = 100, color = { 190, 90, 255 }, size = 4 },
	{ id = "KaraDelik", weight = 28, color = { 255, 170, 40 }, size = 5 },
	{ id = "Supernova", weight = 2, color = { 255, 70, 110 }, size = 6 },
} :: { Rarity }

-- Denge: 1. seviyede geri ödeme süresi (fiyat / gelir) 2-5 dakika, nadirlik arttıkça uzar.
-- Blip 120 sn · Zıpzıp 135 · Tost 150 · Kedi 167 · Bulutçuk 184 · Hamster 214 · Manda 238 · Ahtapot 268 · Ejder 294
Catalog.SPECIES = {
	{ id = "Blip", rarity = "Toz", price = 120, income = 1, color = { 150, 230, 140 } },
	{ id = "Zipzip", rarity = "Toz", price = 270, income = 2, color = { 240, 220, 120 } },
	{ id = "TostUzayli", rarity = "Toz", price = 450, income = 3, color = { 230, 170, 110 } },
	{ id = "KozmikKedi", rarity = "Nebula", price = 2000, income = 12, color = { 120, 200, 255 } },
	{ id = "Bulutcuk", rarity = "Nebula", price = 3500, income = 19, color = { 225, 235, 255 } },
	{ id = "RoketHamster", rarity = "Kuasar", price = 15000, income = 70, color = { 255, 120, 60 } },
	{ id = "MeteorManda", rarity = "Kuasar", price = 25000, income = 105, color = { 150, 110, 90 } },
	{ id = "KaraDelikAhtapotu", rarity = "KaraDelik", price = 150000, income = 560, color = { 40, 30, 60 } },
	{ id = "GalaksiEjderi", rarity = "Supernova", price = 1000000, income = 3400, color = { 255, 90, 200 } },
} :: { Species }

local speciesById: { [string]: Species } = {}
local rarityById: { [string]: Rarity } = {}
local speciesByRarity: { [string]: { Species } } = {}

for _, rarity in Catalog.RARITIES do
	rarityById[rarity.id] = rarity
	speciesByRarity[rarity.id] = {}
end
for _, species in Catalog.SPECIES do
	speciesById[species.id] = species
	local list = speciesByRarity[species.rarity]
	if list then
		table.insert(list, species)
	end
end

function Catalog.getSpecies(id: string): Species?
	return speciesById[id]
end

function Catalog.getRarity(id: string): Rarity?
	return rarityById[id]
end

function Catalog.speciesOfRarity(rarityId: string): { Species }
	return speciesByRarity[rarityId] or {}
end

function Catalog.isKnownSpecies(id: any): boolean
	return type(id) == "string" and speciesById[id] ~= nil
end

return Catalog
