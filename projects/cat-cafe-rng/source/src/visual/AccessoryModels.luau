--!strict
-- Kedi aksesuarları (S5.3, yalnızca elmasla): Accessories.ITEMS'teki `style` + `color` → Blender modeli (AksesuarKit)
-- ya da yedek parça modeli, kedinin
-- iskeletine takılır (CatRig.attach; kafa, yüz, boyun, sırt). Ölçüler birim kedi uzayında (boyu 1.0), kafa ve
-- gövde mesh boyutlarından (CatMeshData) türetilir; look.size ile ölçeklenir. İleri = −Z.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatMeshData = require(script.Parent:WaitForChild("CatMeshData"))
local CatRig = require(script.Parent:WaitForChild("CatRig"))
local Accessories = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Accessories"))

local AccessoryModels = {}

local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder
local NEON, GLASS, METAL, FABRIC = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal, Enum.Material.Fabric
local UP = CFrame.Angles(0, 0, math.rad(90)) -- silindir ekseni X → Y
local FACE = CFrame.Angles(0, math.rad(90), 0) -- silindir ekseni X → Z (yüze bakan disk)

local function hex(s: string): Color3
	local ok, c = pcall(Color3.fromHex, s)
	return if ok then c else Color3.new(1, 1, 1)
end

type Ctx = {
	rig: CatRig.Rig,
	s: number,
	add: (
		bone: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?,
		transparency: number?
	) -> (),
}

-- Kafa ve gövde ölçüleri (birim uzay)
local function dims(rig: CatRig.Rig): (Vector3, Vector3)
	local head = CatMeshData.meshes.cat_head
	local torso = CatMeshData.meshes.cat_torso
	local hs = (head and head.size or Vector3.new(1.77, 1.33, 1.45)) * rig.k.head
	local ts = (torso and torso.size or Vector3.new(1.6, 1.4, 2.2)) * rig.k.torso
	return hs, ts
end

local function ring(
	c: Ctx,
	bone: string,
	center: CFrame,
	radius: number,
	n: number,
	ball: number,
	color: Color3 | { Color3 },
	material: Enum.Material?
)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local col = if typeof(color) == "Color3"
			then color
			else (color :: { Color3 })[(i - 1) % #(color :: { Color3 }) + 1]
		c.add(
			bone,
			Vector3.one * ball,
			center * CFrame.new(math.cos(a) * radius, 0, math.sin(a) * radius),
			col,
			material,
			BALL
		)
	end
end

local function eyes(): (Vector3, Vector3)
	local l = CatMeshData.face.eyeL
	local r = CatMeshData.face.eyeR
	return (if l then l[1] else Vector3.new(-0.32, 0.03, -0.64)), (if r then r[1] else Vector3.new(0.32, 0.03, -0.64))
end

local BUILD: { [string]: (Ctx, Color3, Vector3, Vector3) -> () } = {}

-- ── Kafa ──
local function top(hs: Vector3): number
	return hs.Y * 0.44
end

BUILD.beret = function(c, col, hs)
	c.add(
		"head",
		Vector3.new(0.95, 0.22, 0.95),
		CFrame.new(0.08, top(hs), 0.05) * CFrame.Angles(0, 0, math.rad(-12)),
		col,
		FABRIC,
		BALL
	)
	c.add(
		"head",
		Vector3.new(0.12, 0.14, 0.12),
		CFrame.new(0.1, top(hs) + 0.12, 0.05),
		col:Lerp(Color3.new(0, 0, 0), 0.2),
		FABRIC,
		BALL
	)
end
BUILD.crown_paper = function(c, col, hs)
	c.add("head", Vector3.new(0.22, 0.7, 0.7), CFrame.new(0, top(hs), 0.02) * UP, col, nil, CYL)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		c.add(
			"head",
			Vector3.new(0.12, 0.18, 0.12),
			CFrame.new(math.cos(a) * 0.33, top(hs) + 0.17, math.sin(a) * 0.33 + 0.02),
			col,
			nil,
			BALL
		)
	end
end
BUILD.chef_hat = function(c, col, hs)
	c.add("head", Vector3.new(0.24, 0.62, 0.62), CFrame.new(0, top(hs) + 0.02, 0.02) * UP, col, FABRIC, CYL)
	c.add("head", Vector3.new(0.78, 0.5, 0.78), CFrame.new(0, top(hs) + 0.34, 0.02), col, FABRIC, BALL)
end
BUILD.flower_crown = function(c, col, hs)
	ring(
		c,
		"head",
		CFrame.new(0, top(hs) - 0.02, 0.02),
		0.42,
		9,
		0.16,
		{ col, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 226, 120) }
	)
