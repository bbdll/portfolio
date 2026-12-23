--!strict
-- Kafe eşyası modelleri (sunucu çizimi + istemci yerleştirme hayaleti aynı modülü kullanır). Hepsi Blender'da
-- (tools/blender/decor.py → Import 3D → assemble.py dekor → HaritaKit.BL_<eşya>; istemcide ReplicatedStorage.DekorKit),
-- gerçek ölçüde ve ayak izine göre çizildi: ölçeklenmez, masa sandalyeleri SEATS noktalarında.
-- Model yerel ekseni: taban ortası orijinde, önü +Z. Yerleşimde yaw = 180 − rot × 90: rot 0 → önü −z (kapıya),
-- rot 1 → +x, rot 2 → +z, rot 3 → −x (Decor ön hücresi).

local DecorModels = {}

export type Spec = {
	y: number?, -- asılı eşyanın orta yüksekliği / tünek yüksekliği
	cat: string, -- rafta sekme
	name: string, -- görünen ad (İngilizce)
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Decor = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Decor"))

local CELL = 2

-- Eşya → rafta sekme ve görünen ad; asılı eşyada orta yükseklik (y).
DecorModels.SPECS = {
	cushion = { cat = "cat", name = "Cushion" },
	food_bowl = { cat = "cat", name = "Food Bowl" },
	table_2 = { cat = "seat", name = "Café Table" },
	cardboard_box = { cat = "cat", name = "Cardboard Box" },
	yarn_basket = { cat = "cat", name = "Yarn Basket" },
	scratch_post = { cat = "cat", name = "Scratch Post" },
	table_4 = { cat = "seat", name = "Big Table" },
	cat_bed = { cat = "cat", name = "Cat Bed" },
	water_fountain = { cat = "cat", name = "Water Fountain" },
	window_perch = { y = 3, cat = "cat", name = "Window Perch" },
	cat_tree_small = { cat = "cat", name = "Cat Tree" },
	heater = { cat = "cat", name = "Cozy Heater" },
	jukebox = { cat = "fun", name = "Jukebox" },
	cat_tree_tall = { cat = "cat", name = "Tall Cat Tree" },
	rug_round = { cat = "decor", name = "Round Rug" },
	plant_pot = { cat = "decor", name = "Potted Plant" },
	yarn_ball = { cat = "cat", name = "Yarn Ball" },
	armchair = { cat = "seat", name = "Armchair" },
	floor_lamp = { cat = "decor", name = "Floor Lamp" },
	sofa = { cat = "seat", name = "Comfy Sofa" },
	bench = { cat = "seat", name = "Bench" },
	rug_long = { cat = "decor", name = "Long Rug" },
	bookshelf = { cat = "decor", name = "Bookshelf" },
	cake_stand = { cat = "decor", name = "Cake Stand" },
	cat_condo = { cat = "cat", name = "Cat Condo" },
	fish_tank = { cat = "fun", name = "Fish Tank" },
	fireplace = { cat = "decor", name = "Fireplace" },
	piano = { cat = "fun", name = "Piano" },
	bar_stool = { cat = "seat", name = "Bar Stool" },
	coffee_table = { cat = "seat", name = "Coffee Table" },
	side_table = { cat = "decor", name = "Side Table" },
	bean_bag = { cat = "seat", name = "Bean Bag" },
	cat_pouf = { cat = "cat", name = "Cat Pouf" },
	mushroom_stool = { cat = "decor", name = "Mushroom Stool" },
	flower_pot = { cat = "decor", name = "Flower Pot" },
	plant_tall = { cat = "decor", name = "Tall Plant" },
	lantern = { cat = "decor", name = "Lantern" },
	balloons = { cat = "fun", name = "Balloons" },
	toy_box = { cat = "cat", name = "Toy Box" },
	cat_house = { cat = "cat", name = "Cat House" },
	donut_bed = { cat = "cat", name = "Donut Bed" },
	cat_tunnel = { cat = "cat", name = "Cat Tunnel" },
	cat_hammock = { cat = "cat", name = "Cat Hammock" },
	cabinet = { cat = "decor", name = "Cabinet" },
	coffee_machine = { cat = "decor", name = "Coffee Bar" },
	teacup_seat = { cat = "seat", name = "Teacup Seat" },
	pastry_case = { cat = "decor", name = "Pastry Case" },
	gumball_stand = { cat = "fun", name = "Gumball Stand" },
	claw_machine = { cat = "fun", name = "Claw Machine" },
	telescope = { cat = "fun", name = "Telescope" },
	photo_booth = { cat = "fun", name = "Photo Booth" },
	swing_seat = { cat = "fun", name = "Swing Seat" },
	painting_cat = { y = 8.6, cat = "wall", name = "Cat Painting" },
	painting_small = { y = 8.6, cat = "wall", name = "Little Painting" },
	wall_clock = { y = 10, cat = "wall", name = "Kitty Clock" },
	wall_shelf = { y = 7.4, cat = "wall", name = "Wall Shelf" },
	wall_plant = { y = 10, cat = "wall", name = "Hanging Plant" },
	mirror = { y = 8.2, cat = "wall", name = "Mirror" },
	garland = { y = 11.4, cat = "wall", name = "Fairy Lights" },
	window_round = { y = 8.6, cat = "wall", name = "Round Window" },
	window_tall = { y = 8.3, cat = "wall", name = "Tall Window" },
	neon_sign = { y = 10.6, cat = "wall", name = "Neon Sign" },
} :: { [string]: Spec }

-- Rafın sekmeleri (sıra)
DecorModels.CATEGORIES = {
	{ id = "seat", name = "Seats" },
	{ id = "cat", name = "Cat Stuff" },
	{ id = "decor", name = "Decor" },
	{ id = "wall", name = "Walls" },
	{ id = "fun", name = "Fun" },
}

-- Oturma noktaları (model yereli, taban ortası orijin, önü +Z): { x, z } → müşteri sandalyede, masaya bakar.
DecorModels.SEAT_Y = 1.72 -- sandalye minderinin üstü (decor.py chair seat)
DecorModels.SEATS = {
	table_2 = { { -2.05, 0 }, { 2.05, 0 } },
	table_4 = { { -2.75, 0 }, { 2.75, 0 }, { 0, -2.75 }, { 0, 2.75 } },
} :: { [string]: { { number } } }

DecorModels.BLENDER = "BL_"

-- Kütüphane modeli adları (sunucu bunları istemciye DekorKit olarak kopyalar)
function DecorModels.kitNames(): { string }
	local list = {}
	for id in DecorModels.SPECS do
		table.insert(list, DecorModels.BLENDER .. id)
	end
	return list
end

-- Eşya modeli: taban ortası orijinde, önü +Z. find: kütüphane modeli bulucu (sunucu: HaritaKit, istemci:
-- DekorKit). Model bulunamazsa nil.
function DecorModels.create(itemId: string, _w: number, d: number, find: (string) -> Instance?): Model?
	local spec = DecorModels.SPECS[itemId]
	local src = spec and find(DecorModels.BLENDER .. itemId)
	if not spec or not src or not src:IsA("Model") then
		return nil
	end
	local m = src:Clone()
	m.Name = itemId
	m:SetAttribute("Blender", true)
	m.PrimaryPart = nil
	m:PivotTo(CFrame.new(m:GetPivot().Position))
	-- taban ortası orijine. Asılı eşya: y = orta yüksekliği, arkası duvara (−Z kenarı) dayalı.
	-- Duvar önündeki zemin eşyası (kitaplık, şömine…): arkası duvara yaslanır.
	local box, bsize = m:GetBoundingBox()
	local item = Decor.item(itemId)
	local hang = item ~= nil and item.hang == true
	local againstWall = item ~= nil and (item.wall == true or hang)
	m.WorldPivot = CFrame.new(box.Position - Vector3.new(0, if hang then 0 else bsize.Y / 2, 0))
	local back = if againstWall then -(d * CELL / 2) + bsize.Z / 2 + 0.08 else 0
	m:PivotTo(CFrame.new(0, spec.y or 0, back))
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanTouch = false
			part.CastShadow = false
		end
	end
	return m
end

-- Yerleşim kaydı → yerel (iç mekân) CFrame: ayak izi ortası, yön.
function DecorModels.localFrame(x: number, z: number, rot: number, w: number, d: number): CFrame
	local r = rot % 4
	local fw, fd = w, d
	if r % 2 == 1 then
		fw, fd = d, w
	end
	return CFrame.new((x + fw / 2) * CELL, 0, (z + fd / 2) * CELL) * CFrame.Angles(0, math.rad(180 - r * 90), 0)
end

-- Oturma noktası (iç mekân yereli): masanın k. sandalyesi; konum (y = SEAT_Y) ve bakış (masanın ortasına).
function DecorModels.seat(itemId: string, k: number, x: number, z: number, rot: number): (Vector3?, Vector3?)
	local list = DecorModels.SEATS[itemId]
	local item = Decor.item(itemId)
	if not list or not item or #list == 0 then
		return nil, nil
	end
	local a = list[(k - 1) % #list + 1]
	local frame = DecorModels.localFrame(x, z, rot, item.w, item.d)
	local pos = frame:PointToWorldSpace(Vector3.new(a[1], DecorModels.SEAT_Y, a[2]))
	local center = frame.Position
	local look = Vector3.new(center.X - pos.X, 0, center.Z - pos.Z)
	return pos, if look.Magnitude > 1e-3 then look.Unit else Vector3.new(0, 0, 1)
end

-- Görünen ad
function DecorModels.name(itemId: string): string
	local spec = DecorModels.SPECS[itemId]
	return spec and spec.name or itemId
end

return DecorModels
