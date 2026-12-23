--!strict
-- Kafenin iç mekânı (Adopt Me evleri gibi ayrı, sıcak bir oda; dış kulübe CafeExterior). Kullanıcı
-- 2026-09-27: "ciddi anlamda küçült, kafe gibi hissettirsin; tavan biraz alçalabilir".
-- Yalnızca mimari: tahta zemin, pati desenli duvar kâğıdı + lambri, tavan kirişleri ve sarkan lambalar,
-- perdeli sahte pencereler (dışarısı görünmez), çift kapı (çıkış), arka duvarda kedi kulaklı tabela ve menü
-- tahtası, arka solda tezgâh ve bar tabureleri, duvarlarda yüksekte kedi resimleri. Mobilyaların hepsini
-- oyuncu satın alıp kendisi yerleştirir (yerleştirme modu; kullanıcı 2026-09-27).
-- Ayrılmış alanlar Decor.RESERVED ile aynı. Yerel eksen: x 0..56, z 0..44 (kapı ön ortada, z = 0).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Decor = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Decor"))
local CafeDecor = require(script.Parent:WaitForChild("CafeDecor"))
local MapKit = require(script.Parent:WaitForChild("MapKit"))
local Icons = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("UiIcons"))

local CafeShell = {}

CafeShell.W = 56 -- Decor.BOUNDS
CafeShell.D = 44
CafeShell.WALL_H = 16
CafeShell.DOOR_X0 = 24 -- Decor.RESERVED kapı hücreleri 12–15
CafeShell.DOOR_X1 = 32

export type Theme = {
	name: string,
	floor: Color3,
	floorMaterial: Enum.Material,
	wall: Color3,
	paper: Color3, -- duvar kâğıdı
	paw: Color3, -- kâğıttaki pati deseni
	wainscot: Color3,
	trim: Color3,
	awningA: Color3, -- perde, abajur, minder
	awningB: Color3,
	sign: Color3,
	signText: Color3,
	accent: Color3,
	glass: Color3,
	light: Color3,
	sofa: Color3,
}

-- Blender'da pişmiş iç mekân dokuları (tools/blender/interior.py; nötr açık, tema rengiyle boyanır).
-- Kullanıcı 2026-09-27: "kafe içlerini Blender ile yeniden tasarla; sahte cam, ışık çıksın ama cam olsun".
CafeShell.TEX = {
	floor_wood = "rbxassetid://83738187692404", -- 8 × 8 stud, şaşırtmalı tahta
	floor_tile = "rbxassetid://99007681129766", -- 8 × 8 stud, mermer karo
	wallpaper = "rbxassetid://139023067588516", -- 6 × 6 stud, çizgili, pati ve çiçek motifli
	wainscot = "rbxassetid://115264766702362", -- 4 × 4.4 stud, çerçeveli pano
	ceiling = "rbxassetid://125676300869109", -- 6 × 6 stud, dil-oluk tahta
	window = "rbxassetid://110535358221053", -- 7.2 × 9 kemerli pencere, içten aydınlık buzlu cam
	curtain_l = "rbxassetid://72573176123189", -- 2.4 × 9.6 kıvrımlı perde (sol)
	curtain_r = "rbxassetid://71855412166551",
	lightray = "rbxassetid://134209138324321", -- pencereden süzülen ışık huzmesi (Beam)
}