end
BUILD.witch_hat = function(c, col, hs)
	c.add("head", Vector3.new(0.06, 1.1, 1.1), CFrame.new(0, top(hs), 0.02) * UP, col, FABRIC, CYL)
	for i = 0, 3 do
		local r = 0.52 - i * 0.12
		c.add(
			"head",
			Vector3.new(0.2, r, r),
			CFrame.new(0.02 * i, top(hs) + 0.12 + i * 0.18, 0.02) * UP,
			col,
			FABRIC,
			CYL
		)
	end
	c.add(
		"head",
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.new(0.1, top(hs) + 0.82, 0.02),
		Color3.fromRGB(255, 220, 120),
		NEON,
		BALL
	)
end
BUILD.top_hat = function(c, col, hs)
	c.add("head", Vector3.new(0.06, 0.95, 0.95), CFrame.new(0, top(hs), 0.02) * UP, col, nil, CYL)
	c.add("head", Vector3.new(0.6, 0.58, 0.58), CFrame.new(0, top(hs) + 0.3, 0.02) * UP, col, nil, CYL)
	c.add(
		"head",
		Vector3.new(0.1, 0.6, 0.6),
		CFrame.new(0, top(hs) + 0.1, 0.02) * UP,
		Color3.fromRGB(255, 120, 160),
		FABRIC,
		CYL
	)
end
BUILD.halo = function(c, col, hs)
	ring(c, "head", CFrame.new(0, top(hs) + 0.3, 0.05), 0.36, 12, 0.1, col, NEON)
end
BUILD.crown_royal = function(c, col, hs)
	c.add("head", Vector3.new(0.2, 0.72, 0.72), CFrame.new(0, top(hs), 0.02) * UP, col, METAL, CYL)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		c.add(
			"head",
			Vector3.new(0.13, 0.13, 0.13),
			CFrame.new(math.cos(a) * 0.34, top(hs) + 0.16, math.sin(a) * 0.34 + 0.02),
			col,
			METAL,
			BALL
		)
	end
	c.add(
		"head",
		Vector3.new(0.12, 0.12, 0.08),
		CFrame.new(0, top(hs) + 0.02, -0.35),
		Color3.fromRGB(255, 80, 140),
		NEON,
		BALL
	)
end

-- ── Yüz ──
local function lens(c: Ctx, at: Vector3, radius: number, rim: Color3, glass: Color3, transparency: number)
	local cf = CFrame.new(at + Vector3.new(0, 0.02, -0.07))
	c.add("head", Vector3.new(0.04, radius * 2 + 0.06, radius * 2 + 0.06), cf * FACE, rim, METAL, CYL)
	c.add(
		"head",
		Vector3.new(0.05, radius * 2, radius * 2),
		cf * CFrame.new(0, 0, -0.01) * FACE,
		glass,
		GLASS,
		CYL,
		transparency
	)
