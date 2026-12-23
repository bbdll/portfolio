--!strict
-- Harita parkı (2026-09-30, kullanıcı: "haritanın etrafını doldur, boş yerlere atlıkarınca koy, hepsi Blender'da"):
-- meydan ile sınır duvarı arasındaki çayır üç temalı bölgeye ve yoğun bir kenar ormanına bölünür; boş kalan yerlere
-- Blender süsleri serpilir. Modeller HaritaKit.BL_<ad> (tools/blender/mapprops.py → assemble.py cila). Kit yoksa hiçbir
-- şey kurulmaz. Ayrıca: bulut denizi (duvarın dışı), iç içe geçen süslerin temizliği (declutter).
-- Canlandırma istemcide (MapLife.client): "KK_Don" etiketli modeller döner, "KK_Suzul" süzülür.

local CollectionService = game:GetService("CollectionService")

local MapKit = require(script.Parent:WaitForChild("MapKit"))

local MapPark = {}

MapPark.SPIN_TAG = "KK_Don"
MapPark.FLOAT_TAG = "KK_Suzul"

type Ctx = {
	gapAngle: (number) -> number,
	boundary: number, -- sınır duvarının yarıçapı
	plaza: number, -- meydan yarıçapı
}

local function polar(a: number, r: number, y: number): Vector3
	local t = math.rad(a)
	return Vector3.new(math.cos(t) * r, y, math.sin(t) * r)
end

-- Yüzü (+Z) hedef noktaya dönük yaw (derece).
local function yawToward(from: Vector3, to: Vector3): number
	local d = to - from
	return math.deg(math.atan2(d.X, d.Z))
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Görünmez çarpışma parçası (Blender süsleri çarpışmasız gelir).
local function collider(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame)
	local p = Instance.new("Part")
	p.Name = "Carpisma"
	p.Anchored = true
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Parent = parent
end

local function column(parent: Instance, base: Vector3, radius: number, height: number)
	collider(
		parent,
		Enum.PartType.Cylinder,
		Vector3.new(height, radius * 2, radius * 2),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	)
end

local function boxOf(parent: Instance, m: Model, shrink: number?)
	local cf, size = m:GetBoundingBox()
	local k = shrink or 0.85
	collider(parent, Enum.PartType.Block, Vector3.new(size.X * k, size.Y, size.Z * k), cf)
end

-- Oturulabilir bank yeri
local function seat(parent: Instance, cf: CFrame)
	local s = Instance.new("Seat")
	s.Name = "Oturak"
	s.Anchored = true
	s.Size = Vector3.new(2, 0.2, 2)
	s.CFrame = cf
	s.Transparency = 1
	s.CanTouch = true
	s.Parent = parent
end

-- ── doluluk: mevcut zemin eşyaları (daire listesi) ──────────────────────────────────────────────────────

type Spot = { x: number, z: number, r: number }

local function occupied(spots: { Spot }, p: Vector3, r: number): boolean
	for _, s in spots do
		local dx, dz = s.x - p.X, s.z - p.Z
		local rr = s.r + r
		if dx * dx + dz * dz < rr * rr then
			return true
		end
	end
	return false
end

local function take(spots: { Spot }, p: Vector3, r: number)
	table.insert(spots, { x = p.X, z = p.Z, r = r })
end

-- Kökteki (meydan, çevre, cutecore) zemine yakın her eşyanın izdüşümü.
local function scanGround(root: Instance, spots: { Spot })
	for _, name in { "Meydan", "Cevre", "Cutecore", "Park" } do
		local f = root:FindFirstChild(name)
		if f then
			for _, c in f:GetChildren() do
				local cf, size
				if c:IsA("Model") then
					cf, size = c:GetBoundingBox()
				elseif c:IsA("BasePart") then
					cf, size = c.CFrame, c.Size
				end
				if cf and size and cf.Position.Y - size.Y / 2 < 30 then
					local r = math.max(size.X, size.Z) / 2
					if r < 150 then -- meydan zemini ayrı
						take(spots, cf.Position, math.min(r, 70))
					end
				end
			end
		end
	end
end

-- ── yerleştirme ──────────────────────────────────────────────────────────────────────────────────────────

local function put(parent: Instance, name: string, pos: Vector3, yaw: number, scale: number?): Model?
	local m = MapKit.place(parent, "BL_" .. name, pos, { yaw = yaw, scale = scale or 1, shadow = true })
	return m
end