local function texture(p: BasePart, face: Enum.NormalId, id: string, u: number, v: number, tint: Color3): Texture
	local t = Instance.new("Texture")
	t.Texture = id
	t.Face = face
	t.StudsPerTileU = u
	t.StudsPerTileV = v
	t.Color3 = tint
	t.Parent = p
	return t
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Kafe basamakları (S2.5, 10 basamak): her basamak zemini, duvar kâğıdını, lambriyi, ışığı ve süsleri değiştirir;
-- yerleşim (Decor ızgarası) aynı kalır.
CafeShell.THEMES = {
	{
		name = "Corner Café",
		floor = rgb(214, 170, 124),
		floorMaterial = Enum.Material.WoodPlanks,
		wall = rgb(255, 244, 228),
		paper = rgb(255, 226, 234),
		paw = rgb(230, 150, 175),
		wainscot = rgb(176, 214, 196),
		trim = rgb(255, 255, 250),
		awningA = rgb(255, 176, 190),
		awningB = rgb(255, 250, 244),
		sign = rgb(255, 176, 190),
		signText = rgb(92, 58, 82),
		accent = rgb(92, 58, 82),
		glass = rgb(214, 236, 250),
		light = rgb(255, 214, 170),
		sofa = rgb(206, 190, 240),
	},
	{
		name = "Cozy Café",
		floor = rgb(200, 146, 96),
		floorMaterial = Enum.Material.WoodPlanks,
		wall = rgb(255, 238, 220),
		paper = rgb(255, 222, 200),
		paw = rgb(226, 160, 120),
		wainscot = rgb(214, 170, 120),
		trim = rgb(255, 248, 236),
		awningA = rgb(255, 190, 150),
		awningB = rgb(255, 240, 220),
		sign = rgb(255, 190, 150),
		signText = rgb(110, 64, 50),
		accent = rgb(120, 76, 60),
		glass = rgb(236, 226, 214),
		light = rgb(255, 200, 150),
		sofa = rgb(255, 214, 170),
	},
	{
		name = "Garden Café",
		floor = rgb(226, 196, 150),
		floorMaterial = Enum.Material.WoodPlanks,
		wall = rgb(240, 250, 236),
		paper = rgb(214, 238, 206),
		paw = rgb(150, 200, 150),
		wainscot = rgb(255, 255, 250),
		trim = rgb(255, 255, 255),
		awningA = rgb(170, 224, 170),
		awningB = rgb(255, 250, 244),
		sign = rgb(170, 224, 170),
		signText = rgb(60, 100, 70),
		accent = rgb(70, 120, 84),
		glass = rgb(220, 244, 226),
		light = rgb(255, 236, 190),
		sofa = rgb(190, 230, 190),
	},
	{
		name = "Lavender Lounge",
		floor = rgb(236, 228, 240),
		floorMaterial = Enum.Material.Marble,
		wall = rgb(244, 238, 255),
		paper = rgb(226, 212, 250),
		paw = rgb(170, 140, 220),
		wainscot = rgb(150, 120, 190),
		trim = rgb(255, 255, 255),
		awningA = rgb(200, 170, 240),
		awningB = rgb(250, 244, 255),
		sign = rgb(200, 170, 240),
		signText = rgb(80, 56, 120),
		accent = rgb(96, 66, 140),
		glass = rgb(230, 222, 250),
		light = rgb(240, 214, 255),
		sofa = rgb(176, 150, 230),
	},
	{
		name = "Golden Parlour",
		floor = rgb(250, 240, 222),
		floorMaterial = Enum.Material.Marble,
		wall = rgb(255, 250, 236),
		paper = rgb(255, 238, 190),
		paw = rgb(230, 190, 110),
		wainscot = rgb(240, 214, 150),
		trim = rgb(255, 214, 110),
		awningA = rgb(255, 214, 120),
		awningB = rgb(255, 250, 230),
		sign = rgb(255, 204, 90),
		signText = rgb(110, 76, 30),
		accent = rgb(170, 120, 50),
		glass = rgb(255, 246, 220),
		light = rgb(255, 220, 150),
		sofa = rgb(255, 226, 160),
	},
	{
		name = "Sakura Salon",
		floor = rgb(150, 100, 90),
		floorMaterial = Enum.Material.WoodPlanks,
		wall = rgb(255, 240, 244),
		paper = rgb(255, 214, 226),
		paw = rgb(240, 150, 180),
		wainscot = rgb(120, 80, 76),
		trim = rgb(255, 246, 248),
		awningA = rgb(255, 170, 196),
		awningB = rgb(255, 236, 242),
		sign = rgb(255, 170, 196),
		signText = rgb(100, 50, 70),
		accent = rgb(110, 60, 70),
		glass = rgb(255, 226, 236),
		light = rgb(255, 210, 220),
		sofa = rgb(255, 190, 210),
	},
	{
		name = "Moonlit Café",
		floor = rgb(80, 70, 110),
		floorMaterial = Enum.Material.WoodPlanks,
		wall = rgb(60, 64, 110),
		paper = rgb(70, 76, 130),
		paw = rgb(190, 200, 255),
		wainscot = rgb(44, 48, 86),
		trim = rgb(214, 220, 255),
		awningA = rgb(150, 160, 230),
		awningB = rgb(200, 206, 250),
		sign = rgb(150, 160, 230),
		signText = rgb(250, 250, 255),
		accent = rgb(220, 226, 255),
		glass = rgb(120, 130, 200),
		light = rgb(190, 200, 255),
		sofa = rgb(120, 110, 200),
	},
	{
		name = "Porcelain Palace",
		floor = rgb(244, 246, 252),
		floorMaterial = Enum.Material.Marble,
		wall = rgb(250, 252, 255),
		paper = rgb(226, 236, 255),
		paw = rgb(120, 150, 220),
		wainscot = rgb(255, 255, 255),
		trim = rgb(120, 150, 220),
		awningA = rgb(150, 180, 240),
		awningB = rgb(240, 246, 255),
		sign = rgb(150, 180, 240),
		signText = rgb(40, 70, 140),
		accent = rgb(60, 90, 170),
		glass = rgb(220, 232, 255),
		light = rgb(230, 240, 255),
		sofa = rgb(190, 210, 250),
	},
	{
		name = "Aurora Observatory",
		floor = rgb(70, 90, 110),
		floorMaterial = Enum.Material.Marble,
		wall = rgb(40, 60, 80),
		paper = rgb(60, 110, 120),
		paw = rgb(150, 255, 220),
		wainscot = rgb(90, 70, 140),
		trim = rgb(170, 255, 230),
		awningA = rgb(170, 140, 255),
		awningB = rgb(150, 250, 220),
		sign = rgb(120, 230, 210),
		signText = rgb(30, 40, 70),
		accent = rgb(200, 180, 255),
		glass = rgb(120, 200, 220),
		light = rgb(170, 255, 230),
		sofa = rgb(150, 120, 230),
	},
	{
		name = "Paw's Dream",
		floor = rgb(255, 236, 246),
		floorMaterial = Enum.Material.SmoothPlastic,
		wall = rgb(255, 250, 255),
		paper = rgb(236, 226, 255),
		paw = rgb(255, 150, 200),
		wainscot = rgb(170, 230, 250),
		trim = rgb(255, 255, 255),
		awningA = rgb(255, 170, 220),
		awningB = rgb(200, 240, 255),
		sign = rgb(255, 200, 120),
		signText = rgb(120, 60, 110),
		accent = rgb(150, 90, 200),
		glass = rgb(240, 230, 255),
		light = rgb(255, 220, 250),
		sofa = rgb(255, 200, 230),
	},
} :: { Theme }