end
BUILD.glasses_round = function(c, col)
	local l, r = eyes()
	lens(c, l, 0.2, col, Color3.fromRGB(220, 240, 255), 0.55)
	lens(c, r, 0.2, col, Color3.fromRGB(220, 240, 255), 0.55)
	c.add(
		"head",
		Vector3.new((r - l).Magnitude - 0.4, 0.04, 0.04),
		CFrame.new((l + r) / 2 + Vector3.new(0, 0.06, -0.09)),
		col,
		METAL
	)
end
BUILD.blush = function(c, col)
	local l, r = eyes()
	for _, e in { l, r } do
		c.add(
			"head",
			Vector3.new(0.26, 0.14, 0.04),
			CFrame.new(e + Vector3.new(math.sign(e.X) * 0.12, -0.2, -0.05)),
			col,
			nil,
			BALL,
			0.15
		)
	end
end
BUILD.star_glasses = function(c, col)
	local l, r = eyes()
	for _, e in { l, r } do
		lens(c, e, 0.22, col, col:Lerp(Color3.new(1, 1, 1), 0.4), 0.25)
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2 + math.pi / 2
			c.add(
				"head",
				Vector3.new(0.09, 0.09, 0.06),
				CFrame.new(e + Vector3.new(math.cos(a) * 0.26, math.sin(a) * 0.26 + 0.02, -0.08)),
				col,
				nil,
				BALL
			)
		end
	end
end
BUILD.monocle = function(c, col)
	local _, r = eyes()
	lens(c, r, 0.21, col, Color3.fromRGB(230, 245, 255), 0.6)
	c.add(
		"head",
		Vector3.new(0.02, 0.4, 0.02),
		CFrame.new(r + Vector3.new(0.2, -0.3, -0.04)) * CFrame.Angles(0, 0, math.rad(20)),
		col,
		METAL
	)
end
BUILD.heart_glasses = function(c, col)
	local l, r = eyes()
	for _, e in { l, r } do
		c.add("head", Vector3.new(0.2, 0.2, 0.06), CFrame.new(e + Vector3.new(-0.06, 0.05, -0.08)), col, nil, BALL, 0.1)
		c.add("head", Vector3.new(0.2, 0.2, 0.06), CFrame.new(e + Vector3.new(0.06, 0.05, -0.08)), col, nil, BALL, 0.1)
		c.add(
			"head",
			Vector3.new(0.2, 0.2, 0.06),
			CFrame.new(e + Vector3.new(0, -0.07, -0.08)) * CFrame.Angles(0, 0, math.rad(45)),
			col,
			nil,
			nil,
			0.1
		)
	end
end
BUILD.mask = function(c, col)
	local l, r = eyes()
	local mid = (l + r) / 2
	c.add(
		"head",
		Vector3.new((r - l).Magnitude + 0.5, 0.26, 0.06),
		CFrame.new(mid + Vector3.new(0, 0.04, -0.06)),
		col,
		FABRIC
	)
	for _, e in { l, r } do
		c.add(
			"head",
			Vector3.new(0.18, 0.12, 0.07),
			CFrame.new(e + Vector3.new(0, 0.04, -0.08)),
			Color3.fromRGB(30, 20, 40),
			nil,
			BALL
		)
	end
end
BUILD.visor = function(c, col)
	local l, r = eyes()
	local mid = (l + r) / 2
	c.add(
		"head",
		Vector3.new((r - l).Magnitude + 0.55, 0.2, 0.06),
		CFrame.new(mid + Vector3.new(0, 0.05, -0.09)),
		col,
		NEON,
		nil,
		0.25
	)
end
BUILD.eyepatch_galaxy = function(c, col)
	local l = eyes()
	c.add("head", Vector3.new(0.05, 0.32, 0.32), CFrame.new(l + Vector3.new(0, 0.03, -0.07)) * FACE, col, NEON, CYL)
	c.add(
		"head",
		Vector3.new(1.3, 0.04, 0.04),
		CFrame.new(l.X * 0.1, l.Y + 0.2, -0.3) * CFrame.Angles(0, 0, math.rad(-18)),
		Color3.fromRGB(40, 30, 60)
	)
