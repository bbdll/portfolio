--!strict
-- S5.4 Petler kutudan çıkar (kullanıcı 2026-09-27: "sağlam pet kutudan çıksın, erken oyunda sıkılmasınlar").
-- Sıra sabit: ilk pet (Mochi) FIRST_BOX. kutuda garanti, sonrakiler sırayla, her Wish dışı kutuda (tür fark
-- etmez) 1 / oneIn şansla. 2–6. petler ilk ~6 saate yayılır; Divine her oyuncu için (1–2 gün), Celestial ve
-- Unique bağımlı oyuncular için (kullanıcı 2026-09-27). Envanterde "1 in N" gösterilir (HudModel.pets).
-- Tek pet takılır; otomatik takılmaz, oyuncu equipPet ile kendisi takar (kullanıcı: şanslı hissetsinler).
-- Etkiler mevcut tavanlar içinde: gelir yetenek bonusuna (B ≤ 3.0), luck yetenek kategorisine.
-- Görsel Mac'te (Strings pet_<id>, style/color). Saf modül: Roblox API'si ve require yok.

local Pets = {}

export type Pet = { id: string, rarity: string, income: number, luck: number, oneIn: number?, style: string, color: string }

-- Kimlikler altın liste (silinmez, yeniden adlandırılmaz, sadece sona eklenir); sıra = düşme sırası.
Pets.PETS = {
	{ id = "mochi", rarity = "Epic", income = 0.15, luck = 0.15, style = "lucky_cat_spirit", color = "#FFD6E8" },
	{ id = "clover_bunny", rarity = "Epic", income = 0.10, luck = 0.25, oneIn = 600, style = "bunny", color = "#8BD17C" },
	{ id = "golden_koi", rarity = "Legendary", income = 0.25, luck = 0.15, oneIn = 900, style = "koi", color = "#FFB627" },
	{ id = "star_fox", rarity = "Legendary", income = 0.25, luck = 0.25, oneIn = 1200, style = "fox", color = "#FF7B39" },
	{ id = "moon_owl", rarity = "Mythic", income = 0.35, luck = 0.30, oneIn = 1500, style = "owl", color = "#9FA8FF" },
	{ id = "sun_dragon", rarity = "Mythic", income = 0.50, luck = 0.40, oneIn = 1800, style = "dragon", color = "#FF4E3D" },
	{ id = "aurora_lynx", rarity = "Divine", income = 0.75, luck = 0.50, oneIn = 15000, style = "lynx_aurora", color = "#7FFFD4" },
	{ id = "celestial_whale", rarity = "Celestial", income = 1.00, luck = 0.60, oneIn = 250000, style = "whale_star", color = "#4B6BFF" },
	{ id = "pawsocks_phoenix", rarity = "Unique", income = 1.50, luck = 0.75, oneIn = 2000000, style = "phoenix_pawsocks", color = "#FF2E88" },
} :: { Pet }
Pets.FIRST_BOX = 20 -- ilk pet garantisi (~1. dakika)
-- S5.5 sezon petleri: 14 günlük dönemlerde sırayla (Hooks.seasonAt), sezonda 1/Hooks.SEASON_ONE_IN.
-- Sıralı listeye girmez; koleksiyon ve gösteriş için orta güç. Kimlikler altın liste.
Pets.SEASONAL = {
	{ id = "sakura_kitsune", rarity = "Legendary", income = 0.30, luck = 0.20, style = "kitsune_sakura", color = "#FFB7C5" },
	{ id = "pumpkin_bat", rarity = "Legendary", income = 0.30, luck = 0.20, style = "bat_pumpkin", color = "#FF8C1A" },
	{ id = "snow_seal", rarity = "Legendary", income = 0.30, luck = 0.20, style = "seal_snow", color = "#DDEEFF" },
	{ id = "heart_puppy", rarity = "Legendary", income = 0.30, luck = 0.20, style = "puppy_heart", color = "#FF6F91" },
} :: { Pet }

local BY_ID: { [string]: Pet } = {}
local ORDER: { [string]: number } = {}
for i, pet in Pets.PETS do
	BY_ID[pet.id] = pet
	ORDER[pet.id] = i
end
-- S5.6 Starter Paws'a özel pet: kutudan düşmez, pass alınınca verilir ve takılır (GameActions).
Pets.PASS_PETS = {
	{ id = "scarf_kitten", rarity = "Legendary", income = 0.40, luck = 0.35, style = "kitten_scarf", color = "#E63946" },
} :: { Pet }
for _, pet in Pets.SEASONAL do
	BY_ID[pet.id] = pet
end
for _, pet in Pets.PASS_PETS do
	BY_ID[pet.id] = pet
end

function Pets.get(id: any): Pet?
	return if type(id) == "string" then BY_ID[id] else nil
end

function Pets.power(pet: Pet): number
	return pet.income + pet.luck
end

export type Save = { owned: { string }, equipped: string? }

-- Takılı pet ya da nil.
function Pets.active(data: { pets: Save }): Pet?
	local id = data.pets and data.pets.equipped
	return if id then BY_ID[id] else nil
end

-- Sıradaki (henüz sahip olunmayan ilk sıralı) pet ve sırası. Takasla alınan ileri petler sırayı atlatmaz.
function Pets.nextPet(save: Save): (Pet?, number)
	for n, pet in Pets.PETS do
		if not table.find(save.owned, pet.id) then
			return pet, n
		end
	end
	return nil, #Pets.PETS + 1
end

-- Sezon peti düşer mi? seasonIndex: Hooks.seasonAt sırası; roll: [0, 1); oneIn: Hooks.SEASON_ONE_IN.
function Pets.rollSeasonal(save: Save, seasonIndex: number, roll: number, oneIn: number): Pet?
	local pet = Pets.SEASONAL[seasonIndex]
	if not pet or table.find(save.owned, pet.id) then
		return nil
	end
	return if roll < 1 / oneIn then pet else nil
end

-- Bu kutuda pet düşer mi? boxes: bu kutu dahil açılan kutu sayısı; roll: [0, 1).
function Pets.rollDrop(save: Save, boxes: number, roll: number): Pet?
	local pet, n = Pets.nextPet(save)
	if not pet then
		return nil
	end
	if n == 1 then
		return if boxes >= Pets.FIRST_BOX then pet else nil
	end
	return if roll < 1 / (pet.oneIn or 1) then pet else nil
end

-- Envanter bilgisi: kutu başına "1 / oneIn" (ilk pet: FIRST_BOX. kutuda garanti) ve önceki pet (sıra şartı).
function Pets.odds(id: string): { oneIn: number?, guaranteedBox: number?, after: string? }?
	local pet = BY_ID[id]
	if not pet then
		return nil
	end
	local n = ORDER[id]
	if not n then
		return { oneIn = nil }
	end
	local after = if n > 1 then Pets.PETS[n - 1].id else nil
	if n == 1 then
		return { guaranteedBox = Pets.FIRST_BOX }
	end
	return { oneIn = pet.oneIn, after = after }
end

return Pets
