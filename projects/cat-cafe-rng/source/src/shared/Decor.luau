--!strict
-- S2.2 Kafe dekoru = yükseltme. Tasarım: docs/tasarim/Decor.md (ONAY + denetim cevapları).
-- Parçalar Cash ile alınır (cafe.stored'a düşer), ızgaraya yerleştirilir (cafe.layout), kaldırılınca
-- depoya döner (satış yok). Rebirth'te korunur. Dört şeyi besler: CatBehavior POI'leri ve engelleri,
-- CafeCustomers koltukları, dekor puanı (0–35) ve gelir dekor bonusu (≤ +%60).
-- Saf modül: Roblox API'si ve require yok. Trigonometri yok: yön 0–3 (90°), ızgara tam sayı.
-- Izgara (Mac, harita v3, kullanıcı 2026-09-27: "ciddi anlamda küçült, kafe gibi hissettirsin"): iç mekân
-- 56 × 44 stud, hücre 2 × 2 → 28 × 22 hücre. Kapı ön ortada (hücre x 12–15, z 0–1; yürünür ama parça
-- konmaz), tezgâh arka solda (x 0–5, z 17–21, engel). Kafenin geri kalanını oyuncu kendisi döşer
-- (kullanıcı 2026-09-27: "cafenin içindeki her şeyi oyuncular satın alıp yerleştirsin"; yerleştirme modu).
-- Düz parçalar (halı, flat = true) yürünür, üstlerine başka parça konabilir; yalnızca birbirleriyle çakışamaz.

local Decor = {}

Decor.GRID = { w = 28, d = 22, cell = 2 }
Decor.BOUNDS = { minX = 0, maxX = 56, minZ = 0, maxZ = 44 }
Decor.ENTRANCE = { x = 28, z = 0.5 }
export type Zone = { x0: number, x1: number, z0: number, z1: number, walkable: boolean }
Decor.RESERVED = {
	{ x0 = 12, x1 = 15, z0 = 0, z1 = 1, walkable = true }, -- kapı önü
	{ x0 = 0, x1 = 5, z0 = 17, z1 = 21, walkable = false }, -- sabit tezgâh
} :: { Zone }
Decor.DOOR_CELLS = { 12, 13, 14, 15 }
-- Duvar yuvası (asılı eşyalar): duvar = rot (0 arka z+, 1 sol x−, 2 ön z−, 3 sağ x+), duvar boyunca hücre aralığı.
-- CafeShell'in sabit pencereleri, kapısı ve menü tahtası.
Decor.WALL_RESERVED = {
	{ rot = 1, a0 = 3, a1 = 7 }, -- sol pencereler
	{ rot = 1, a0 = 10, a1 = 14 },
	{ rot = 3, a0 = 3, a1 = 7 }, -- sağ pencereler
	{ rot = 3, a0 = 10, a1 = 14 },
	{ rot = 2, a0 = 3, a1 = 7 }, -- ön pencereler
	{ rot = 2, a0 = 20, a1 = 24 },
	{ rot = 2, a0 = 11, a1 = 16 }, -- kapı ve çıkış tabelası
	{ rot = 0, a0 = 0, a1 = 5 }, -- menü tahtası (tezgâh arkası)
} -- z = 0 satırı: yol aramasının başlangıcı
Decor.MAX_SCORE = 35
Decor.MAX_INCOME = 0.60
Decor.COUNTER_ID = "counter_upgrade"

export type PoiSpec = { kind: string, capacity: number, ys: { number }? }
export type Item = {
	id: string,
	w: number,
	d: number,
	poi: PoiSpec?,
	seats: number?,
	score: number,
	income: number,
	price: number,
	tier: number?, -- S2.5 kafe basamağı kilidi (denetim: ★n → basamak n)
	rebirth: number?,
	max: number,
	wall: boolean?, -- arkası duvara dayalı olmalı (pencere tüneği)
	flat: boolean?, -- zemine serili (halı): yürünür, engel değil, üstüne parça konur
	hang: boolean?, -- duvara asılı (resim, pencere, raf): zeminde yer kaplamaz, duvar yuvası kaplar
	tall: boolean?, -- duvar önündeyse üstündeki duvar yuvalarını kapatır (asılı eşyayla iç içe girmesin)
}
export type CounterLevel = { price: number, tier: number?, rebirth: number? }

-- Katalog (altın liste: silinmez, yeniden adlandırılmaz, sadece sona eklenir). Fiyatlar simülasyonla
-- kalibre (Decor.md §7): 10. dk puan ≥ 5, 1. sa ~15 ve +%15–20, R1 civarı +%45–60, 26. sa +%60 tavanı.
Decor.ITEMS = {
	{ id = "cushion", w = 1, d = 1, poi = { kind = "cushion", capacity = 1 }, score = 1, income = 0.01, price = 500, max = 6 },
	{ id = "food_bowl", w = 1, d = 1, poi = { kind = "bowl", capacity = 1 }, score = 1, income = 0.01, price = 5e4, max = 4 },
	{ id = "table_2", w = 3, d = 2, seats = 2, score = 1, income = 0.01, price = 1.2e5, max = 4 },
	{ id = "cardboard_box", w = 1, d = 1, poi = { kind = "box", capacity = 1 }, score = 1, income = 0.01, price = 2.5e5, max = 4 },
	{ id = "yarn_basket", w = 1, d = 1, poi = { kind = "yarn", capacity = 2 }, score = 2, income = 0.02, price = 1e6, tier = 2, max = 3 },
	{ id = "scratch_post", w = 1, d = 1, poi = { kind = "scratcher", capacity = 1 }, score = 2, income = 0.02, price = 2e6, tier = 2, max = 3 },
	{ id = "table_4", w = 4, d = 4, seats = 4, score = 2, income = 0.02, price = 4e6, tier = 3, max = 4 },
	{ id = "cat_bed", w = 2, d = 1, poi = { kind = "cushion", capacity = 2, ys = { 0.3 } }, score = 2, income = 0.02, price = 8e6, tier = 3, max = 3 },
	{ id = "water_fountain", w = 1, d = 1, poi = { kind = "bowl", capacity = 2 }, score = 2, income = 0.02, price = 1.5e7, tier = 4, max = 2 },
	{ id = "window_perch", w = 2, d = 1, poi = { kind = "window", capacity = 2, ys = { 3 } }, score = 3, income = 0.03, price = 4e7, tier = 5, max = 2, wall = true },
	{ id = "cat_tree_small", w = 2, d = 2, tall = true, poi = { kind = "tree", capacity = 2, ys = { 2, 4 } }, score = 3, income = 0.03, price = 8e7, tier = 5, max = 2 },
	{ id = "heater", w = 1, d = 1, poi = { kind = "heater", capacity = 2 }, score = 3, income = 0.03, price = 2e8, tier = 6, max = 2 },
	{ id = "jukebox", w = 2, d = 1, score = 4, income = 0.04, price = 5e8, rebirth = 1, max = 1 },
	{ id = "cat_tree_tall", w = 3, d = 3, tall = true, poi = { kind = "tree", capacity = 4, ys = { 2, 4, 6, 8 } }, score = 5, income = 0.05, price = 3e9, tier = 7, max = 2 },
	{ id = "counter_upgrade", w = 0, d = 0, score = 3, income = 0.03, price = 2e7, tier = 4, max = 3 }, -- tezgâh seviyesi
	-- Süs eşyaları (Mac, 2026-09-27; oyuncu kafeyi kendisi döşer): puan/gelir yok, ekonomi aynı kalır.
	-- Kediler bazılarını kullanır (kanepe ve koltukta oturur, şöminede ısınır, kedi evinde saklanır).
	{ id = "rug_round", w = 3, d = 3, flat = true, score = 0, income = 0, price = 1500, max = 4 },
	{ id = "plant_pot", w = 1, d = 1, score = 0, income = 0, price = 1200, max = 8 },
	{ id = "yarn_ball", w = 1, d = 1, poi = { kind = "yarn", capacity = 1 }, score = 0, income = 0, price = 800, max = 6 },
	{ id = "armchair", w = 2, d = 2, poi = { kind = "cushion", capacity = 1, ys = { 1.3 } }, score = 0, income = 0, price = 6000, max = 4 },
	{ id = "floor_lamp", w = 1, d = 1, score = 0, income = 0, price = 4000, max = 4 },
	{ id = "sofa", w = 3, d = 2, poi = { kind = "cushion", capacity = 2, ys = { 1.4 } }, score = 0, income = 0, price = 25000, max = 2 },
	{ id = "bench", w = 2, d = 1, score = 0, income = 0, price = 9000, max = 3 },
	{ id = "rug_long", w = 4, d = 3, flat = true, score = 0, income = 0, price = 6000, tier = 2, max = 3 },
	{ id = "bookshelf", w = 2, d = 1, score = 0, income = 0, price = 20000, tier = 2, max = 3, wall = true },
	{ id = "cake_stand", w = 1, d = 1, score = 0, income = 0, price = 15000, tier = 2, max = 3 },
	{ id = "cat_condo", w = 2, d = 2, poi = { kind = "box", capacity = 2 }, score = 0, income = 0, price = 60000, tier = 3, max = 2 },
	{ id = "fish_tank", w = 3, d = 1, score = 0, income = 0, price = 2e5, tier = 4, max = 1, wall = true },
	{ id = "fireplace", w = 3, d = 1, poi = { kind = "heater", capacity = 2 }, score = 0, income = 0, price = 1.5e6, tier = 5, max = 1, wall = true },
	{ id = "piano", w = 3, d = 2, score = 0, income = 0, price = 5e6, tier = 6, max = 1, wall = true },
	-- Mac, 2026-09-27 (kullanıcı: "daha fazla dekorasyon, bol bol dekore edebilsinler"): zemin süsleri
	{ id = "bar_stool", w = 1, d = 1, score = 0, income = 0, price = 2000, max = 8 },
	{ id = "coffee_table", w = 2, d = 2, score = 0, income = 0, price = 8000, max = 3 },
	{ id = "side_table", w = 1, d = 1, score = 0, income = 0, price = 3000, max = 4 },
	{ id = "bean_bag", w = 2, d = 2, poi = { kind = "cushion", capacity = 1, ys = { 0.9 } }, score = 0, income = 0, price = 12000, max = 3 },
	{ id = "cat_pouf", w = 1, d = 1, poi = { kind = "cushion", capacity = 1, ys = { 0.9 } }, score = 0, income = 0, price = 9000, max = 4 },
	{ id = "mushroom_stool", w = 1, d = 1, score = 0, income = 0, price = 5000, max = 4 },
	{ id = "flower_pot", w = 1, d = 1, score = 0, income = 0, price = 2500, max = 8 },
	{ id = "plant_tall", w = 1, d = 1, score = 0, income = 0, price = 7000, max = 6 },
	{ id = "lantern", w = 1, d = 1, score = 0, income = 0, price = 6000, max = 4 },
	{ id = "balloons", w = 1, d = 1, score = 0, income = 0, price = 4000, max = 4 },
	{ id = "toy_box", w = 2, d = 1, score = 0, income = 0, price = 10000, max = 2 },
	{ id = "cat_house", w = 2, d = 2, poi = { kind = "box", capacity = 1 }, score = 0, income = 0, price = 20000, tier = 2, max = 2 },
	{ id = "donut_bed", w = 2, d = 2, poi = { kind = "cushion", capacity = 2 }, score = 0, income = 0, price = 30000, tier = 2, max = 2 },
	{ id = "cat_tunnel", w = 3, d = 1, poi = { kind = "box", capacity = 1 }, score = 0, income = 0, price = 25000, tier = 2, max = 2 },
	{ id = "cat_hammock", w = 2, d = 2, poi = { kind = "cushion", capacity = 1, ys = { 2.2 } }, score = 0, income = 0, price = 40000, tier = 2, max = 2 },
	{ id = "cabinet", w = 2, d = 1, score = 0, income = 0, price = 15000, tier = 2, max = 2, wall = true },
	{ id = "coffee_machine", w = 2, d = 1, score = 0, income = 0, price = 50000, tier = 2, max = 1, wall = true },
	{ id = "teacup_seat", w = 2, d = 2, poi = { kind = "cushion", capacity = 1, ys = { 1.2 } }, score = 0, income = 0, price = 45000, tier = 3, max = 2 },
	{ id = "pastry_case", w = 3, d = 1, score = 0, income = 0, price = 1.2e5, tier = 3, max = 2, wall = true },
	{ id = "gumball_stand", w = 2, d = 2, score = 0, income = 0, price = 3e5, tier = 3, max = 1 },
	{ id = "claw_machine", w = 2, d = 2, score = 0, income = 0, price = 8e5, tier = 4, max = 1 },
	{ id = "telescope", w = 2, d = 2, score = 0, income = 0, price = 1.5e6, tier = 5, max = 1 },
	{ id = "photo_booth", w = 2, d = 2, tall = true, score = 0, income = 0, price = 2e6, tier = 5, max = 1 },
	{ id = "swing_seat", w = 3, d = 2, tall = true, score = 0, income = 0, price = 4e6, tier = 6, max = 1 },
	-- duvara asılanlar (zemin hücresi kaplamaz; duvar yuvası)
	{ id = "painting_cat", w = 2, d = 1, hang = true, score = 0, income = 0, price = 6000, max = 6 },
	{ id = "painting_small", w = 1, d = 1, hang = true, score = 0, income = 0, price = 2500, max = 8 },
	{ id = "wall_clock", w = 1, d = 1, hang = true, score = 0, income = 0, price = 4000, max = 2 },
	{ id = "wall_shelf", w = 2, d = 1, hang = true, score = 0, income = 0, price = 5000, max = 6 },
	{ id = "wall_plant", w = 1, d = 1, hang = true, score = 0, income = 0, price = 3000, max = 6 },
	{ id = "mirror", w = 1, d = 1, hang = true, score = 0, income = 0, price = 9000, max = 3 },
	{ id = "garland", w = 3, d = 1, hang = true, score = 0, income = 0, price = 15000, tier = 2, max = 4 },
	{ id = "window_round", w = 2, d = 1, hang = true, score = 0, income = 0, price = 20000, tier = 2, max = 4 },
	{ id = "window_tall", w = 2, d = 1, hang = true, score = 0, income = 0, price = 35000, tier = 3, max = 4 },
	{ id = "neon_sign", w = 3, d = 1, hang = true, score = 0, income = 0, price = 60000, tier = 3, max = 2 },
} :: { Item }
Decor.COUNTER_LEVELS = {
	{ price = 2e7, tier = 4 },
	{ price = 3e8, tier = 6 },
	{ price = 1e9, rebirth = 1 },
} :: { CounterLevel }

local BY_ID: { [string]: Item } = {}
for _, item in Decor.ITEMS do
	BY_ID[item.id] = item
end

export type LayoutItem = { item: string, x: number, z: number, rot: number }
export type Layout = { LayoutItem }

Decor.DEFAULT_LAYOUT = {
	-- 2 masa (basamak 1'in 4 koltuğu) + minder; puan 3 (ekonomi aynı). İlk izlenim boş olmasın diye puansız
	-- süsler (halı, saksılar, lambader, tablo, saat; satılamaz, ekonomiyi etkilemez). Gerisini oyuncu döşer.
	{ item = "table_2", x = 6, z = 8, rot = 0 },
	{ item = "table_2", x = 18, z = 8, rot = 0 },
	{ item = "cushion", x = 10, z = 14, rot = 0 },
	{ item = "rug_round", x = 9, z = 13, rot = 0 },
	{ item = "plant_pot", x = 0, z = 1, rot = 0 },
	{ item = "plant_pot", x = 27, z = 1, rot = 0 },
	{ item = "plant_pot", x = 27, z = 20, rot = 0 },
	{ item = "floor_lamp", x = 27, z = 16, rot = 0 },
	{ item = "painting_cat", x = 20, z = 21, rot = 0 },
	{ item = "wall_clock", x = 24, z = 21, rot = 0 },
} :: Layout

function Decor.item(id: any): Item?
	return if type(id) == "string" then BY_ID[id] else nil
end

local function isPlaceable(item: Item?): boolean
	return item ~= nil and item.w > 0
end

-- Sayım ve fiyat ------------------------------------------------------------------------------------

-- Sahip olunan adet (yerleşik + depodaki).
function Decor.count(itemId: string, layout: Layout, stored: { string }): number
	local n = 0
	for _, entry in layout do
		if entry.item == itemId then
			n += 1
		end
	end
	for _, id in stored do
		if id == itemId then
			n += 1
		end
	end
	return n
end

function Decor.price(itemId: string, counterLevel: number?): number?
	if itemId == Decor.COUNTER_ID then
		local next = Decor.COUNTER_LEVELS[(counterLevel or 0) + 1]
		return if next then next.price else nil
	end
	local item = BY_ID[itemId]
	return if item then item.price else nil
end

-- Satın alınabilir mi? reason: "unknown" | "locked_tier" | "locked_rebirth" | "max_count".
function Decor.canBuy(itemId: string, layout: Layout, stored: { string }, tier: number, rebirths: number, counterLevel: number): (boolean, string?)
	local item = BY_ID[itemId]
	if not item then
		return false, "unknown"
	end
	local lockTier, lockRebirth = item.tier, item.rebirth
	if itemId == Decor.COUNTER_ID then
		local next = Decor.COUNTER_LEVELS[counterLevel + 1]
		if not next then
			return false, "max_count"
		end
		lockTier, lockRebirth = next.tier, next.rebirth
	elseif Decor.count(itemId, layout, stored) >= item.max then
		return false, "max_count"
	end
	if lockTier and tier < lockTier then
		return false, "locked_tier"
	end
	if lockRebirth and rebirths < lockRebirth then
		return false, "locked_rebirth"
	end
	return true, nil
end

-- Geometri ---------------------------------------------------------------------------------------

type Rect = { x0: number, x1: number, z0: number, z1: number }

-- Döndürülmüş ayak izi (hücre, dahil sınırlar).
local function footprint(item: Item, entry: LayoutItem): Rect
	local w, d = item.w, item.d
	if entry.rot % 2 == 1 then
		w, d = d, w
	end
	return { x0 = entry.x, x1 = entry.x + w - 1, z0 = entry.z, z1 = entry.z + d - 1 }
end

-- Ön (yaklaşma) hücresi: rot 0 → −z, 1 → +x, 2 → +z, 3 → −x; kenarın ortası.
local function frontCell(r: Rect, rot: number): (number, number)
	local midX = r.x0 + (r.x1 - r.x0) // 2
	local midZ = r.z0 + (r.z1 - r.z0) // 2
	if rot == 0 then
		return midX, r.z0 - 1
	elseif rot == 1 then
		return r.x1 + 1, midZ
	elseif rot == 2 then
		return midX, r.z1 + 1
	end
	return r.x0 - 1, midZ
end

local function backOutside(r: Rect, rot: number): boolean
	if rot == 0 then
		return r.z1 + 1 >= Decor.GRID.d
	elseif rot == 1 then
		return r.x0 - 1 < 0
	elseif rot == 2 then
		return r.z0 - 1 < 0
	end
	return r.x1 + 1 >= Decor.GRID.w
end

local function inGrid(x: number, z: number): boolean
	return x >= 0 and x < Decor.GRID.w and z >= 0 and z < Decor.GRID.d
end

local function key(x: number, z: number): number
	return z * Decor.GRID.w + x
end

local function reservedAt(x: number, z: number): Zone?
	for _, zone in Decor.RESERVED do
		if x >= zone.x0 and x <= zone.x1 and z >= zone.z0 and z <= zone.z1 then
			return zone
		end
	end
	return nil
end

-- Duvar yuvası anahtarı: duvar (rot) + duvar boyunca hücre.
local function slot(rot: number, a: number): number
	return rot * 64 + a
end

local function wallReserved(rot: number, a: number): boolean
	for _, z in Decor.WALL_RESERVED do
		if z.rot == rot and a >= z.a0 and a <= z.a1 then
			return true
		end
	end
	return false
end

-- Hücrenin dokunduğu duvar yuvaları (köşede iki).
local function touchingSlots(x: number, z: number): { number }
	local list = {}
	if z == Decor.GRID.d - 1 then
		table.insert(list, slot(0, x))
	end
	if x == 0 then
		table.insert(list, slot(1, z))
	end
	if z == 0 then
		table.insert(list, slot(2, x))
	end
	if x == Decor.GRID.w - 1 then
		table.insert(list, slot(3, z))
	end
	return list
end

local function needsFront(item: Item): boolean
	return item.poi ~= nil or (item.seats or 0) > 0
end

-- Yerleşim çözümlemesi: dolu hücreler (+ tezgâh) ve ön hücreler. Geçersiz ilk parçanın nedeni.
local function occupancy(layout: Layout): ({ [number]: boolean }, { { x: number, z: number } }, string?, number?)
	local blocked: { [number]: boolean } = {}
	for _, zone in Decor.RESERVED do
		if not zone.walkable then
			for x = zone.x0, zone.x1 do
				for z = zone.z0, zone.z1 do
					blocked[key(x, z)] = true
				end
			end
		end
	end
	local fronts = {}
	local floor: { [number]: boolean } = {} -- düz parçalar (halı) kendi katmanında
	local hung: { [number]: boolean } = {} -- duvar yuvaları (asılı eşyalar)
	local tallSlots: { [number]: boolean } = {} -- uzun eşyaların kapattığı duvar yuvaları
	for index, entry in layout do
		local item = BY_ID[entry.item]
		if isPlaceable(item) and (item :: Item).hang then
			local it = item :: Item
			local r = footprint(it, entry)
			if not backOutside(r, entry.rot) then
				return blocked, fronts, "wall", index
			end
			for x = r.x0, r.x1 do
				for z = r.z0, r.z1 do
					if not inGrid(x, z) then
						return blocked, fronts, "bounds", index
					end
					local a = if entry.rot % 2 == 0 then x else z
					local k = slot(entry.rot, a)
					if wallReserved(entry.rot, a) then
						return blocked, fronts, "reserved", index
					end
					if hung[k] or tallSlots[k] then
						return blocked, fronts, "overlap", index
					end
					hung[k] = true
				end
			end
		elseif isPlaceable(item) then
			local it = item :: Item
			local r = footprint(it, entry)
			local layer = if it.flat then floor else blocked
			for x = r.x0, r.x1 do
				for z = r.z0, r.z1 do
					if not inGrid(x, z) then
						return blocked, fronts, "bounds", index
					end
					if reservedAt(x, z) then
						return blocked, fronts, "reserved", index
					end
					if layer[key(x, z)] then
						return blocked, fronts, "overlap", index
					end
					layer[key(x, z)] = true
				end
			end
			if it.wall and not backOutside(r, entry.rot) then
				return blocked, fronts, "wall", index
			end
			if it.tall then
				for x = r.x0, r.x1 do
					for z = r.z0, r.z1 do
						for _, k in touchingSlots(x, z) do
							if hung[k] then
								return blocked, fronts, "overlap", index
							end
							tallSlots[k] = true
						end
					end
				end
			end
			if needsFront(it) then
				local fx, fz = frontCell(r, entry.rot)
				table.insert(fronts, { x = fx, z = fz, index = index } :: any)
			end
		end
	end
	for _, f in fronts do
		if not inGrid(f.x, f.z) or blocked[key(f.x, f.z)] then
			return blocked, fronts, "front_blocked", (f :: any).index
		end
	end
	return blocked, fronts, nil, nil
end

-- Kapıdan BFS (4 komşu): her ön hücreye ulaşılabiliyor mu?
local function reachable(blocked: { [number]: boolean }, fronts: { { x: number, z: number } }): (boolean, number?)
	local seen: { [number]: boolean } = {}
	local queue: { number } = {}
	for _, x in Decor.DOOR_CELLS do
		local k = key(x, 0)
		if not blocked[k] then
			seen[k] = true
			table.insert(queue, k)
		end
	end
	local head = 1
	local w = Decor.GRID.w
	while head <= #queue do
		local k = queue[head]
		head += 1
		local x, z = k % w, k // w
		-- 4 komşu (tablo ayırmadan)
		for dir = 1, 4 do
			local nx = if dir == 1 then x + 1 elseif dir == 2 then x - 1 else x
			local nz = if dir == 3 then z + 1 elseif dir == 4 then z - 1 else z
			if inGrid(nx, nz) then
				local nk = key(nx, nz)
				if not seen[nk] and not blocked[nk] then
					seen[nk] = true
					queue[#queue + 1] = nk
				end
			end
		end
	end
	for _, f in fronts do
		if not seen[key(f.x, f.z)] then
			return false, (f :: any).index
		end
	end
	return true, nil
end

-- Yerleşim tamamen geçerli mi? (nil = geçerli; yoksa neden ve parça sırası)
function Decor.check(layout: Layout): (string?, number?)
	local blocked, fronts, reason, index = occupancy(layout)
	if reason then
		return reason, index
	end
	local ok, bad = reachable(blocked, fronts)
	if not ok then
		return "blocks_path", bad
	end
	return nil, nil
end

local function copyLayout(layout: Layout): Layout
	local result = table.create(#layout)
	for i, entry in layout do
		result[i] = { item = entry.item, x = entry.x, z = entry.z, rot = entry.rot }
	end
	return result
end

-- Yerleştirme: yeni yerleşim ya da (nil, neden). Neden: "unknown" | "bounds" | "reserved" |
-- "overlap" | "wall" | "front_blocked" | "blocks_path".
function Decor.place(layout: Layout, itemId: string, x: number, z: number, rot: number): (Layout?, string?)
	if not isPlaceable(BY_ID[itemId]) then
		return nil, "unknown"
	end
	if type(x) ~= "number" or type(z) ~= "number" or type(rot) ~= "number" or x ~= math.floor(x) or z ~= math.floor(z) or rot ~= math.floor(rot) then
		return nil, "bounds"
	end
	local result = copyLayout(layout)
	table.insert(result, { item = itemId, x = x, z = z, rot = rot % 4 })
	local reason = Decor.check(result)
	if reason then
		return nil, reason
	end
	return result, nil
end

-- Kaldırma: (yeni yerleşim, kaldırılan parça kimliği) ya da (nil, nil, "not_found").
function Decor.remove(layout: Layout, index: number): (Layout?, string?, string?)
	local entry = layout[index]
	if type(index) ~= "number" or not entry then
		return nil, nil, "not_found"
	end
	local result = copyLayout(layout)
	table.remove(result, index)
	return result, entry.item, nil
end

-- Kayıt onarımı (CafeSave Rules.validateLayout): sırayla yerleştirir; geçersiz ya da tavan üstü
-- parça depoya (removed). Bilinmeyen kimlik yerinde tutulur (etkisiz). Temiz yerleşimde değişmez.
function Decor.validate(layout: Layout): (Layout, { string }, { string })
	local result: Layout = {}
	local fixes: { string } = {}
	local removed: { string } = {}
	local counts: { [string]: number } = {}
	for _, entry in layout do
		local item = BY_ID[entry.item]
		if not item then
			table.insert(result, { item = entry.item, x = entry.x, z = entry.z, rot = entry.rot })
		elseif not isPlaceable(item) or (counts[entry.item] or 0) >= item.max then
			table.insert(removed, entry.item)
			table.insert(fixes, entry.item .. " fazla ya da yerleştirilemez, depoya alındı")
		else
			local attempt = copyLayout(result)
			table.insert(attempt, { item = entry.item, x = entry.x, z = entry.z, rot = entry.rot % 4 })
			local reason = Decor.check(attempt)
			if reason then
				table.insert(removed, entry.item)
				table.insert(fixes, ("%s geçersiz (%s), depoya alındı"):format(entry.item, reason))
			else
				result = attempt
				counts[entry.item] = (counts[entry.item] or 0) + 1
			end
		end
	end
	return result, fixes, removed
end

-- Puan ve gelir -----------------------------------------------------------------------------------

-- (dekor puanı ≤ 35, gelir bonusu ≤ 0.60). Bilinmeyen parçalar etkisiz. IncomeTick bunu kullanır.
function Decor.bonus(layout: Layout, counterLevel: number?): (number, number)
	local score, income = 0, 0
	for _, entry in layout do
		local item = BY_ID[entry.item]
		if isPlaceable(item) then
			score += (item :: Item).score
			income += (item :: Item).income
		end
	end
	local counter = BY_ID[Decor.COUNTER_ID]
	local level = math.clamp(math.floor(counterLevel or 0), 0, #Decor.COUNTER_LEVELS)
	score += counter.score * level
	income += counter.income * level
	return math.min(score, Decor.MAX_SCORE), math.min(math.floor(income * 1000 + 0.5) / 1000, Decor.MAX_INCOME)
end

-- Kafe çıktısı -----------------------------------------------------------------------------------

local function center(x: number, z: number): (number, number)
	local c = Decor.GRID.cell
	return c * x + c / 2, c * z + c / 2
end

export type Output = {
	pois: { any }, -- CatBehavior.Poi
	obstacles: { any }, -- CatBehavior.Rect (dünya koordinatı)
	seats: { any }, -- CafeCustomers.Seat
	decorScore: number,
	incomeBonus: number,
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number },
	entrance: { x: number, z: number },
}

-- CatBehavior ve CafeCustomers girdileri. Geçersiz parçalar atlanır (önce validate çağrılmalı).
function Decor.toCafe(layout: Layout, counterLevel: number?): Output
	local pois, obstacles, seats = {}, {}, {}
	local c = Decor.GRID.cell
	-- tezgâh engeli
	for _, zone in Decor.RESERVED do
		if not zone.walkable then
			table.insert(obstacles, { minX = zone.x0 * c, maxX = (zone.x1 + 1) * c, minZ = zone.z0 * c, maxZ = (zone.z1 + 1) * c })
		end
	end
	for index, entry in layout do
		local item = BY_ID[entry.item]
		if isPlaceable(item) then
			local it = item :: Item
			local r = footprint(it, entry)
			local minX, maxX, minZ, maxZ = r.x0 * c, (r.x1 + 1) * c, r.z0 * c, (r.z1 + 1) * c
			if not it.flat and not it.hang then
				table.insert(obstacles, { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ })
			end
			local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
			local fx, fz = frontCell(r, entry.rot)
			local ax, az = center(fx, fz)
			if it.poi then
				local spec = it.poi
				if spec.ys and #spec.ys > 1 then
					for k, y in spec.ys do
						table.insert(pois, { id = ("%d:%s:%d"):format(index, it.id, k), kind = spec.kind, x = cx, z = cz, y = y, capacity = 1, approachX = ax, approachZ = az })
					end
				else
					local y = if spec.ys then spec.ys[1] else 0
					table.insert(pois, { id = ("%d:%s:1"):format(index, it.id), kind = spec.kind, x = cx, z = cz, y = y, capacity = spec.capacity, approachX = ax, approachZ = az })
				end
			end
			for k = 1, it.seats or 0 do
				-- koltuklar masanın ön kenarı boyunca eşit aralıklı
				local t = (k - 0.5) / (it.seats :: number)
				local sx = if entry.rot % 2 == 0 then minX + (maxX - minX) * t else (if entry.rot == 1 then maxX else minX)
				local sz = if entry.rot % 2 == 1 then minZ + (maxZ - minZ) * t else (if entry.rot == 0 then minZ else maxZ)
				table.insert(seats, { id = ("%d:%s:%d"):format(index, it.id, k), x = sx, z = sz, catX = ax, catZ = az })
			end
		end
	end
	local score, income = Decor.bonus(layout, counterLevel)
	return {
		pois = pois,
		obstacles = obstacles,
		seats = seats,
		decorScore = score,
		incomeBonus = income,
		bounds = table.clone(Decor.BOUNDS),
		entrance = table.clone(Decor.ENTRANCE),
	}
end

-- Basit otomatik yerleştirme (simülasyon ve "Auto place" düğmesi): ön satırlardan başlayarak ilk
-- geçerli hücre ve yön. Bulamazsa nil.
function Decor.autoPlace(layout: Layout, itemId: string): Layout?
	local item = BY_ID[itemId]
	if not isPlaceable(item) then
		return nil
	end
	local it = item :: Item
	if it.hang then
		for _, rot in { 0, 1, 3, 2 } do
			local len = if rot % 2 == 0 then Decor.GRID.w else Decor.GRID.d
			for a = 0, len - it.w do
				local x = if rot == 0 or rot == 2 then a elseif rot == 1 then 0 else Decor.GRID.w - 1
				local z = if rot == 1 or rot == 3 then a elseif rot == 0 then Decor.GRID.d - 1 else 0
				local placed = Decor.place(layout, itemId, x, z, rot)
				if placed then
					return placed
				end
			end
		end
		return nil
	end
	local blocked = occupancy(layout)
	-- ucuz ön eleme (ayak izi ve ön hücre boş); yol kontrolü yalnızca adaylar için (Decor.place)
	local function free(x: number, z: number): boolean
		-- düz parçada ön eleme yok (kendi katmanı; kesin kontrol Decor.place)
		return inGrid(x, z) and (it.flat or not blocked[key(x, z)]) and reservedAt(x, z) == nil
	end
	for z = 2, Decor.GRID.d - 1, 3 do
		for x = 2, Decor.GRID.w - 1, 3 do
			for _, rot in { 0, 2, 1, 3 } do
				local r = footprint(it, { item = itemId, x = x, z = z, rot = rot })
				local ok = true
				for cx = r.x0, r.x1 do
					for cz = r.z0, r.z1 do
						if not free(cx, cz) then
							ok = false
						end
					end
				end
				if ok and needsFront(it) then
					local fx, fz = frontCell(r, rot)
					ok = inGrid(fx, fz) and not blocked[key(fx, fz)]
				end
				if ok then
					local placed = Decor.place(layout, itemId, x, z, rot)
					if placed then
						return placed
					end
				end
			end
		end
	end
	return nil
end

return Decor