end

-- ── Boyun ──
local function neckCf(c: Ctx): CFrame
	return CFrame.new(CatRig.neck(c.rig) + Vector3.new(0, -0.08, 0.12))
end
BUILD.bell_collar = function(c, col)
	local at = neckCf(c)
	ring(c, "body", at, 0.46, 12, 0.13, col, FABRIC)
	c.add("body", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(0, -0.1, -0.5), Color3.fromRGB(255, 205, 80), METAL, BALL)
end
BUILD.bandana = function(c, col)
	local at = neckCf(c)
	ring(c, "body", at, 0.46, 12, 0.12, col, FABRIC)
	c.add(
		"body",
		Vector3.new(0.42, 0.34, 0.1),
		at * CFrame.new(0, -0.18, -0.47) * CFrame.Angles(0, 0, math.rad(45)),
		col,
		FABRIC
	)
	c.add(
		"body",
		Vector3.new(0.12, 0.12, 0.11),
		at * CFrame.new(-0.08, -0.14, -0.49),
		Color3.new(1, 1, 1),
		FABRIC,
		BALL
	)
end
BUILD.bow_tie = function(c, col)
	local at = neckCf(c) * CFrame.new(0, -0.08, -0.5)
	c.add("body", Vector3.new(0.24, 0.18, 0.1), at * CFrame.new(-0.13, 0, 0), col, FABRIC, BALL)
	c.add("body", Vector3.new(0.24, 0.18, 0.1), at * CFrame.new(0.13, 0, 0), col, FABRIC, BALL)
	c.add("body", Vector3.new(0.1, 0.1, 0.1), at, col:Lerp(Color3.new(1, 1, 1), 0.2), FABRIC, BALL)
end
BUILD.scarf = function(c, col)
	local at = neckCf(c)
	ring(c, "body", at, 0.46, 10, 0.2, col, FABRIC)
	c.add(
		"body",
		Vector3.new(0.2, 0.46, 0.08),
		at * CFrame.new(0.28, -0.28, -0.4) * CFrame.Angles(0, 0, math.rad(-12)),
		col,
		FABRIC
	)
end
BUILD.pearls = function(c, col)
	ring(c, "body", neckCf(c), 0.47, 16, 0.1, col, nil)
end
BUILD.pendant_clover = function(c, col)
	local at = neckCf(c)
	ring(c, "body", at, 0.46, 14, 0.06, Color3.fromRGB(255, 220, 120), METAL)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2
		c.add(
			"body",
			Vector3.new(0.1, 0.1, 0.05),
			at * CFrame.new(math.cos(a) * 0.06, -0.18 + math.sin(a) * 0.06, -0.5),
			col,
			nil,
			BALL
		)
	end
end
BUILD.chain_gold = function(c, col)
	ring(c, "body", neckCf(c), 0.48, 14, 0.11, col, METAL)
end
BUILD.ruff_rainbow = function(c, col)
	ring(c, "body", neckCf(c), 0.5, 12, 0.24, {
		Color3.fromRGB(255, 140, 170),
		Color3.fromRGB(255, 220, 130),
		Color3.fromRGB(160, 235, 180),
		Color3.fromRGB(150, 200, 255),
		col,
	}, FABRIC)
end

-- ── Sırt ──
local function backCf(ts: Vector3): CFrame
	return CFrame.new(0, ts.Y * 0.46, 0.05)
end
BUILD.backpack = function(c, col, _hs, ts)
	c.add("body", Vector3.new(0.7, 0.5, 0.6), backCf(ts) * CFrame.new(0, 0.12, 0), col, FABRIC)
	c.add(
		"body",
		Vector3.new(0.72, 0.18, 0.62),
		backCf(ts) * CFrame.new(0, 0.38, 0),
		col:Lerp(Color3.new(1, 1, 1), 0.25),
		FABRIC
	)