-- Kulübeye özgü küçük renk varyasyonu (yumak, bulut, hediye)
local function tint(m: Model, key: string, color: Color3)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == key then
			d.Color = color
		end
	end
end

local PASTEL = {
	Color3.fromRGB(255, 170, 205),
	Color3.fromRGB(170, 225, 255),
	Color3.fromRGB(200, 185, 250),
	Color3.fromRGB(170, 232, 205),
	Color3.fromRGB(255, 220, 140),
}

-- Lunapark: atlıkarınca (döner), dondurma standları, balon.
local function funFair(park: Folder, center: Vector3, spots: { Spot })
	local zone = folder(park, "Lunapark")
	local face = yawToward(center, Vector3.new(0, 0, 0))
	local front = CFrame.Angles(0, math.rad(face), 0) * Vector3.new(0, 0, 1)
	-- taban modelinin sınır kutusu öndeki basamakla 1.1 stud öne kayık (mapprops.carousel_base); dönen kısım
	-- tabanın 1.7 üstünden başlar
	local base = put(zone, "carousel_base", center + front * 1.1, face)
	local ride = put(zone, "carousel_ride", center + Vector3.new(0, 1.7, 0), face)
	if base then
		column(zone, center, 15.4, 1.7)
	end
	if ride then
		ride.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		ride:SetAttribute("Don", 14) -- derece/sn
		CollectionService:AddTag(ride, MapPark.SPIN_TAG)
		column(zone, center, 1.3, 20)
	end
	take(spots, center, 22)
	for _, off in { -1, 1 } do
		local p = center + (CFrame.Angles(0, math.rad(face), 0) * Vector3.new(off * 30, 0, 14))
		local m = put(zone, "icecream_stand", p, face)
		if m then
			boxOf(zone, m)
			take(spots, p, 7)
		end
	end
	for k = 0, 5 do -- girişte lambalar
		local p = center + (CFrame.Angles(0, math.rad(face), 0) * Vector3.new((k - 2.5) * 9, 0, 27))
		if put(zone, "lamp_cat", p, face) then
			column(zone, p, 0.4, 9)
		end
	end
end

-- Bahçe: kedili çeşme, çevresinde çiçek kemerleri, banklar ve tarhlar.
local function garden(park: Folder, center: Vector3, spots: { Spot })
	local zone = folder(park, "Bahce")
	local face = yawToward(center, Vector3.new(0, 0, 0))
	if put(zone, "fountain_cat", center, face) then
		column(zone, center, 9.8, 1.9)
		column(zone, center, 2.0, 9)
	end
	take(spots, center, 40)
	for k = 0, 3 do
		local a = face + k * 90
		local p = center + (CFrame.Angles(0, math.rad(a), 0) * Vector3.new(0, 0, 25))
		local arch = put(zone, "flower_arch", p, a + 90)
		if arch then
			for _, sx in { -1, 1 } do
				column(zone, p + (CFrame.Angles(0, math.rad(a + 90), 0) * Vector3.new(sx * 6, 0, 0)), 0.6, 6)
			end
		end
	end
	for k = 0, 7 do
		local a = face + 45 + k * 90 / 2
		if k % 2 == 0 then
			local p = center + (CFrame.Angles(0, math.rad(a), 0) * Vector3.new(0, 0, 15))
			local m = put(zone, "bench_cat", p, a + 180)
			if m then
				local cf = CFrame.new(p) * CFrame.Angles(0, math.rad(a + 180), 0)
				collider(zone, Enum.PartType.Block, Vector3.new(5.6, 1.6, 1.8), cf * CFrame.new(0, 0.8, 0))
				for _, sx in { -1.4, 1.4 } do
					seat(zone, cf * CFrame.new(sx, 1.7, 0))
				end
			end
		else
			put(zone, "flower_bed", center + (CFrame.Angles(0, math.rad(a), 0) * Vector3.new(0, 0, 33)), a)
		end
	end
	for k = 0, 3 do
		local a = face + 45 + k * 90
		local p = center + (CFrame.Angles(0, math.rad(a), 0) * Vector3.new(0, 0, 38))
		if put(zone, "lamp_cat", p, a + 180) then
			column(zone, p, 0.4, 9)
		end
	end
end