type Props = { [string]: any }

local function part(parent: Instance, frame: CFrame, props: Props): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" and k ~= "At" then
			(p :: any)[k] = v
		end
	end
	p.CFrame = frame * (props.At :: CFrame)
	p.Parent = parent
	return p
end

-- Yerel kutu: merkez (x, y, z) ve boyut.
local function box(
	parent: Instance,
	frame: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	props: Props
): BasePart
	props.Size = Vector3.new(sx, sy, sz)
	props.At = CFrame.new(x, y, z)
	return part(parent, frame, props)
end

local function signText(board: BasePart, face: Enum.NormalId, text: string, color: Color3, stroke: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Yazi"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.9, 0.8)
	label.Position = UDim2.fromScale(0.05, 0.1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	if stroke then
		label.TextStrokeColor3 = stroke
		label.TextStrokeTransparency = 0
	end
	label.Parent = gui
end

-- Blender kafe parçası (HaritaKit.BL_<ad>; tools/blender/decor.py): gerçek ölçüde, taban ortası `at`ta; parça adı
-- renk anahtarıdır, `colors` temadan boyar. Model yoksa nil (çağıran eski parça sürümünü kurar).
local function blender(m: Model, frame: CFrame, name: string, at: Vector3, yaw: number, colors: { [string]: Color3 }): Model?
	local _, frameYaw = frame:ToEulerAnglesYXZ()
	local model = MapKit.place(
		m,
		"BL_" .. name,
		frame:PointToWorldSpace(at),
		{ scale = 1, yaw = yaw + math.deg(frameYaw), shadow = false }
	)
	if not model then
		return nil
	end
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and colors[p.Name] then
			p.Color = colors[p.Name]
		end
	end
	return model
end

-- Modeli, adı verilen parçanın merkezi dünya z'sine gelecek şekilde kaydırır (kapı kanadı duvar boşluğunda).
local function alignZ(model: Model, partName: string, z: number)
	local p = model:FindFirstChild(partName)
	if p and p:IsA("BasePart") then
		model:PivotTo(model:GetPivot() + Vector3.new(0, 0, z - p.Position.Z))
	end
end

-- Parçanın dünyada `dir` yönüne en çok bakan yüzü (tabela yazısı için).
local function faceToward(p: BasePart, dir: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -2
	for _, n in Enum.NormalId:GetEnumItems() do
		local d = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(dir)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end

-- Tebeşir menüsü: başlık ve içecekler, tebeşir renkleri.
local function menuText(board: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = board
	local lines = {
		{ "~ Menu ~", Color3.fromRGB(255, 214, 226), 0.24 },
		{ "Latte", Color3.fromRGB(255, 250, 240), 0.15 },
		{ "Cocoa", Color3.fromRGB(255, 236, 170), 0.15 },
		{ "Matcha", Color3.fromRGB(196, 240, 210), 0.15 },
		{ "Fish Cookies", Color3.fromRGB(200, 226, 255), 0.15 },
	}
	local y = 0.06
	for _, l in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.08, y)
		label.Size = UDim2.fromScale(0.84, l[3])
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = l[1]
		label.TextColor3 = l[2]
		label.Parent = gui
		y += l[3] + 0.01
	end
end

local function plant(parent: Instance, frame: CFrame, x: number, z: number, theme: Theme)
	local pot = part(parent, frame, {
		Name = "Saksi",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.2, 2.4, 2.4),
		At = CFrame.new(x, 1.1, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = theme.wainscot,
	})
	pot.Material = Enum.Material.SmoothPlastic
	for k, off in { Vector3.new(0, 3.1, 0), Vector3.new(0.7, 2.6, 0.4), Vector3.new(-0.6, 2.7, -0.5) } do
		part(parent, frame, {
			Name = "Yaprak",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (if k == 1 then 2.6 else 1.9),
			At = CFrame.new(x + off.X, off.Y, z + off.Z),
			Color = if k == 1 then Color3.fromRGB(140, 200, 140) else Color3.fromRGB(120, 184, 128),
			CanCollide = false,
		})
	end
end

-- Sahte pencere (Adopt Me gibi): opak, içten aydınlık gökyüzü geçişi ve parlama çizgileri; dışarısı görünmez.
local function fakeWindow(m: Model, frame: CFrame, center: Vector3, size: Vector3, face: Enum.NormalId)
	local pane = box(m, frame, center.X, center.Y, center.Z, size.X, size.Y, size.Z, {
		Name = "SahteCam",
		Color = Color3.fromRGB(214, 236, 252),
		CastShadow = false,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.Parent = pane
	local sky = Instance.new("Frame")
	sky.BorderSizePixel = 0
	sky.Size = UDim2.fromScale(1, 1)
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(178, 216, 250)),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(226, 238, 252)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 232, 242)),
	})
	gradient.Parent = sky
	for k, spec in { { 0.3, 0.16 }, { 0.52, 0.07 } } do
		local shine = Instance.new("Frame")
		shine.BorderSizePixel = 0
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(spec[1], 0.45)
		shine.Size = UDim2.fromScale(spec[2], 1.6)
		shine.Rotation = 28
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BackgroundTransparency = if k == 1 then 0.45 else 0.3
		shine.Parent = sky
	end
	return pane