end
local function wingPair(
	c: Ctx,
	ts: Vector3,
	col: Color3,
	size: Vector3,
	material: Enum.Material?,
	transparency: number?,
	tilt: number?
)
	for _, sx in { -1, 1 } do
		c.add(
			"body",
			size,
			backCf(ts)
				* CFrame.new(sx * 0.42, 0.25, 0.1)
				* CFrame.Angles(0, math.rad(sx * 20), math.rad(sx * (tilt or 25))),
			col,
			material,
			BALL,
			transparency
		)
	end
end
BUILD.wings_bee = function(c, col, _hs, ts)
	wingPair(c, ts, col, Vector3.new(0.5, 0.35, 0.08), GLASS, 0.35)
end
BUILD.cape = function(c, col, _hs, ts)
	c.add(
		"body",
		Vector3.new(1.0, 0.06, 1.3),
		backCf(ts) * CFrame.new(0, 0.02, 0.35) * CFrame.Angles(math.rad(-12), 0, 0),
		col,
		FABRIC
	)
end
BUILD.wings_butterfly = function(c, col, _hs, ts)
	wingPair(c, ts, col, Vector3.new(0.55, 0.45, 0.06), nil, 0.1, 30)
	wingPair(c, ts, col:Lerp(Color3.new(1, 1, 1), 0.35), Vector3.new(0.35, 0.3, 0.06), nil, 0.1, -10)
end
BUILD.wings_bat = function(c, col, _hs, ts)
	wingPair(c, ts, col, Vector3.new(0.65, 0.32, 0.06), nil, 0, 15)
end
BUILD.jetpack = function(c, col, _hs, ts)
	for _, sx in { -0.18, 0.18 } do
		c.add("body", Vector3.new(0.5, 0.26, 0.26), backCf(ts) * CFrame.new(sx, 0.2, 0.1) * UP, col, METAL, CYL)
		c.add(
			"body",
			Vector3.new(0.16, 0.2, 0.16),
			backCf(ts) * CFrame.new(sx, -0.12, 0.1),
			Color3.fromRGB(255, 160, 60),
			NEON,
			BALL,
			0.2
		)
	end
end
BUILD.wings_angel = function(c, col, _hs, ts)
	wingPair(c, ts, col, Vector3.new(0.75, 0.42, 0.1), nil, 0, 30)
	wingPair(c, ts, col, Vector3.new(0.5, 0.3, 0.1), nil, 0, 5)
end
BUILD.wings_phoenix = function(c, col, _hs, ts)
	wingPair(c, ts, col, Vector3.new(0.8, 0.45, 0.08), NEON, 0.1, 30)
	wingPair(c, ts, Color3.fromRGB(255, 210, 90), Vector3.new(0.5, 0.3, 0.08), NEON, 0.2, 5)
end

-- Blender aksesuarı (tools/blender/accessories.py → assemble.py aksesuar → HaritaKit.AK_<stil>; sunucu istemciye
-- ReplicatedStorage.AksesuarKit olarak kopyalar). Parçalar takma noktasına göre çizildi; "main*" parçaları eşyanın
-- rengini alır. Yoksa aşağıdaki parça modeli (BUILD) kullanılır.
local MAIN_MATERIAL: { [string]: Enum.Material } = {
	halo = NEON,
	visor = NEON,
	eyepatch_galaxy = NEON,
	wings_phoenix = NEON,
	crown_royal = METAL,
	chain_gold = METAL,
	monocle = METAL,
	glasses_round = METAL,
	jetpack = METAL,
	beret = FABRIC,
	chef_hat = FABRIC,
	witch_hat = FABRIC,
	bandana = FABRIC,
	scarf = FABRIC,
	cape = FABRIC,
	bow_tie = FABRIC,
	bell_collar = FABRIC,
	backpack = FABRIC,
}