-- Kedi oyun alanı: dev kedi heykeli, dev yumaklar, hediye kuleleri, kedi mantar evleri.
local function playground(park: Folder, center: Vector3, spots: { Spot }, rng: Random)
	local zone = folder(park, "OyunAlani")
	local face = yawToward(center, Vector3.new(0, 0, 0))
	local statue = put(zone, "cat_statue", center, face, 1.3)
	if statue then
		column(zone, center, 5.4, 8)
	end
	take(spots, center, 12)
	local ring = {
		{ "yarn_giant", 20, 0 },
		{ "gift_stack", 22, 50 },
		{ "mushroom_cat", 26, 95 },
		{ "yarn_giant", 21, 140 },
		{ "gift_stack", 24, 190 },
		{ "mushroom_cat", 25, 235 },
		{ "yarn_giant", 22, 280 },
		{ "mushroom_cat", 27, 320 },
	}
	for i, e in ring do
		local a = face + e[3]
		local p = center + (CFrame.Angles(0, math.rad(a), 0) * Vector3.new(0, 0, e[2]))
		local m = put(zone, e[1], p, a + rng:NextNumber(-40, 40), rng:NextNumber(0.95, 1.25))
		if m then
			boxOf(zone, m, 0.8)
			if e[1] == "yarn_giant" then
				tint(m, "yarnPink", PASTEL[i % #PASTEL + 1])
				tint(m, "yarnDark", PASTEL[i % #PASTEL + 1]:Lerp(Color3.fromRGB(90, 60, 90), 0.25))
			elseif e[1] == "gift_stack" then
				tint(m, "giftA", PASTEL[(i + 1) % #PASTEL + 1])
			end
			take(spots, p, 7)
		end
	end
end

-- Duvar dibinde yoğun, pastel orman (patika ağızları açık kalır).
local function border(park: Folder, ctx: Ctx, spots: { Spot }, rng: Random)
	local zone = folder(park, "KenarOrman")
	local trees = { "puff_tree_pink", "puff_tree_mint", "puff_tree_lav", "puff_tree_pink", "lolli_tree" }
	local function nearPath(a: number): boolean
		for k = 0, 3 do
			local d = (a - ctx.gapAngle(k)) % 360
			if d > 180 then
				d = 360 - d
			end
			if d < 6 then
				return true
			end
		end
		return false
	end
	for row, radius in { ctx.boundary - 88, ctx.boundary - 58 } do
		local step = if row == 1 then 5 else 4
		local a = row * 2.2
		while a < 360 do
			local aa = a + rng:NextNumber(-1.2, 1.2)
			if not nearPath(aa) then
				local p = polar(aa, radius + rng:NextNumber(-6, 6), 0)
				if not occupied(spots, p, 5) then
					local name = trees[rng:NextInteger(1, #trees)]
					local s = rng:NextNumber(0.9, 1.45)
					if put(zone, name, p, rng:NextNumber(0, 360), s) then
						column(zone, p, 1.1 * s, 10 * s)
						take(spots, p, 5 * s)
					end
				end
			end
			a += step
		end
	end
	-- ağaç diplerinde çalılar
	for k = 0, 89 do
		local aa = k * 4 + rng:NextNumber(0, 3)
		if not nearPath(aa) then
			local p = polar(aa, ctx.boundary - 112 + rng:NextNumber(-8, 8), 0)
			if not occupied(spots, p, 3) then
				local m = put(zone, if k % 3 == 0 then "bush_pink" else "bush_round", p, rng:NextNumber(0, 360), rng:NextNumber(0.9, 1.4))
				if m then
					take(spots, p, 3.5)
				end
			end
		end
	end
end

-- Patikalar: dört yolun iki yanında kedi lambaları.
local function pathLamps(park: Folder, ctx: Ctx, spots: { Spot })
	local zone = folder(park, "Lambalar")
	for k = 0, 3 do
		local a = ctx.gapAngle(k)
		local r = ctx.plaza + 30
		while r < ctx.boundary - 130 do
			for _, side in { -1, 1 } do
				local p = polar(a, r, 0) + polar(a + 90, side * 12, 0)
				if not occupied(spots, p, 2) then
					if put(zone, "lamp_cat", p, yawToward(p, polar(a, r, 0))) then
						column(zone, p, 0.4, 9)
						take(spots, p, 2)
					end
				end
			end
			r += 46
		end
	end
end

-- Kalan boşluklara serpiştirme (Poisson benzeri ızgara; bölgelerden ve yollardan uzak).
local function scatter(park: Folder, ctx: Ctx, spots: { Spot }, rng: Random)
	local zone = folder(park, "Serpinti")
	local pool = {
		{ "bush_round", 26, 3.5, false },
		{ "bush_pink", 16, 3, false },
		{ "flower_bed", 16, 3, false },
		{ "rock_pastel", 8, 2.5, false },
		{ "puff_tree_pink", 6, 5, true },
		{ "puff_tree_mint", 6, 5, true },
		{ "puff_tree_lav", 6, 5, true },
		{ "lolli_tree", 6, 4, true },
		{ "mushroom_cat", 6, 4, true },
		{ "gift_stack", 3, 3, true },
		{ "yarn_giant", 3, 4, true },
	}
	local total = 0
	for _, e in pool do
		total += e[2]
	end
	local function pick()
		local x = rng:NextNumber(0, total)
		for _, e in pool do
			x -= e[2]
			if x <= 0 then
				return e
			end
		end
		return pool[1]
	end
	local cell = 24
	local lo, hi = ctx.plaza + 25, ctx.boundary - 125
	for gx = -hi, hi, cell do
		for gz = -hi, hi, cell do
			local p = Vector3.new(gx + rng:NextNumber(-9, 9), 0, gz + rng:NextNumber(-9, 9))
			local r = p.Magnitude
			if r > lo and r < hi and rng:NextNumber() < 0.36 then
				local a = math.deg(math.atan2(p.Z, p.X))
				local onPath = false
				for k = 0, 3 do
					local d = math.abs(((a - ctx.gapAngle(k)) + 180) % 360 - 180)
					if math.rad(d) * r < 16 then
						onPath = true
					end
				end
				local e = pick()
				if not onPath and not occupied(spots, p, e[3]) then
					local s = rng:NextNumber(0.85, 1.3)
					local m = put(zone, e[1], p, rng:NextNumber(0, 360), s)
					if m then
						if e[4] then
							if string.sub(e[1], 1, 4) == "puff" or e[1] == "lolli_tree" then
								column(zone, p, 1.0 * s, 10 * s)
							else
								boxOf(zone, m, 0.8)
							end
						end
						if e[1] == "yarn_giant" then
							tint(m, "yarnPink", PASTEL[rng:NextInteger(1, #PASTEL)])
						end
						take(spots, p, e[3] * s)
					end
				end
			end
		end
	end
end

-- Gökyüzünde süzülen kedi yüzlü sıcak hava balonları.
local function balloons(park: Folder, ctx: Ctx, rng: Random)
	local zone = folder(park, "Balonlar")
	for k = 0, 8 do
		local a = k * 40 + rng:NextNumber(-12, 12)
		local p = polar(a, rng:NextNumber(ctx.plaza + 90, ctx.boundary - 80), rng:NextNumber(70, 170))
		local m = put(zone, "balloon_hot", p, yawToward(p, Vector3.new(0, p.Y, 0)), rng:NextNumber(1.1, 1.6))
		if m then
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			tint(m, "envA", PASTEL[k % #PASTEL + 1])
			m:SetAttribute("Suzul", rng:NextNumber(2, 4))
			m:SetAttribute("Faz", rng:NextNumber(0, 6.28))
			CollectionService:AddTag(m, MapPark.FLOAT_TAG)
		end
	end
end

-- Duvarın dışı: bulut denizi (kullanıcı: "duvarların dışındaki koca yeşil alanı kaldır"). Ada bulutların üstünde.
function MapPark.clouds(root: Instance, islandRadius: number)
	if not MapKit.has("BL_cloud_a") then
		return
	end
	local zone = folder(root, "BulutDenizi")
	local rng = Random.new(8080)
	local names = { "cloud_a", "cloud_b", "cloud_c" }
	local tints = {
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(255, 232, 244),
		Color3.fromRGB(236, 228, 255),
		Color3.fromRGB(255, 244, 250),
	}
	local rings = {
		{ r = islandRadius - 10, n = 44, y = -18, s = { 1.6, 2.4 } }, -- adanın kenarını örter
		{ r = islandRadius + 160, n = 40, y = -40, s = { 2.2, 3.4 } },
		{ r = islandRadius + 420, n = 44, y = -70, s = { 2.8, 4.2 } },
		{ r = islandRadius + 760, n = 48, y = -110, s = { 3.5, 5.0 } },
	}
	for _, ring in rings do
		for k = 0, ring.n - 1 do
			local a = k * 360 / ring.n + rng:NextNumber(-3, 3)
			local p = polar(a, ring.r + rng:NextNumber(-40, 40), ring.y + rng:NextNumber(-10, 10))
			local m = MapKit.place(zone, "BL_" .. names[rng:NextInteger(1, #names)], p, {
				yaw = rng:NextNumber(0, 360),
				scale = rng:NextNumber(ring.s[1], ring.s[2]),
				shadow = false,
			})
			if m then
				tint(m, "cloud", tints[rng:NextInteger(1, #tints)])
			end
		end
	end
end

-- Terasın dev kedi kulakları (Blender). Dönüş: kuruldu mu (yoksa eski parça kulaklar kalır).
function MapPark.giantEar(parent: Instance, base: Vector3, toward: Vector3, roll: number): boolean
	local m = MapKit.place(parent, "BL_giant_ear", base, { yaw = yawToward(base, toward), height = 17, shadow = true })
	if not m then
		return false
	end
	m.Name = "DevKulak"
	m:PivotTo(m:GetPivot() * CFrame.Angles(0, 0, math.rad(roll)))
	return true
end

function MapPark.build(root: Instance, ctx: Ctx)
	if not MapKit.has("BL_carousel_base") then
		return
	end
	local park = folder(root, "Park")
	local rng = Random.new(3030)
	local spots: { Spot } = {}
	take(spots, Vector3.zero, ctx.plaza + 12)
	scanGround(root, spots)
	local mid = (ctx.plaza + ctx.boundary - 120) / 2 + 20
	funFair(park, polar(90, mid, 0), spots)
	garden(park, polar(-90, mid, 0), spots)
	playground(park, polar(180, mid, 0), spots, rng)
	pathLamps(park, ctx, spots)
	border(park, ctx, spots, rng)
	scatter(park, ctx, spots, rng)
	balloons(park, ctx, rng)
end

-- İç içe geçen süsleri temizler: bir ağaç/çalı/çiçek kümesi, yanındaki özel yapının (fotoğraf kalbi, kemer, köşk,
-- lunapark…) içine giriyorsa kaldırılır (kullanıcı 2026-09-30: "içine girme sorununu çöz").
local FILLER = { Agac_ = true, Cali_ = true, Mantar = true }
local FLOOR = {
	TerasHali = true, TerasMerkez = true, TerasTahta = true, TerasKorkuluk = true, TerasDirek = true,
	MeydanZemin = true, MeydanKenar = true, Desen = true, Tas = true, Carpisma = true, Tarh = true, TarhToprak = true,
	Cicek_Kume = true, PatiIzi = true, PatiIziParmak = true, Flama = true, FlamaIp = true,
}

local function isFiller(inst: Instance): boolean
	local n = inst.Name
	for prefix in FILLER do
		if string.sub(n, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function aabb(inst: Instance): (Vector3?, Vector3?)
	local cf, size
	if inst:IsA("Model") then
		local ok, c, s = pcall(function()
			return inst:GetBoundingBox()
		end)
		if not ok then
			return nil, nil
		end
		cf, size = c, s
	elseif inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	else
		return nil, nil
	end
	local half = Vector3.new(
		math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z,
		math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z,
		math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
	) / 2
	return cf.Position - half, cf.Position + half
end

function MapPark.declutter(root: Instance): number
	local removed = 0
	for _, area in { "Teras", "Cevre", "Cutecore", "Meydan" } do
		local f = root:FindFirstChild(area)
		if f then
			-- aday: doğrudan çocuklar ve alt klasörlerin (GokTakilma) çocukları
			local items: { Instance } = {}
			for _, c in f:GetChildren() do
				if c:IsA("Folder") then
					for _, cc in c:GetChildren() do
						table.insert(items, cc)
					end
				else
					table.insert(items, c)
				end
			end
			local features: { { Vector3 } } = {}
			local fillers: { Instance } = {}
			for _, it in items do
				if isFiller(it) then
					table.insert(fillers, it)
				elseif not FLOOR[it.Name] then
					local lo, hi = aabb(it)
					if lo and hi and (hi - lo).Magnitude < 120 then
						table.insert(features, { lo, hi })
					end
				end
			end
			for _, fl in fillers do
				local lo, hi = aabb(fl)
				if lo and hi then
					-- dolgu küçültülür: taç kenarlarının hafif değmesi sorun değil
					local c = (lo + hi) / 2
					local h = (hi - lo) / 2 * Vector3.new(0.7, 0.9, 0.7)
					local a, b = c - h, c + h
					for _, ft in features do
						local flo, fhi = ft[1], ft[2]
						if a.X < fhi.X and b.X > flo.X and a.Y < fhi.Y and b.Y > flo.Y and a.Z < fhi.Z and b.Z > flo.Z then
							fl:Destroy()
							removed += 1
							break
						end
					end
				end
			end
		end
	end
	return removed
end

return MapPark
