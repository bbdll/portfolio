--!strict
-- Kedi Ağacı Şehri (harita kararı B, 2026-09-26): ortada dev bir tırmalama gövdesi, çevresinde
-- sarmal rampa, rampanın geçtiği 8 platformda kafeler, tepede etkinlik terası, tabanda meydan.
-- Tamamen koddan kurulur (hazır model yok). Sunucu açılışta kurar; Studio'da düzenleme modunda da
-- çağrılabilir: require(...CatTreeMap).build()
--
-- Kafe yerel ekseni (Decor ızgarası ve CatBehavior ile aynı): x 0..48 (teğet), z 0..40 (dışa doğru),
-- y 0 = kafe zemininin üstü. Ön cephe (z = 0) gövdeye ve rampaya bakar; kapı x 22..28.

local Workspace = game:GetService("Workspace")

local CafeShell = require(script.Parent:WaitForChild("CafeShell"))
local CafeExterior = require(script.Parent:WaitForChild("CafeExterior"))
local MapKit = require(script.Parent:WaitForChild("MapKit"))
local MapPark = require(script.Parent:WaitForChild("MapPark"))

local CatTreeMap = {}

CatTreeMap.FOLDER = "KediAgaci"
CatTreeMap.TRUNK_RADIUS = 56 -- "kocaman", bulutların üstüne çıkar (kullanıcı, 2026-09-26)
CatTreeMap.RAMP_INNER = 56
CatTreeMap.RAMP_OUTER = 72
CatTreeMap.CAFE_COUNT = 8 -- sunucu 8 kişilik (kullanıcı kararı, 2026-09-26): oyuncu başına bir kafe
CatTreeMap.START_ANGLE = -90 -- 1. kafenin açısı (derece)
CatTreeMap.ANGLE_STEP = 90 -- 1,5 tur: aynı yöndeki iki kafe arasında 144 stud boşluk (ferahlık)
CatTreeMap.FIRST_FLOOR = 36
CatTreeMap.RISE_PER_DEGREE = 36 / 90 -- rampa eğimi sabit (~24°); rampada hız artışı var
CatTreeMap.FLOOR_STEP = CatTreeMap.ANGLE_STEP * CatTreeMap.RISE_PER_DEGREE
CatTreeMap.PLATFORM_CENTER = 132 -- yuvarlak platform merkezinin gövdeye uzaklığı
CatTreeMap.PLATFORM_RADIUS = 30
CatTreeMap.COTTAGE_W = CafeExterior.W * CafeExterior.SCALE -- dış kulübe (iç mekân ayrı ve büyük: CafeShell)
CatTreeMap.COTTAGE_D = CafeExterior.D * CafeExterior.SCALE
CatTreeMap.COTTAGE_FRONT = CatTreeMap.PLATFORM_CENTER - CatTreeMap.COTTAGE_D / 2 + 4 -- önünde veranda
CatTreeMap.TERRACE_Y = 520 -- bulut denizinin (330–370) üstünde: Cloud Lounge
CatTreeMap.CLOUD_Y = 350
CatTreeMap.SPEED_TAG = "HizRampa"
CatTreeMap.TERRACE_RADIUS = 96
-- İç mekânlar (Adopt Me evleri gibi): kapıdan girilince ışınlanılan büyük odalar, haritanın çok üstünde.
CatTreeMap.INTERIOR_W = 56 -- kullanıcı 2026-09-27: küçük, sıcak kafe; Decor ızgarası 28 × 22 hücre
CatTreeMap.INTERIOR_D = 44
CatTreeMap.INTERIOR_Y = 1200
CatTreeMap.INTERIOR_SPACING = 480
CatTreeMap.INTERIOR_X = 12000

-- Pastel palet (taslak v2.2 stil rehberi)
local C = {
	sisal = Color3.fromRGB(255, 214, 224), -- cutecore: pembe şeker direği gibi gövde
	sisalDark = Color3.fromRGB(244, 180, 202),
	sisalLight = Color3.fromRGB(255, 246, 240),
	board = Color3.fromRGB(236, 214, 182),
	carpets = {
		Color3.fromRGB(255, 196, 206), -- pudra
		Color3.fromRGB(182, 230, 206), -- nane
		Color3.fromRGB(206, 190, 240), -- lavanta
		Color3.fromRGB(255, 226, 150), -- tereyağı
		Color3.fromRGB(176, 214, 246), -- bebek mavisi
		Color3.fromRGB(255, 206, 170), -- şeftali
		Color3.fromRGB(214, 236, 170), -- fıstık
		Color3.fromRGB(246, 190, 232), -- orkide
	},
	ramp = Color3.fromRGB(255, 240, 238),
	rampEdge = Color3.fromRGB(206, 190, 240),
	rail = Color3.fromRGB(255, 244, 232),
	plaza = Color3.fromRGB(246, 232, 214),
	plazaEdge = Color3.fromRGB(226, 204, 178),
	plum = Color3.fromRGB(92, 58, 82),
	pink = Color3.fromRGB(255, 170, 190),
	cream = Color3.fromRGB(255, 248, 236),
	leaf = Color3.fromRGB(168, 226, 190),
	leafDark = Color3.fromRGB(118, 180, 120),
	blossom = Color3.fromRGB(255, 200, 214),
	bark = Color3.fromRGB(150, 110, 84),
	cloud = Color3.fromRGB(255, 255, 255),
	lavender = Color3.fromRGB(214, 196, 246),
	butter = Color3.fromRGB(255, 232, 160),
	baby = Color3.fromRGB(186, 222, 250),
	ink = Color3.fromRGB(70, 48, 66),
}
CatTreeMap.PALETTE = C

type Props = { [string]: any }

local function part(parent: Instance, props: Props): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end
CatTreeMap.part = part

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Dikey silindir: Roblox silindirinin ekseni X'tir, Z etrafında 90° döndürülür.
local function cylinder(parent: Instance, center: Vector3, radius: number, height: number, props: Props): BasePart
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, radius * 2, radius * 2)
	props.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	return part(parent, props)
end
CatTreeMap.cylinder = cylinder

local function polar(angleDeg: number, radius: number, y: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * radius, y, math.sin(a) * radius)
end

-- Kafe i (1..8) ------------------------------------------------------------------------------------

-- Cutecore yardımcıları -------------------------------------------------------------------------

-- Puf kalp: iki top + 45° dönük kutu. cf kalbin merkezi; yüzü cf'nin -Z yönüne bakar.
function CatTreeMap.heart(parent: Instance, cf: CFrame, size: number, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Kalp"
	for _, sx in { -1, 1 } do
		part(m, {
			Name = "KalpTop",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * 0.62,
			CFrame = cf * CFrame.new(sx * size * 0.2, size * 0.12, 0),
			Color = color,
			CanCollide = false,
		})
	end
	part(m, {
		Name = "KalpUc",
		Size = Vector3.new(size * 0.56, size * 0.56, size * 0.44),
		CFrame = cf * CFrame.new(0, -size * 0.16, 0) * CFrame.Angles(0, 0, math.rad(45)),
		Color = color,
		CanCollide = false,
	})
	m.Parent = parent
	return m
end

-- Yumuşak parıltı (motorun yerleşik parıltı dokusu; hazır model değil).
function CatTreeMap.sparkles(holder: Instance, color: Color3, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Parilti"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = rate
	e.Lifetime = NumberRange.new(1.5, 2.8)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.Parent = holder
	return e
end

function CatTreeMap.label(board: BasePart, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.9, 0.78)
	t.Position = UDim2.fromScale(0.05, 0.11)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
end

function CatTreeMap.cafeAngle(i: number): number
	return CatTreeMap.START_ANGLE + (i - 1) * CatTreeMap.ANGLE_STEP
end

function CatTreeMap.cafeHeight(i: number): number
	return CatTreeMap.FIRST_FLOOR + (i - 1) * CatTreeMap.FLOOR_STEP
end

local function radial(i: number): (Vector3, Vector3)
	local a = math.rad(CatTreeMap.cafeAngle(i))
	return Vector3.new(math.cos(a), 0, math.sin(a)), Vector3.new(math.sin(a), 0, -math.cos(a))
end

-- Dış kulübenin yerel çerçevesi: orijin ön-sol köşe, zemin üstü; +z dışa doğru, ön cephe gövdeye bakar.
function CatTreeMap.cafeFrame(i: number): CFrame
	local out, xAxis = radial(i)
	local origin = out * CatTreeMap.COTTAGE_FRONT
		- xAxis * (CatTreeMap.COTTAGE_W / 2)
		+ Vector3.new(0, CatTreeMap.cafeHeight(i), 0)
	return CFrame.fromMatrix(origin, xAxis, Vector3.yAxis)
end

-- İç mekânın yerel çerçevesi: orijin ön-sol köşe, zemin üstü; kapı ön ortada (z = 0), +z içeri.
-- Decor ızgarası ve CatBehavior bu eksende çalışır (0..INTERIOR_W, 0..INTERIOR_D).
function CatTreeMap.interiorFrame(i: number): CFrame
	-- çok uzakta: haritadan hiç görünmez (pus gizler), Adopt Me evleri gibi
	local x = CatTreeMap.INTERIOR_X + (i - 1) * CatTreeMap.INTERIOR_SPACING
	return CFrame.new(x, CatTreeMap.INTERIOR_Y, 0)
end

-- Rampa: tek eğimli sarmal. 1. kafenin 90° gerisinde yerden başlar, son kafeden 90° sonra terasa varır.
function CatTreeMap.rampStart(): number
	return CatTreeMap.cafeAngle(1) - CatTreeMap.FIRST_FLOOR / CatTreeMap.RISE_PER_DEGREE
end

function CatTreeMap.rampEnd(): number
	return CatTreeMap.rampStart() + CatTreeMap.TERRACE_Y / CatTreeMap.RISE_PER_DEGREE
end

function CatTreeMap.rampHeight(angle: number): number
	local h = (angle - CatTreeMap.rampStart()) * CatTreeMap.RISE_PER_DEGREE
	return math.clamp(h, 0, CatTreeMap.TERRACE_Y)
end

-- Parçalar -----------------------------------------------------------------------------------------

local PASTELS = {
	Color3.fromRGB(255, 190, 206),
	Color3.fromRGB(255, 226, 150),
	Color3.fromRGB(206, 190, 240),
	Color3.fromRGB(176, 214, 246),
	Color3.fromRGB(255, 255, 250),
	Color3.fromRGB(255, 206, 170),
}

-- Meydan yolları arasındaki açılar: kafe yönlerinin tam ortası (üstte platform yok, gökyüzü açık).
local function gapAngle(k: number): number
	return CatTreeMap.cafeAngle(1) - CatTreeMap.ANGLE_STEP / 2 + k * CatTreeMap.ANGLE_STEP
end

local function flowerCluster(
	parent: Instance,
	center: Vector3,
	radius: number,
	count: number,
	color: Color3,
	rng: Random
)
	if MapKit.has("Cicek_Kume") then
		for _ = 1, math.max(1, math.floor(count / 6)) do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = math.sqrt(rng:NextNumber()) * radius
			MapKit.place(
				parent,
				"Cicek_Kume",
				center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r),
				{ height = rng:NextNumber(2.2, 3.4), yaw = rng:NextNumber(0, 360) }
			)
		end
		return
	end
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = math.sqrt(rng:NextNumber()) * radius
		local p = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		part(parent, {
			Name = "Yaprak",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.4, 0.9, 1.4),
			CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)),
			Color = C.leaf,
			CanCollide = false,
			CastShadow = false,
		})
		part(parent, {
			Name = "Cicek",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * rng:NextNumber(0.7, 1.1),
			CFrame = CFrame.new(p + Vector3.new(0, 0.9, 0)),
			Color = color,
			CanCollide = false,
			CastShadow = false,
		})
	end
end
CatTreeMap.flowerCluster = flowerCluster