local function kitModel(styleName: string): Model?
	local kit = ReplicatedStorage:FindFirstChild("AksesuarKit")
	local m = kit and kit:FindFirstChild("AK_" .. styleName)
	return if m and m:IsA("Model") then m else nil
end

-- Takma noktası (birim uzay): kafa tepesi, göz ortası, boyun halkası, sırt tepesi
local function anchor(rig: CatRig.Rig, slot: string, hs: Vector3, ts: Vector3): (string, CFrame)
	if slot == "head" then
		return "head", CFrame.new(0, top(hs), 0)
	elseif slot == "face" then
		local l, r = eyes()
		return "head", CFrame.new((l + r) / 2)
	elseif slot == "neck" then
		return "body", CFrame.new(CatRig.neck(rig) + Vector3.new(0, -0.08, 0.12))
	end
	return "body", backCf(ts)
end

local function tone(key: string, col: Color3): Color3?
	if key == "main" then
		return col
	elseif key == "mainLight" then
		return col:Lerp(Color3.new(1, 1, 1), 0.35)
	elseif key == "mainDark" then
		return col:Lerp(Color3.new(0, 0, 0), 0.25)
	elseif key == "mainGlass" then
		return col:Lerp(Color3.new(1, 1, 1), 0.3)
	end
	return nil
end

-- Aksesuarı kedinin iskeletine takar (bilinmeyen kimlik ya da stil: sessizce atlar).
function AccessoryModels.attach(rig: CatRig.Rig, id: string)
	local item = Accessories.item(id)
	if not item or (rig :: any).creature then
		return -- yaratıklar (Mythic+) kendine özgü; giydirme aksesuarı takılmaz
	end
	local s = rig.look.size
	local hs, ts = dims(rig)
	local col = hex(item.color)
	local model = kitModel(item.style)
	if model then
		local bone, at = anchor(rig, item.slot, hs, ts)
		for _, src in model:GetChildren() do
			if src:IsA("BasePart") then
				local p = src:Clone()
				p.Name = "Aksesuar_" .. id
				p.Size = src.Size * s
				p.CastShadow = false
				local c = tone(src.Name, col)
				if c then
					p.Color = c
					local m = MAIN_MATERIAL[item.style]
					if m and src.Name ~= "mainGlass" then
						p.Material = m
					end
				end
				CatRig.attach(rig, p, bone, at * src.CFrame)
			end
		end
		return
	end
	local build = BUILD[item.style]
	if not build then
		return
	end
	local ctx: Ctx = {
		rig = rig,
		s = s,
		add = function(bone, size, cf, color, material, shape, transparency)
			local p = Instance.new("Part")
			p.Name = "Aksesuar_" .. id
			if shape then
				p.Shape = shape
			end
			p.Size = size * s
			p.Color = color
			p.Material = material or Enum.Material.SmoothPlastic
			p.Transparency = transparency or 0
			p.CastShadow = false
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			CatRig.attach(rig, p, bone, cf)
		end,
	}
	build(ctx, col, hs, ts)
end

-- ── Katalog görünümü (tools/blender/catlooks.py → HaritaKit.KS_<görünüm>_<nokta> → ReplicatedStorage.KediSusKit) ──
-- Kedinin kendi katalog aksesuarı ve özel dönüşümü (Uncommon süs → Rare şapka → Epic hayvan kostümü → Legendary
-- temalı dönüşüm). Parçalar kafa/gövde ölçüsüne göre ölçeklenir (tombul ırkta da oturur). Yaratıklarda (Mythic+) yok.
local LOOK_SLOTS = { "head", "face", "neck", "back", "torso", "tail" }
-- Gövde parçaları kedinin dış çizgi kabuğunun dışında kalsın (kostüm gövdesi, çörek, mochi); Legendary dönüşümleri
-- uzaktan da okunsun diye büyütülür.
local SLOT_BOOST = { torso = 1.12 }
local LOOK_BOOST: { [string]: number } = {
	tiara = 1.35,
	bigFlower = 1.3,
	lionMane = 1.12,
	fruitHat = 1.2,
	cherries = 1.25,
	cupcake = 1.15,
	boba = 1.15,
	pudding = 1.2,
	cookie = 1.2,
	sushi = 1.3,
	donut = 1.1,
	mochi = 1.08,
	cloud = 1.1,
	sakura = 1.3,
}