end

-- Duvara asılı çerçeveli resim (ikon kedi resmi).
local function picture(
	m: Model,
	frame: CFrame,
	center: Vector3,
	size: number,
	face: Enum.NormalId,
	along: string,
	icon: string,
	theme: Theme
)
	local fx = if along == "x" then size + 0.6 else 0.25
	local fz = if along == "x" then 0.25 else size + 0.6
	box(m, frame, center.X, center.Y, center.Z, fx, size + 0.6, fz, { Name = "ResimCerceve", Color = theme.accent })
	local inner = box(
		m,
		frame,
		center.X + (if along == "z" then (if face == Enum.NormalId.Right then 0.1 else -0.1) else 0),
		center.Y,
		center.Z + (if along == "x" then (if face == Enum.NormalId.Back then -0.1 else 0.1) else 0),
		if along == "x" then size else 0.2,
		size,
		if along == "x" then 0.2 else size,
		{ Name = "Resim", Color = theme.wall }
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0.3
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = inner
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(0.9, 0.9)
	img.Position = UDim2.fromScale(0.05, 0.05)
	img.Image = Icons[icon] or ""
	img.ScaleType = Enum.ScaleType.Fit
	img.Parent = gui
end

-- Sarkan lamba ve bar taburesi: Blender modelleri (tools/blender/decor.py shell_lamp, bar_stool; HaritaKit.BL_*).
-- Abajur temanın tentesi, ampul temanın ışığı rengini alır.
local function pendant(m: Model, frame: CFrame, x: number, z: number, H: number, theme: Theme)
	local lamp = MapKit.place(m, "BL_shell_lamp", frame:PointToWorldSpace(Vector3.new(x, 0, z)), { scale = 1, shadow = false })
	if not lamp then
		return
	end
	lamp:PivotTo(lamp:GetPivot() + Vector3.new(0, H - lamp:GetExtentsSize().Y, 0))
	lamp.Name = "Lamba"
	for _, p in lamp:GetChildren() do
		if p:IsA("BasePart") and p.Name == "shade" then
			p.Color = theme.awningA
		elseif p:IsA("BasePart") and p.Name == "glow" then
			p.Color = theme.light
			local light = Instance.new("PointLight")
			light.Color = theme.light
			light.Range = 18
			light.Brightness = 0.55
			light.Shadows = false
			light.Parent = p
		end
	end
end

local function stool(m: Model, frame: CFrame, x: number, z: number, theme: Theme)
	local st = MapKit.place(m, "BL_bar_stool", frame:PointToWorldSpace(Vector3.new(x, 0, z)), { scale = 1, collide = true })
	if st then
		st.Name = "Tabure"
		for _, p in st:GetChildren() do
			if p:IsA("BasePart") and p.Name == "mint" then
				p.Color = theme.awningA
			end
		end
	end
end

local function kit(amb: Instance, frame: CFrame, name: string, at: Vector3, opts: { [string]: any })
	return MapKit.place(amb, name, frame:PointToWorldSpace(at), opts)
end

local SHELL = {
	Tavan = true,
	DuvarKagidi = true,
	Lambri = true,
	KapiUst = true,
	["Korniş"] = true,
	Supurgelik = true,
	SandalyeBandi = true,
	Zemin = true,
	KapiArka = true,
}

-- İç mekânı kurar. parent'ın altında "Ic" modeli olur; eskisi varsa silinir.
-- Dönen: model, çıkış tetikleyicisi (dokununca dışarı), giriş noktası (Attachment).
function CafeShell.build(parent: Instance, frame: CFrame, tier: number, title: string?): (Model, BasePart, Attachment)
	local theme = CafeShell.THEMES[math.clamp(tier, 1, #CafeShell.THEMES)]
	local old = parent:FindFirstChild("Ic")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Ic"
	local W, D, H = CafeShell.W, CafeShell.D, CafeShell.WALL_H
	local D0, D1 = CafeShell.DOOR_X0, CafeShell.DOOR_X1
	local cx, cz = W / 2, D / 2
	local lam = 4.4 -- lambri yüksekliği
	local paper = theme.paper

	-- zemin: tahta, kenarda koyu şerit
	local floor = box(m, frame, cx, -0.2, cz, W, 0.4, D, { Name = "Zemin", Color = theme.floor })
	local wood = theme.floorMaterial == Enum.Material.WoodPlanks
	texture(
		floor,
		Enum.NormalId.Top,
		if wood then CafeShell.TEX.floor_wood else CafeShell.TEX.floor_tile,
		8,
		8,
		theme.floor:Lerp(Color3.new(1, 1, 1), if wood then 0.08 else 0.25)
	)
	for _, e in { { cx, 0.6, W, 1.2 }, { cx, D - 0.6, W, 1.2 } } do
		box(m, frame, e[1], 0.02, e[2], e[3], 0.05, e[4], {
			Name = "ZeminSerit",
			Color = theme.floor:Lerp(Color3.new(0, 0, 0), 0.18),
			CanCollide = false,
		})
	end

	-- duvarlar: lambri, sandalye bandı, pati desenli kâğıt, süpürgelik
	local function wall(x: number, z: number, sx: number, sz: number, face: Enum.NormalId)
		local panel = box(m, frame, x, lam / 2, z, sx, lam, sz, { Name = "Lambri", Color = theme.wainscot })
		texture(panel, face, CafeShell.TEX.wainscot, 4, lam, theme.wainscot)
		local upper = box(m, frame, x, lam + (H - lam) / 2, z, sx, H - lam, sz, { Name = "DuvarKagidi", Color = paper })
		texture(upper, face, CafeShell.TEX.wallpaper, 6, 6, paper)
		box(
			m,
			frame,
			x,
			lam + 0.15,
			z,
			sx + (if sx > sz then 0 else 0.5),
			0.35,
			sz + (if sz > sx then 0 else 0.5),
			{ Name = "SandalyeBandi", Color = theme.trim }
		)
		box(
			m,
			frame,
			x,
			0.35,
			z,
			sx + (if sx > sz then 0 else 0.4),
			0.7,
			sz + (if sz > sx then 0 else 0.4),
			{ Name = "Supurgelik", Color = theme.trim }
		)
		box(
			m,
			frame,
			x,
			H - 0.4,
			z,
			sx + (if sx > sz then 0 else 0.8),
			0.8,
			sz + (if sz > sx then 0 else 0.8),
			{ Name = "Korniş", Color = theme.trim }
		)
	end
	wall(cx, D + 0.5, W + 1, 1, Enum.NormalId.Front) -- arka
	wall(-0.5, cz, 1, D, Enum.NormalId.Right) -- sol
	wall(W + 0.5, cz, 1, D, Enum.NormalId.Left) -- sağ
	for _, seg in { { 0, D0 }, { D1, W } } do -- ön (kapı iki yanı)
		local w = seg[2] - seg[1]
		wall((seg[1] + seg[2]) / 2, -0.5, w, 1, Enum.NormalId.Back)
	end
	-- kapı boşluğu kanat boyunda (10): üstünden ve kanatların arasından dışarısı görünmüyordu
	local overDoor = box(m, frame, cx, 10 + (H - 10) / 2, -0.5, D1 - D0, H - 10, 1, { Name = "KapiUst", Color = paper })
	texture(overDoor, Enum.NormalId.Back, CafeShell.TEX.wallpaper, 6, 6, paper)

	-- tavan: krem, kirişler, sarkan lambalar
	local ceiling =
		box(m, frame, cx, H + 0.25, cz, W + 2, 0.5, D + 2, { Name = "Tavan", Color = Color3.fromRGB(246, 232, 224) })
	texture(ceiling, Enum.NormalId.Bottom, CafeShell.TEX.ceiling, 6, 6, Color3.fromRGB(252, 242, 236))
	for x = 7, W - 7, 10.5 do
		local beam = box(
			m,
			frame,
			x,
			H - 0.5,
			cz,
			1.1,
			1,
			D,
			{ Name = "Kiris", Color = theme.floor:Lerp(Color3.new(0, 0, 0), 0.06), CanCollide = false }
		)
		beam.Material = Enum.Material.SmoothPlastic -- zemin dokusu kirişte çapraz kesiliyordu: düz ahşap rengi
	end
	for _, p in { { 14, 14 }, { 42, 14 }, { 28, 24 }, { 14, 32 }, { 42, 32 } } do
		pendant(m, frame, p[1], p[2], H, theme)
	end

	-- pencereler (sahte cam, Adopt Me gibi): Blender'da pişmiş kemerli pencere dışarıyı göstermez, içten
	-- aydınlık buzlu cam; odaya yumuşak SurfaceLight ve süzülen ışık huzmesi; iki yanda kıvrımlı perde + korniş
	local WIN_W, WIN_H, WIN_Y0 = 7.2, 9, 5
	local function window(at: Vector3, normal: Vector3, face: Enum.NormalId)
		-- at: duvar ortasında pencere merkezi (yükseklik hariç); normal: odaya doğru
		local along = Vector3.new(0, 1, 0):Cross(normal) -- odadan bakana göre sağ
		local surface = at + normal * 0.5 -- duvarın oda yüzü
		local function flat(name: string, center: Vector3, w: number, h: number): BasePart
			local size = if math.abs(normal.X) > 0.5 then Vector3.new(0.05, h, w) else Vector3.new(w, h, 0.05)
			return box(m, frame, center.X, center.Y, center.Z, size.X, size.Y, size.Z, {
				Name = name,
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			})
		end
		local cy = WIN_Y0 + WIN_H / 2
		local pane = flat("SahteCam", surface + normal * 0.04 + Vector3.new(0, cy, 0), WIN_W, WIN_H)
		-- Blender kemerli pencere (çerçeve, kayıtlar, eşik, saksı, korniş, bağlı perdeler); yoksa pişmiş doku
		local win = blender(m, frame, "shell_window", surface, math.deg(math.atan2(normal.X, normal.Z)), {
			frame = theme.trim,
			sill = theme.trim,
			rod = theme.accent,
			curtain = theme.awningA,
			curtainLight = theme.awningA:Lerp(Color3.new(1, 1, 1), 0.4),
		})
		local low = win and win:FindFirstChild("glassLow") :: BasePart?
		if win and low then
			-- cam duvarın hemen önünde (z çakışması yok); cam opak ve içten aydınlık (dışarısı görünmez)
			local target = frame:PointToWorldSpace(surface + normal * 0.03 + Vector3.new(0, WIN_Y0 + 2.7, 0))
			win:PivotTo(win:GetPivot() + (target - low.Position))
			for _, g in win:GetChildren() do
				if g:IsA("BasePart") and (g.Name == "glass" or g.Name == "glassLow" or g.Name == "glare") then
					g.Material = Enum.Material.SmoothPlastic
					g.Transparency = if g.Name == "glare" then 0.35 else 0
					g.Reflectance = 0
				end
			end
		else
			local decal = Instance.new("Decal")
			decal.Texture = CafeShell.TEX.window
			decal.Color3 = Color3.fromRGB(222, 228, 240) -- yakından bembeyaz patlamasın (bloom)
			decal.Face = face
			decal.Parent = pane
		end
		local glow = Instance.new("SurfaceLight")
		glow.Face = face
		glow.Angle = 75
		glow.Brightness = 0.6
		glow.Range = 16
		glow.Color = Color3.fromRGB(255, 244, 226)
		glow.Shadows = false
		glow.Parent = pane
		-- ışık huzmesi: pencereden odanın ortasına, tabana doğru
		local a0 = Instance.new("Attachment")
		a0.Name = "IsikBas"
		a0.Position = Vector3.new(0, 0.6, 0)
		a0.Parent = pane
		local a1 = Instance.new("Attachment")
		a1.Name = "IsikSon"
		a1.WorldPosition = (frame * CFrame.new(surface + normal * 11 + Vector3.new(0, 0.2, 0))).Position
		a1.Parent = pane
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Texture = CafeShell.TEX.lightray
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.FaceCamera = true
		beam.Width0 = WIN_W * 0.7
		beam.Width1 = WIN_W * 1.1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 248, 228))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Segments = 1
		beam.Parent = pane
		if win then
			return
		end
		-- pervaz: pencerenin altında odaya çıkan eşik, üstünde korniş çubuğu
		local sill = surface + normal * 0.35 + Vector3.new(0, WIN_Y0 + 0.05, 0)
		local sillSize = if math.abs(normal.X) > 0.5 then Vector3.new(0.7, 0.3, WIN_W + 0.6) else Vector3.new(WIN_W + 0.6, 0.3, 0.7)
		box(m, frame, sill.X, sill.Y, sill.Z, sillSize.X, sillSize.Y, sillSize.Z, {
			Name = "PencereEsigi",
			Color = theme.trim,
			CastShadow = false,
		})
		local rod = surface + normal * 0.45 + Vector3.new(0, WIN_Y0 + WIN_H + 0.55, 0)
		part(m, frame, {
			Name = "PerdeKornisi",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(WIN_W + 2.6, 0.26, 0.26),
			At = CFrame.new(rod) * CFrame.fromMatrix(Vector3.zero, along, Vector3.new(0, 1, 0)),
			Color = theme.accent,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
		for _, side in { -1, 1 } do
			local tip = rod + along * side * (WIN_W / 2 + 1.2)
			part(m, frame, {
				Name = "KornisUcu",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.5,
				At = CFrame.new(tip),
				Color = theme.accent,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CastShadow = false,
			})
			-- perde: dış kenar duvar tarafında, iç kenar bağla toplanmış (sol/sağ ayrı doku)
			local c = surface + normal * 0.3 + along * side * (WIN_W / 2 + 0.2) + Vector3.new(0, WIN_Y0 + 4.6, 0)
			local cur = flat("Perde", c, 2.4, 9.6)
			local d = Instance.new("Decal")
			d.Texture = if side < 0 then CafeShell.TEX.curtain_l else CafeShell.TEX.curtain_r
			d.Color3 = theme.awningA
			d.Face = face
			d.Parent = cur
		end
	end
	local L, R, F = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1)
	window(Vector3.new(-0.5, 0, 11), L, Enum.NormalId.Right)
	window(Vector3.new(-0.5, 0, 25), L, Enum.NormalId.Right)
	window(Vector3.new(W + 0.5, 0, 11), R, Enum.NormalId.Left)
	window(Vector3.new(W + 0.5, 0, 25), R, Enum.NormalId.Left)
	window(Vector3.new(11, 0, -0.5), F, Enum.NormalId.Back)
	window(Vector3.new(45, 0, -0.5), F, Enum.NormalId.Back)

	-- kapı: Blender çift kanat (çerçeve kulaklı, yuvarlak camlar, pati kulplar, üstte "Exit" levhası, paspas);
	-- model yoksa eski parça kapı
	local door = blender(m, frame, "shell_door", Vector3.new(cx, 0, 0), 0, {
		doorFrame = theme.accent,
		doorLeaf = theme.wainscot,
		doorPanel = theme.wainscot:Lerp(Color3.new(1, 1, 1), 0.3),
		doorMat = theme.awningA,
		exitPlate = theme.trim,
		signInner = theme.sign:Lerp(Color3.fromRGB(255, 120, 160), 0.5),
	})
	if door then
		alignZ(door, "doorLeaf", frame:PointToWorldSpace(Vector3.new(0, 0, -0.4)).Z)
		local plate = door:FindFirstChild("exitPlate") :: BasePart?
		if plate then
			signText(plate, faceToward(plate, frame.LookVector * -1), "Exit", theme.accent)
		end
	else
		for _, x in { D0, D1 } do
			box(m, frame, x, 5.5, -0.5, 1, 11, 1.4, { Name = "KapiDirek", Color = theme.accent })
		end
		for _, side in { -1, 1 } do
			local x = cx + side * (D1 - D0) / 4
			local leaf = box(
				m,
				frame,
				x,
				5,
				-0.6,
				(D1 - D0) / 2 - 0.2,
				10,
				0.3,
				{ Name = "KapiKanat", Color = theme.wainscot, CanCollide = false }
			)
			texture(leaf, Enum.NormalId.Back, CafeShell.TEX.wainscot, (D1 - D0) / 2 - 0.2, 5, theme.wainscot)
			fakeWindow(m, frame, Vector3.new(x, 7, -0.4), Vector3.new(2.4, 2.4, 0.2), Enum.NormalId.Back)
			part(m, frame, {
				Name = "KapiTopuz",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.7,
				At = CFrame.new(cx - side * 0.8, 4.6, -0.3),
				Color = Color3.fromRGB(255, 214, 120),
				Material = Enum.Material.Metal,
				CanCollide = false,
			})
		end
		local exitSign = box(m, frame, cx, 12.4, 0.1, 7, 1.6, 0.3, { Name = "CikisTabela", Color = theme.accent })
		signText(exitSign, Enum.NormalId.Back, "Exit", theme.trim)
		box(
			m,
			frame,
			cx,
			0.03,
			3,
			7,
			0.06,
			3.4,
			{ Name = "Paspas", Color = theme.awningA, Material = Enum.Material.Fabric, CanCollide = false }
		)
	end
	box(m, frame, cx, H / 2, -1.6, D1 - D0 + 2, H, 1, { Name = "KapiArka", Color = theme.wainscot:Lerp(Color3.new(0, 0, 0), 0.25) })
	local exit = box(
		m,
		frame,
		cx,
		3.5,
		-0.2,
		D1 - D0 - 1,
		7,
		1.4,
		{ Name = "CikisTetik", Transparency = 1, CanCollide = false, CanQuery = false }
	)

	-- arka duvar: Blender kafe tabelası (kedi kulaklı levha, patili rozetler) ve tebeşir menü panosu; yoksa eski parçalar
	local sign = blender(m, frame, "shell_sign", Vector3.new(cx, 0, D - 0.5), 180, {
		signPlate = theme.sign,
		signFrame = theme.accent,
		signBack = theme.trim,
		signEar = theme.sign,
		signInner = theme.sign:Lerp(Color3.fromRGB(255, 120, 160), 0.5),
	})
	if sign then
		sign:PivotTo(sign:GetPivot() + Vector3.new(0, H - 0.3 - sign:GetExtentsSize().Y, 0))
		local plate = sign:FindFirstChild("signPlate") :: BasePart?
		if plate then
			signText(plate, faceToward(plate, frame.LookVector), title or theme.name, theme.signText, theme.trim)
		end
	else
		local board = box(m, frame, cx, H - 3.2, D - 0.2, 18, 3, 0.5, { Name = "Tabela", Color = theme.sign })
		box(m, frame, cx, H - 3.2, D + 0.02, 19, 3.8, 0.3, { Name = "TabelaCerceve", Color = theme.accent })
		for _, side in { -1, 1 } do
			part(m, frame, {
				ClassName = "WedgePart",
				Name = "TabelaKulak",
				Size = Vector3.new(0.5, 2.4, 2.8),
				At = CFrame.new(cx + side * 6.5, H - 0.9, D - 0.2) * CFrame.Angles(0, math.rad(90 * side), 0),
				Color = theme.sign,
			})
		end
		signText(board, Enum.NormalId.Front, title or theme.name, theme.signText, theme.trim)
	end
	local menuBoard = blender(m, frame, "shell_menu", Vector3.new(7, 6.6, D - 0.4), 180, { pink = theme.awningA })
	local chalk = menuBoard and menuBoard:FindFirstChild("chalk") :: BasePart?
	if chalk then
		menuText(chalk, faceToward(chalk, frame.LookVector))
	else
		local menu = box(m, frame, 7, 9, D - 0.15, 9, 4, 0.3, { Name = "Menu", Color = Color3.fromRGB(70, 80, 76) })
		box(
			m,
			frame,
			7,
			9,
			D + 0.02,
			9.8,
			4.8,
			0.3,
			{ Name = "MenuCerceve", Color = theme.trim }
		)
		signText(menu, Enum.NormalId.Front, "Latte  Cocoa  Matcha", Color3.fromRGB(255, 250, 240))
	end

	-- tezgâh bölgesi (arka sol; Decor x 0..12, z 34..44): tezgâh modeli + bar tabureleri
	local amb = Instance.new("Folder")
	amb.Name = "Sus"
	amb.Parent = m
	for _, x in { 3, 6.5, 10 } do
		stool(m, frame, x, 36.4, theme)
	end

	-- Kafenin geri kalanı boş: oyuncu kendisi döşer (yerleştirme modu; kullanıcı 2026-09-27).

	local spawnHolder = box(
		m,
		frame,
		cx,
		0.2,
		5,
		0.2,
		0.2,
		0.2,
		{ Name = "GirisNokta", Transparency = 1, CanCollide = false, CanQuery = false }
	)
	local spawn = Instance.new("Attachment")
	spawn.Name = "Giris"
	spawn.Parent = spawnHolder

	-- üretilmiş tezgâh (HaritaKit)
	CafeDecor.counter(m, frame)
	CafeDecor.render(m, frame, Decor.DEFAULT_LAYOUT)

	-- Kabuk (tavan, duvarlar, zemin) gölge düşürür: güneş odaya sızıp her şeyi beyaza boğmaz, ışık pencerelerden
	-- ve lambalardan gelir (2026-09-27). Eşyalar ve süsler gölge düşürmez: aydınlık, pastel oda.
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = SHELL[d.Name] == true
		end
	end
	m.Parent = parent
	return m, exit, spawn
end

return CafeShell