local function buildGround(root: Instance)
	local terrain = Workspace.Terrain
	-- Gökyüzü adası (kullanıcı 2026-09-30: "duvarların dışındaki koca yeşil alanı kaldır"): çayır yalnızca sınır
	-- duvarının biraz dışına kadar, yuvarlak; dışı bulut denizi (MapPark.clouds). FillBlock yüzeyi tam y = 0'a oturur
	-- (FillCylinder 4 stud ızgarada ±2 yuvarlar): ada 16 stud'luk şeritlerle çizilir.
	local island = CatTreeMap.ISLAND_RADIUS
	local strip = 16
	for x = -island, island - strip, strip do
		local cx = x + strip / 2
		local half = math.sqrt(math.max(0, island * island - cx * cx))
		if half > 4 then
			terrain:FillBlock(CFrame.new(cx, -8, 0), Vector3.new(strip, 12, half * 2), Enum.Material.Grass)
		end
	end
	-- adanın altı: aşağı doğru daralan toprak koni (yukarıdan bakınca kenarı bulutlar örter)
	for k = 1, 4 do
		local r = island - k * 70
		terrain:FillCylinder(CFrame.new(0, -14 - k * 18, 0), 20, r, Enum.Material.Ground)
	end
	-- meydanın altı toprak: çim yaprakları taş zemini örtmesin
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(164, 218, 140))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(196, 170, 140))
	-- gölet (meydanın uzağında, bir yol ucunda)
	local pond = polar(gapAngle(2), 330, 0)
	terrain:FillCylinder(CFrame.new(pond + Vector3.new(0, -4.5, 0)), 5, 48, Enum.Material.Water)

	local plaza = folder(root, "Meydan")
	local rng = Random.new(7)
	cylinder(plaza, Vector3.new(0, -0.2, 0), 178, 0.8, { Color = C.plazaEdge, Name = "MeydanKenar" })
	cylinder(
		plaza,
		Vector3.new(0, -0.05, 0),
		175,
		0.8,
		{ Color = C.plaza, Name = "MeydanZemin", Material = Enum.Material.SmoothPlastic }
	)
	-- güneş deseni: kafe yönlerinde açık renk şeritler
	for k = 0, 7 do
		local a = CatTreeMap.cafeAngle(1) + k * 45
		local c = polar(a, 110, 0.37)
		part(plaza, {
			Name = "Desen",
			Size = Vector3.new(12, 0.1, 128),
			CFrame = CFrame.lookAt(c, Vector3.new(0, 0.37, 0)),
			Color = C.plaza:Lerp(C.pink, 0.22),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	-- yollar arasında çiçek tarhları, kenarda fenerler ve banklar
	for k = 0, 3 do
		local a = gapAngle(k) + CatTreeMap.ANGLE_STEP / 2
		do
			local bed = polar(a, 150, 0.2)
			cylinder(plaza, bed, 11, 0.9, { Name = "Tarh", Color = C.plazaEdge })
			cylinder(
				plaza,
				bed + Vector3.new(0, 0.2, 0),
				10.3,
				0.9,
				{ Name = "TarhToprak", Color = Color3.fromRGB(170, 130, 100), Material = Enum.Material.Ground }
			)
			flowerCluster(plaza, bed + Vector3.new(0, 0.4, 0), 9.4, 34, PASTELS[k % #PASTELS + 1], rng)
		end
	end
	for k = 0, 19 do
		local a = k * 18 + 9
		local base = polar(a, 170, 0)
		if MapKit.place(plaza, "Fener", base, { height = 11, yaw = -a, collide = true }) then
			continue
		end
		cylinder(plaza, base + Vector3.new(0, 4.5, 0), 0.35, 9, { Name = "FenerDirek", Color = C.plum })
		part(plaza, {
			Name = "Fener",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.8,
			CFrame = CFrame.new(base + Vector3.new(0, 9.6, 0)),
			Color = Color3.fromRGB(255, 226, 170),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		cylinder(
			plaza,
			base + Vector3.new(0, 10.6, 0),
			1.2,
			0.4,
			{ Name = "FenerSapka", Color = C.pink, CanCollide = false }
		)
		CatTreeMap.heart(plaza, CFrame.lookAt(base + Vector3.new(0, 12, 0), Vector3.new(0, 12, 0)), 1.6, C.pink)
	end
	for k = 0, 11 do
		local a = k * 30 + 15
		local cf = CFrame.lookAt(polar(a, 140, 1.5), Vector3.new(0, 1.5, 0))
		if MapKit.place(plaza, "Bank", polar(a, 140, 0), { height = 3.5, yaw = -a - 90, collide = true }) then
			continue
		end
		part(plaza, {
			Name = "Bank",
			Size = Vector3.new(6, 0.5, 2),
			CFrame = cf,
			Color = C.board,
			Material = Enum.Material.WoodPlanks,
		})
		part(plaza, {
			Name = "BankSirt",
			Size = Vector3.new(6, 1.8, 0.4),
			CFrame = cf * CFrame.new(0, 1.1, 0.9),
			Color = C.board,
			Material = Enum.Material.WoodPlanks,
		})
		for _, x in { -2.5, 2.5 } do
			part(plaza, {
				Name = "BankAyak",
				Size = Vector3.new(0.4, 1.5, 1.6),
				CFrame = cf * CFrame.new(x, -0.7, 0),
				Color = C.pink,
			})
		end
	end
	-- dört patika: meydandan çayıra basamak taşları
	for k = 0, 3 do
		local a = gapAngle(k)
		local r = 186
		local n = 0
		while r < 282 do
			n += 1
			local wob = math.sin(n * 0.7 + k) * 5
			local c = polar(a + math.deg(wob / r), r, 0.15)
			cylinder(
				plaza,
				c,
				2.6 + (n % 2) * 0.4,
				0.5,
				{ Name = "Tas", Color = C.plaza:Lerp(C.plazaEdge, (n % 3) * 0.3) }
			)
			r += 9
		end
	end
	-- giriş: pati izleri
	local spawnAngle = CatTreeMap.cafeAngle(1) - CatTreeMap.ANGLE_STEP / 2
	for k = 0, 3 do
		local r = 96 + k * 9
		local side = if k % 2 == 0 then -2.5 else 2.5
		local tangent = spawnAngle + math.deg(side / r)
		cylinder(plaza, polar(tangent, r, 0.4), 2, 0.3, { Color = C.pink, Name = "PatiIzi", CanCollide = false })
		for t = -1, 1 do
			local toe = polar(tangent + t * math.deg(1.3 / r), r - 2.4 - (if t == 0 then 0.4 else 0), 0.4)
			cylinder(plaza, toe, 0.8, 0.3, { Color = C.pink, Name = "PatiIziParmak", CanCollide = false })
		end
	end
	-- gölet kenarı: taşlar ve nilüferler
	for k = 0, 23 do
		local a = k * 15
		part(plaza, {
			Name = "GoletTas",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4, 2.2, 4) * rng:NextNumber(0.8, 1.2),
			CFrame = CFrame.new(pond + Vector3.new(math.cos(math.rad(a)) * 48.5, 0.2, math.sin(math.rad(a)) * 48.5)),
			Color = Color3.fromRGB(226, 222, 214),
		})
	end
	for k = 0, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(8, 38)
		local p = pond + Vector3.new(math.cos(a) * r, 0.05, math.sin(a) * r)
		cylinder(plaza, p, 2.2, 0.2, { Name = "Nilufer", Color = C.leafDark, CanCollide = false })
		part(plaza, {
			Name = "NiluferCicek",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1,
			CFrame = CFrame.new(p + Vector3.new(0.6, 0.4, 0)),
			Color = C.blossom,
			CanCollide = false,
		})
	end
end

local function buildTrunk(root: Instance)
	local trunk = folder(root, "Govde")
	local R = CatTreeMap.TRUNK_RADIUS
	local top = CatTreeMap.TERRACE_Y
	cylinder(
		trunk,
		Vector3.new(0, top / 2, 0),
		R,
		top,
		{ Color = C.sisal, Material = Enum.Material.Fabric, Name = "Govde" }
	)
	-- sisal ip sargısı: ince, hafif taşan bantlar
	local n = 0
	local y = 1.2
	while y < top - 1 do
		n += 1
		local color = if n % 2 == 0 then C.sisalDark else C.sisalLight
		cylinder(
			trunk,
			Vector3.new(0, y, 0),
			R + 0.18,
			0.7,
			{ Color = color, Material = Enum.Material.Fabric, Name = "Sargi", CanCollide = false }
		)
		y += 3.2
	end
	-- taban: gövdeyi zemine oturtan yumuşak halka
	cylinder(trunk, Vector3.new(0, 0.6, 0), R + 3, 1.2, { Color = C.board, Name = "Taban" })
end

local function buildRamp(root: Instance)
	local ramp = folder(root, "Rampa")
	local a0, a1 = CatTreeMap.rampStart(), CatTreeMap.rampEnd()
	local rIn, rOut = CatTreeMap.RAMP_INNER, CatTreeMap.RAMP_OUTER
	local rMid = (rIn + rOut) / 2
	local width = rOut - rIn
	local step = 5
	local BRIDGE = 7 -- köprü açıklığının yarım açısı (korkuluk yok)
	local function nearCafe(a: number): boolean
		for i = 1, CatTreeMap.CAFE_COUNT do
			if math.abs(a - CatTreeMap.cafeAngle(i)) <= BRIDGE then
				return true
			end
		end
		return false
	end
	local stepIndex = 0
	local a = a0
	while a < a1 - 0.01 do
		local b = math.min(a + step, a1)
		local ha, hb = CatTreeMap.rampHeight(a), CatTreeMap.rampHeight(b)
		local pa, pb = polar(a, rMid, ha), polar(b, rMid, hb)
		local length = (pb - pa).Magnitude * (rOut / rMid) + 0.3
		local cf = CFrame.lookAt((pa + pb) / 2, pb) * CFrame.new(0, -0.6, 0)
		-- yürüme zemini: pürüzsüz, görünmez rampa (hız artışı bozulmasın); görünen: basamaklar + alt kiriş
		local seg = part(ramp, {
			Name = "Rampa",
			Size = Vector3.new(width, 1.2, length),
			CFrame = cf * CFrame.new(0, 0.5, 0),
			Transparency = 1,
			Color = C.ramp,
		})
		seg:AddTag(CatTreeMap.SPEED_TAG) -- istemci: üstündeyken hız artışı (SpeedRamp)
		part(ramp, {
			Name = "RampaAlt",
			Size = Vector3.new(width, 1.2, length),
			CFrame = cf * CFrame.new(0, -0.9, 0),
			Color = C.board,
			CanCollide = false,
			CanQuery = false,
		})
		stepIndex += 1
		for sub = 0, 1 do
			local s0 = a + sub * (b - a) / 2
			local sm = s0 + (b - a) / 4
			local top = CatTreeMap.rampHeight(sm) + 0.5
			local c = polar(sm, rMid, top - 0.6)
			local tangent = Vector3.new(-math.sin(math.rad(sm)), 0, math.cos(math.rad(sm)))
			local tread = 2 * rOut * math.sin(math.rad((b - a) / 4)) * 1.08
			part(ramp, {
				Name = "Basamak",
				Size = Vector3.new(width, 1.2, tread),
				CFrame = CFrame.lookAt(c, c + tangent),
				Color = if (stepIndex * 2 + sub) % 2 == 0 then C.cloud else Color3.fromRGB(255, 214, 226),
				CanCollide = false,
				CanQuery = false,
			})
		end
		part(ramp, {
			Name = "RampaKenar",
			Size = Vector3.new(0.6, 1.5, length),
			CFrame = cf * CFrame.new(width / 2 - 0.3, -0.1, 0),
			Color = C.rampEdge,
			CanCollide = false,
		})
		local mid = (a + b) / 2
		if not nearCafe(mid) and mid > a0 + 8 then
			local post = polar(mid, rOut - 0.5, CatTreeMap.rampHeight(mid) + 1.6)
			part(
				ramp,
				{ Name = "KorkulukDirek", Size = Vector3.new(0.5, 3.2, 0.5), CFrame = CFrame.new(post), Color = C.rail }
			)
			local mid2 = mid + step
			if not nearCafe(mid2) and mid2 < a1 then
				local post2 = polar(mid2, rOut - 0.5, CatTreeMap.rampHeight(mid2) + 1.6)
				local top1, top2 = post + Vector3.new(0, 1.5, 0), post2 + Vector3.new(0, 1.5, 0)
				part(ramp, {
					Name = "Korkuluk",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new((top2 - top1).Magnitude + 0.4, 0.55, 0.55),
					CFrame = CFrame.lookAt((top1 + top2) / 2, top2) * CFrame.Angles(0, math.rad(90), 0),
					Color = if stepIndex % 2 == 0 then C.pink else C.cloud, -- şeker çizgili trabzan
				})
			end
			local base = polar(mid, rOut - 1.2, CatTreeMap.rampHeight(mid) + 0.5)
			if stepIndex % 6 == 0 then
				MapKit.place(ramp, "Fener", base, { height = 7, yaw = -mid, collide = false })
			end
			if stepIndex % 4 == 0 then
				local p0 = polar(mid, rIn - 1, CatTreeMap.rampHeight(mid) - 9)
				local p1 = polar(mid, rOut - 1.5, CatTreeMap.rampHeight(mid) - 1.6)
				part(ramp, {
					Name = "Konsol",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new((p1 - p0).Magnitude, 1.4, 1.4),
					CFrame = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0),
					Color = C.board,
					CanCollide = false,
					CanQuery = false,
				})
			end
			part(ramp, {
				Name = "KorkulukTop",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.9,
				CFrame = CFrame.new(post + Vector3.new(0, 1.8, 0)),
				Color = C.pink,
				CanCollide = false,
			})
		end
		a = b
	end
	-- görünmez çarpışma trabzanı: 2.5°'lik dilimler, yalnız köprü ağızlarında (köprü korkuluğunun değdiği açıya
	-- kadar) açık; böylece köprü yanlarında düşülecek boşluk kalmaz (kullanıcı: "çitler bağlanmıyor")
	do
		local railR = rOut - 0.5
		local half = math.deg(math.asin(5.7 / railR))
		local function open(ang: number): boolean
			for i = 1, CatTreeMap.CAFE_COUNT do
				if math.abs(ang - CatTreeMap.cafeAngle(i)) < half then
					return true
				end
			end
			return false
		end
		local ang = a0 + 8
		while ang < a1 - 0.01 do
			local nxt = math.min(ang + 2.5, a1)
			local m1 = (ang + nxt) / 2
			if not open(ang) and not open(nxt) and not open(m1) then
				local p0 = polar(ang, railR, CatTreeMap.rampHeight(ang) + 1.9)
				local p1 = polar(nxt, railR, CatTreeMap.rampHeight(nxt) + 1.9)
				part(ramp, {
					Name = "TrabzanCarpisma",
					Size = Vector3.new(0.8, 3.6, (p1 - p0).Magnitude + 0.2),
					CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
					Transparency = 1,
					CastShadow = false,
				})
			end
			ang = nxt
		end
	end
	-- köprüler: rampadan yuvarlak platforma kısa, korkuluklu tahta yol
	local bridgeFrom, bridgeTo = rOut - 0.5, CatTreeMap.PLATFORM_CENTER - CatTreeMap.PLATFORM_RADIUS + 1.5
	for i = 1, CatTreeMap.CAFE_COUNT do
		local ang, h = CatTreeMap.cafeAngle(i), CatTreeMap.cafeHeight(i)
		local p0, p1 = polar(ang, bridgeFrom, h), polar(ang, bridgeTo, h)
		local cf = CFrame.lookAt((p0 + p1) / 2, p1)
		local len = (p1 - p0).Magnitude
		part(ramp, {
			Name = "Kopru" .. i,
			Size = Vector3.new(12, 1, len),
			CFrame = cf * CFrame.new(0, -0.5, 0),
			Color = C.board,
			Material = Enum.Material.WoodPlanks,
		})
		for _, side in { -1, 1 } do
			for k = 0, 4 do
				local z = -len / 2 + 0.6 + k * (len - 1.2) / 4
				part(ramp, {
					Name = "KopruDirek",
					Size = Vector3.new(0.5, 3, 0.5),
					CFrame = cf * CFrame.new(side * 5.7, 1.5, z),
					Color = C.rail,
				})
			end
			part(ramp, {
				Name = "KopruKorkuluk",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(len, 0.55, 0.55),
				CFrame = cf * CFrame.new(side * 5.7, 3, 0) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.pink,
			})
		end
	end
end

local function buildPlatforms(root: Instance)
	local plats = folder(root, "Platformlar")
	local R = CatTreeMap.PLATFORM_RADIUS
	for i = 1, CatTreeMap.CAFE_COUNT do
		local ang, h = CatTreeMap.cafeAngle(i), CatTreeMap.cafeHeight(i)
		local center = polar(ang, CatTreeMap.PLATFORM_CENTER, h)
		local carpet = C.carpets[(i - 1) % #C.carpets + 1]
		-- kalın tahta disk, üstünde halı, kenarında yumuşak şerit (gerçek kedi ağacı katı)
		cylinder(plats, center - Vector3.new(0, 2.4, 0), R, 3.2, { Name = "Tahta" .. i, Color = C.board })
		cylinder(
			plats,
			center - Vector3.new(0, 0.4, 0),
			R + 0.4,
			0.8,
			{ Name = "Hali" .. i, Color = carpet, Material = Enum.Material.Fabric }
		)
		cylinder(plats, center - Vector3.new(0, 1.1, 0), R + 0.7, 0.6, {
			Name = "Serit" .. i,
			Color = carpet:Lerp(C.plum, 0.18),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		for k = 0, 39 do
			part(plats, {
				Name = "Dantel",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.4,
				CFrame = CFrame.new(center + polar(k * 9, R + 0.6, -1.6)),
				Color = C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
		-- gövdeden çıkan dal: platformu taşır
		local p0 = polar(ang, CatTreeMap.TRUNK_RADIUS - 1, h - 34)
		local p1 = polar(ang, CatTreeMap.PLATFORM_CENTER - 4, h - 4)
		local len = (p1 - p0).Magnitude
		part(plats, {
			Name = "Dal" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(len, 9, 9),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0),
			Color = C.sisal,
			Material = Enum.Material.Fabric,
		})
		for k = 1, 9 do
			local q = p0:Lerp(p1, k / 10)
			part(plats, {
				Name = "DalSargi",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1, 9.5, 9.5),
				CFrame = CFrame.lookAt(q, p1) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.sisalDark,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		cylinder(
			plats,
			center - Vector3.new(0, 4.6, 0),
			8,
			1.6,
			{ Name = "DalBaslik", Color = C.sisalDark, Material = Enum.Material.Fabric }
		)
		-- platformdan sarkan oyuncak top (her ikinci katta)
		if i % 2 == 0 then
			local hang = polar(ang + 9, CatTreeMap.PLATFORM_CENTER + R - 3, h - 2.4)
			local drop = 7
			part(plats, {
				Name = "Ip",
				Size = Vector3.new(0.2, drop, 0.2),
				CFrame = CFrame.new(hang - Vector3.new(0, drop / 2, 0)),
				Color = C.plum,
				CanCollide = false,
			})
			part(plats, {
				Name = "OyuncakTop",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.4,
				CFrame = CFrame.new(hang - Vector3.new(0, drop + 1, 0)),
				Color = C.carpets[(i + 2) % #C.carpets + 1],
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
end

local function buildTerrace(root: Instance)
	local terrace = folder(root, "Teras")
	local Y = CatTreeMap.TERRACE_Y
	local R = CatTreeMap.TERRACE_RADIUS
	-- rampanın son bölümü terasın altından geçer: orada açıklık bırak
	local gapFrom, gapTo = CatTreeMap.rampEnd() - 60, CatTreeMap.rampEnd()
	local function inGap(a: number): boolean
		local rel = (a - gapFrom) % 360
		return rel < (gapTo - gapFrom)
	end
	cylinder(
		terrace,
		Vector3.new(0, Y - 0.4, 0), -- gövde tepesinin üstünde (z-fighting olmasın)
		CatTreeMap.TRUNK_RADIUS,
		1.2,
		{ Color = C.carpets[3], Material = Enum.Material.Fabric, Name = "TerasMerkez" }
	)
	local seg = 10
	for k = 0, 360 / seg - 1 do
		local a = k * seg + seg / 2
		if not inGap(a) then
			local inner = CatTreeMap.TRUNK_RADIUS - 1
			local rm = (inner + R) / 2
			local w = 2 * R * math.sin(math.rad(seg / 2)) + 0.4
			local c = polar(a, rm, Y - 0.6)
			local cf = CFrame.lookAt(c, Vector3.new(0, Y - 0.6, 0))
			part(terrace, {
				Name = "TerasHali",
				Size = Vector3.new(w, 1.2, R - inner),
				CFrame = cf,
				Color = C.carpets[3],
				Material = Enum.Material.Fabric,
			})
			part(terrace, {
				Name = "TerasTahta",
				Size = Vector3.new(w, 1.6, R - inner),
				CFrame = cf * CFrame.new(0, -1.4, 0),
				Color = C.board,
			})
			local post = polar(k * seg, R - 0.6, Y + 1.6)
			local post2 = polar((k + 1) * seg, R - 0.6, Y + 1.6)
			if not inGap(k * seg + 0.5) or not inGap((k + 1) * seg - 0.5) then
				part(terrace, {
					Name = "TerasDirek",
					Size = Vector3.new(0.6, 3.2, 0.6),
					CFrame = CFrame.new(post),
					Color = C.rail,
				})
				local t1, t2 = post + Vector3.new(0, 1.5, 0), post2 + Vector3.new(0, 1.5, 0)
				part(terrace, {
					Name = "TerasKorkuluk",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new((t2 - t1).Magnitude + 0.3, 0.6, 0.6),
					CFrame = CFrame.lookAt((t1 + t2) / 2, t2) * CFrame.Angles(0, math.rad(90), 0),
					Color = C.pink,
				})
			end
		end
	end
	-- terasın kenarı dev bir kedi yatağı gibi puf halka (mantar kapağı gibi durmasın)
	for k = 0, 59 do
		local a = k * 6
		if not inGap(a) then
			part(terrace, {
				Name = "TerasPuf",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(9, 7, 9),
				CFrame = CFrame.new(polar(a, R + 2, Y - 1)),
				Color = if k % 2 == 0 then C.pink else C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
	-- Cloud Lounge: oyuncuların oturup sohbet ettiği köşe (masa, minderler, şemsiye)
	local lounge = folder(terrace, "CloudLounge")
	local top = Vector3.new(0, Y, 0)
	cylinder(
		lounge,
		top + Vector3.new(0, 0.3, 0),
		15,
		0.6,
		{ Name = "Kilim", Color = C.cream, Material = Enum.Material.Fabric }
	)
	cylinder(
		lounge,
		top + Vector3.new(0, 0.35, 0),
		13.5,
		0.6,
		{ Name = "KilimIc", Color = C.lavender, Material = Enum.Material.Fabric }
	)
	-- çay masası ve takımı
	cylinder(lounge, top + Vector3.new(0, 1.2, 0), 1.2, 2, { Name = "MasaAyak", Color = C.cream })
	cylinder(lounge, top + Vector3.new(0, 2.35, 0), 4.2, 0.5, { Name = "Masa", Color = C.cream })
	cylinder(
		lounge,
		top + Vector3.new(0, 2.55, 0),
		4.35,
		0.12,
		{ Name = "MasaOrtu", Color = C.pink, Material = Enum.Material.Fabric, CanCollide = false }
	)
	part(lounge, {
		Name = "Caydanlik",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.8, 1.6, 1.8),
		CFrame = CFrame.new(top + Vector3.new(0, 3.4, 0)),
		Color = C.baby,
	})
	part(lounge, {
		Name = "CaydanlikKapak",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 0.6,
		CFrame = CFrame.new(top + Vector3.new(0, 4.25, 0)),
		Color = C.pink,
	})
	for k = 0, 4 do
		local a = k * 72
		local cup = polar(a, 2.9, Y + 2.95)
		cylinder(
			lounge,
			cup,
			0.35,
			0.6,
			{ Name = "Fincan", Color = if k % 2 == 0 then C.pink else C.cloud, CanCollide = false }
		)
	end
	-- minderler: gerçek Seat, masaya dönük; arkada puf sırtlık halkası
	local seats = 10
	for k = 0, seats - 1 do
		local a = k * (360 / seats)
		local pos = polar(a, 8.6, Y + 1.1)
		local cf = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
		local color = ({ C.pink, C.lavender, C.baby, C.butter, C.carpets[2] })[k % 5 + 1]
		part(lounge, {
			Name = "Minder",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.2, 3.8, 3.8),
			CFrame = cf * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			Material = Enum.Material.Fabric,
		})
		local seat = Instance.new("Seat")
		seat.Name = "Oturak"
		seat.Anchored = true
		seat.Size = Vector3.new(2.6, 0.4, 2.6)
		seat.CFrame = cf * CFrame.new(0, 0.5, 0)
		seat.Transparency = 1
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.Parent = lounge
	end
	for k = 0, 25 do
		part(lounge, {
			Name = "Sirtlik",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 3.4,
			CFrame = CFrame.new(polar(k * (360 / 26), 11.4, Y + 2)),
			Color = if k % 2 == 0 then C.pink else C.cloud,
			Material = Enum.Material.Fabric,
		})
	end
	-- fırfırlı dev şemsiye: dilimler, dantel kenar, tepede kalp, sarkan ampuller
	local ch = Y + 17
	cylinder(
		lounge,
		Vector3.new(0, (Y + 2.6 + ch) / 2, 0),
		0.45,
		ch - Y - 2.6,
		{ Name = "SemsiyeDirek", Color = C.cloud }
	)
	local slices = 16
	local cr = 15
	for k = 0, slices - 1 do
		local a = (k + 0.5) * (360 / slices)
		local mid = polar(a, cr / 2, ch - 1.4)
		local cf = CFrame.lookAt(mid, Vector3.new(0, ch - 1.4, 0)) * CFrame.Angles(math.rad(-10), 0, 0)
		part(lounge, {
			Name = "SemsiyeDilim",
			Size = Vector3.new(2 * cr * math.sin(math.rad(180 / slices)) + 0.3, 0.4, cr),
			CFrame = cf,
			Color = if k % 2 == 0 then C.pink else C.cloud,
			Material = Enum.Material.Fabric,
			CastShadow = true,
		})
		part(lounge, {
			Name = "SemsiyeFirfir",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.8,
			CFrame = CFrame.new(polar(a, cr - 0.2, ch - 2.9)),
			Color = if k % 2 == 0 then C.cloud else C.pink,
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		local bulbPos = polar(a, cr - 1, ch - 4.6)
		part(lounge, {
			Name = "Ampul",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.7,
			CFrame = CFrame.new(bulbPos),
			Color = C.butter,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		part(lounge, {
			Name = "AmpulIp",
			Size = Vector3.new(0.1, 1.6, 0.1),
			CFrame = CFrame.new(bulbPos + Vector3.new(0, 1, 0)),
			Color = C.ink,
			CanCollide = false,
			CastShadow = false,
		})
	end
	CatTreeMap.heart(lounge, CFrame.new(0, ch + 1.6, 0), 3.2, C.pink)
	local glowHolder = part(lounge, {
		Name = "LoungeIsik",
		Size = Vector3.one * 0.2,
		CFrame = CFrame.new(0, ch - 5, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local glow = Instance.new("PointLight")
	glow.Color = C.butter
	glow.Range = 26
	glow.Brightness = 0.9
	glow.Parent = glowHolder
	CatTreeMap.sparkles(glowHolder, C.pink, 4)
	-- tabela
	local signCf = CFrame.lookAt(polar(CatTreeMap.rampEnd() + 8, R - 4, Y + 5), Vector3.new(0, Y + 5, 0))
	local board =
		part(lounge, { Name = "LoungeTabela", Size = Vector3.new(12, 3, 0.5), CFrame = signCf, Color = C.cream })
	part(lounge, {
		Name = "LoungeTabelaCerceve",
		Size = Vector3.new(12.8, 3.8, 0.3),
		CFrame = signCf * CFrame.new(0, 0, 0.3),
		Color = C.lavender,
	})
	for _, x in { -4.5, 4.5 } do
		part(lounge, {
			Name = "LoungeTabelaAyak",
			Size = Vector3.new(0.5, 5, 0.5),
			CFrame = signCf * CFrame.new(x, -3.5, 0.3),
			Color = C.cloud,
		})
	end
	CatTreeMap.label(board, "Cloud Lounge", C.plum)
	-- iki dev kedi kulağı: uzaktan tanınan siluet (açıklığın karşısında)
	for _, side in { -1, 1 } do
		local base = polar(CatTreeMap.rampEnd() + 150 + side * 18, R - 12, Y + 13)
		if MapPark.giantEar(terrace, polar(CatTreeMap.rampEnd() + 150 + side * 18, R - 12, Y), Vector3.new(0, Y, 0), side * 10) then
			continue
		end
		local ear = CFrame.lookAt(base, Vector3.new(0, Y + 7, 0)) * CFrame.Angles(0, 0, math.rad(side * 12))
		part(terrace, {
			ClassName = "WedgePart",
			Name = "Kulak",
			Size = Vector3.new(1.4, 14, 10),
			CFrame = ear,
			Color = C.sisal,
			Material = Enum.Material.Fabric,
		})
		part(terrace, {
			ClassName = "WedgePart",
			Name = "KulakIc",
			Size = Vector3.new(1.6, 9, 6.2),
			CFrame = ear * CFrame.new(0, -1.6, -0.6),
			Color = C.pink,
			Material = Enum.Material.Fabric,
		})
	end
end

local function buildTree(parent: Instance, pos: Vector3, scale: number, blossom: boolean)
	local trees = MapKit.available(if blossom then { "Agac_Pembe" } else { "Agac_Nane", "Agac_Lavanta", "Agac_Pembe" })
	if #trees > 0 then
		local pick = trees[(math.floor(math.abs(pos.X) * 7 + math.abs(pos.Z) * 3) % #trees) + 1]
		MapKit.place(parent, pick, pos, { height = 13 * scale, yaw = (pos.X * 13 + pos.Z * 7) % 360 })
		return
	end
	local h = 10 * scale
	cylinder(
		parent,
		pos + Vector3.new(0, h / 2, 0),
		1.3 * scale,
		h,
		{ Color = C.bark, Name = "AgacGovde", Material = Enum.Material.Wood }
	)
	local tones = { C.leaf, C.lavender, C.butter, C.baby }
	local leaf = if blossom then C.blossom else tones[(math.floor(pos.X * 7 + pos.Z * 3) % #tones) + 1]
	local puffs = {
		{ 0, 1.0, 0, 5.2 },
		{ 3, 0.6, 1, 3.8 },
		{ -2.6, 0.7, -1.6, 3.6 },
		{ 0.6, 1.9, -0.8, 3.4 },
		{ -1, 0.4, 2.6, 3.2 },
	}
	for k, p in puffs do
		local color = if k % 2 == 0 then leaf:Lerp(Color3.new(1, 1, 1), 0.12) else leaf
		part(parent, {
			Name = "AgacTac",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (p[4] * 2 * scale),
			CFrame = CFrame.new(pos + Vector3.new(p[1] * scale, h + p[2] * scale * 3, p[3] * scale)),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
end

-- Cutecore süsleri ve takılma alanları ---------------------------------------------------------------

local function seat(parent: Instance, cf: CFrame): Seat
	local st = Instance.new("Seat")
	st.Name = "Oturak"
	st.Anchored = true
	st.Size = Vector3.new(2.4, 0.4, 2.4)
	st.CFrame = cf
	st.Transparency = 1
	st.Parent = parent
	return st
end

local function mushroom(parent: Instance, pos: Vector3, scale: number, cap: Color3)
	if MapKit.place(parent, "Mantar_Pembe", pos, { height = 5 * scale, yaw = (pos.X * 11 + pos.Z * 5) % 360 }) then
		return
	end
	cylinder(
		parent,
		pos + Vector3.new(0, 1.5 * scale, 0),
		0.9 * scale,
		3 * scale,
		{ Name = "MantarSap", Color = C.cream, CanCollide = false }
	)
	local top = pos + Vector3.new(0, 3.2 * scale, 0)
	part(parent, {
		Name = "MantarSapka",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5, 3, 5) * scale,
		CFrame = CFrame.new(top),
		Color = cap,
		CanCollide = false,
	})
	for k = 0, 4 do
		local a = math.rad(k * 72 + 20)
		part(parent, {
			Name = "MantarBenek",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.8 * scale,
			CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 1.7 * scale, 0.9 * scale, math.sin(a) * 1.7 * scale)),
			Color = C.cloud,
			CanCollide = false,
		})
	end
end

local function picnic(parent: Instance, center: Vector3, facing: number, rng: Random)
	local m = folder(parent, "PicnicMeadow")
	if MapKit.has("Piknik") then
		for b = 0, 2 do
			local c = polar(facing + (b - 1) * 38, 18, 0) + center
			MapKit.place(m, "Piknik", c, { scale = 2.4, yaw = rng:NextNumber(0, 360) })
			for k = 0, 2 do
				local sp = c + polar(facing + 180 + (k - 1) * 40, 5.5, 0.6)
				seat(m, CFrame.lookAt(sp, Vector3.new(c.X, sp.Y, c.Z)))
			end
		end
		return
	end
	for b = 0, 2 do
		local a = facing + (b - 1) * 38
		local c = polar(a, 18, 0) + center
		local cf = CFrame.new(c) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 90)), 0)
		local colorA = ({ C.pink, C.baby, C.lavender })[b + 1]
		for gx = 0, 3 do
			for gz = 0, 3 do
				part(m, {
					Name = "Ortu",
					Size = Vector3.new(2.5, 0.12, 2.5),
					CFrame = cf * CFrame.new((gx - 1.5) * 2.5, 0.2, (gz - 1.5) * 2.5),
					Color = if (gx + gz) % 2 == 0 then colorA else C.cloud,
					Material = Enum.Material.Fabric,
					CanCollide = false,
				})
			end
		end
		for k = 0, 2 do
			local sc = cf * CFrame.new((k - 1) * 3, 0.5, 3.2) * CFrame.Angles(0, math.pi, 0)
			cylinder(
				m,
				(sc * CFrame.new(0, -0.1, 0)).Position,
				1.3,
				0.7,
				{ Name = "Minder", Color = colorA:Lerp(C.plum, 0.1), Material = Enum.Material.Fabric }
			)
			seat(m, sc * CFrame.new(0, 0.35, 0))
		end
		part(m, {
			Name = "Sepet",
			Size = Vector3.new(2.4, 1.4, 1.6),
			CFrame = cf * CFrame.new(-2, 0.9, -2),
			Color = C.bark,
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
		for k = 0, 3 do
			part(m, {
				Name = "Cilek",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.7,
				CFrame = cf * CFrame.new(1 + k * 0.7, 0.55, -1.5),
				Color = Color3.fromRGB(255, 120, 150),
				CanCollide = false,
			})
		end
	end
end

local function teacupGarden(parent: Instance, center: Vector3)
	local m = folder(parent, "TeacupGarden")
	part(m, {
		Name = "Caydanlik",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(12, 10, 12),
		CFrame = CFrame.new(center + Vector3.new(0, 5, 0)),
		Color = C.baby,
	})
	part(m, {
		Name = "CaydanlikKapak",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5, 3, 5),
		CFrame = CFrame.new(center + Vector3.new(0, 10, 0)),
		Color = C.pink,
	})
	part(m, {
		Name = "CaydanlikTopuz",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.6,
		CFrame = CFrame.new(center + Vector3.new(0, 12, 0)),
		Color = C.butter,
	})
	part(m, {
		Name = "Emzik",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7, 1.6, 1.6),
		CFrame = CFrame.new(center + Vector3.new(7, 6.5, 0)) * CFrame.Angles(0, 0, math.rad(35)),
		Color = C.baby,
	})
	CatTreeMap.heart(m, CFrame.new(center + Vector3.new(0, 5.5, -6.1)), 3, C.pink)
	local colors = { C.pink, C.lavender, C.butter, C.carpets[2] }
	for k = 0, 3 do
		local c = center + polar(k * 90 + 45, 15, 0)
		if MapKit.place(m, "Fincan", c, { height = 6.5, yaw = k * 90 + 45, collide = true }) then
			for j = 0, 2 do
				local sp = c + polar(j * 120, 2, 3.4)
				seat(m, CFrame.lookAt(sp, Vector3.new(c.X, sp.Y, c.Z)))
			end
			continue
		end
		cylinder(m, c + Vector3.new(0, 0.3, 0), 6.2, 0.6, { Name = "Tabak", Color = C.cloud })
		cylinder(m, c + Vector3.new(0, 2.2, 0), 4.6, 3.4, { Name = "Fincan", Color = colors[k + 1] })
		cylinder(m, c + Vector3.new(0, 4, 0), 4.9, 0.4, { Name = "FincanAgiz", Color = C.cloud, CanCollide = false })
		cylinder(m, c + Vector3.new(0, 3.6, 0), 4, 0.3, { Name = "FincanIc", Color = C.cream })
		local out = (c - center).Unit
		for j = 0, 5 do
			local a = math.rad(j * 36 - 90)
			part(m, {
				Name = "Kulp",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.9,
				CFrame = CFrame.new(c + out * (5 + math.cos(a) * 1.2) + Vector3.new(0, 2.2 + math.sin(a) * 1.2, 0)),
				Color = C.cloud,
				CanCollide = false,
			})
		end
		for j = 0, 2 do
			local sp = c + polar(j * 120, 2, 3.95)
			seat(m, CFrame.lookAt(sp, Vector3.new(c.X, sp.Y, c.Z)))
		end
	end
end

local function gazebo(parent: Instance, center: Vector3)
	if MapKit.place(parent, "Kosk", center, { height = 22, yaw = 20, collide = true }) then
		return
	end
	local m = folder(parent, "KoiGazebo")
	cylinder(
		m,
		center + Vector3.new(0, 0.4, 0),
		9,
		0.8,
		{ Name = "KoskZemin", Color = C.cream, Material = Enum.Material.WoodPlanks }
	)
	for k = 0, 5 do
		cylinder(m, center + polar(k * 60, 8, 5), 0.5, 10, { Name = "KoskDirek", Color = C.cloud })
		local sp = center + polar(k * 60 + 30, 6.2, 1.3)
		part(m, {
			Name = "KoskBank",
			Size = Vector3.new(4, 0.6, 2),
			CFrame = CFrame.lookAt(sp, Vector3.new(center.X, sp.Y, center.Z)),
			Color = C.lavender,
			Material = Enum.Material.Fabric,
		})
		seat(m, CFrame.lookAt(sp + Vector3.new(0, 0.45, 0), Vector3.new(center.X, sp.Y + 0.45, center.Z)))
	end
	for k = 0, 4 do
		cylinder(
			m,
			center + Vector3.new(0, 10.2 + k * 1.1, 0),
			10.5 - k * 2.2,
			1.1,
			{ Name = "KoskCati", Color = if k % 2 == 0 then C.pink else C.cloud }
		)
	end
	CatTreeMap.heart(m, CFrame.new(center + Vector3.new(0, 17.4, 0)), 2.6, C.pink)
end

local function swingHill(parent: Instance, center: Vector3)
	local m = folder(parent, "SwingHill")
	Workspace.Terrain:FillBall(center - Vector3.new(0, 48, 0), 62, Enum.Material.Grass)
	local top = center + Vector3.new(0, 8, 0)
	if MapKit.place(m, "Salincak", top, { height = 12, yaw = 0, collide = true }) then
		for _, x in { -2.2, 2.2 } do
			seat(m, CFrame.new(top + Vector3.new(x, 2.4, 0)))
		end
		return
	end
	for _, x in { -9, 9 } do
		for _, z in { -2.5, 2.5 } do
			local foot, head = top + Vector3.new(x, 0, z * 1.8), top + Vector3.new(x, 11, 0)
			part(m, {
				Name = "SalincakAyak",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new((head - foot).Magnitude, 0.7, 0.7),
				CFrame = CFrame.lookAt((foot + head) / 2, head) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.pink,
			})
		end
	end
	part(m, {
		Name = "SalincakUst",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(19, 0.8, 0.8),
		CFrame = CFrame.new(top + Vector3.new(0, 11, 0)),
		Color = C.lavender,
	})
	for k = -1, 1 do
		local x = k * 5.5
		for _, dx in { -1, 1 } do
			part(m, {
				Name = "SalincakIp",
				Size = Vector3.new(0.15, 8, 0.15),
				CFrame = CFrame.new(top + Vector3.new(x + dx, 7, 0)),
				Color = C.cloud,
				CanCollide = false,
			})
		end
		part(m, {
			Name = "SalincakTahta",
			Size = Vector3.new(2.6, 0.3, 1.4),
			CFrame = CFrame.new(top + Vector3.new(x, 2.9, 0)),
			Color = ({ C.baby, C.butter, C.carpets[2] })[k + 2],
		})
		seat(m, CFrame.new(top + Vector3.new(x, 3.2, 0)))
	end
	local base = top + Vector3.new(0, 0, 14)
	part(m, {
		Name = "KaydirakKule",
		Size = Vector3.new(4, 7, 4),
		CFrame = CFrame.new(base + Vector3.new(0, 3.5, 0)),
		Color = C.cream,
	})
	part(m, {
		Name = "KaydirakCati",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5, 3, 5),
		CFrame = CFrame.new(base + Vector3.new(0, 7.6, 0)),
		Color = C.pink,
	})
	part(m, {
		ClassName = "WedgePart",
		Name = "Kaydirak",
		Size = Vector3.new(3, 7, 12),
		CFrame = CFrame.new(base + Vector3.new(0, 3.5, 8)) * CFrame.Angles(0, math.pi, 0),
		Color = C.butter,
	})
end

local function rainbow(parent: Instance, base: Vector3, facing: number)
	local m = folder(parent, "Gokkusagi")
	local t = polar(facing + 90, 1, 0)
	local colors = { C.carpets[1], C.carpets[6], C.butter, C.carpets[2], C.baby, C.lavender }
	for band, color in colors do
		local r = 32 - band * 2.4
		local segs = 20
		for k = 0, segs - 1 do
			local a0, a1 = math.pi * k / segs, math.pi * (k + 1) / segs
			local p0 = base + t * math.cos(a0) * r + Vector3.new(0, math.sin(a0) * r, 0)
			local p1 = base + t * math.cos(a1) * r + Vector3.new(0, math.sin(a1) * r, 0)
			part(m, {
				Name = "Serit",
				Size = Vector3.new(2.5, 2.5, (p1 - p0).Magnitude + 0.2),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
				Color = color,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	for _, sx in { -1, 1 } do
		for j = 0, 3 do
			part(m, {
				Name = "GokkusagiBulut",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * (10 - j * 1.4),
				CFrame = CFrame.new(base + t * sx * (22 + j * 3.4) + Vector3.new(0, 2 + (j % 2), 0)),
				Color = C.cloud,
				CanCollide = false,
			})
		end
	end
end

-- Bulutların üstündeki terasta takılma alanları (Cloud Lounge'ın çevresi). Açılar rampanın terasa
-- vardığı noktaya göre: rampa açıklığı [-60, 0], tabela +8, kulaklar +132/+168.
-- Teras takılma alanı, üretilmiş modellerle (HaritaKit): merkezde fıskiye + lounge setleri, çevrede
-- stand, oyuncak makineleri, fotoğraf kabini, dans pisti, salıncak, hamak, teleskop; kenarda ağaç ve fener.
-- Açılar rampanın terasa vardığı noktaya göre: açıklık [-60, 0], tabela +8, kulaklar +132/+168.
local function buildSkyHangoutsKit(root: Instance)
	local terrace = root:WaitForChild("Teras")
	local lounge = terrace:FindFirstChild("CloudLounge")
	if lounge then
		for _, d in lounge:GetChildren() do
			if not d.Name:match("^LoungeTabela") then
				d:Destroy() -- basit lounge parçaları; tabela kalır
			end
		end
	end
	local sky = folder(terrace, "GokTakilma")
	local Y = CatTreeMap.TERRACE_Y
	local A0 = CatTreeMap.rampEnd()
	local center = Vector3.new(0, Y, 0)
	local function at(offset: number, r: number, y: number?): Vector3
		return polar(A0 + offset, r, Y + (y or 0))
	end
	local function faceYaw(pos: Vector3): number
		-- modelin önü (+Z) merkeze baksın
		return math.deg(math.atan2(-pos.X, -pos.Z))
	end
	local function seatsAround(c: Vector3, radius: number, count: number, y: number)
		for k = 0, count - 1 do
			local sp = c + polar(k * (360 / count) + 45, radius, y)
			seat(sky, CFrame.lookAt(sp, Vector3.new(c.X, sp.Y, c.Z)))
		end
	end

	-- merkez: fıskiye, halılar, lounge setleri, kedi pufları
	MapKit.place(sky, "Fiskiye", center, { height = 18, yaw = A0, collide = true })
	for k = 0, 3 do
		local c = center + polar(A0 + 45 + k * 90, 30, 0)
		MapKit.place(sky, "Hali_Yuvarlak", c + Vector3.new(0, 0.05, 0), { scale = 1.7, yaw = k * 40 })
		MapKit.place(sky, "Lounge_Set", c, { height = 13, yaw = faceYaw(c), collide = true })
		seatsAround(c, 6.5, 4, 1.3)
	end
	for k = 0, 11 do
		local c = center + polar(A0 + k * 30, 46, 0)
		if k % 3 ~= 1 then
			MapKit.place(sky, "Puf_Kedi", c, { height = 4.2, yaw = faceYaw(c), collide = true })
			seat(sky, CFrame.lookAt(c + Vector3.new(0, 1.8, 0), Vector3.new(0, Y + 1.8, 0)))
		end
	end

	-- çevre halkası
	MapKit.place(sky, "Seker_Standi", at(22, 76), { height = 12, yaw = faceYaw(at(22, 76)), collide = true })
	for _, off in { 40, 48 } do
		MapKit.place(sky, "Oyuncak_Makinesi", at(off, 80), { height = 9.5, yaw = faceYaw(at(off, 80)), collide = true })
	end
	MapKit.place(sky, "Foto_Kabin", at(64, 78), { height = 10.5, yaw = faceYaw(at(64, 78)), collide = true })

	-- dans pisti (büyük dama) ve disko kalp
	do
		local c = at(100, 72, 0.08)
		local cf = CFrame.lookAt(c, Vector3.new(0, c.Y, 0))
		local colors = { C.pink, C.cloud, C.lavender, C.cloud, C.baby }
		for gx = 0, 6 do
			for gz = 0, 6 do
				part(sky, {
					Name = "DansKaro",
					Size = Vector3.new(5, 0.16, 5),
					CFrame = cf * CFrame.new((gx - 3) * 5, 0, (gz - 3) * 5),
					Color = colors[(gx + gz) % #colors + 1],
				})
			end
		end
		local disco = CatTreeMap.heart(sky, cf * CFrame.new(0, 16, 0), 6, C.pink)
		disco:SetAttribute("Suzul", true)
		CatTreeMap.sparkles(disco:FindFirstChild("KalpUc") :: BasePart, C.lavender, 8)
	end

	-- kalp fotoğraf çerçevesi (kulakların arasında)
	do
		local cf = CFrame.lookAt(at(150, 84), Vector3.new(0, Y, 0))
		for k = 0, 47 do
			local t = k / 48 * math.pi * 2
			local x = 16 * math.sin(t) ^ 3
			local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
			part(sky, {
				Name = "FotoKalp",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 3,
				CFrame = cf * CFrame.new(x * 0.7, 16 + y * 0.7, 0),
				Color = if k % 2 == 0 then C.pink else C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end

	-- salıncaklar, hamaklar, piknik, teleskoplar
	for _, off in { 190, 212 } do
		local p = at(off, 76)
		MapKit.place(sky, "Salincak", p, { height = 12, yaw = faceYaw(p) + 90, collide = true })
		local right = CFrame.lookAt(p, Vector3.new(0, p.Y, 0)).RightVector
		for _, sx in { -2.2, 2.2 } do
			seat(sky, CFrame.new(p + right * sx + Vector3.new(0, 2.4, 0)))
		end
	end
	for _, off in { 236, 254 } do
		local p = at(off, 78)
		MapKit.place(sky, "Hamak", p, { height = 6, yaw = faceYaw(p) + 90, collide = false })
		seat(sky, CFrame.lookAt(p + Vector3.new(0, 2.2, 0), Vector3.new(0, p.Y + 2.2, 0)))
	end
	MapKit.place(sky, "Piknik", at(222, 60), { scale = 2.4, yaw = 30 })
	for _, off in { 272, 284 } do
		local p = at(off, 90)
		MapKit.place(sky, "Teleskop", p, { height = 5.5, yaw = faceYaw(p) + 180, collide = true })
	end

	-- kenar: ağaçlar, fenerler, çiçekler (rampa açıklığı hariç)
	for k = 0, 35 do
		local off = k * 10
		if off < 292 then
			local p = at(off + 5, 92)
			if k % 3 == 0 then
				buildTree(sky, p, 1.25, k % 2 == 0)
			else
				MapKit.place(sky, "Fener", p, { height = 10, yaw = faceYaw(p), collide = true })
			end
			MapKit.place(sky, "Cicek_Kume", at(off, 86), { height = 2.6, yaw = off * 7 })
		end
	end
end

local function buildSkyHangouts(root: Instance)
	if MapKit.has("Lounge_Set") and MapKit.has("Fiskiye") then
		buildSkyHangoutsKit(root)
		return
	end
	local sky = folder(root:WaitForChild("Teras"), "GokTakilma")
	local Y = CatTreeMap.TERRACE_Y
	local A0 = CatTreeMap.rampEnd()
	local function at(offset: number, r: number, y: number?): Vector3
		return polar(A0 + offset, r, Y + (y or 0))
	end
	local function facingCenter(pos: Vector3): CFrame
		return CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	end

	-- pamuk şeker standı
	do
		local cf = facingCenter(at(35, 80, 2.2))
		part(sky, { Name = "StandTezgah", Size = Vector3.new(12, 4.4, 5), CFrame = cf, Color = C.cloud })
		part(sky, {
			Name = "StandSerit",
			Size = Vector3.new(12.2, 1, 5.2),
			CFrame = cf * CFrame.new(0, 1.2, 0),
			Color = C.pink,
			CanCollide = false,
		})
		for k = 0, 5 do
			part(sky, {
				Name = "StandTente",
				Size = Vector3.new(2.1, 0.3, 6),
				CFrame = cf * CFrame.new(-5.25 + k * 2.1, 8, 0.6) * CFrame.Angles(math.rad(-18), 0, 0),
				Color = if k % 2 == 0 then C.pink else C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		for _, x in { -5.6, 5.6 } do
			part(sky, {
				Name = "StandDirek",
				Size = Vector3.new(0.5, 6, 0.5),
				CFrame = cf * CFrame.new(x, 4.6, 2.4),
				Color = C.lavender,
			})
		end
		for k = 0, 2 do
			local p = cf * CFrame.new(-3 + k * 3, 3.6, -1)
			part(sky, {
				Name = "SekerCubuk",
				Size = Vector3.new(0.25, 3, 0.25),
				CFrame = p,
				Color = C.cloud,
				CanCollide = false,
			})
			part(sky, {
				Name = "PamukSeker",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.6,
				CFrame = p * CFrame.new(0, 2.4, 0),
				Color = ({ C.pink, C.baby, C.lavender })[k + 1],
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		local board = part(sky, {
			Name = "StandTabela",
			Size = Vector3.new(9, 1.8, 0.4),
			CFrame = cf * CFrame.new(0, 9.6, -1.6),
			Color = C.butter,
		})
		CatTreeMap.label(board, "Cotton Candy", C.plum)
	end

	-- dans pisti ve disko kalp
	do
		local center = at(80, 76, 0.08)
		local cf = facingCenter(center)
		local colors = { C.pink, C.cloud, C.lavender, C.cloud, C.baby }
		for gx = 0, 4 do
			for gz = 0, 4 do
				part(sky, {
					Name = "DansKaro",
					Size = Vector3.new(4, 0.16, 4),
					CFrame = cf * CFrame.new((gx - 2) * 4, 0, (gz - 2) * 4),
					Color = colors[(gx + gz) % #colors + 1],
					Material = Enum.Material.SmoothPlastic,
				})
			end
		end
		local disco = CatTreeMap.heart(sky, cf * CFrame.new(0, 13, 0), 5, C.pink)
		disco:SetAttribute("Suzul", true)
		CatTreeMap.sparkles(disco:FindFirstChild("KalpUc") :: BasePart, C.lavender, 6)
	end

	-- fotoğraf köşesi: iki dev kulağın arasında kalp çerçeve
	do
		local base = at(150, 84, 0)
		local cf = facingCenter(base)
		for k = 0, 43 do
			local t = k / 44 * math.pi * 2
			local x = 16 * math.sin(t) ^ 3
			local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
			part(sky, {
				Name = "FotoKalp",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.4,
				CFrame = cf * CFrame.new(x * 0.5, 12 + y * 0.5, 0),
				Color = if k % 2 == 0 then C.pink else C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		local mark = part(sky, {
			Name = "FotoIsaret",
			Size = Vector3.new(6, 1.4, 0.3),
			CFrame = cf * CFrame.new(0, 1.4, -2),
			Color = C.lavender,
		})
		CatTreeMap.label(mark, "Say Cheese!", C.cloud)
		cylinder(
			sky,
			(cf * CFrame.new(0, 0.1, -6)).Position,
			3,
			0.2,
			{ Name = "FotoNokta", Color = C.butter, CanCollide = false }
		)
	end

	-- puf minder köşesi
	do
		local center = at(200, 74, 0)
		cylinder(sky, center + Vector3.new(0, 1, 0), 3, 2, { Name = "PufMasa", Color = C.cloud })
		cylinder(sky, center + Vector3.new(0, 2.3, 0), 1.4, 1.2, { Name = "Pasta", Color = C.pink, CanCollide = false })
		part(sky, {
			Name = "Cilek",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.8,
			CFrame = CFrame.new(center + Vector3.new(0, 3.2, 0)),
			Color = Color3.fromRGB(255, 110, 140),
			CanCollide = false,
		})
		for k = 0, 3 do
			local p = center + polar(k * 90 + 45, 6.5, 1.3)
			local cf = CFrame.lookAt(p, Vector3.new(center.X, p.Y, center.Z))
			part(sky, {
				Name = "FasulyePuf",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(4.6, 2.8, 4.6),
				CFrame = cf,
				Color = ({ C.lavender, C.butter, C.baby, C.pink })[k + 1],
				Material = Enum.Material.Fabric,
			})
			seat(sky, cf * CFrame.new(0, 1.1, 0))
		end
	end

	-- hamak (iç halkada)
	do
		local center = at(232, 70, 0)
		local cf = facingCenter(center)
		local left, right = cf * CFrame.new(-7, 4, 0), cf * CFrame.new(7, 4, 0)
		for _, pcf in { left, right } do
			part(sky, {
				Name = "HamakDirek",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(8, 0.8, 0.8),
				CFrame = pcf * CFrame.Angles(0, 0, math.rad(90)),
				Color = C.cloud,
			})
		end
		local n = 7
		for k = 0, n - 1 do
			local t0, t1 = k / n, (k + 1) / n
			local function point(t: number): Vector3
				return (cf * CFrame.new(-6.4 + 12.8 * t, 5.6 - math.sin(math.pi * t) * 3, 0)).Position
			end
			local p0, p1 = point(t0), point(t1)
			part(sky, {
				Name = "Hamak",
				Size = Vector3.new(3, 0.25, (p1 - p0).Magnitude + 0.1),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
				Color = if k % 2 == 0 then C.carpets[2] else C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
		seat(sky, cf * CFrame.new(0, 2.9, 0) * CFrame.Angles(0, math.rad(90), 0))
	end

	-- salıncaklar
	do
		local cf = facingCenter(at(262, 78, 0))
		for _, x in { -8, 8 } do
			for _, z in { -3, 3 } do
				local foot, head = (cf * CFrame.new(x, 0, z)).Position, (cf * CFrame.new(x, 10, 0)).Position
				part(sky, {
					Name = "SalincakAyak",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new((head - foot).Magnitude, 0.6, 0.6),
					CFrame = CFrame.lookAt((foot + head) / 2, head) * CFrame.Angles(0, math.rad(90), 0),
					Color = C.lavender,
				})
			end
		end
		part(sky, {
			Name = "SalincakUst",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(17, 0.7, 0.7),
			CFrame = cf * CFrame.new(0, 10, 0),
			Color = C.pink,
		})
		for _, x in { -3.6, 3.6 } do
			for _, dx in { -0.9, 0.9 } do
				part(sky, {
					Name = "SalincakIp",
					Size = Vector3.new(0.15, 7.4, 0.15),
					CFrame = cf * CFrame.new(x + dx, 6.3, 0),
					Color = C.cloud,
					CanCollide = false,
				})
			end
			part(sky, {
				Name = "SalincakTahta",
				Size = Vector3.new(2.4, 0.3, 1.3),
				CFrame = cf * CFrame.new(x, 2.5, 0),
				Color = C.butter,
			})
			seat(sky, cf * CFrame.new(x, 2.8, 0))
		end
	end

	-- teleskoplar: kenarda, manzaraya bakar
	for _, off in { 282, 292 } do
		local base = at(off, 88, 0)
		local out = Vector3.new(base.X, 0, base.Z).Unit
		for k = 0, 2 do
			local a = math.rad(k * 120)
			local foot = base + Vector3.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4)
			local head = base + Vector3.new(0, 4, 0)
			part(sky, {
				Name = "TeleskopAyak",
				Size = Vector3.new(0.25, (head - foot).Magnitude, 0.25),
				CFrame = CFrame.lookAt((foot + head) / 2, head) * CFrame.Angles(math.rad(90), 0, 0),
				Color = C.cloud,
			})
		end
		local tube = base + Vector3.new(0, 4.6, 0)
		part(sky, {
			Name = "TeleskopTup",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4, 1.2, 1.2),
			CFrame = CFrame.lookAt(tube, tube + out + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, math.rad(90), 0),
			Color = if off == 282 then C.baby else C.pink,
		})
	end
end

-- Bir klasörü modele çevirip merkezine göre büyütür (takılma alanları dev ağaca göre küçük kalmasın).
local function grow(parent: Instance, name: string, center: Vector3, scale: number)
	local f = parent:FindFirstChild(name)
	if not f then
		return
	end
	local m = Instance.new("Model")
	m.Name = name
	for _, child in f:GetChildren() do
		child.Parent = m
	end
	f:Destroy()
	m.WorldPivot = CFrame.new(center)
	m:ScaleTo(scale)
	m.Parent = parent
end

-- Pastel dönme dolap: yüzü ağaca bakar; kabinler yuvarlak, göbekte kalp. (İstemci ileride döndürür.)
local function ferrisWheel(parent: Instance, base: Vector3)
	-- üretilmiş dolap: geniş yüzü ağaca baksın (modelin +Z'si)
	local facing = math.deg(math.atan2(-base.X, -base.Z))
	if MapKit.place(parent, "Dolap", base, { height = 72, yaw = facing, collide = true }) then
		return
	end
	local m = folder(parent, "DonmeDolap")
	local n = Vector3.new(base.X, 0, base.Z).Unit -- dolabın normali: ağaca doğru/dışa
	local t = Vector3.new(-n.Z, 0, n.X)
	local R, hubH = 50, 62
	local hub = base + Vector3.new(0, hubH, 0)
	for _, side in { -1, 1 } do
		for _, sx in { -1, 1 } do
			local foot, head = base + n * side * 8 + t * sx * 26, hub + n * side * 6
			part(m, {
				Name = "DolapAyak",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new((head - foot).Magnitude, 2.4, 2.4),
				CFrame = CFrame.lookAt((foot + head) / 2, head) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.cloud,
			})
		end
	end
	part(m, {
		Name = "DolapMil",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(14, 3, 3),
		CFrame = CFrame.lookAt(hub, hub + n) * CFrame.Angles(0, math.rad(90), 0),
		Color = C.lavender,
	})
	for _, side in { -1, 1 } do
		for k = 0, 35 do
			local a0, a1 = math.rad(k * 10), math.rad((k + 1) * 10)
			local p0 = hub + n * side * 4 + t * math.cos(a0) * R + Vector3.new(0, math.sin(a0) * R, 0)
			local p1 = hub + n * side * 4 + t * math.cos(a1) * R + Vector3.new(0, math.sin(a1) * R, 0)
			part(m, {
				Name = "DolapHalka",
				Size = Vector3.new(1.6, 1.6, (p1 - p0).Magnitude + 0.2),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
				Color = if k % 2 == 0 then C.pink else C.cloud,
				CanCollide = false,
			})
		end
	end
	for k = 0, 11 do
		local a = math.rad(k * 30 + 15)
		local rim = t * math.cos(a) * R + Vector3.new(0, math.sin(a) * R, 0)
		for _, side in { -1, 1 } do
			local p0 = hub + n * side * 4
			local p1 = p0 + rim
			part(m, {
				Name = "DolapKol",
				Size = Vector3.new(0.7, 0.7, R),
				CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
				Color = C.cloud,
				CanCollide = false,
			})
		end
		local c = hub + rim - Vector3.new(0, 5.5, 0)
		part(m, {
			Name = "Kabin",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(7.5, 6.5, 7.5),
			CFrame = CFrame.new(c),
			Color = PASTELS[k % #PASTELS + 1],
			CanCollide = false,
		})
		part(m, {
			Name = "KabinCati",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(8, 2.4, 8),
			CFrame = CFrame.new(c + Vector3.new(0, 3.4, 0)),
			Color = C.pink,
			CanCollide = false,
		})
		part(m, {
			Name = "KabinAsma",
			Size = Vector3.new(0.4, 3, 0.4),
			CFrame = CFrame.new(c + Vector3.new(0, 4.8, 0)),
			Color = C.cloud,
			CanCollide = false,
		})
	end
	local toward = -n
	CatTreeMap.heart(m, CFrame.lookAt(hub + toward * 6, hub + toward * 30), 9, C.pink)
	cylinder(m, base + Vector3.new(0, 0.6, 0), 30, 1.2, { Name = "DolapZemin", Color = C.cream })
end

-- Kedi şekilli çalı heykeli: saksıda oturan yeşil kedi, pembe tasmalı.
local function catTopiary(parent: Instance, pos: Vector3, scale: number)
	local m = folder(parent, "KediCali")
	local cf = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
	cylinder(m, pos + Vector3.new(0, 1.2 * scale, 0), 6 * scale, 2.4 * scale, { Name = "Saksi", Color = C.cream })
	local green, light = C.leafDark, C.leaf
	part(m, {
		Name = "Govde",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(8, 8, 9) * scale,
		CFrame = cf * CFrame.new(0, 6 * scale, 0),
		Color = green,
	})
	part(m, {
		Name = "Bas",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 6.6 * scale,
		CFrame = cf * CFrame.new(0, 11.6 * scale, -2.6 * scale),
		Color = light,
	})
	for _, sx in { -1, 1 } do
		part(m, {
			ClassName = "WedgePart",
			Name = "Kulak",
			Size = Vector3.new(0.9, 2.8, 2.4) * scale,
			CFrame = cf
				* CFrame.new(sx * 1.9 * scale, 15.4 * scale, -2.6 * scale)
				* CFrame.Angles(0, math.rad(90 * sx), 0),
			Color = light,
		})
	end
	for k = 0, 6 do
		local u = k / 6
		part(m, {
			Name = "Kuyruk",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (2.4 - u * 0.9) * scale,
			CFrame = cf * CFrame.new(
				math.sin(u * math.pi) * 1.5 * scale,
				(4 + u * 9) * scale,
				(4.6 + math.sin(u * math.pi) * 2.4) * scale
			),
			Color = green,
		})
	end
	part(m, {
		Name = "Tasma",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9, 5.4, 5.4) * scale,
		CFrame = cf * CFrame.new(0, 9.1 * scale, -2.2 * scale) * CFrame.Angles(0, 0, math.rad(90)),
		Color = C.pink,
	})
	CatTreeMap.heart(m, cf * CFrame.new(0, 8.2 * scale, -4.7 * scale), 1.8 * scale, C.pink)
end

local function buildCute(root: Instance)
	local cute = folder(root, "Cutecore")
	local rng = Random.new(1717)
	-- takılma alanları: dört patikanın ucunda
	local spots = {
		picnic = polar(gapAngle(0), 330, 0),
		teacup = polar(gapAngle(1), 330, 0),
		gazebo = polar(gapAngle(2), 330, 0) + polar(gapAngle(2) + 180, 70, 0),
		swing = polar(gapAngle(3), 335, 0),
	}
	picnic(cute, spots.picnic, gapAngle(0) + 180, rng)
	teacupGarden(cute, spots.teacup)
	gazebo(cute, spots.gazebo)
	swingHill(cute, spots.swing)
	grow(cute, "PicnicMeadow", spots.picnic, 1.8)
	grow(cute, "TeacupGarden", spots.teacup, 1.8)
	grow(cute, "KoiGazebo", spots.gazebo, 1.8)
	grow(cute, "SwingHill", spots.swing, 1.8)
	-- dönme dolap ve kedi çalıları
	ferrisWheel(cute, polar(gapAngle(1) + 45, 360, 0))
	for k = 0, 7 do
		catTopiary(cute, polar(k * 45 + 22.5, 240, 0), 1.4)
	end
	-- gökkuşağı kemeri: girişten meydana
	rainbow(cute, polar(gapAngle(0), 192, 0), gapAngle(0))
	for g = 1, 3 do
		MapKit.place(
			cute,
			"Kemer",
			polar(gapAngle(g), 186, 0),
			{ height = 26, yaw = 90 - gapAngle(g), collide = false }
		)
	end
	-- mantarlar
	local caps = { Color3.fromRGB(255, 150, 170), C.lavender, C.carpets[6] }
	for k = 0, 27 do
		local p = polar(k * (360 / 28) + rng:NextNumber(-5, 5), rng:NextNumber(195, 520), 0)
		mushroom(cute, p, rng:NextNumber(1.2, 2.4), caps[k % 3 + 1])
	end
	-- süzülen puf kalpler ve parıltılar (istemci ileride hafifçe sallar)
	for k = 0, 19 do
		local a = k * (360 / 20) + rng:NextNumber(-6, 6)
		local pos = polar(a, rng:NextNumber(165, 260), rng:NextNumber(40, 230))
		local h = CatTreeMap.heart(
			cute,
			CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)),
			rng:NextNumber(3.5, 6),
			if k % 2 == 0 then C.pink else C.lavender
		)
		h:SetAttribute("Suzul", true)
		if k % 3 == 0 then
			CatTreeMap.sparkles(h:FindFirstChild("KalpUc") :: BasePart, C.pink, 2)
		end
	end
	-- flamalar: meydan fenerlerinin arasında
	local flagColors = { C.pink, C.cloud, C.lavender, C.butter, C.baby }
	for k = 0, 19 do
		local p0, p1 = polar(k * 18 + 9, 170, 9.2), polar((k + 1) * 18 + 9, 170, 9.2)
		part(cute, {
			Name = "FlamaIp",
			Size = Vector3.new(0.12, 0.12, (p1 - p0).Magnitude),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = C.cloud,
			CanCollide = false,
			CastShadow = false,
		})
		for j = 1, 6 do
			local q = p0:Lerp(p1, j / 7)
			local out = Vector3.new(q.X, 0, q.Z).Unit
			local sag = math.sin(math.pi * j / 7) * 1.4
			part(cute, {
				ClassName = "WedgePart",
				Name = "Flama",
				Size = Vector3.new(0.1, 1.6, 1.4),
				CFrame = CFrame.fromMatrix(q - Vector3.new(0, 0.9 + sag, 0), out, Vector3.yAxis)
					* CFrame.Angles(0, 0, math.pi),
				Color = flagColors[(j + k) % #flagColors + 1],
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

local function balloon(parent: Instance, pos: Vector3, colorA: Color3, colorB: Color3)
	if
		MapKit.place(parent, "Balon", pos - Vector3.new(0, 20, 0), { height = 40, yaw = pos.X % 360, shadow = false })
	then
		return
	end
	part(parent, {
		Name = "Balon",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 24,
		CFrame = CFrame.new(pos),
		Color = colorA,
		CanCollide = false,
		CastShadow = false,
	})
	for k = -1, 1, 2 do
		part(parent, {
			Name = "BalonSerit",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2.4, 24.2, 24.2),
			CFrame = CFrame.new(pos + Vector3.new(k * 5.5, 0, 0)),
			Color = colorB,
			CanCollide = false,
			CastShadow = false,
		})
	end
	part(parent, {
		Name = "BalonAgiz",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(9, 8, 9),
		CFrame = CFrame.new(pos - Vector3.new(0, 11, 0)),
		Color = colorA,
		CanCollide = false,
		CastShadow = false,
	})
	part(parent, {
		Name = "Sepet",
		Size = Vector3.new(5, 3.6, 5),
		CFrame = CFrame.new(pos - Vector3.new(0, 21, 0)),
		Color = C.bark,
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		CastShadow = false,
	})
	for _, o in { Vector3.new(2, 0, 2), Vector3.new(-2, 0, 2), Vector3.new(2, 0, -2), Vector3.new(-2, 0, -2) } do
		part(parent, {
			Name = "Ip",
			Size = Vector3.new(0.2, 7, 0.2),
			CFrame = CFrame.new(pos + o - Vector3.new(0, 16, 0)),
			Color = C.plum,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

local function buildScenery(root: Instance)
	local s = folder(root, "Cevre")
	local rng = Random.new(20260926)
	-- ağaçlar geniş bir çayırın dış halkasında, küçük korular hâlinde (merkez ferah kalsın)
	for g = 0, 13 do
		local ga = g * (360 / 14) + rng:NextNumber(-6, 6)
		local gr = rng:NextNumber(470, 680)
		for _ = 1, 3 do
			local p = polar(ga + rng:NextNumber(-5, 5), gr + rng:NextNumber(-30, 30), 0)
			buildTree(s, p, rng:NextNumber(2.4, 3.6), rng:NextNumber() < 0.35)
		end
	end
	-- çalılar ve çiçek tarlaları
	for k = 0, 23 do
		local p = polar(k * 15 + rng:NextNumber(-5, 5), rng:NextNumber(200, 320), 0)
		if MapKit.place(s, "Cali_Cicekli", p, { height = rng:NextNumber(4, 6.5), yaw = rng:NextNumber(0, 360) }) then
			continue
		end
		for j = 0, 2 do
			part(s, {
				Name = "Cali",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * (5 - j),
				CFrame = CFrame.new(p + Vector3.new(j * 2.2, 1.2, j * 1.1)),
				Color = if j == 1 then C.leaf else C.leafDark,
				CanCollide = false,
			})
		end
	end
	for k = 0, 23 do
		local p = polar(k * 15 + 7, rng:NextNumber(210, 580), 0)
		flowerCluster(s, p, rng:NextNumber(6, 10), 20, PASTELS[k % #PASTELS + 1], rng)
	end
	-- dopdolu çayır: patikalar arasında iç halka ağaçları ve kaya kümeleri
	for k = 0, 27 do
		local a = k * (360 / 28) + rng:NextNumber(-4, 4)
		local r = rng:NextNumber(200, 400)
		local near = false
		for g = 0, 3 do
			if math.abs(((a - gapAngle(g) + 180) % 360) - 180) < 9 then
				near = true -- patikanın üstüne ağaç dikme
			end
		end
		if not near then
			buildTree(s, polar(a, r, 0), rng:NextNumber(1.6, 2.4), k % 4 == 0)
		end
	end
	for k = 0, 17 do
		MapKit.place(
			s,
			"Kaya",
			polar(k * 20 + rng:NextNumber(-6, 6), rng:NextNumber(190, 560), 0),
			{ height = rng:NextNumber(2.5, 5.5), yaw = rng:NextNumber(0, 360), collide = true }
		)
	end
	-- sıcak hava balonları: gökyüzüne derinlik
	balloon(s, polar(gapAngle(1) + 10, 460, 250), C.carpets[1], C.carpets[5])
	balloon(s, polar(gapAngle(3) - 15, 540, 300), C.carpets[3], C.carpets[4])
	balloon(s, polar(gapAngle(0) + 30, 620, 220), C.carpets[2], C.carpets[1])
	-- bulutlar: yuvarlak top kümeleri (ilk hâli, kullanıcı isteği)
	for k = 0, 11 do
		local a = k * 30 + rng:NextNumber(-10, 10)
		local center = polar(a, rng:NextNumber(260, 520), rng:NextNumber(200, 320))
		local cloudNames = MapKit.available({ "Bulut_1", "Bulut_2" })
		if #cloudNames > 0 then
			MapKit.place(
				s,
				cloudNames[k % #cloudNames + 1],
				center,
				{ scale = rng:NextNumber(5, 8), yaw = rng:NextNumber(0, 360), shadow = false }
			)
			continue
		end
		for _ = 1, 5 do
			local off = Vector3.new(rng:NextNumber(-22, 22), rng:NextNumber(-3, 6), rng:NextNumber(-9, 9))
			part(s, {
				Name = "Bulut",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * rng:NextNumber(18, 34),
				CFrame = CFrame.new(center + off),
				Color = C.cloud,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	-- dev yumak: meydanın simge süsü
	local yarn = polar(CatTreeMap.cafeAngle(1) - 45, 128, 7)
	if not MapKit.place(s, "Yumak", yarn - Vector3.new(0, 7, 0), { height = 16, yaw = 30, collide = true }) then
		part(s, {
			Name = "DevYumak",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 9,
			CFrame = CFrame.new(yarn),
			Color = Color3.fromRGB(176, 214, 246),
			Material = Enum.Material.Fabric,
		})
		for k = 0, 3 do
			local band = CFrame.new(yarn) * CFrame.Angles(math.rad(k * 45), math.rad(k * 30), 0)
			part(s, {
				Name = "YumakIp",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.35, 9.25, 9.25),
				CFrame = band,
				Color = Color3.fromRGB(150, 192, 236),
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
end

-- Geniş taban ve yan direkler: ağaç tek bir direk gibi değil, gerçek, tıknaz bir kedi ağacı gibi dursun.
local function buildBaseAndPosts(root: Instance)
	local b = folder(root, "TabanVeDirekler")
	local R0 = CatTreeMap.TRUNK_RADIUS
	-- taban yatağı: kalın halı disk, kenarında puf halka
	cylinder(
		b,
		Vector3.new(0, 0.6, 0),
		108,
		1.2,
		{ Name = "TabanYatak", Color = C.carpets[3], Material = Enum.Material.Fabric }
	)
	cylinder(b, Vector3.new(0, 0.2, 0), 110, 0.8, { Name = "TabanTahta", Color = C.board })
	for k = 0, 71 do
		part(b, {
			Name = "TabanPuf",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(6, 3.2, 6),
			CFrame = CFrame.new(polar(k * 5, 110, 1)),
			Color = if k % 2 == 0 then C.pink else C.cloud,
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end
	-- gövde eteği: tabana oturan geniş sisal halka
	cylinder(
		b,
		Vector3.new(0, 3, 0),
		R0 + 8,
		6,
		{ Name = "GovdeEtek", Color = C.sisalDark, Material = Enum.Material.Fabric }
	)
	cylinder(
		b,
		Vector3.new(0, 7, 0),
		R0 + 4,
		2,
		{ Name = "GovdeEtek2", Color = C.sisalLight, Material = Enum.Material.Fabric }
	)

	-- üç yan direk, kafe yönlerinin arasında; her birinin tepesinde bir kedi köşesi
	local posts = {
		{ angle = CatTreeMap.cafeAngle(1) + 45, height = 170, kind = "yatak", radius = 13 },
		{ angle = CatTreeMap.cafeAngle(1) + 120, height = 240, kind = "oyuncak", radius = 12 },
		{ angle = CatTreeMap.cafeAngle(1) + 135, height = 300, kind = "ev", radius = 15 },
		{ angle = CatTreeMap.cafeAngle(1) + 245, height = 120, kind = "oyuncak", radius = 12 },
		{ angle = CatTreeMap.cafeAngle(1) + 315, height = 395, kind = "yatak", radius = 16 },
	}
	for n, post in posts do
		local r = R0 + 46
		local h = post.height
		local base = polar(post.angle, r, 0)
		cylinder(
			b,
			base + Vector3.new(0, h / 2, 0),
			post.radius,
			h,
			{ Name = "YanDirek" .. n, Color = C.sisal, Material = Enum.Material.Fabric }
		)
		local y = 4
		local band = 0
		while y < h - 2 do
			band += 1
			cylinder(b, base + Vector3.new(0, y, 0), post.radius + 0.3, 1, {
				Name = "YanSargi",
				Color = if band % 2 == 0 then C.sisalDark else C.sisalLight,
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
			y += 3.2
		end
		cylinder(
			b,
			base + Vector3.new(0, 3, 0),
			post.radius + 6,
			6,
			{ Name = "YanDirekEtek", Color = C.carpets[n + 1], Material = Enum.Material.Fabric }
		)
		-- gövdeye bağlayan kalın dal (yarı yükseklikte)
		local p0 = polar(post.angle, R0 - 1, h * 0.55)
		local p1 = polar(post.angle, r - 10, h * 0.55 + 10)
		part(b, {
			Name = "YanDal",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new((p1 - p0).Magnitude, 8, 8),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0),
			Color = C.sisalDark,
			Material = Enum.Material.Fabric,
		})
		local top = base + Vector3.new(0, h, 0)
		cylinder(b, top + Vector3.new(0, 0.4, 0), 22, 2.4, { Name = "YanPlatform", Color = C.board })
		cylinder(
			b,
			top + Vector3.new(0, 1.8, 0),
			22.4,
			0.8,
			{ Name = "YanHali", Color = C.carpets[n + 3], Material = Enum.Material.Fabric }
		)
		for k = 0, 29 do
			part(b, {
				Name = "Dantel",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.4,
				CFrame = CFrame.new(top + polar(k * 12, 22.6, 0.8)),
				Color = C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
		if
			post.kind == "yatak"
			and MapKit.place(
				b,
				"Yatak_Simit",
				top + Vector3.new(0, 2.2, 0),
				{ height = 11, yaw = post.angle, collide = true }
			)
		then
			-- üretilmiş simit yatak (HaritaKit)
		elseif post.kind == "yatak" then
			-- dev simit yatak
			for k = 0, 23 do
				part(b, {
					Name = "YatakPuf",
					Shape = Enum.PartType.Ball,
					Size = Vector3.one * 7,
					CFrame = CFrame.new(top + polar(k * 15, 13, 5)),
					Color = if k % 2 == 0 then C.lavender else C.cloud,
					Material = Enum.Material.Fabric,
				})
			end
			cylinder(
				b,
				top + Vector3.new(0, 2.8, 0),
				12,
				1.6,
				{ Name = "YatakIc", Color = C.cream, Material = Enum.Material.Fabric }
			)
		elseif
			post.kind == "ev"
			and MapKit.place(
				b,
				"Condo",
				top + Vector3.new(0, 2.2, 0),
				{ height = 30, yaw = -post.angle - 90, collide = true }
			)
		then
			-- üretilmiş kedi evi (HaritaKit)
		elseif post.kind == "ev" then
			-- kedi evi (condo): yuvarlak kapılı küp, üstünde kulaklar
			local cf = CFrame.lookAt(top + Vector3.new(0, 14, 0), Vector3.new(0, top.Y + 14, 0))
			part(b, {
				Name = "Condo",
				Size = Vector3.new(28, 24, 28),
				CFrame = cf,
				Color = C.sisalLight,
				Material = Enum.Material.Fabric,
			})
			part(b, {
				Name = "CondoDelik",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.6, 13, 13),
				CFrame = cf * CFrame.new(0, -2, -14) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.plum,
			})
			part(b, {
				Name = "CondoDelikKenar",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.4, 15, 15),
				CFrame = cf * CFrame.new(0, -2, -13.9) * CFrame.Angles(0, math.rad(90), 0),
				Color = C.pink,
			})
			part(b, {
				Name = "CondoCati",
				Size = Vector3.new(30, 2, 30),
				CFrame = cf * CFrame.new(0, 13, 0),
				Color = C.carpets[1],
				Material = Enum.Material.Fabric,
			})
			for _, side in { -1, 1 } do
				local ear = cf * CFrame.new(side * 8, 20, 0) * CFrame.Angles(0, math.rad(90 * side), 0)
				part(b, {
					ClassName = "WedgePart",
					Name = "CondoKulak",
					Size = Vector3.new(2, 11, 9),
					CFrame = ear,
					Color = C.carpets[1],
					Material = Enum.Material.Fabric,
				})
				part(b, {
					ClassName = "WedgePart",
					Name = "CondoKulakIc",
					Size = Vector3.new(2.2, 7, 5.4),
					CFrame = ear * CFrame.new(0, -1.4, -0.9),
					Color = C.cloud,
					Material = Enum.Material.Fabric,
				})
			end
			CatTreeMap.heart(b, cf * CFrame.new(0, 6, -14.4), 5, C.pink)
		else
			-- sarkan oyuncaklar ve tepede dev yumak
			MapKit.place(b, "Yumak", top + Vector3.new(0, 2.2, 0), { height = 9, yaw = post.angle, collide = true })
			for k = 0, 4 do
				local hang = top + polar(k * 72 + 20, 18, -0.4)
				local drop = 10 + (k % 3) * 4
				part(b, {
					Name = "Ip",
					Size = Vector3.new(0.3, drop, 0.3),
					CFrame = CFrame.new(hang - Vector3.new(0, drop / 2, 0)),
					Color = C.plum,
					CanCollide = false,
				})
				part(b, {
					Name = "OyuncakTop",
					Shape = Enum.PartType.Ball,
					Size = Vector3.one * 4,
					CFrame = CFrame.new(hang - Vector3.new(0, drop + 1.6, 0)),
					Color = PASTELS[k % #PASTELS + 1],
					Material = Enum.Material.Fabric,
					CanCollide = false,
				})
			end
			CatTreeMap.heart(b, CFrame.new(top + Vector3.new(0, 8, 0)), 7, C.pink)
		end
	end
end

-- Harita sınırı (kullanıcı fikri): birbirine kaynaşan, tepesi çimenli dev sütun kayalardan halka. Hem
-- dünyanın duvarı hem çerçevesi; öne alçak, arkaya yüksek. Kütüphanede sütun yoksa kurulmaz.
CatTreeMap.BOUNDARY_RADIUS = 720
CatTreeMap.ISLAND_RADIUS = 850 -- çayırın bittiği yer (duvarın biraz dışı); ötesi bulut denizi
local function buildBoundary(root: Instance)
	if not MapKit.has("Sinir_Sutun") then
		return
	end
	local ring = folder(root, "Sinir")
	local rng = Random.new(4242)
	local R = CatTreeMap.BOUNDARY_RADIUS
	-- üç katlı birleşik dağ duvarı: sütunlar üst üste biner, arada boşluk kalmaz (kullanıcı isteği)
	local tiers = {
		{ radius = R - 50, count = 128, height = 72, jitter = 5, widen = 2.1, trees = 6 },
		{ radius = R + 15, count = 72, height = 132, jitter = 10, widen = 1.45, trees = 4 },
		{ radius = R + 85, count = 56, height = 200, jitter = 18, widen = 1.35, trees = 6 },
	}
	-- duvar dibi: çimenli toprak seti; sütun dipleri gömülür, aralarda boşluk kalmaz
	for k = 0, 119 do
		local a = k * 3
		Workspace.Terrain:FillBall(polar(a, R - 40, -16), 36, Enum.Material.Grass)
	end
	for t, tier in tiers do
		for k = 0, tier.count - 1 do
			local a = (k + (t - 1) * 0.5) * (360 / tier.count) + rng:NextNumber(-0.6, 0.6)
			local h = tier.height + rng:NextNumber(-tier.jitter, tier.jitter)
			local p = polar(a, tier.radius + rng:NextNumber(-4, 4), 0)
			MapKit.place(ring, "Sinir_Sutun", p - Vector3.new(0, 4, 0), {
				height = h,
				yaw = rng:NextNumber(0, 360),
				collide = true,
				shadow = t == 1,
				widthScale = tier.widen,
			})
			if k % tier.trees == 0 then
				buildTree(ring, p + Vector3.new(0, h - 6, 0), rng:NextNumber(1.8, 2.8), k % 2 == 0)
			end
		end
	end
end

-- Kule süslemesi: belli yüksekliklerde fırfırlı halı kuşaklar (kedi pencereleri ve sarmaşıklar kullanıcı
-- isteğiyle kaldırıldı). Blender gövdesi (KK_Govde) varsa kuşaklar gövdenin içinde, bunlar kurulmaz.
local function dressTower(root: Instance)
	local deco = folder(root, "KuleSus")
	local R0 = CatTreeMap.TRUNK_RADIUS
	local turn = 360 * CatTreeMap.RISE_PER_DEGREE -- bir turda yükselme (144)
	-- fırfırlı halı kuşaklar (rampayla kesiştiği yerde çarpışmasız)
	for _, h in { 120, 264, 408 } do
		cylinder(deco, Vector3.new(0, h, 0), R0 + 1.2, 2.4, {
			Name = "Kusak",
			Color = C.carpets[(h // 72) % #C.carpets + 1],
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		for k = 0, 59 do
			part(deco, {
				Name = "KusakFirfir",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 2.6,
				CFrame = CFrame.new(polar(k * 6, R0 + 1.6, h - 1.4)),
				Color = C.cloud,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

-- Pati asansörü kapıları: gövdede, tabanda ve her sahanlıkta. Sunucu durak listesini ProximityPrompt
-- ile açar (ElevatorStop özniteliği: 0 = meydan, 1..8 = kafe, 9 = teras).
local function door(parent: Instance, angle: number, y: number, stop: number)
	local R = CatTreeMap.TRUNK_RADIUS
	local base = polar(angle, R + 0.1, y)
	local cf = CFrame.lookAt(base, Vector3.new(0, y, 0))
	local d = part(parent, {
		Name = "AsansorKapi" .. stop,
		Size = Vector3.new(5, 7, 0.6),
		CFrame = cf * CFrame.new(0, 3.5, 0),
		Color = C.plum,
	})
	part(parent, {
		Name = "KapiKemer",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 5, 5),
		CFrame = cf * CFrame.new(0, 7, 0) * CFrame.Angles(0, math.rad(90), 0),
		Color = C.plum,
	})
	part(
		parent,
		{ Name = "KapiCerceve", Size = Vector3.new(6.2, 0.6, 1), CFrame = cf * CFrame.new(0, 0.3, 0), Color = C.pink }
	)
	-- pati işareti
	cylinder(
		parent,
		(cf * CFrame.new(0, 8.4, -0.5)).Position,
		0.9,
		0.2,
		{ Name = "KapiPati", Color = C.pink, CanCollide = false }
	).CFrame = cf
		* CFrame.new(0, 8.3, -0.45)
		* CFrame.Angles(0, math.rad(90), 0)
	d:SetAttribute("ElevatorStop", stop)
	return d
end

local function buildElevator(root: Instance)
	local e = folder(root, "PatiAsansoru")
	door(e, CatTreeMap.cafeAngle(1) - CatTreeMap.ANGLE_STEP / 2, 0, 0)
	for i = 1, CatTreeMap.CAFE_COUNT do
		door(e, CatTreeMap.cafeAngle(i) + 12, CatTreeMap.rampHeight(CatTreeMap.cafeAngle(i) + 12), i)
	end
	local pad = cylinder(
		e,
		polar(CatTreeMap.rampEnd() - 150, 38, CatTreeMap.TERRACE_Y + 0.15),
		3,
		0.3,
		{ Name = "AsansorKapi" .. (CatTreeMap.CAFE_COUNT + 1), Color = C.plum }
	)
	pad:SetAttribute("ElevatorStop", CatTreeMap.CAFE_COUNT + 1)
end

-- Kafeler: her biri için dış kulübe (ağaçta) ve büyük iç mekân (gökte, ayrı oda). Kapı tetikleyicileri
-- CafeIndex özniteliği taşır; sunucu (CafeDoors) giriş/çıkışta ışınlar.
local function buildCafes(root: Instance): { Model }
	local cafes = folder(root, "Kafeler")
	local list = {}
	for i = 1, CatTreeMap.CAFE_COUNT do
		local cafe = Instance.new("Model")
		cafe.Name = "Kafe" .. i
		cafe:SetAttribute("CafeIndex", i)
		cafe:SetAttribute("ExteriorFrame", CatTreeMap.cafeFrame(i))
		cafe:SetAttribute("InteriorFrame", CatTreeMap.interiorFrame(i))
		cafe.Parent = cafes
		local _, enter = CafeExterior.build(cafe, CatTreeMap.cafeFrame(i), 1, nil)
		local _, exit = CafeShell.build(cafe, CatTreeMap.interiorFrame(i), 1, nil)
		enter:SetAttribute("CafeIndex", i)
		exit:SetAttribute("CafeIndex", i)
		list[i] = cafe
	end
	return list
end

function CatTreeMap.spawnCFrame(): CFrame
	local a = CatTreeMap.cafeAngle(1) - CatTreeMap.ANGLE_STEP / 2
	local p = polar(a, 150, 0.5)
	return CFrame.lookAt(p, Vector3.new(0, 0.5, 0))
end

-- Üretilmiş dokular (MaterialService, yapay zekâ): gövde, yan direkler ve dallar gerçek sisal ip gibi
-- görünür; doku varsa eski çizgi bantları kaldırılır. Doku yoksa hiçbir şey değişmez.
CatTreeMap.SISAL = "KK_Sisal1" -- yatay sarım (ilk varyant dikey görünüyordu)
CatTreeMap.WOOD = "KK_PastelTahta1" -- pembe-krem tahta (0 numara mavi/yıpranmış çıktı)
local SISAL_PARTS = { Govde = true, YanDal = true, GovdeEtek = true }
local BAND_PARTS = { Sargi = true, YanSargi = true, DalSargi = true }
local function dressMaterials(root: Instance)
	local MaterialService = game:GetService("MaterialService")
	if not MaterialService:FindFirstChild(CatTreeMap.SISAL, true) then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if BAND_PARTS[d.Name] then
				d:Destroy()
			elseif
				(d.Name == "Rampa" or d.Name:match("^Kopru%d+$"))
				and MaterialService:FindFirstChild(CatTreeMap.WOOD, true)
			then
				d.Material = Enum.Material.WoodPlanks
				d.MaterialVariant = CatTreeMap.WOOD
				if d.Name ~= "Basamak" then
					d.Color = Color3.fromRGB(255, 244, 240)
				end -- basamaklar pembe-krem sırayla
			elseif SISAL_PARTS[d.Name] or d.Name:match("^YanDirek%d+$") or d.Name:match("^Dal%d+$") then
				d.Material = Enum.Material.Fabric
				d.MaterialVariant = CatTreeMap.SISAL
				d.Color = Color3.fromRGB(255, 232, 238)
			end
		end
	end
end

-- Blender kulesi (tools/blender/tower.py → Import 3D → HaritaKit.Kule_Blender, dünya konumuna hizalı):
-- varsa kulenin bütün görseli bu modeldir. Eski parçalardan çarpışanlar görünmez zemin olarak kalır
-- (rampa, köprü, platform, teras, trabzan), yalnız görsel olanlar silinir. Üretilmiş eşyalar korunur.
local KEEP_VISIBLE = { Kulak = true, KulakIc = true, Ip = true, OyuncakTop = true, DevKulak = true }
-- Blender korkuluk dilimlerinin taban ortası (build/mapprops/props.json, mapprops.rail_bases)
local RAIL_BASES = {
	BL_tower_rail_1 = Vector3.new(0.2341, 3.6, 0),
	BL_tower_rail_2 = Vector3.new(0, 110.229, 0),
	BL_tower_rail_3 = Vector3.new(0.0033, 218.229, -0.0031),
}
local TOWER_FOLDERS = { "Govde", "Platformlar", "TabanVeDirekler", "Teras", "Rampa", "KuleSus" }
local function useTowerKit(root: Instance)
	local ServerStorage = game:GetService("ServerStorage")
	local kitFolder = ServerStorage:FindFirstChild(MapKit.FOLDER)
	local kit = kitFolder and kitFolder:FindFirstChild("Kule_Blender")
	if not kit then
		return
	end
	local m = kit:Clone()
	m.Name = "KuleGorsel"
	-- yeni Blender korkuluğu (mapprops.tower_rail_*): kesintisiz, köprü köşelerinde uzun direkler
	if MapKit.has("BL_tower_rail_1") then
		local old = m:FindFirstChild("KK_Korkuluk", true)
		if old then
			old:Destroy()
		end
		for name, base in RAIL_BASES do
			local src = kitFolder:FindFirstChild(name)
			if src then
				local rail = src:Clone()
				rail:PivotTo(CFrame.new(base))
				for _, d in rail:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
						d.CastShadow = false
					end
				end
				rail.Parent = m
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	for _, name in TOWER_FOLDERS do
		local f = root:FindFirstChild(name)
		if f then
			for _, d in f:GetChildren() do
				if d:IsA("BasePart") and not KEEP_VISIBLE[d.Name] then
					if d.CanCollide then
						d.Transparency = 1
						d.CastShadow = false
						for _, g in d:GetChildren() do
							if g:IsA("SurfaceGui") or g:IsA("Decal") then
								g:Destroy()
							end
						end
					else
						d:Destroy()
					end
				end
			end
		end
	end
	m.Parent = root
end

-- Zemin parçalarının (meydan, yollar, piknik, taban, yürüyüş yolları) altındaki çimi toprağa çevirir: Roblox'un
-- hareketli çim yaprakları taş ve tahta zeminlerin içinden fışkırmasın (kullanıcı 2026-09-27: "çimen olmaması
-- gereken yerdeki çimenleri kaldır"). Arazi şekli değişmez, yalnız malzeme (ReplaceMaterial).
local function clearGrassUnder(root: Instance)
	local terrain = Workspace.Terrain
	local count = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf, size = d.CFrame, d.Size
			-- dönüşten bağımsız dünya sınır kutusu
			local ax = math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z
			local ay = math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
			local az = math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
			local bottom = cf.Position.Y - ay / 2
			-- yere yakın (çim boyu içinde) ve en az 3×3 stud yatay kaplayan parçalar
			if bottom < 2.5 and bottom > -6 and ay <= 2.5 and ax >= 3 and az >= 3 then -- yalnız düz zeminler
				local lo = Vector3.new(cf.Position.X - ax / 2 - 1, -8, cf.Position.Z - az / 2 - 1)
				local hi = Vector3.new(cf.Position.X + ax / 2 + 1, 4, cf.Position.Z + az / 2 + 1)
				local region = Region3.new(lo, hi):ExpandToGrid(4)
				pcall(terrain.ReplaceMaterial, terrain, region, 4, Enum.Material.Grass, Enum.Material.Ground)
				count += 1
			end
		end
	end
	return count
end

function CatTreeMap.build(): { root: Folder, cafes: { Model } }
	local old = Workspace:FindFirstChild(CatTreeMap.FOLDER)
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = CatTreeMap.FOLDER
	buildGround(root)
	buildTrunk(root)
	buildBaseAndPosts(root)
	buildRamp(root)
	dressTower(root)
	buildPlatforms(root)
	buildTerrace(root)
	buildElevator(root)
	buildScenery(root)
	buildCute(root)
	buildBoundary(root)
	buildSkyHangouts(root)
	MapPark.build(root, {
		gapAngle = gapAngle,
		boundary = CatTreeMap.BOUNDARY_RADIUS,
		plaza = 178,
	})
	MapPark.declutter(root)
	MapPark.clouds(root, CatTreeMap.ISLAND_RADIUS)
	local cafes = buildCafes(root)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Giris"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CatTreeMap.spawnCFrame()
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = root
	dressMaterials(root)
	useTowerKit(root)
	clearGrassUnder(root)
	for _, name in { "Govde", "TabanVeDirekler", "Platformlar", "Teras", "Rampa" } do
		for _, d in (root:FindFirstChild(name) :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
	end
	root.Parent = Workspace
	return { root = root, cafes = cafes }
end

return CatTreeMap