local function lookAnchor(rig: CatRig.Rig, slot: string, hs: Vector3, ts: Vector3): (string, CFrame, Vector3)
	local k = rig.k
	if slot == "torso" then
		return "body", CFrame.new(0, 0, 0.05), k.torso
	elseif slot == "tail" then
		return "tail" .. rig.tailBones, CFrame.new(0, 0, 0.25 * k.tail.Z), Vector3.one
	end
	local bone, at = anchor(rig, slot, hs, ts)
	return bone, at, if bone == "head" then k.head else k.torso
end

local function lookTone(key: string, main: Color3, fur: Color3): Color3?
	if key == "fur" then
		return fur
	elseif key == "furLight" then
		return fur:Lerp(Color3.new(1, 1, 1), 0.4)
	elseif key == "furDark" then
		return fur:Lerp(Color3.new(0, 0, 0), 0.25)
	end
	return tone(key, main)
end

local function rgbList(v: any): Color3?
	if type(v) == "table" and type(v[1]) == "number" then
		return Color3.fromRGB(v[1], v[2], v[3])
	end
	return nil
end

function AccessoryModels.attachLook(rig: CatRig.Rig, cat: any)
	if (rig :: any).creature or type(cat) ~= "table" or type(cat.visual) ~= "table" then
		return
	end
	local kit = ReplicatedStorage:FindFirstChild("KediSusKit")
	if not kit then
		return
	end
	local visual = cat.visual
	local s = rig.look.size
	local hs, ts = dims(rig)
	for _, name in { visual.accessory, visual.special } do
		if type(name) == "string" then
			local hideEars = false
			for _, slot in LOOK_SLOTS do
				local model = kit:FindFirstChild(("KS_%s_%s"):format(name, slot))
				if model and model:IsA("Model") then
					hideEars = hideEars or model:GetAttribute("HideEars") == true
					local main = rgbList(visual.accessoryColor) or (model:GetAttribute("Main") :: Color3?) or Color3.fromRGB(240, 120, 160)
					local bone, at, scale = lookAnchor(rig, slot, hs, ts)
					scale *= (SLOT_BOOST[slot] or 1) * (LOOK_BOOST[name] or 1)
					for _, src in model:GetChildren() do
						if src:IsA("BasePart") then
							local p = src:Clone()
							p.Name = "Gorunum_" .. name
							p.Size = src.Size * scale * s
							p.CastShadow = false
							local c = lookTone(src.Name, main, rig.look.fur)
							if c then
								p.Color = c
							end
							local rel = src.CFrame
							CatRig.attach(rig, p, bone, at * CFrame.new(rel.Position * scale) * rel.Rotation)
						end
					end
				end
			end
			if hideEars then
				-- kapüşon kulakları kedinin kendi kulaklarını örter
				for _, part in rig.model:GetChildren() do
					if part:IsA("BasePart") and string.sub(part.Name, 1, 8) == "cat_ear_" then
						part.Transparency = 1
					end
				end
			end
		end
	end
end

-- "head=id,neck=id" (CafeCats "acc" özniteliği) → hepsini tak.
function AccessoryModels.attachList(rig: CatRig.Rig, list: any)
	if type(list) ~= "string" or list == "" then
		return
	end
	for pair in string.gmatch(list, "[^,]+") do
		local id = string.match(pair, "=(.+)$")
		if id then
			AccessoryModels.attach(rig, id)
		end
	end
end

return AccessoryModels
