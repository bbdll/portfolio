--!strict
-- Kedi modelleri: chibi oranlarda (büyük kafa, tombul oturan gövde), temel parçalar ve elipsoid ağlarla kodla kurulur.
-- Hazır model ya da dış asset yok; parçacık dokuları Roblox istemcisinin yerleşik (rbxasset://) dosyalarıdır.
-- Irk görünümü BREEDS tablosunda veridir. Nadirlik süsleri ve efektleri (minder, tasma, kurdele, parıltı, aura,
-- ışık sütunu, taç, hale, kanat, yörünge yıldızları) basamağa göre birikir: basamak arttıkça daha "premium" görünür.
-- Yapı: "Govde" tek ankrajlı parçadır, diğer tüm parçalar WeldConstraint ile ona bağlıdır; modeli taşımak için
-- sadece gövdenin CFrame'i değişir. Model pivotu kedinin ayak altı ortasıdır, yüzü -Z yönündedir.
-- Performans: PointLight yok; parıltı Neon malzeme ve düşük hızlı parçacıklarla.
-- Bu modül İSTEMCİDE çalışır: sunucu sadece hafif bir çapa (tek parça + nitelikler) replike eder, detaylı modeli
-- her oyuncu kendisi kurar (ağ yükü ve sunucu parça sayısı düşük kalır).

local CatModels = {}

export type Breed = {
	fur: Color3,
	accent: Color3?, -- desen rengi (çizgi, leke, uç)
	chest: Color3?, -- göğüs / ağız çevresi / pati
	eyes: Color3,
	eyes2: Color3?, -- farklı renk gözler (heterokromi)
	pattern: string, -- solid | tabby | tiger | tuxedo | calico | tortie | points | spots | bicolor | smoke
	ears: string?, -- normal | fold | tufts | big | bunny
	tail: string?, -- fluffy (varsayılan) | thin | none
	fluffy: boolean?,
	material: Enum.Material?,
	short: boolean?, -- kısa bacak (Munchkin)
	special: string?, -- strawberry | mochi | bee | frog | sakura | cloud | crystal | ghost | royal | lava | ice | devil | galaxy | rainbow
}

local PINK = Color3.fromRGB(255, 160, 185)
local DARK = Color3.fromRGB(35, 28, 35)
local WHITE = Color3.fromRGB(255, 252, 248)
local ORANGE = Color3.fromRGB(240, 150, 70)
local GOLD = Color3.fromRGB(255, 205, 80)
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local function c(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

CatModels.BREEDS = {
	-- Gerçek ırklar
	Tabby = {
		fur = c(245, 170, 90),
		accent = c(205, 115, 50),
		chest = c(255, 236, 210),
		eyes = c(110, 190, 90),
		pattern = "tabby",
	},
	GrayTabby = {
		fur = c(170, 170, 180),
		accent = c(95, 95, 105),
		chest = c(240, 240, 245),
		eyes = c(150, 200, 90),
		pattern = "tabby",
	},
	Tuxedo = { fur = c(45, 42, 50), chest = WHITE, eyes = c(240, 200, 70), pattern = "tuxedo" },
	Midnight = { fur = c(38, 35, 45), chest = c(38, 35, 45), eyes = c(255, 210, 60), pattern = "solid" },
	Snowball = { fur = WHITE, chest = WHITE, eyes = c(90, 170, 255), pattern = "solid" },
	Cream = { fur = c(250, 225, 180), chest = c(255, 245, 225), eyes = c(210, 140, 60), pattern = "solid" },
	Calico = { fur = WHITE, accent = ORANGE, chest = WHITE, eyes = c(120, 180, 90), pattern = "calico" },
	Tortie = {
		fur = c(60, 45, 40),
		accent = c(215, 120, 55),
		chest = c(60, 45, 40),
		eyes = c(230, 170, 60),
		pattern = "tortie",
	},
	RussianBlue = { fur = c(140, 155, 175), chest = c(165, 178, 195), eyes = c(90, 210, 120), pattern = "solid" },
	ScottishFold = { fur = c(200, 205, 215), chest = WHITE, eyes = c(240, 170, 60), pattern = "solid", ears = "fold" },
	Siamese = {
		fur = c(250, 236, 215),
		accent = c(120, 90, 75),
		chest = c(255, 246, 232),
		eyes = c(80, 160, 255),
		pattern = "points",
	},
	TurkishVan = {
		fur = WHITE,
		accent = c(225, 135, 70),
		chest = WHITE,
		eyes = c(90, 170, 255),
		eyes2 = c(240, 190, 70),
		pattern = "bicolor",
	},
	Persian = { fur = c(255, 225, 190), chest = WHITE, eyes = c(230, 150, 60), pattern = "solid", fluffy = true },
	MaineCoon = {
		fur = c(150, 110, 80),
		accent = c(90, 60, 45),
		chest = c(240, 225, 205),
		eyes = c(150, 200, 80),
		pattern = "tabby",
		ears = "tufts",
		fluffy = true,
	},
	Bengal = {
		fur = c(235, 185, 100),
		accent = c(110, 70, 40),
		chest = c(255, 235, 200),
		eyes = c(120, 200, 110),
		pattern = "spots",
	},
	Sphynx = {
		fur = c(245, 200, 190),
		chest = c(250, 215, 205),
		eyes = c(120, 210, 170),
		pattern = "solid",
		ears = "big",
		tail = "thin",
	},
	Ragdoll = {
		fur = c(250, 245, 238),
		accent = c(140, 150, 180),
		chest = WHITE,
		eyes = c(70, 140, 255),
		pattern = "points",
		fluffy = true,
	},
	Abyssinian = {
		fur = c(210, 130, 70),
		accent = c(150, 85, 45),
		chest = c(245, 200, 160),
		eyes = c(200, 180, 60),
		pattern = "smoke",
		ears = "big",
	},
	TurkishAngora = {
		fur = WHITE,
		chest = WHITE,
		eyes = c(90, 170, 255),
		eyes2 = c(240, 190, 70),
		pattern = "solid",
		fluffy = true,
	},
	Shorthair = { fur = c(170, 170, 180), chest = c(240, 240, 245), eyes = c(120, 200, 110), pattern = "solid" },
	Bicolor = { fur = c(245, 170, 90), chest = WHITE, eyes = c(110, 180, 230), pattern = "blaze" },
	Munchkin = {
		fur = c(245, 170, 90),
		chest = c(255, 236, 210),
		eyes = c(130, 190, 90),
		pattern = "solid",
		ears = "small",
		short = true,
	},
	NorwegianForest = {
		fur = c(150, 110, 80),
		accent = c(90, 60, 45),
		chest = c(245, 235, 220),
		eyes = c(170, 200, 80),
		pattern = "tabby",
		ears = "tufts",
		fluffy = true,
	},
	Toyger = {
		fur = c(235, 150, 60),
		accent = c(60, 40, 30),
		chest = c(255, 230, 200),
		eyes = c(160, 200, 80),
		pattern = "tiger",
	},
	Savannah = {
		fur = c(235, 205, 140),
		accent = c(90, 60, 35),
		chest = c(250, 235, 205),
		eyes = c(200, 190, 70),
		pattern = "spots",
		ears = "big",
	},

	-- Fantastik kediler
	Strawberry = {
		fur = c(255, 205, 215),
		chest = WHITE,
		eyes = c(230, 80, 110),
		pattern = "solid",
		special = "strawberry",
	},
	Mochi = {
		fur = c(255, 240, 245),
		accent = c(255, 190, 210),
		chest = WHITE,
		eyes = c(90, 60, 80),
		pattern = "solid",
		fluffy = true,
		special = "mochi",
	},
	HoneyBee = {
		fur = c(255, 210, 70),
		accent = c(50, 40, 35),
		chest = c(255, 235, 150),
		eyes = c(90, 60, 30),
		pattern = "tiger",
		special = "bee",
	},
	FrogHat = {
		fur = c(170, 225, 150),
		chest = c(235, 250, 220),
		eyes = c(80, 140, 60),
		pattern = "solid",
		special = "frog",
	},
	Bunny = {
		fur = c(250, 240, 250),
		chest = WHITE,
		eyes = c(220, 90, 130),
		pattern = "solid",
		ears = "bunny",
		fluffy = true,
	},
	Sakura = {
		fur = c(255, 220, 235),
		accent = c(255, 150, 190),
		chest = WHITE,
		eyes = c(200, 90, 150),
		pattern = "solid",
		fluffy = true,
		special = "sakura",
	},
	Cloud = {
		fur = c(235, 245, 255),
		chest = WHITE,
		eyes = c(110, 170, 255),
		pattern = "solid",
		fluffy = true,
		special = "cloud",
	},
	Crystal = {
		fur = c(170, 235, 255),
		chest = c(215, 250, 255),
		eyes = c(60, 150, 255),
		pattern = "solid",
		material = Enum.Material.Glass,
		special = "crystal",
	},
	Ghost = {
		fur = c(235, 240, 255),
		chest = WHITE,
		eyes = c(120, 110, 200),
		pattern = "solid",
		tail = "thin",
		special = "ghost",
	},
	Royal = {
		fur = c(250, 245, 235),
		chest = WHITE,
		eyes = c(90, 120, 230),
		pattern = "solid",
		fluffy = true,
		special = "royal",
	},
	Lava = {
		fur = c(55, 35, 35),
		accent = c(255, 110, 30),
		chest = c(80, 45, 40),
		eyes = c(255, 140, 40),
		pattern = "solid",
		special = "lava",
	},
	Frost = {
		fur = c(215, 240, 255),
		accent = c(150, 210, 255),
		chest = WHITE,
		eyes = c(90, 200, 255),
		pattern = "solid",
		fluffy = true,
		special = "ice",
	},
	Devil = { fur = c(60, 30, 45), chest = c(90, 45, 60), eyes = c(255, 60, 80), pattern = "solid", special = "devil" },
	Galaxy = {
		fur = c(80, 50, 150),
		accent = c(200, 140, 255),
		chest = c(140, 100, 220),
		eyes = c(255, 200, 255),
		pattern = "solid",
		fluffy = true,
		material = Enum.Material.Neon,
		special = "galaxy",
	},
	Rainbow = {
		fur = WHITE,
		chest = WHITE,
		eyes = c(150, 90, 230),
		eyes2 = c(90, 200, 255),
		pattern = "solid",
		fluffy = true,
		special = "rainbow",
	},
} :: { [string]: Breed }

-- Nadirlik basamakları (1 = en sıradan). Süsler ve efektler bu sıraya göre birikir.
CatModels.TIERS =
	{ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Unique" }

local TIER_COLORS: { [string]: Color3 } = {
	Common = c(205, 205, 215),
	Uncommon = c(130, 220, 140),
	Rare = c(110, 180, 255),
	Epic = c(190, 120, 255),
	Legendary = c(255, 200, 60),
	Mythic = c(255, 100, 170),
	Secret = c(120, 255, 240),
	Divine = c(255, 235, 150),
	Celestial = c(150, 130, 255),
	Unique = c(255, 120, 200),
}
CatModels.TIER_COLORS = TIER_COLORS

type Builder = {
	model: Model,
	root: BasePart,
	u: number,
	breed: Breed,
	hideEars: boolean?,
	-- poz çapaları (applyPose doldurur)
	pose: any,
	poseName: string,
	bodyScale: Vector3,
	head: Vector3,
	neck: Vector3,
	neckCFrame: CFrame,
	neckFront: Vector3,
	back: Vector3,
	front: Vector3,
	center: Vector3,
	cushion: any,
	bodyCenter: Vector3,
	bodySize: Vector3,
	tail: { Vector3 },
	tailBase: Vector3,
	paws: { Vector3 },
}

local function weldTo(b: Builder, part: BasePart)
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = b.root
	weld.Part1 = part
	weld.Parent = part
end

local function basePart(
	b: Builder,
	class: string,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = Instance.new(class) :: BasePart
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = b.model
	weldTo(b, part)
	return part
end

local function V(b: Builder, x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z) * b.u
end

local function ellipsoid(
	b: Builder,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = basePart(b, "Part", name, size * b.u, cframe, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function ball(
	b: Builder,
	name: string,
	diameter: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = basePart(b, "Part", name, Vector3.one * diameter * b.u, CFrame.new(position), color, material);
	(part :: Part).Shape = Enum.PartType.Ball
	return part
end

local function rod(
	b: Builder,
	name: string,
	from: Vector3,
	to: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material?
): BasePart
	local length = (to - from).Magnitude
	local cframe = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.rad(90), 0)
	local part =
		basePart(b, "Part", name, Vector3.new(length, thickness * b.u, thickness * b.u), cframe, color, material);
	(part :: Part).Shape = Enum.PartType.Cylinder
	return part
end

local function disc(
	b: Builder,
	name: string,
	diameter: number,
	thickness: number,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = basePart(
		b,
		"Part",
		name,
		Vector3.new(thickness, diameter, diameter) * b.u,
		cframe * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	);
	(part :: Part).Shape = Enum.PartType.Cylinder
	return part
end

-- İkizkenar üçgen (iki kama sırt sırta). base: tabanın ortası, yukarı doğru; üçgen yerel XY düzleminde.
local function triangle(
	b: Builder,
	name: string,
	base: CFrame,
	width: number,
	height: number,
	thickness: number,
	color: Color3,
	material: Enum.Material?
)
	local w, h, t = width * b.u, height * b.u, thickness * b.u
	local size = Vector3.new(t, h, w / 2)
	basePart(
		b,
		"WedgePart",
		name,
		size,
		base * CFrame.new(-w / 4, h / 2, 0) * CFrame.Angles(0, math.rad(90), 0),
		color,
		material
	)
	basePart(
		b,
		"WedgePart",
		name,
		size,
		base * CFrame.new(w / 4, h / 2, 0) * CFrame.Angles(0, math.rad(-90), 0),
		color,
		material
	)
end

local function emitter(
	b: Builder,
	name: string,
	parent: Instance,
	color: ColorSequence,
	rate: number,
	size: number,
	speed: number,
	lifetime: number,
	spread: number?
): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SPARKLE_TEXTURE
	e.Color = color
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * b.u), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(lifetime * 0.7, lifetime)
	e.Rate = rate
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(spread or 180, spread or 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Parent = parent
	return e
end

local function tierIndex(tier: string): number
	return table.find(CatModels.TIERS, tier) or 1
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, c(255, 90, 90)),
	ColorSequenceKeypoint.new(0.2, c(255, 180, 70)),
	ColorSequenceKeypoint.new(0.4, c(255, 240, 90)),
	ColorSequenceKeypoint.new(0.6, c(110, 230, 120)),
	ColorSequenceKeypoint.new(0.8, c(90, 170, 255)),
	ColorSequenceKeypoint.new(1, c(200, 110, 255)),
})
local RAINBOW_COLORS =
	{ c(255, 110, 110), c(255, 185, 90), c(255, 235, 110), c(130, 225, 130), c(110, 180, 255), c(190, 130, 255) }

-- ── Pozlar ────────────────────────────────────────────────────────────
-- Tüm değerler u biriminde, kedinin ayak altı ortası orijin, yüz -Z yönünde.
type Pose = {
	body: { size: Vector3, pos: Vector3 },
	chest: { size: Vector3, pos: Vector3 }?,
	haunch: { size: Vector3, pos: Vector3 }?, -- x için ± aynalanır
	frontPaws: { Vector3 },
	backPaws: { Vector3 },
	legs: { { Vector3 } }?, -- { üst, alt }
	head: Vector3,
	tail: { Vector3 }, -- kübik Bezier noktaları
	neck: Vector3,
	neckTilt: number, -- derece (X ekseni etrafında)
	back: Vector3,
	front: Vector3,
	cushion: { size: Vector3, pos: Vector3 },
}

local POSES: { [string]: Pose } = {
	sit = {
		body = { size = Vector3.new(1.55, 1.35, 1.6), pos = Vector3.new(0, 0.75, 0.15) },
		chest = { size = Vector3.new(1.05, 0.95, 0.55), pos = Vector3.new(0, 0.8, -0.55) },
		haunch = { size = Vector3.new(0.75, 0.8, 1.05), pos = Vector3.new(0.55, 0.42, 0.25) },
		frontPaws = { Vector3.new(-0.3, 0.15, -0.62), Vector3.new(0.3, 0.15, -0.62) },
		backPaws = { Vector3.new(-0.7, 0.14, -0.05), Vector3.new(0.7, 0.14, -0.05) },
		head = Vector3.new(0, 2.05, -0.2),
		tail = {
			Vector3.new(0, 0.35, 0.85),
			Vector3.new(0.95, 0.25, 1.25),
			Vector3.new(1.0, 1.25, 1.2),
			Vector3.new(0.6, 1.7, 0.9),
		},
		neck = Vector3.new(0, 1.28, -0.15),
		neckTilt = 0,
		back = Vector3.new(0, 1.2, 0.55),
		front = Vector3.new(0.55, 0.55, -0.95),
		cushion = { size = Vector3.new(2.6, 0.45, 2.6), pos = Vector3.new(0, -0.12, 0.1) },
	},
	loaf = {
		body = { size = Vector3.new(1.9, 1.05, 2.3), pos = Vector3.new(0, 0.55, 0.3) },
		chest = { size = Vector3.new(1.2, 0.75, 0.5), pos = Vector3.new(0, 0.55, -0.72) },
		haunch = { size = Vector3.new(0.8, 0.72, 1.1), pos = Vector3.new(0.62, 0.42, 0.7) },
		frontPaws = { Vector3.new(-0.3, 0.12, -1.0), Vector3.new(0.3, 0.12, -1.0) },
		backPaws = {},
		head = Vector3.new(0, 1.42, -0.8),
		tail = {
			Vector3.new(0.5, 0.3, 1.35),
			Vector3.new(1.3, 0.25, 1.2),
			Vector3.new(1.3, 0.25, 0.0),
			Vector3.new(0.9, 0.25, -0.75),
		},
		neck = Vector3.new(0, 0.95, -0.72),
		neckTilt = 0,
		back = Vector3.new(0, 0.95, 0.6),
		front = Vector3.new(0.75, 0.4, -1.2),
		cushion = { size = Vector3.new(2.8, 0.45, 3.1), pos = Vector3.new(0, -0.12, 0.15) },
	},
	stand = {
		body = { size = Vector3.new(1.3, 1.15, 2.3), pos = Vector3.new(0, 1.35, 0.35) },
		chest = { size = Vector3.new(0.95, 0.95, 0.6), pos = Vector3.new(0, 1.3, -0.55) },
		haunch = { size = Vector3.new(0.62, 0.9, 0.95), pos = Vector3.new(0.4, 1.25, 0.95) },
		legs = {
			{ Vector3.new(-0.38, 1.05, -0.45), Vector3.new(-0.38, 0.22, -0.52) },
			{ Vector3.new(0.38, 1.05, -0.45), Vector3.new(0.38, 0.22, -0.52) },
			{ Vector3.new(-0.38, 1.0, 1.0), Vector3.new(-0.38, 0.22, 0.98) },
			{ Vector3.new(0.38, 1.0, 1.0), Vector3.new(0.38, 0.22, 0.98) },
		},
		frontPaws = { Vector3.new(-0.38, 0.13, -0.58), Vector3.new(0.38, 0.13, -0.58) },
		backPaws = { Vector3.new(-0.38, 0.13, 0.95), Vector3.new(0.38, 0.13, 0.95) },
		head = Vector3.new(0, 2.35, -0.95),
		tail = {
			Vector3.new(0, 1.55, 1.4),
			Vector3.new(0, 2.35, 1.95),
			Vector3.new(0.35, 3.05, 1.65),
			Vector3.new(0.15, 3.1, 1.1),
		},
		neck = Vector3.new(0, 1.85, -0.7),
		neckTilt = -25,
		back = Vector3.new(0, 1.9, 0.5),
		front = Vector3.new(0.6, 1.0, -1.4),
		cushion = { size = Vector3.new(2.4, 0.45, 3.2), pos = Vector3.new(0, -0.12, 0.25) },
	},
	sleep = {
		body = { size = Vector3.new(2.1, 0.95, 1.9), pos = Vector3.new(0, 0.48, 0.15) },
		haunch = { size = Vector3.new(0.8, 0.7, 1.0), pos = Vector3.new(0.65, 0.42, 0.45) },
		frontPaws = { Vector3.new(-0.1, 0.12, -0.95), Vector3.new(0.3, 0.12, -0.9) },
		backPaws = {},
		head = Vector3.new(-0.35, 0.95, -0.6),
		tail = {
			Vector3.new(0.95, 0.3, 0.75),
			Vector3.new(1.45, 0.25, -0.4),
			Vector3.new(0.55, 0.25, -1.4),
			Vector3.new(-0.75, 0.25, -1.25),
		},
		neck = Vector3.new(-0.2, 0.8, -0.3),
		neckTilt = 0,
		back = Vector3.new(0, 0.9, 0.45),
		front = Vector3.new(0.75, 0.3, -1.2),
		cushion = { size = Vector3.new(2.9, 0.45, 2.9), pos = Vector3.new(0, -0.12, 0.1) },
	},
}
CatModels.POSES = POSES

local BODY_SCALE: { [string]: Vector3 } = {
	normal = Vector3.one,
	chubby = Vector3.new(1.14, 1.06, 1.1),
	slim = Vector3.new(0.84, 1.0, 1.04),
}

-- Poz verisinden builder çapalarını kurar (hepsi stud cinsinden, dünya koordinatı = model orijinine göre)
local function applyPose(b: Builder, poseName: string, bodyType: string)
	local pose = POSES[poseName] or POSES.sit
	b.pose = pose
	b.poseName = poseName
	b.bodyScale = BODY_SCALE[bodyType] or Vector3.one
	b.head = pose.head * b.u
	b.neck = pose.neck * b.u
	b.neckCFrame = CFrame.new(b.neck) * CFrame.Angles(math.rad(pose.neckTilt), 0, 0)
	b.neckFront = (b.neckCFrame * CFrame.new(0, -0.1 * b.u, -0.63 * b.u)).Position
	b.back = pose.back * b.u
	b.front = pose.front * b.u
	b.center = Vector3.new(pose.cushion.pos.X, 0, pose.cushion.pos.Z) * b.u
	b.cushion = pose.cushion
	b.bodyCenter = pose.body.pos * b.u
	b.bodySize = pose.body.size * b.bodyScale
	local p0, p1, p2, p3 = pose.tail[1], pose.tail[2], pose.tail[3], pose.tail[4]
	local points = {}
	for i = 0, 9 do
		local t = i / 9
		local mt = 1 - t
		table.insert(points, (p0 * mt ^ 3 + p1 * 3 * mt ^ 2 * t + p2 * 3 * mt * t ^ 2 + p3 * t ^ 3) * b.u)
	end
	b.tail = points
	b.tailBase = p0 * b.u
end

local function tailPoints(b: Builder): { Vector3 }
	return b.tail
end

-- ── Yüz ifadeleri ─────────────────────────────────────────────────────

local function arc(b: Builder, name: string, points: { Vector3 }, thickness: number, color: Color3)
	for i = 1, #points - 1 do
		rod(b, name, points[i], points[i + 1], thickness, color)
	end
end

local function drawEye(b: Builder, s: number, style: string, eyeColor: Color3, lidColor: Color3)
	local h = b.head
	local eyeCF = CFrame.new(h + V(b, s * 0.44, 0.06, -0.7)) * CFrame.Angles(0, math.rad(s * -14), 0)
	local function at(x: number, y: number, z: number): Vector3
		return (eyeCF * CFrame.new(x * b.u, y * b.u, z * b.u)).Position
	end
	if style == "happy" or (style == "wink" and s == 1) then
		-- kapalı mutlu göz "^"
		arc(b, "MutluGoz", { at(-0.17, -0.05, -0.08), at(0, 0.1, -0.1), at(0.17, -0.05, -0.08) }, 0.07, DARK)
		return
	end
	if style == "closed" then
		-- uyuyan göz "︶"
		arc(b, "KapaliGoz", { at(-0.18, 0.04, -0.08), at(0, -0.06, -0.1), at(0.18, 0.04, -0.08) }, 0.06, DARK)
		return
	end
	local big = if style == "sparkle" then 1.12 else 1
	ellipsoid(b, "Iris", Vector3.new(0.42, 0.52, 0.16) * big, eyeCF, eyeColor)
	ellipsoid(b, "Gozbebegi", Vector3.new(0.28, 0.4, 0.16) * big, eyeCF * CFrame.new(0, -0.02 * b.u, -0.03 * b.u), DARK)
	ball(b, "Parilti", 0.16 * big, at(0.07, 0.11, -0.1), WHITE, Enum.Material.Neon)
	ball(b, "ParlakNokta", 0.07, at(-0.07, -0.12, -0.1), WHITE, Enum.Material.Neon)
	if style == "sparkle" then
		-- yıldız pırıltısı: artı biçimli dört ince ışık
		for _, dir in { Vector3.new(1, 0, 0), Vector3.new(0, 1, 0) } do
			local center = at(-0.05, 0.02, -0.12)
			rod(b, "YildizGoz", center - dir * 0.1 * b.u, center + dir * 0.1 * b.u, 0.035, WHITE, Enum.Material.Neon)
		end
	elseif style == "sleepy" then
		-- üst göz kapağı: tüy renginde, gözün üst yarısını örter
		ellipsoid(b, "GozKapagi", Vector3.new(0.48, 0.3, 0.2), eyeCF * CFrame.new(0, 0.16 * b.u, -0.04 * b.u), lidColor)
	end
end

local function drawMouth(b: Builder, style: string)
	local h = b.head
	if style == "open" then
		ellipsoid(b, "AcikAgiz", Vector3.new(0.22, 0.17, 0.08), CFrame.new(h + V(b, 0, -0.38, -0.87)), c(90, 40, 60))
		ellipsoid(b, "Dil", Vector3.new(0.14, 0.07, 0.06), CFrame.new(h + V(b, 0, -0.42, -0.89)), c(255, 130, 160))
		return
	end
	if style == "smile" then
		arc(
			b,
			"Agiz",
			{ h + V(b, -0.16, -0.31, -0.84), h + V(b, 0, -0.38, -0.88), h + V(b, 0.16, -0.31, -0.84) },
			0.035,
			DARK
		)
		return
	end
	-- "ω" (w ve blep)
	arc(b, "Agiz", {
		h + V(b, -0.2, -0.32, -0.83),
		h + V(b, -0.1, -0.39, -0.87),
		h + V(b, 0, -0.32, -0.88),
		h + V(b, 0.1, -0.39, -0.87),
		h + V(b, 0.2, -0.32, -0.83),
	}, 0.035, DARK)
	if style == "blep" then
		ellipsoid(
			b,
			"Dil",
			Vector3.new(0.13, 0.14, 0.07),
			CFrame.new(h + V(b, 0.02, -0.43, -0.86)) * CFrame.Angles(math.rad(-20), 0, 0),
			c(255, 130, 160)
		)
	end
end

-- ── Kedi gövdesi ──────────────────────────────────────────────────────

local function buildCat(b: Builder, look: { [string]: string })
	local breed = b.breed
	local pose = b.pose
	local fur, chest = breed.fur, breed.chest or breed.fur
	local accent = breed.accent or breed.fur:Lerp(DARK, 0.35)
	local material = breed.material
	local h = b.head
	local pattern = breed.pattern
	local scale = b.bodyScale
	local pawColor = if pattern == "points" then accent else chest

	-- Gövde: kök parça (applyPose sonrasında boyutu ve yeri ayarlanır)
	b.root.Size = pose.body.size * scale * b.u
	b.root.CFrame = CFrame.new(pose.body.pos * b.u)
	if pose.chest then
		ellipsoid(b, "Gogus", pose.chest.size * scale, CFrame.new(pose.chest.pos * b.u), chest, material)
	end
	if pose.haunch then
		for _, s in { -1, 1 } do
			local p = pose.haunch.pos
			ellipsoid(
				b,
				"Kalca",
				pose.haunch.size * scale,
				CFrame.new(Vector3.new(s * p.X * scale.X, p.Y, p.Z) * b.u),
				fur,
				material
			)
		end
	end
	for _, leg in pose.legs or {} do
		rod(b, "Bacak", leg[1] * b.u, leg[2] * b.u, 0.36 * scale.X, fur, material)
	end
	local paws = {}
	for _, p in pose.frontPaws do
		table.insert(paws, p)
		ellipsoid(b, "OnPati", Vector3.new(0.42, 0.3, 0.55), CFrame.new(p * b.u), pawColor, material)
		for i = -1, 1, 2 do
			ellipsoid(
				b,
				"PatiCizgi",
				Vector3.new(0.03, 0.12, 0.06),
				CFrame.new((p + Vector3.new(i * 0.07, 0.01, -0.27)) * b.u),
				pawColor:Lerp(DARK, 0.35)
			)
		end
	end
	for _, p in pose.backPaws do
		table.insert(paws, p)
		ellipsoid(b, "ArkaPati", Vector3.new(0.45, 0.28, 0.55), CFrame.new(p * b.u), pawColor, material)
	end
	b.paws = paws

	-- Kafa ve ağızlık
	ellipsoid(b, "Kafa", Vector3.new(2.0, 1.72, 1.7), CFrame.new(h), fur, material)
	local muzzleColor = if pattern == "points" then accent:Lerp(fur, 0.25) else chest
	ellipsoid(b, "Agizlik", Vector3.new(0.74, 0.44, 0.24), CFrame.new(h + V(b, 0, -0.34, -0.72)), muzzleColor, material)
	if pattern == "points" then
		ellipsoid(
			b,
			"Maske",
			Vector3.new(1.4, 1.05, 0.2),
			CFrame.new(h + V(b, 0, -0.08, -0.6)),
			accent:Lerp(fur, 0.45),
			material
		)
	end
	if breed.fluffy then
		for _, s in { -1, 1 } do
			for i = 0, 2 do
				ball(
					b,
					"YanakTuyu",
					0.55 - i * 0.08,
					h + V(b, s * (0.85 + i * 0.06), -0.2 - i * 0.2, -0.22),
					fur,
					material
				)
			end
		end
		ellipsoid(
			b,
			"Yele",
			Vector3.new(1.55, 0.85, 0.85),
			b.neckCFrame * CFrame.new(0, -0.08 * b.u, -0.27 * b.u),
			chest,
			material
		)
	end

	-- Kulaklar (başlık/kask takan kedide kulaklar başlığın içinde kalır)
	local earStyle = if b.hideEars then "none" else (breed.ears or "normal")
	local earOuter = if pattern == "points" or pattern == "bicolor" then accent else fur
	for _, s in { -1, 1 } do
		local earBase = CFrame.new(h + V(b, s * 0.52, 0.6, -0.05)) * CFrame.Angles(0, 0, math.rad(-s * 18))
		if earStyle == "none" then
			-- başlık kulakları örtüyor
		elseif earStyle == "fold" then
			ellipsoid(
				b,
				"Kulak",
				Vector3.new(0.5, 0.3, 0.45),
				earBase * CFrame.new(0, 0.1 * b.u, -0.1 * b.u) * CFrame.Angles(math.rad(-30), 0, 0),
				earOuter,
				material
			)
		elseif earStyle == "bunny" then
			local bunnyBase = CFrame.new(h + V(b, s * 0.35, 0.65, 0)) * CFrame.Angles(0, 0, math.rad(-s * 10))
			ellipsoid(
				b,
				"TavsanKulak",
				Vector3.new(0.38, 1.3, 0.25),
				bunnyBase * CFrame.new(0, 0.6 * b.u, 0),
				fur,
				material
			)
			ellipsoid(
				b,
				"TavsanKulakIci",
				Vector3.new(0.22, 1.0, 0.1),
				bunnyBase * CFrame.new(0, 0.6 * b.u, -0.1 * b.u),
				PINK
			)
		else
			local earScale = if earStyle == "big" then 1.3 elseif earStyle == "small" then 0.8 else 1
			triangle(b, "Kulak", earBase, 0.66 * earScale, 0.72 * earScale, 0.2, earOuter, material)
			triangle(
				b,
				"KulakIci",
				earBase * CFrame.new(0, 0.05 * b.u, -0.1 * b.u),
				0.36 * earScale,
				0.45 * earScale,
				0.05,
				PINK
			)
			if earStyle == "tufts" then
				rod(
					b,
					"KulakPuskulu",
					(earBase * CFrame.new(0, 0.7 * b.u, 0)).Position,
					(earBase * CFrame.new(s * 0.08 * b.u, 1.0 * b.u, 0)).Position,
					0.07,
					accent
				)
			end
		end
	end

	-- Gözler, allık, bıyıklar
	for _, s in { -1, 1 } do
		local eyeColor = if s == 1 and breed.eyes2 then breed.eyes2 else breed.eyes
		drawEye(b, s, look.eyes, eyeColor, fur)
		local blush = ellipsoid(
			b,
			"Allik",
			Vector3.new(0.34, 0.15, 0.08),
			CFrame.new(h + V(b, s * 0.66, -0.24, -0.6)) * CFrame.Angles(0, math.rad(s * -38), 0),
			PINK,
			Enum.Material.Neon
		)
		blush.Transparency = 0.5
		for i = -1, 1 do
			local from = h + V(b, s * 0.46, -0.33 + i * 0.06, -0.73)
			local to = h + V(b, s * 0.92, -0.28 + i * 0.12, -0.62)
			rod(b, "Biyik", from, to, 0.025, c(250, 245, 240)).Transparency = 0.3
		end
	end
	ellipsoid(
		b,
		"Burun",
		Vector3.new(0.2, 0.13, 0.1),
		CFrame.new(h + V(b, 0, -0.22, -0.86)),
		if pattern == "points" then c(90, 60, 60) else PINK
	)
	drawMouth(b, look.mouth)

	-- Kuyruk (stil: fluffy | long | curly | bob | thin)
	local tailStyle = if breed.tail == "none" then "none" elseif breed.tail == "thin" then "thin" else look.tail
	if tailStyle ~= "none" then
		local points = table.clone(b.tail)
		if tailStyle == "bob" then
			points = { points[1], points[2] }
		elseif tailStyle == "long" then
			local last, prev = points[#points], points[#points - 1]
			local dir = (last - prev)
			for k = 1, 3 do
				table.insert(points, last + dir * k)
			end
		elseif tailStyle == "curly" then
			local last = points[#points]
			for k = 1, 5 do
				local a = k * 1.1
				table.insert(points, last + V(b, math.cos(a) * 0.25 - 0.25, math.sin(a) * 0.25, 0))
			end
		end
		for i, point in points do
			local t = (i - 1) / math.max(1, #points - 1)
			local tip = t > 0.85
			local color = if pattern == "points" or pattern == "bicolor"
				then accent
				elseif tip and pattern ~= "solid" then chest
				else fur
			if pattern == "tiger" and i % 2 == 0 then
				color = accent
			end
			local diameter = if tailStyle == "thin"
				then 0.22
				elseif tailStyle == "bob" then 0.55
				else (if breed.fluffy then 0.55 else 0.44) - t * 0.08
			local tailBall = ball(b, "Kuyruk", diameter, point, color, material)
			tailBall:SetAttribute("SallanmaAgirligi", t)
		end
	end

	-- Desenler (gövde merkezine ve boyutuna göre)
	local bc, bs = b.bodyCenter, b.bodySize
	local function bodyPoint(x: number, y: number, z: number): Vector3
		return bc + Vector3.new(x * bs.X * 0.5, y * bs.Y * 0.5, z * bs.Z * 0.5) * b.u
	end
	if (pattern == "tabby" or pattern == "tiger") and not b.hideEars then
		for i = -1, 1 do
			ellipsoid(
				b,
				"AlinCizgisi",
				Vector3.new(0.12, 0.42, 0.12),
				CFrame.new(h + V(b, i * 0.22, 0.58, -0.55)) * CFrame.Angles(math.rad(-35), 0, math.rad(i * -12)),
				accent
			)
		end
	end
	if pattern == "tabby" or pattern == "tiger" then
		local count = if pattern == "tiger" then 4 else 3
		for _, s in { -1, 1 } do
			for i = 0, count - 1 do
				local z = -0.5 + i * (1.0 / math.max(1, count - 1))
				ellipsoid(
					b,
					"GovdeCizgisi",
					Vector3.new(0.12, bs.Y * 0.55, 0.16),
					CFrame.new(bodyPoint(s * 0.93, 0.1, z)) * CFrame.Angles(0, 0, math.rad(s * 12)),
					accent
				)
			end
			ellipsoid(
				b,
				"YanakCizgisi",
				Vector3.new(0.3, 0.07, 0.07),
				CFrame.new(h + V(b, s * 0.85, 0.05, -0.35)) * CFrame.Angles(0, math.rad(s * -40), 0),
				accent
			)
		end
	elseif pattern == "calico" or pattern == "tortie" then
		local second = if pattern == "calico" then DARK else accent
		ellipsoid(b, "Leke", Vector3.new(0.7, 0.56, 0.42), CFrame.new(h + V(b, -0.45, 0.5, -0.3)), accent)
		ellipsoid(b, "Leke", Vector3.new(0.6, 0.48, 0.36), CFrame.new(h + V(b, 0.5, 0.4, -0.35)), second)
		ellipsoid(b, "Leke", Vector3.new(0.8, 0.64, 0.48), CFrame.new(bodyPoint(0.7, 0.2, 0.1)), accent)
		ellipsoid(b, "Leke", Vector3.new(0.7, 0.56, 0.42), CFrame.new(bodyPoint(-0.75, 0.0, 0.3)), second)
		ellipsoid(b, "Leke", Vector3.new(0.7, 0.56, 0.42), CFrame.new(bodyPoint(0.1, 0.5, 0.7)), accent)
	elseif pattern == "spots" then
		local spots = {
			{ 0.7, 0.3, 0 },
			{ -0.7, 0.2, 0.2 },
			{ 0.45, -0.1, 0.6 },
			{ -0.3, 0.6, 0.5 },
			{ 0.8, -0.2, -0.3 },
			{ -0.8, -0.3, -0.2 },
		}
		for _, p in spots do
			ball(b, "Benek", 0.24, bodyPoint(p[1], p[2], p[3]), accent, material)
		end
		for _, s in { -1, 1 } do
			ball(b, "Benek", 0.2, h + V(b, s * 0.55, 0.45, -0.45), accent, material)
		end
	elseif pattern == "blaze" then
		ellipsoid(b, "AlinSeridi", Vector3.new(0.35, 0.9, 0.25), CFrame.new(h + V(b, 0, 0.1, -0.68)), chest, material)
	elseif pattern == "bicolor" then
		for _, s in { -1, 1 } do
			if not b.hideEars then
				ellipsoid(
					b,
					"BasLekesi",
					Vector3.new(0.75, 0.5, 0.6),
					CFrame.new(h + V(b, s * 0.42, 0.52, -0.2)),
					accent
				)
			end
		end
	elseif pattern == "smoke" then
		ellipsoid(
			b,
			"SirtGolgesi",
			Vector3.new(bs.X * 0.9, 0.7, bs.Z * 0.88),
			CFrame.new(bodyPoint(0, 0.6, 0.1)),
			accent,
			material
		)
		ellipsoid(b, "KafaGolgesi", Vector3.new(1.3, 0.6, 1.1), CFrame.new(h + V(b, 0, 0.5, 0.1)), accent, material)
	end
end

-- ── Fantastik ekler ───────────────────────────────────────────────────

local SPECIALS: { [string]: (Builder) -> () } = {}

SPECIALS.strawberry = function(b)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	local hat = h + V(b, 0, 0.95, 0)
	ellipsoid(b, "Cilek", Vector3.new(1.1, 0.95, 1.1), CFrame.new(hat), c(240, 60, 80))
	for i = 0, 7 do
		local a = math.rad(i * 45)
		ball(
			b,
			"CilekCekirdegi",
			0.07,
			hat + V(b, math.cos(a) * 0.48, -0.1 + (i % 2) * 0.2, math.sin(a) * 0.48),
			c(255, 230, 120)
		)
	end
	for i = 0, 4 do
		local a = math.rad(i * 72)
		triangle(
			b,
			"CilekYapragi",
			CFrame.new(hat + V(b, math.cos(a) * 0.2, 0.4, math.sin(a) * 0.2)) * CFrame.Angles(0, -a, math.rad(70)),
			0.35,
			0.45,
			0.05,
			c(90, 190, 80)
		)
	end
end

SPECIALS.mochi = function(b)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		ball(
			b,
			"CicekYaprak",
			0.18,
			h + V(b, 0.55 + math.cos(a) * 0.12, 0.72 + math.sin(a) * 0.12, -0.35),
			c(255, 170, 200)
		)
	end
	ball(b, "CicekOrta", 0.12, h + V(b, 0.55, 0.72, -0.4), c(255, 230, 120))
end

SPECIALS.bee = function(b)
	for _, s in { -1, 1 } do
		local wing = ellipsoid(
			b,
			"AriKanadi",
			Vector3.new(0.12, 0.8, 0.55),
			CFrame.new(V(b, s * 0.55, 1.3, 0.55)) * CFrame.Angles(0, 0, math.rad(s * -30)),
			WHITE,
			Enum.Material.Neon
		)
		wing.Transparency = 0.45
	end
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	for _, s in { -1, 1 } do
		local top = h + V(b, s * 0.35, 1.35, -0.2)
		rod(b, "AriAnteni", h + V(b, s * 0.25, 0.75, -0.1), top, 0.05, DARK)
		ball(b, "AriAntenUcu", 0.16, top, DARK)
	end
end

SPECIALS.frog = function(b)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	local hat = h + V(b, 0, 0.72, 0)
	ellipsoid(b, "KurbagaSapka", Vector3.new(1.5, 0.55, 1.35), CFrame.new(hat), c(110, 200, 90))
	for _, s in { -1, 1 } do
		ball(b, "KurbagaGoz", 0.42, hat + V(b, s * 0.38, 0.3, -0.35), c(110, 200, 90))
		ball(b, "KurbagaGozAk", 0.28, hat + V(b, s * 0.38, 0.35, -0.52), WHITE)
		ball(b, "KurbagaGozBebek", 0.14, hat + V(b, s * 0.38, 0.35, -0.63), DARK)
	end
	ellipsoid(b, "KurbagaAgzi", Vector3.new(0.7, 0.05, 0.05), CFrame.new(hat + V(b, 0, 0.0, -0.66)), c(60, 120, 50))
end

SPECIALS.sakura = function(b)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	local flower = h + V(b, -0.6, 0.72, -0.3)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		ellipsoid(
			b,
			"SakuraYaprak",
			Vector3.new(0.26, 0.16, 0.26),
			CFrame.new(flower + V(b, math.cos(a) * 0.17, 0, math.sin(a) * 0.17)),
			c(255, 175, 205)
		)
	end
	ball(b, "SakuraOrta", 0.12, flower + V(b, 0, 0.06, 0), c(255, 230, 140))
	emitter(b, "SakuraYapraklari", b.root, ColorSequence.new(c(255, 180, 210)), 1.5, 0.18, 1, 3)
end

SPECIALS.cloud = function(b)
	for i = 0, 6 do
		local a = math.rad(i * 51)
		ball(b, "Bulut", 0.8, V(b, math.cos(a) * 1.25, 0.05, 0.1 + math.sin(a) * 1.25), c(245, 250, 255))
	end
end

SPECIALS.crystal = function(b)
	local spikes = { { 0, 1.5, 0.55, 0 }, { 0.35, 1.3, 0.7, -20 }, { -0.35, 1.3, 0.7, 20 }, { 0, 1.1, 0.95, 0 } }
	for _, sp in spikes do
		triangle(
			b,
			"Kristal",
			CFrame.new(V(b, sp[1], sp[2], sp[3])) * CFrame.Angles(0, 0, math.rad(sp[4])),
			0.35,
			0.8,
			0.3,
			c(140, 230, 255),
			Enum.Material.Glass
		)
	end
	emitter(b, "KristalParilti", b.root, ColorSequence.new(c(190, 245, 255)), 2, 0.12, 1, 1.5)
end

SPECIALS.ghost = function(b)
	for _, d in b.model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Parilti" and d.Name ~= "ParlakNokta" then
			d.Transparency = math.max(d.Transparency, 0.35)
		end
	end
	emitter(b, "Ruh", b.root, ColorSequence.new(c(200, 210, 255)), 2, 0.3, 0.5, 2)
end

SPECIALS.royal = function(b)
	triangle(
		b,
		"Pelerin",
		CFrame.new(V(b, 0, 0.1, 0.95)) * CFrame.Angles(math.rad(10), 0, 0),
		1.9,
		1.4,
		0.08,
		c(200, 40, 70)
	)
	disc(b, "PelerinYaka", 1.35, 0.2, CFrame.new(V(b, 0, 1.3, -0.1)), c(255, 250, 245))
end

SPECIALS.lava = function(b)
	local cracks = { { 0.5, 0.9, 0.2, 20 }, { -0.5, 0.8, 0.3, -30 }, { 0.2, 0.5, 0.75, 60 }, { -0.3, 1.2, 0.6, 10 } }
	for _, cr in cracks do
		ellipsoid(
			b,
			"LavCatlagi",
			Vector3.new(0.08, 0.55, 0.08),
			CFrame.new(V(b, cr[1], cr[2], cr[3])) * CFrame.Angles(0, 0, math.rad(cr[4])),
			c(255, 120, 30),
			Enum.Material.Neon
		)
	end
	local fire = Instance.new("Fire")
	fire.Size = 3 * b.u
	fire.Heat = 6
	fire.Color = c(255, 140, 40)
	fire.SecondaryColor = c(255, 60, 20)
	fire.Parent = b.root
end

SPECIALS.ice = function(b)
	emitter(b, "Kar", b.root, ColorSequence.new(c(220, 245, 255)), 3, 0.14, 0.8, 2.5)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	for i = -1, 1 do
		triangle(
			b,
			"BuzTaci",
			CFrame.new(h + V(b, i * 0.3, 0.8, 0)),
			0.2,
			0.45 - math.abs(i) * 0.12,
			0.12,
			c(170, 225, 255),
			Enum.Material.Glass
		)
	end
end

SPECIALS.devil = function(b)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	for _, s in { -1, 1 } do
		triangle(
			b,
			"Boynuz",
			CFrame.new(h + V(b, s * 0.3, 0.78, -0.2)) * CFrame.Angles(0, 0, math.rad(s * -15)),
			0.2,
			0.4,
			0.18,
			c(230, 50, 70)
		)
	end
	local points = tailPoints(b)
	local tip = points[#points]
	triangle(b, "KuyrukUcu", CFrame.new(tip) * CFrame.Angles(0, 0, math.rad(-30)), 0.35, 0.4, 0.08, c(230, 50, 70))
end

SPECIALS.galaxy = function(b)
	local stars = { { 0.5, 0.9, 0.2 }, { -0.4, 1.1, 0.4 }, { 0.3, 0.5, 0.7 }, { -0.6, 0.6, -0.1 } }
	for _, st in stars do
		ball(b, "GalaksiYildiz", 0.12, V(b, st[1] * 1.05, st[2], st[3]), WHITE, Enum.Material.Neon)
	end
	emitter(b, "Yildiztozu", b.root, ColorSequence.new(c(220, 170, 255), c(120, 220, 255)), 3, 0.14, 1, 2)
end

SPECIALS.rainbow = function(b)
	-- Gövdeye gökkuşağı bantları
	for i, color in RAINBOW_COLORS do
		ellipsoid(b, "GokkusagiBant", Vector3.new(1.62, 0.2, 1.66), CFrame.new(V(b, 0, 0.25 + i * 0.17, 0.15)), color)
	end
	emitter(b, "GokkusagiParilti", b.root, RAINBOW, 3, 0.14, 1, 2)
end

SPECIALS.storm = function(b)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		ball(
			b,
			"FirtinaBulutu",
			0.7,
			V(b, math.cos(a) * 0.5, 3.6 + math.sin(a * 2) * 0.1, 0.1 + math.sin(a) * 0.5),
			c(110, 115, 140)
		)
	end
	for i = 0, 2 do
		local x = (i - 1) * 0.35
		rod(b, "Simsek", V(b, x, 3.3, 0), V(b, x + 0.12, 3.0, -0.05), 0.07, c(255, 240, 120), Enum.Material.Neon)
		rod(
			b,
			"Simsek",
			V(b, x + 0.12, 3.0, -0.05),
			V(b, x - 0.05, 2.75, -0.1),
			0.07,
			c(255, 240, 120),
			Enum.Material.Neon
		)
	end
	emitter(b, "Elektrik", b.root, ColorSequence.new(c(200, 230, 255), c(255, 250, 150)), 4, 0.12, 2, 0.6)
end

SPECIALS.leaves = function(b)
	emitter(b, "Yapraklar", b.root, ColorSequence.new(c(120, 200, 90), c(200, 230, 110)), 2.5, 0.2, 0.8, 3)
end

SPECIALS.bubbles = function(b)
	local e = emitter(b, "Kabarciklar", b.root, ColorSequence.new(c(200, 240, 255)), 4, 0.22, 1.5, 3)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 1.2, 0)
end

SPECIALS.sand = function(b)
	emitter(b, "Kum", b.root, ColorSequence.new(c(240, 210, 150), c(255, 235, 190)), 5, 0.1, 1.2, 1.8)
end

SPECIALS.comet = function(b)
	local points = tailPoints(b)
	for i, p in points do
		ball(b, "KuyrukyildizIzi", 0.3 + i * 0.03, p + V(b, 0, 0, 0.3), c(170, 220, 255), Enum.Material.Neon).Transparency = 0.2
			+ i * 0.05
	end
	emitter(b, "YildizTozu", b.root, ColorSequence.new(c(170, 220, 255), WHITE), 5, 0.15, 1.5, 1.5)
end

-- ── Aksesuarlar ───────────────────────────────────────────────────────
-- Her aksesuar (Builder, renk?) -> () fonksiyonudur. Konumlar kafa merkezine (HEAD) göredir.
-- Kafa yarıçapları (u): x 1.0, y 0.86, z 0.85; kafa tepesi y ≈ 2.9.

local ACCESSORIES: { [string]: (Builder, Color3?) -> () } = {}
CatModels.HOOD_ACCESSORIES = {} :: { [string]: boolean }

local function headPos(b: Builder, x: number, y: number, z: number): Vector3
	return V(b, HEAD.X + x, HEAD.Y + y, HEAD.Z + z)
end

-- Koni: üst üste inceltilmiş diskler (asset'siz koni)
local function cone(
	b: Builder,
	name: string,
	base: CFrame,
	diameter: number,
	height: number,
	colors: { Color3 },
	material: Enum.Material?
)
	local steps = 8
	for i = 0, steps - 1 do
		local t = i / steps
		local d = diameter * (1 - t) + 0.08
		local color = colors[(i % #colors) + 1]
		disc(
			b,
			name,
			d,
			height / steps + 0.02,
			base * CFrame.new(0, (t * height + height / steps / 2) * b.u, 0),
			color,
			material
		)
	end
end

local function hat(b: Builder): CFrame
	return CFrame.new(headPos(b, 0, 0.72, 0.05)) * CFrame.Angles(0, 0, math.rad(-8))
end

ACCESSORIES.wizardHat = function(b)
	local base = hat(b)
	disc(b, "SapkaKenar", 1.9, 0.08, base, c(90, 50, 170))
	cone(b, "BuyucuSapka", base, 1.2, 1.6, { c(110, 60, 200) })
	ball(
		b,
		"Yildiz",
		0.22,
		(base * CFrame.new(0.25 * b.u, 0.5 * b.u, -0.45 * b.u)).Position,
		c(255, 230, 90),
		Enum.Material.Neon
	)
	ball(
		b,
		"Yildiz",
		0.14,
		(base * CFrame.new(-0.2 * b.u, 1.0 * b.u, -0.3 * b.u)).Position,
		c(255, 230, 90),
		Enum.Material.Neon
	)
end

ACCESSORIES.witchHat = function(b)
	local base = hat(b)
	disc(b, "SapkaKenar", 2.0, 0.08, base, c(40, 30, 50))
	disc(b, "SapkaBandi", 1.22, 0.15, base * CFrame.new(0, 0.12 * b.u, 0), c(170, 90, 220))
	cone(b, "CadiSapka", base * CFrame.Angles(0, 0, math.rad(-10)), 1.15, 1.5, { c(45, 35, 55) })
end

ACCESSORIES.partyHat = function(b)
	local base = hat(b) * CFrame.Angles(0, 0, math.rad(15))
	cone(b, "PartiSapka", base, 0.8, 1.1, { c(255, 120, 170), c(255, 230, 110), c(120, 200, 255) })
	ball(b, "Ponpon", 0.3, (base * CFrame.new(0, 1.15 * b.u, 0)).Position, c(255, 255, 255))
end

ACCESSORIES.santaHat = function(b)
	local base = hat(b) * CFrame.Angles(0, 0, math.rad(-18))
	disc(b, "NoelKenar", 1.35, 0.22, base, WHITE)
	cone(b, "NoelSapka", base * CFrame.new(0, 0.1 * b.u, 0), 1.2, 1.2, { c(220, 40, 50) })
	ball(b, "Ponpon", 0.32, (base * CFrame.new(0, 1.3 * b.u, 0)).Position, WHITE)
end

ACCESSORIES.topHat = function(b)
	local base = hat(b)
	disc(b, "SapkaKenar", 1.6, 0.08, base, c(30, 28, 36))
	disc(b, "SapkaGovde", 1.0, 1.0, base * CFrame.new(0, 0.5 * b.u, 0), c(30, 28, 36))
	disc(b, "SapkaBandi", 1.03, 0.16, base * CFrame.new(0, 0.15 * b.u, 0), c(200, 40, 70))
end

ACCESSORIES.chefHat = function(b)
	local base = hat(b)
	disc(b, "AsciBandi", 1.25, 0.4, base * CFrame.new(0, 0.2 * b.u, 0), WHITE)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		ball(
			b,
			"AsciPuf",
			0.75,
			(base * CFrame.new(math.cos(a) * 0.32 * b.u, 0.7 * b.u, math.sin(a) * 0.32 * b.u)).Position,
			WHITE
		)
	end
	ball(b, "AsciPuf", 0.85, (base * CFrame.new(0, 0.95 * b.u, 0)).Position, WHITE)
end

ACCESSORIES.pirateHat = function(b)
	local base = hat(b)
	ellipsoid(b, "KorsanKenar", Vector3.new(2.3, 0.35, 1.5), base * CFrame.new(0, 0.1 * b.u, 0), c(35, 30, 40))
	ellipsoid(b, "KorsanTepe", Vector3.new(1.2, 0.8, 1.1), base * CFrame.new(0, 0.35 * b.u, 0.05 * b.u), c(35, 30, 40))
	ball(b, "Kurukafa", 0.3, (base * CFrame.new(0, 0.4 * b.u, -0.58 * b.u)).Position, WHITE)
	disc(b, "KorsanSeridi", 2.35, 0.05, base * CFrame.new(0, 0.2 * b.u, 0), c(230, 190, 80))
end

ACCESSORIES.beret = function(b)
	local base = hat(b) * CFrame.Angles(0, 0, math.rad(-12))
	ellipsoid(b, "Bere", Vector3.new(1.55, 0.35, 1.4), base * CFrame.new(0, 0.1 * b.u, 0), c(200, 50, 70))
	ball(b, "BereUcu", 0.12, (base * CFrame.new(0, 0.28 * b.u, 0)).Position, c(200, 50, 70))
end

ACCESSORIES.strawHat = function(b)
	local base = hat(b)
	disc(b, "HasirKenar", 2.4, 0.08, base, c(240, 205, 120))
	ellipsoid(b, "HasirTepe", Vector3.new(1.2, 0.7, 1.2), base * CFrame.new(0, 0.2 * b.u, 0), c(240, 205, 120))
	disc(b, "HasirBant", 1.22, 0.14, base * CFrame.new(0, 0.1 * b.u, 0), c(220, 70, 70))
end

ACCESSORIES.cap = function(b, color)
	local base = hat(b) * CFrame.Angles(0, 0, math.rad(8))
	local capColor = color or c(90, 150, 240)
	ellipsoid(b, "Kasket", Vector3.new(1.75, 0.8, 1.6), base * CFrame.new(0, 0.05 * b.u, 0.05 * b.u), capColor)
	ellipsoid(
		b,
		"Siperlik",
		Vector3.new(1.2, 0.1, 0.9),
		base * CFrame.new(0, -0.1 * b.u, -0.8 * b.u),
		capColor:Lerp(WHITE, 0.3)
	)
	ball(b, "KasketDugme", 0.12, (base * CFrame.new(0, 0.42 * b.u, 0)).Position, WHITE)
end

ACCESSORIES.detectiveHat = function(b)
	local base = hat(b)
	ellipsoid(b, "DedektifTepe", Vector3.new(1.75, 0.8, 1.6), base * CFrame.new(0, 0.05 * b.u, 0), c(150, 120, 85))
	for _, z in { -1, 1 } do
		ellipsoid(
			b,
			"DedektifSiper",
			Vector3.new(1.0, 0.1, 0.55),
			base * CFrame.new(0, -0.1 * b.u, z * 0.8 * b.u),
			c(130, 100, 70)
		)
	end
end

ACCESSORIES.beanie = function(b)
	local base = hat(b)
	ellipsoid(b, "Bere", Vector3.new(1.9, 0.9, 1.7), base * CFrame.new(0, -0.02 * b.u, 0.05 * b.u), c(120, 190, 255))
	disc(b, "BereKivrim", 1.9, 0.22, base * CFrame.new(0, -0.08 * b.u, 0.05 * b.u), c(250, 250, 255))
	ball(b, "Ponpon", 0.4, (base * CFrame.new(0, 0.55 * b.u, 0)).Position, c(250, 250, 255))
end

ACCESSORIES.knightHelmet = function(b)
	ellipsoid(
		b,
		"Migfer",
		Vector3.new(2.15, 1.35, 1.85),
		CFrame.new(headPos(b, 0, 0.3, 0.05)),
		c(190, 195, 205),
		Enum.Material.Metal
	)
	ellipsoid(b, "MigferYarik", Vector3.new(1.2, 0.08, 0.2), CFrame.new(headPos(b, 0, 0.25, -0.88)), c(40, 40, 45))
	rod(b, "Sorguc", headPos(b, 0, 0.95, 0.1), headPos(b, 0, 1.45, 0.45), 0.1, c(200, 40, 50))
	ball(b, "SorgucUcu", 0.35, headPos(b, 0, 1.5, 0.5), c(220, 50, 60))
end
CatModels.HOOD_ACCESSORIES.knightHelmet = true

ACCESSORIES.spaceHelmet = function(b)
	local glass = ball(b, "UzayKaski", 2.6, headPos(b, 0, 0.05, 0.05), c(200, 230, 255), Enum.Material.Glass)
	glass.Transparency = 0.7
	disc(b, "KaskYakasi", 1.6, 0.25, CFrame.new(V(b, 0, 1.2, -0.15)), c(240, 240, 250), Enum.Material.Metal)
	ball(b, "Anten", 0.18, headPos(b, 0.55, 1.35, 0.1), c(255, 90, 90), Enum.Material.Neon)
end

ACCESSORIES.ninjaBand = function(b)
	disc(
		b,
		"NinjaBandi",
		2.05,
		0.22,
		CFrame.new(headPos(b, 0, 0.35, 0)) * CFrame.Angles(math.rad(-8), 0, 0),
		c(40, 40, 60)
	)
	ellipsoid(
		b,
		"NinjaPlaka",
		Vector3.new(0.45, 0.2, 0.08),
		CFrame.new(headPos(b, 0, 0.4, -0.85)),
		c(200, 205, 215),
		Enum.Material.Metal
	)
	for _, s in { -1, 1 } do
		rod(b, "NinjaKurdele", headPos(b, s * 0.15, 0.35, 0.85), headPos(b, s * 0.45, -0.1, 1.35), 0.14, c(40, 40, 60))
	end
end

ACCESSORIES.headphones = function(b, color)
	local phoneColor = color or c(255, 120, 170)
	local points = {}
	for i = 0, 6 do
		local a = math.rad(180 * i / 6)
		table.insert(points, headPos(b, math.cos(a) * 1.02, 0.2 + math.sin(a) * 0.78, 0))
	end
	for i = 1, #points - 1 do
		rod(b, "KulaklikBandi", points[i], points[i + 1], 0.14, phoneColor)
	end
	for _, s in { -1, 1 } do
		disc(
			b,
			"KulaklikKap",
			0.6,
			0.28,
			CFrame.new(headPos(b, s * 1.0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			phoneColor:Lerp(DARK, 0.2)
		)
	end
end

ACCESSORIES.sunglasses = function(b)
	for _, s in { -1, 1 } do
		ellipsoid(
			b,
			"GunesGozlugu",
			Vector3.new(0.55, 0.4, 0.1),
			CFrame.new(headPos(b, s * 0.44, 0.08, -0.84)) * CFrame.Angles(0, math.rad(s * -14), 0),
			c(25, 25, 35),
			Enum.Material.Glass
		)
	end
	rod(b, "GozlukKopru", headPos(b, -0.18, 0.12, -0.9), headPos(b, 0.18, 0.12, -0.9), 0.06, c(25, 25, 35))
end

ACCESSORIES.roundGlasses = function(b)
	for _, s in { -1, 1 } do
		local frame = disc(
			b,
			"GozlukCerceve",
			0.6,
			0.04,
			CFrame.new(headPos(b, s * 0.44, 0.06, -0.86)) * CFrame.Angles(math.rad(90), 0, 0),
			c(90, 60, 40)
		)
		frame.Transparency = 0.1
		local lens = disc(
			b,
			"GozlukCam",
			0.5,
			0.05,
			CFrame.new(headPos(b, s * 0.44, 0.06, -0.88)) * CFrame.Angles(math.rad(90), 0, 0),
			c(220, 240, 255),
			Enum.Material.Glass
		)
		lens.Transparency = 0.6
	end
	rod(b, "GozlukKopru", headPos(b, -0.16, 0.1, -0.92), headPos(b, 0.16, 0.1, -0.92), 0.05, c(90, 60, 40))
end

ACCESSORIES.bigBow = function(b, color)
	local bowColor = color or c(255, 120, 170)
	local center = CFrame.new(headPos(b, 0.5, 0.7, 0.1)) * CFrame.Angles(0, 0, math.rad(-20))
	for _, s in { -1, 1 } do
		triangle(
			b,
			"Fiyonk",
			center * CFrame.new(s * 0.2 * b.u, 0, 0) * CFrame.Angles(0, 0, math.rad(s * 90)),
			0.6,
			0.55,
			0.12,
			bowColor
		)
	end
	ball(b, "FiyonkOrta", 0.26, center.Position, bowColor:Lerp(WHITE, 0.3))
end

ACCESSORIES.flowerCrown = function(b)
	local colors = { c(255, 170, 200), c(255, 240, 150), c(200, 170, 255), c(255, 255, 255) }
	for i = 0, 9 do
		local a = math.rad(i * 36)
		local p = headPos(b, math.cos(a) * 0.85, 0.55, math.sin(a) * 0.72)
		ball(b, "Cicek", 0.3, p, colors[(i % #colors) + 1])
		ball(b, "CicekOrta", 0.12, p + V(b, 0, 0.1, 0), c(255, 220, 90))
	end
end

ACCESSORIES.sprout = function(b)
	local stemTop = headPos(b, 0, 1.35, 0)
	rod(b, "Filiz", headPos(b, 0, 0.8, 0), stemTop, 0.07, c(90, 180, 80))
	for _, s in { -1, 1 } do
		ellipsoid(
			b,
			"Yaprak",
			Vector3.new(0.55, 0.12, 0.3),
			CFrame.new(stemTop + V(b, s * 0.25, 0.02, 0)) * CFrame.Angles(0, 0, math.rad(s * 20)),
			c(110, 200, 90)
		)
	end
end

ACCESSORIES.scarf = function(b, color)
	local scarfColor = color or c(230, 70, 80)
	disc(b, "Atki", 1.4, 0.3, CFrame.new(V(b, 0, 1.3, -0.15)), scarfColor)
	ellipsoid(
		b,
		"AtkiUcu",
		Vector3.new(0.3, 0.7, 0.15),
		CFrame.new(V(b, 0.35, 0.9, -0.82)) * CFrame.Angles(0, 0, math.rad(10)),
		scarfColor
	)
end

ACCESSORIES.tiara = function(b)
	local points = {}
	for i = -3, 3 do
		table.insert(points, headPos(b, i * 0.18, 0.72 - math.abs(i) * 0.04, -0.3 + math.abs(i) * 0.02))
	end
	for i = 1, #points - 1 do
		rod(b, "Tac", points[i], points[i + 1], 0.07, GOLD, Enum.Material.Metal)
	end
	for i, p in points do
		if i % 2 == 0 then
			ball(
				b,
				"TacTasi",
				if i == 4 then 0.22 else 0.12,
				p + V(b, 0, 0.12, 0),
				c(170, 220, 255),
				Enum.Material.Neon
			)
		end
	end
end

-- Kostüm başlığı: kafayı saran kabuk + türüne özel ekler (kedinin kulakları gizlenir)
local function hood(b: Builder, color: Color3): CFrame
	local center = CFrame.new(headPos(b, 0, 0.18, 0.08))
	local shell = ellipsoid(b, "Baslik", Vector3.new(2.2, 1.55, 1.9), center, color)
	shell.CastShadow = false
	return center
end

local function hoodEars(b: Builder, style: string, color: Color3, inner: Color3?)
	for _, s in { -1, 1 } do
		if style == "round" then
			ball(b, "BaslikKulak", 0.55, headPos(b, s * 0.7, 0.85, 0.1), color)
			ball(b, "BaslikKulakIci", 0.3, headPos(b, s * 0.7, 0.85, -0.05), inner or color:Lerp(WHITE, 0.4))
		elseif style == "pointy" then
			triangle(
				b,
				"BaslikKulak",
				CFrame.new(headPos(b, s * 0.55, 0.78, 0)) * CFrame.Angles(0, 0, math.rad(-s * 15)),
				0.7,
				0.8,
				0.22,
				color
			)
			triangle(
				b,
				"BaslikKulakIci",
				CFrame.new(headPos(b, s * 0.55, 0.82, -0.12)) * CFrame.Angles(0, 0, math.rad(-s * 15)),
				0.38,
				0.5,
				0.05,
				inner or WHITE
			)
		elseif style == "long" then
			local base = CFrame.new(headPos(b, s * 0.38, 0.8, 0.05)) * CFrame.Angles(0, 0, math.rad(-s * 12))
			ellipsoid(b, "BaslikKulak", Vector3.new(0.4, 1.4, 0.28), base * CFrame.new(0, 0.62 * b.u, 0), color)
			ellipsoid(
				b,
				"BaslikKulakIci",
				Vector3.new(0.22, 1.05, 0.1),
				base * CFrame.new(0, 0.62 * b.u, -0.12 * b.u),
				inner or PINK
			)
		end
	end
end

local HOODS: { [string]: (Builder) -> () } = {
	frogHood = function(b)
		hood(b, c(110, 200, 90))
		for _, s in { -1, 1 } do
			ball(b, "KurbagaGoz", 0.5, headPos(b, s * 0.42, 0.95, -0.2), c(110, 200, 90))
			ball(b, "KurbagaGozAk", 0.32, headPos(b, s * 0.42, 1.0, -0.38), WHITE)
			ball(b, "KurbagaGozBebek", 0.16, headPos(b, s * 0.42, 1.0, -0.52), DARK)
		end
	end,
	bunnyHood = function(b)
		hood(b, c(250, 245, 250))
		hoodEars(b, "long", c(250, 245, 250))
	end,
	bearHood = function(b)
		hood(b, c(150, 100, 70))
		hoodEars(b, "round", c(150, 100, 70), c(220, 180, 150))
	end,
	sharkHood = function(b)
		hood(b, c(110, 150, 190))
		triangle(
			b,
			"KopekbaligiYuzgeci",
			CFrame.new(headPos(b, 0, 0.9, 0.2)) * CFrame.Angles(0, math.rad(90), 0),
			0.8,
			0.8,
			0.15,
			c(100, 140, 180)
		)
		for i = -3, 3 do
			triangle(
				b,
				"Dis",
				CFrame.new(headPos(b, i * 0.2, 0.6, -0.85)) * CFrame.Angles(0, 0, math.rad(180)),
				0.16,
				0.18,
				0.05,
				WHITE
			)
		end
	end,
	dinoHood = function(b)
		hood(b, c(120, 200, 110))
		for i = 0, 4 do
			triangle(
				b,
				"DinoDiken",
				CFrame.new(headPos(b, 0, 0.85 - i * 0.1, -0.3 + i * 0.3)) * CFrame.Angles(0, math.rad(90), 0),
				0.35,
				0.35,
				0.12,
				c(255, 200, 80)
			)
		end
	end,
	duckHood = function(b)
		hood(b, c(255, 225, 90))
		ellipsoid(b, "OrdekGagasi", Vector3.new(0.8, 0.2, 0.6), CFrame.new(headPos(b, 0, 0.72, -0.85)), c(255, 150, 50))
	end,
	pandaHood = function(b)
		hood(b, WHITE)
		hoodEars(b, "round", DARK, DARK)
	end,
	penguinHood = function(b)
		hood(b, c(40, 45, 60))
		ellipsoid(
			b,
			"PenguenGagasi",
			Vector3.new(0.45, 0.2, 0.4),
			CFrame.new(headPos(b, 0, 0.72, -0.88)),
			c(255, 170, 60)
		)
	end,
	foxHood = function(b)
		hood(b, c(240, 130, 50))
		hoodEars(b, "pointy", c(240, 130, 50), WHITE)
	end,
	sheepHood = function(b)
		hood(b, WHITE)
		for i = 0, 11 do
			local a = math.rad(i * 30)
			ball(b, "Yun", 0.55, headPos(b, math.cos(a) * 1.0, 0.2 + math.sin(a) * 0.75, 0.2), c(250, 248, 240))
		end
	end,
	cowHood = function(b)
		hood(b, WHITE)
		ellipsoid(b, "InekLekesi", Vector3.new(0.7, 0.55, 0.3), CFrame.new(headPos(b, -0.5, 0.65, -0.3)), DARK)
		for _, s in { -1, 1 } do
			rod(b, "InekBoynuzu", headPos(b, s * 0.55, 0.8, 0), headPos(b, s * 0.75, 1.1, 0), 0.14, c(245, 235, 210))
		end
	end,
	eggHat = function(b)
		ellipsoid(
			b,
			"YumurtaKabugu",
			Vector3.new(1.4, 0.9, 1.3),
			CFrame.new(headPos(b, 0, 0.78, 0.05)),
			c(255, 250, 240)
		)
		for i = -2, 2 do
			triangle(
				b,
				"KabukZigzag",
				CFrame.new(headPos(b, i * 0.25, 0.72, -0.6)) * CFrame.Angles(0, 0, math.rad(180)),
				0.25,
				0.2,
				0.08,
				c(255, 250, 240)
			)
		end
	end,
}
for name, builder in HOODS do
	ACCESSORIES[name] = function(b)
		builder(b)
	end
	CatModels.HOOD_ACCESSORIES[name] = true
end

ACCESSORIES.lionMane = function(b)
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		ball(b, "Yele", 0.62, headPos(b, math.cos(a) * 1.05, -0.05 + math.sin(a) * 0.95, 0.15), c(230, 150, 60))
	end
end

ACCESSORIES.fruitHat = function(b, color)
	local fruitColor = color or c(240, 60, 80)
	local top = headPos(b, 0, 0.95, 0)
	ellipsoid(b, "Meyve", Vector3.new(1.05, 0.9, 1.05), CFrame.new(top), fruitColor)
	for i = 0, 7 do
		local a = math.rad(i * 45)
		ball(
			b,
			"MeyveCekirdegi",
			0.07,
			top + V(b, math.cos(a) * 0.46, -0.05 + (i % 2) * 0.2, math.sin(a) * 0.46),
			fruitColor:Lerp(WHITE, 0.6)
		)
	end
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		triangle(
			b,
			"MeyveYapragi",
			CFrame.new(top + V(b, math.cos(a) * 0.18, 0.38, math.sin(a) * 0.18)) * CFrame.Angles(0, -a, math.rad(70)),
			0.32,
			0.42,
			0.05,
			c(90, 190, 80)
		)
	end
end

ACCESSORIES.cherries = function(b)
	local top = headPos(b, 0.55, 1.15, 0)
	for _, s in { -1, 1 } do
		local cherry = headPos(b, 0.55 + s * 0.22, 0.72, -0.2)
		rod(b, "KirazSapi", top, cherry, 0.05, c(90, 150, 60))
		ball(b, "Kiraz", 0.35, cherry, c(220, 30, 60))
	end
end

ACCESSORIES.donut = function(b)
	local center = CFrame.new(headPos(b, 0, 0.8, 0.05))
	disc(b, "Donut", 1.35, 0.35, center, c(215, 160, 100))
	disc(b, "DonutKrema", 1.25, 0.12, center * CFrame.new(0, 0.18 * b.u, 0), c(255, 150, 190))
	disc(b, "DonutDelik", 0.35, 0.38, center * CFrame.new(0, 0.02 * b.u, 0), c(150, 100, 60))
	for i = 0, 7 do
		local a = math.rad(i * 45 + 10)
		ellipsoid(
			b,
			"Serpme",
			Vector3.new(0.14, 0.05, 0.05),
			center * CFrame.new(math.cos(a) * 0.4 * b.u, 0.26 * b.u, math.sin(a) * 0.4 * b.u) * CFrame.Angles(0, a, 0),
			RAINBOW_COLORS[(i % #RAINBOW_COLORS) + 1]
		)
	end
end

ACCESSORIES.cupcake = function(b)
	local base = CFrame.new(headPos(b, 0, 0.8, 0.05))
	disc(b, "KekKagidi", 0.95, 0.4, base, c(255, 170, 200))
	for i = 0, 2 do
		ball(
			b,
			"KekKrema",
			1.0 - i * 0.25,
			(base * CFrame.new(0, (0.35 + i * 0.25) * b.u, 0)).Position,
			c(255, 240, 245)
		)
	end
	ball(b, "KekKirazi", 0.25, (base * CFrame.new(0, 1.05 * b.u, 0)).Position, c(220, 30, 60))
end

ACCESSORIES.boba = function(b)
	local base = CFrame.new(V(b, 0.55, 0.55, -0.95))
	local cup = disc(b, "BobaBardak", 0.55, 0.8, base, c(245, 225, 200), Enum.Material.Glass)
	cup.Transparency = 0.35
	for i = 0, 4 do
		ball(
			b,
			"BobaInci",
			0.12,
			(base * CFrame.new(((i % 3) - 1) * 0.12 * b.u, -0.3 * b.u, ((i % 2) - 0.5) * 0.12 * b.u)).Position,
			c(60, 40, 35)
		)
	end
	rod(
		b,
		"BobaPipet",
		(base * CFrame.new(0, 0.2 * b.u, 0)).Position,
		(base * CFrame.new(0.05 * b.u, 0.85 * b.u, 0)).Position,
		0.08,
		c(255, 120, 170)
	)
end

ACCESSORIES.pudding = function(b)
	local base = CFrame.new(headPos(b, 0, 0.8, 0.05))
	disc(b, "Puding", 1.0, 0.5, base * CFrame.new(0, 0.1 * b.u, 0), c(255, 220, 110))
	disc(b, "PudingKaramel", 0.8, 0.12, base * CFrame.new(0, 0.38 * b.u, 0), c(160, 90, 40))
	ball(b, "PudingKirazi", 0.22, (base * CFrame.new(0, 0.52 * b.u, 0)).Position, c(220, 30, 60))
end

ACCESSORIES.cookie = function(b)
	local center = CFrame.new(headPos(b, 0.25, 0.78, 0.05)) * CFrame.Angles(0, 0, math.rad(-15))
	disc(b, "Kurabiye", 1.1, 0.18, center, c(215, 165, 105))
	for i = 0, 5 do
		local a = math.rad(i * 60 + 20)
		ball(
			b,
			"Damla",
			0.12,
			(center * CFrame.new(math.cos(a) * 0.3 * b.u, 0.08 * b.u, math.sin(a) * 0.3 * b.u)).Position,
			c(80, 50, 35)
		)
	end
end

ACCESSORIES.sushi = function(b)
	local base = CFrame.new(headPos(b, 0, 0.82, 0.05))
	ellipsoid(b, "Pirinc", Vector3.new(1.2, 0.45, 0.75), base, WHITE)
	ellipsoid(b, "Somon", Vector3.new(1.3, 0.2, 0.8), base * CFrame.new(0, 0.2 * b.u, 0), c(255, 140, 90))
	disc(b, "Nori", 0.9, 0.18, base * CFrame.new(0, 0.05 * b.u, 0) * CFrame.Angles(math.rad(90), 0, 0), c(30, 50, 40))
end

ACCESSORIES.bigFlower = function(b, color)
	local petal = color or c(255, 170, 200)
	local center = CFrame.new(headPos(b, 0.55, 0.62, -0.2)) * CFrame.Angles(math.rad(70), 0, math.rad(-20))
	for i = 0, 5 do
		local a = math.rad(i * 60)
		ellipsoid(
			b,
			"Tac Yaprak",
			Vector3.new(0.35, 0.12, 0.2),
			center * CFrame.new(math.cos(a) * 0.28 * b.u, 0, math.sin(a) * 0.28 * b.u) * CFrame.Angles(0, -a, 0),
			petal
		)
	end
	ball(b, "CicekOrta", 0.24, center.Position, c(255, 215, 80))
end

ACCESSORIES.moonHalo = function(b)
	for i = 0, 10 do
		local a = math.rad(200 + i * 14)
		ball(
			b,
			"Hilal",
			0.28 - math.abs(i - 5) * 0.02,
			headPos(b, math.cos(a) * 1.3, 0.3 + math.sin(a) * 1.3, 0.7),
			c(255, 245, 190),
			Enum.Material.Neon
		)
	end
end

local function wing(
	b: Builder,
	name: string,
	s: number,
	color: Color3,
	material: Enum.Material?,
	size: number,
	layers: number,
	transparency: number?
)
	for i = 0, layers - 1 do
		local base = CFrame.new(V(b, s * 0.5, 1.15 - i * 0.12, 0.55 + i * 0.05))
			* CFrame.Angles(0, math.rad(s * 25), math.rad(s * (-50 - i * 18)))
		local piece = triangle(
			b,
			name,
			base,
			0.8 * size - i * 0.1,
			1.4 * size - i * 0.2,
			0.08,
			color:Lerp(WHITE, i * 0.15),
			material
		)
		_ = piece
	end
	if transparency then
		for _, d in b.model:GetChildren() do
			if d:IsA("BasePart") and d.Name == name then
				d.Transparency = transparency
			end
		end
	end
end

ACCESSORIES.angelWings = function(b)
	for _, s in { -1, 1 } do
		wing(b, "MelekKanat", s, WHITE, Enum.Material.Neon, 1.2, 3)
	end
	disc(b, "Hale", 1.2, 0.08, CFrame.new(headPos(b, 0, 1.3, 0.05)), c(255, 240, 170), Enum.Material.Neon)
end

ACCESSORIES.fairyWings = function(b)
	for _, s in { -1, 1 } do
		for i, size in { 1.1, 0.75 } do
			local w = ellipsoid(
				b,
				"PeriKanat",
				Vector3.new(0.1, size * 1.2, size * 0.8),
				CFrame.new(V(b, s * 0.7, 1.35 - i * 0.45, 0.65))
					* CFrame.Angles(0, math.rad(s * 30), math.rad(s * (-30 - i * 20))),
				c(200, 240, 255),
				Enum.Material.Neon
			)
			w.Transparency = 0.45
		end
	end
	emitter(b, "PeriTozu", b.root, ColorSequence.new(c(220, 255, 240), c(255, 220, 250)), 3, 0.12, 0.8, 2)
end

ACCESSORIES.dragonWings = function(b)
	for _, s in { -1, 1 } do
		wing(b, "EjderKanat", s, c(160, 40, 70), nil, 1.3, 3)
		triangle(
			b,
			"EjderBoynuz",
			CFrame.new(headPos(b, s * 0.35, 0.75, 0.1)) * CFrame.Angles(math.rad(-20), 0, math.rad(s * -15)),
			0.22,
			0.55,
			0.2,
			c(245, 230, 200)
		)
	end
end

ACCESSORIES.fireWings = function(b)
	for _, s in { -1, 1 } do
		wing(b, "AlevKanat", s, c(255, 140, 40), Enum.Material.Neon, 1.3, 3, 0.15)
	end
	emitter(b, "Kivilcim", b.root, ColorSequence.new(c(255, 220, 90), c(255, 90, 30)), 6, 0.14, 1.5, 1.2)
end

ACCESSORIES.unicornHorn = function(b)
	local base = CFrame.new(headPos(b, 0, 0.72, -0.35)) * CFrame.Angles(math.rad(-15), 0, 0)
	cone(b, "Boynuz", base, 0.35, 0.9, { c(255, 230, 150), c(255, 250, 230) }, Enum.Material.Neon)
	for i, color in RAINBOW_COLORS do
		ball(b, "Yele", 0.35, headPos(b, 0.2 - i * 0.02, 0.75 - i * 0.18, 0.55 + i * 0.05), color)
	end
end

ACCESSORIES.fishTail = function(b)
	local points = { V(b, 0, 0.3, 0.85), V(b, 0.5, 0.2, 1.3), V(b, 0.9, 0.3, 1.5) }
	for i, p in points do
		ellipsoid(
			b,
			"BalikKuyruk",
			Vector3.new(0.6 - i * 0.12, 0.45 - i * 0.08, 0.6 - i * 0.1),
			CFrame.new(p),
			c(90, 200, 200)
		)
	end
	for _, s in { -1, 1 } do
		triangle(
			b,
			"KuyrukYuzgec",
			CFrame.new(points[3]) * CFrame.Angles(0, math.rad(60), math.rad(s * 40)),
			0.5,
			0.6,
			0.06,
			c(120, 230, 220),
			Enum.Material.Neon
		)
	end
	emitter(b, "Kabarcik", b.root, ColorSequence.new(c(200, 240, 255)), 2, 0.14, 0.8, 2.5)
end

ACCESSORIES.vampireCape = function(b)
	triangle(
		b,
		"Pelerin",
		CFrame.new(V(b, 0, 0.05, 1.0)) * CFrame.Angles(math.rad(8), 0, 0),
		2.1,
		1.5,
		0.08,
		c(30, 25, 35)
	)
	triangle(
		b,
		"PelerinIci",
		CFrame.new(V(b, 0, 0.1, 0.95)) * CFrame.Angles(math.rad(8), 0, 0),
		1.8,
		1.3,
		0.05,
		c(170, 20, 40)
	)
	for _, s in { -1, 1 } do
		triangle(
			b,
			"Yaka",
			CFrame.new(V(b, s * 0.55, 1.2, 0.2)) * CFrame.Angles(0, math.rad(s * 30), 0),
			0.6,
			0.7,
			0.06,
			c(170, 20, 40)
		)
	end
end

ACCESSORIES.nineTails = function(b)
	for k = 0, 8 do
		local spread = math.rad((k - 4) * 16)
		local p0, p1, p2 = Vector3.new(0, 0.35, 0.85), Vector3.new(0, 0.6, 1.6), Vector3.new(0, 1.7, 1.9)
		for i = 0, 6 do
			local t = i / 6
			local p = p0 * (1 - t) ^ 2 + p1 * 2 * (1 - t) * t + p2 * t ^ 2
			local rotated = CFrame.Angles(0, 0, spread) * CFrame.new(p.X, p.Y - 0.35, p.Z)
			local point = V(b, rotated.Position.X, rotated.Position.Y + 0.35, rotated.Position.Z)
			ball(b, "KitsuneKuyruk", 0.5 - t * 0.15, point, if t > 0.8 then c(255, 220, 150) else b.breed.fur)
		end
	end
	emitter(b, "TilkiAtesi", b.root, ColorSequence.new(c(120, 200, 255), c(200, 150, 255)), 3, 0.2, 0.6, 2)
end

ACCESSORIES.beeSet = function(b)
	SPECIALS.bee(b)
end

-- Pawsocks (tek): kedi kulaklı pembe kapüşonlu + dört patide pati izli pembe patik + kalp
ACCESSORIES.pawsocksHoodie = function(b)
	local pinkHood = c(255, 170, 205)
	hood(b, pinkHood)
	hoodEars(b, "pointy", pinkHood, c(255, 230, 240))
	disc(
		b,
		"KapusonKenari",
		2.0,
		0.18,
		CFrame.new(headPos(b, 0, 0.05, -0.55)) * CFrame.Angles(math.rad(90), 0, 0),
		c(255, 235, 245)
	)
	local paws = { { -0.3, 0.15, -0.62 }, { 0.3, 0.15, -0.62 }, { -0.7, 0.14, -0.05 }, { 0.7, 0.14, -0.05 } }
	for _, p in paws do
		ellipsoid(b, "Patik", Vector3.new(0.5, 0.36, 0.62), CFrame.new(V(b, p[1], p[2], p[3])), c(255, 150, 190))
		ball(b, "PatikIzi", 0.16, V(b, p[1], p[2] + 0.02, p[3] - 0.3), c(255, 225, 235))
		for i = -1, 1 do
			ball(b, "PatikParmak", 0.07, V(b, p[1] + i * 0.1, p[2] + 0.12, p[3] - 0.3), c(255, 225, 235))
		end
	end
	ball(b, "Kalp", 0.25, V(b, 0, 1.02, -0.8), c(255, 90, 150), Enum.Material.Neon)
end

-- ── Nadirlik süsleri ve efektleri ─────────────────────────────────────
-- Hareketli efekt parçaları kaynağa KAYNAKLANMAZ: ankrajlıdır ve "Efekt" niteliği taşır. İstemcideki CatEffects
-- bunları her karede gövdeye göre konumlar (dönme, yörünge, nabız, dalga). Sunucuda/önizlemede durağan kalırlar.

local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local function animated(b: Builder, part: BasePart, kind: string, params: { [string]: any }?)
	for _, child in part:GetChildren() do
		if child:IsA("WeldConstraint") then
			child:Destroy()
		end
	end
	part.Anchored = true
	part:SetAttribute("Efekt", kind)
	part:SetAttribute("Ofset", b.root.CFrame:ToObjectSpace(part.CFrame))
	for key, value in params or {} do
		part:SetAttribute(key, value)
	end
end

local function glowOrbs(b: Builder, parent: Instance, color: Color3, rate: number, size: number)
	local e = emitter(b, "IsikKuresi", parent, ColorSequence.new(color), rate, size, 0.6, 2.5)
	e.Texture = SMOKE_TEXTURE
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5 * b.u),
		NumberSequenceKeypoint.new(0.5, size * b.u),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Acceleration = Vector3.new(0, 0.6, 0)
end

local function risingMotes(b: Builder, parent: Instance, color: ColorSequence, rate: number)
	local e = emitter(b, "YukselenZerre", parent, color, rate, 0.13, 2.2, 1.6, 20)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Drag = 1
end

-- Işık sütunu: kedinin arkasında, ince parlak çekirdek + geniş yumuşak ışıltı + içinde yükselen yıldız tozu.
local function lightPillar(b: Builder, color: ColorSequence, width: number, height: number)
	local anchor = basePart(
		b,
		"Part",
		"SutunTabani",
		Vector3.new(width, 0.2, width) * b.u,
		CFrame.new(V(b, 0, -0.25, 1.35)),
		WHITE
	)
	anchor.Transparency = 1
	local bottom = Instance.new("Attachment")
	bottom.Parent = anchor
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, height * b.u, 0)
	top.Parent = anchor
	local function beam(name: string, w: number, transparency: number)
		local bm = Instance.new("Beam")
		bm.Name = name
		bm.Attachment0 = bottom
		bm.Attachment1 = top
		bm.Color = color
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.FaceCamera = true
		bm.Width0 = w * b.u
		bm.Width1 = w * 0.35 * b.u
		bm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, transparency),
			NumberSequenceKeypoint.new(0.7, (1 + transparency) / 2),
			NumberSequenceKeypoint.new(1, 1),
		})
		bm.Segments = 1
		bm.Parent = anchor
	end
	beam("SutunIsiltisi", width, 0.75)
	beam("SutunCekirdegi", width * 0.25, 0.25)
	local dust = emitter(b, "SutunTozu", anchor, color, 4, 0.16, 7, 2.2, 6)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Shape = Enum.ParticleEmitterShape.Disc
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
end

-- Güneş ışınları: başın arkasında dairesel ışınlar (Beam), istemcide yavaşça döner.
local function sunburst(b: Builder, color: ColorSequence, rays: number, radius: number)
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)
	local hub = basePart(b, "Part", "GunesIsinlari", Vector3.one * 0.2, CFrame.new(h + V(b, 0, 0, 1.0)), WHITE)
	hub.Transparency = 1
	local center = Instance.new("Attachment")
	center.Parent = hub
	for i = 0, rays - 1 do
		local a = math.rad(i * 360 / rays)
		local tip = Instance.new("Attachment")
		tip.Position = Vector3.new(math.cos(a), math.sin(a), 0) * radius * b.u
		tip.Parent = hub
		local ray = Instance.new("Beam")
		ray.Attachment0 = center
		ray.Attachment1 = tip
		ray.Color = color
		ray.LightEmission = 1
		ray.LightInfluence = 0
		ray.FaceCamera = true
		ray.Width0 = 0.5 * b.u
		ray.Width1 = 0.05 * b.u
		ray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		ray.Parent = hub
	end
	animated(b, hub, "spin", { Hiz = 25, Eksen = "Z" })
end

-- Yörünge: halkada dizili parlak yıldızlar; istemcide dönüp hafifçe dalgalanır.
local function orbit(
	b: Builder,
	name: string,
	count: number,
	radius: number,
	height: number,
	colors: { Color3 },
	speed: number,
	starSize: number
)
	for i = 0, count - 1 do
		local a = math.rad(i * 360 / count)
		local star = ball(
			b,
			name,
			starSize,
			V(b, math.cos(a) * radius, height, 0.1 + math.sin(a) * radius),
			colors[(i % #colors) + 1],
			Enum.Material.Neon
		)
		animated(b, star, "spin", { Hiz = speed, Dalga = 0.15, Faz = i })
	end
end

local function auraRing(
	b: Builder,
	name: string,
	diameter: number,
	y: number,
	color: Color3,
	transparency: number,
	speed: number
)
	local ring = disc(b, name, diameter, 0.04, CFrame.new(V(b, 0, y, 0.1)), color, Enum.Material.Neon)
	ring.Transparency = transparency
	animated(b, ring, "pulse", { Hiz = speed, Taban = transparency })
	return ring
end

-- Yerde genişleyen ışık dalgası (istemci büyütüp soldurur)
local function ripple(b: Builder, color: Color3, phase: number)
	local wave = disc(b, "IsikDalgasi", 2.6, 0.03, CFrame.new(V(b, 0, -0.05, 0.1)), color, Enum.Material.Neon)
	wave.Transparency = 0.5
	animated(b, wave, "ripple", { Faz = phase, TabanBoyut = 2.6 * b.u })
end

local function outline(b: Builder, color: Color3)
	local highlight = Instance.new("Highlight")
	highlight.Name = "KutsalCizgi"
	highlight.FillTransparency = 1
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0.15
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = b.model
end

local function decorate(b: Builder, tier: string)
	local index = tierIndex(tier)
	local color = TIER_COLORS[tier] or TIER_COLORS.Common
	local h = V(b, HEAD.X, HEAD.Y, HEAD.Z)

	-- Minder (her kedide): pastel, Rare ve üstünde parlayan kenar
	local cushion =
		ellipsoid(b, "Minder", Vector3.new(2.6, 0.45, 2.6), CFrame.new(V(b, 0, -0.12, 0.1)), color:Lerp(WHITE, 0.45))
	cushion.CastShadow = true
	if index >= 3 then
		local rim = disc(b, "MinderKenari", 2.8, 0.06, CFrame.new(V(b, 0, -0.03, 0.1)), color, Enum.Material.Neon)
		rim.Transparency = if index >= 5 then 0.1 else 0.4
	end

	-- Uncommon: tasma ve çıngırak
	if index >= 2 then
		disc(
			b,
			"Tasma",
			1.28,
			0.16,
			CFrame.new(V(b, 0, 1.28, -0.15)),
			if index >= 5 then GOLD else color,
			if index >= 5 then Enum.Material.Metal else nil
		)
		ball(
			b,
			"Cingirak",
			0.26,
			V(b, 0, 1.18, -0.78),
			if index >= 3 then color else GOLD,
			if index >= 3 then Enum.Material.Neon else Enum.Material.Metal
		)
	end
	-- Rare: kurdele + yıldızcık pırıltıları
	if index >= 3 then
		for _, s in { -1, 1 } do
			triangle(
				b,
				"Kurdele",
				CFrame.new(h + V(b, 0.55 + s * 0.17, 0.62, 0.35)) * CFrame.Angles(0, 0, math.rad(s * 90)),
				0.32,
				0.32,
				0.08,
				color
			)
		end
		ball(b, "KurdeleOrta", 0.15, h + V(b, 0.55, 0.62, 0.35), color:Lerp(WHITE, 0.4))
		local twinkle =
			emitter(b, "Pirilti", b.root, ColorSequence.new(color:Lerp(WHITE, 0.4), WHITE), 1.5, 0.2, 0.4, 1.4)
		twinkle.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0),
			NumberSequenceKeypoint.new(0.5, 0.6),
			NumberSequenceKeypoint.new(0.7, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	-- Epic: iki dönen aura halkası + yükselen zerreler + yumuşak ışık küreleri
	if index >= 4 then
		auraRing(b, "Aura", 3.3, 0.02, color, 0.5, 2)
		auraRing(b, "Aura2", 2.9, 0.05, color:Lerp(WHITE, 0.5), 0.7, 3)
		risingMotes(b, cushion, ColorSequence.new(color, WHITE), 3 + (index - 4))
		glowOrbs(b, b.root, color, 0.8, 1.6)
	end
	-- Legendary: taç + altın ışık sütunu + yörüngede yıldızlar
	if index >= 5 then
		local crownBase = h + V(b, 0, 0.82, 0.05)
		disc(b, "TacHalka", 0.8, 0.22, CFrame.new(crownBase), GOLD, Enum.Material.Metal)
		for i = 0, 4 do
			local a = math.rad(i * 72)
			local p = crownBase + V(b, math.cos(a) * 0.36, 0.2, math.sin(a) * 0.36)
			ball(b, "TacUcu", 0.13, p + V(b, 0, 0.1, 0), GOLD, Enum.Material.Metal)
			rod(b, "TacDisi", p - V(b, 0, 0.12, 0), p + V(b, 0, 0.08, 0), 0.1, GOLD, Enum.Material.Metal)
		end
		ball(b, "TacTasi", 0.2, crownBase + V(b, 0, 0.12, -0.4), color, Enum.Material.Neon)
		if index == 5 or index == 6 then
			lightPillar(b, ColorSequence.new(color, color:Lerp(WHITE, 0.6)), 2.4, 16)
		end
		orbit(b, "Yorunge", 5, 1.6, 1.4, { color:Lerp(WHITE, 0.3) }, 40, 0.16)
	end
	-- Mythic: hale + melek kanatları + yerde ışık dalgaları
	if index >= 6 then
		local halo =
			disc(b, "Hale", 1.1, 0.07, CFrame.new(h + V(b, 0, 1.35, 0.05)), c(255, 245, 190), Enum.Material.Neon)
		animated(b, halo, "bob", { Hiz = 2, Genlik = 0.08 })
		for _, s in { -1, 1 } do
			local wingBase = CFrame.new(V(b, s * 0.55, 1.2, 0.55))
				* CFrame.Angles(0, math.rad(s * 25), math.rad(s * -55))
			triangle(b, "Kanat", wingBase, 0.9, 1.3, 0.08, WHITE, Enum.Material.Neon)
			triangle(
				b,
				"Kanat",
				wingBase * CFrame.new(0, 0, 0.05 * b.u) * CFrame.Angles(0, 0, math.rad(s * 25)),
				0.7,
				1.0,
				0.06,
				color:Lerp(WHITE, 0.6),
				Enum.Material.Neon
			)
		end
		ripple(b, color, 0)
		ripple(b, color, 0.5)
	end
	-- Secret: gökkuşağı sütunu + gökkuşağı yörüngesi + gökkuşağı girdabı
	if index >= 7 then
		lightPillar(b, RAINBOW, 3.2, 22)
		orbit(b, "GokkusagiYorunge", 8, 1.9, 1.7, RAINBOW_COLORS, -55, 0.2)
		local swirl = emitter(b, "Girdap", cushion, RAINBOW, 6, 0.18, 1.5, 2)
		swirl.Shape = Enum.ParticleEmitterShape.Disc
		swirl.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		swirl.EmissionDirection = Enum.NormalId.Top
		swirl.Acceleration = Vector3.new(0, 1, 0)
	end
	-- Divine: güneş ışınları + kutsal dış çizgi + altın/beyaz sütun + tüy pırıltıları
	if index >= 8 then
		sunburst(b, ColorSequence.new(c(255, 240, 180), WHITE), 14, 3.2)
		outline(b, c(255, 225, 120))
		glowOrbs(b, b.root, c(255, 245, 200), 2, 2.4)
	end
	-- Celestial: üç katlı kozmik yörünge + kozmik sütun + yıldız alanı
	if index >= 9 then
		local cosmic = { c(150, 120, 255), c(90, 220, 255), c(255, 160, 240), WHITE }
		orbit(b, "KozmikYorunge1", 10, 2.3, 0.6, cosmic, 70, 0.14)
		orbit(b, "KozmikYorunge2", 7, 1.5, 2.9, cosmic, -45, 0.18)
		lightPillar(b, ColorSequence.new(c(150, 120, 255), c(90, 220, 255)), 4, 28)
		outline(b, c(150, 220, 255))
		local stars = emitter(b, "YildizAlani", b.root, ColorSequence.new(WHITE, c(160, 200, 255)), 8, 0.12, 0.3, 3)
		stars.Shape = Enum.ParticleEmitterShape.Sphere
		stars.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end
	-- Unique: oyundaki tek kedi. Pembe-altın sütun, iki katlı güneş, kalp yörüngesi, altın taç
	if index >= 10 then
		local pinkGold = ColorSequence.new(c(255, 120, 200), c(255, 220, 120))
		lightPillar(b, pinkGold, 5, 34)
		sunburst(b, pinkGold, 20, 4.2)
		orbit(b, "KalpYorunge", 12, 2.8, 1.2, { c(255, 110, 170), c(255, 200, 230), c(255, 225, 130) }, 35, 0.22)
		outline(b, c(255, 150, 210))
		local hearts = emitter(b, "PembeParilti", b.root, pinkGold, 10, 0.2, 1.2, 2.5)
		hearts.Shape = Enum.ParticleEmitterShape.Sphere
		ripple(b, c(255, 150, 210), 0.25)
		ripple(b, c(255, 220, 130), 0.75)
	end
end

-- Görsel tarif: CatCatalog.Visual (renkler RGB dizisi) ya da sadece ırk adı.
local MATERIALS: { [string]: Enum.Material } = {
	Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass,
	Metal = Enum.Material.Metal,
	Foil = Enum.Material.Foil,
}

local function toColor(rgb: { number }?): Color3?
	return if rgb then c(rgb[1], rgb[2], rgb[3]) else nil
end

local function resolveBreed(visual: any): Breed
	local base = CatModels.BREEDS[visual.breed] or CatModels.BREEDS.Tabby
	local breed = table.clone(base) :: any
	breed.fur = toColor(visual.fur) or breed.fur
	breed.accent = toColor(visual.accent) or breed.accent
	breed.chest = toColor(visual.chest) or (if visual.fur and base.chest == base.fur then breed.fur else breed.chest)
	breed.eyes = toColor(visual.eyes) or breed.eyes
	breed.material = if visual.material then MATERIALS[visual.material] else breed.material
	breed.special = visual.special or breed.special
	return breed
end

-- Kedi modeli kurar. visual: CatCatalog kaydının görsel tarifi (ya da ırk adı). scale: 1 = sıradan kedi boyu (~4 stud).
function CatModels.build(visual: any, tier: string, scale: number?): Model
	if type(visual) == "string" then
		visual = { breed = visual }
	end
	local breed = resolveBreed(visual)
	local u = 1.15 * (scale or 1) * (if breed.short then 0.88 else 1)
	local model = Instance.new("Model")
	model.Name = visual.breed

	local root = Instance.new("Part")
	root.Name = "Govde"
	root.Size = Vector3.new(1.55, 1.35, 1.6) * u
	root.CFrame = CFrame.new(Vector3.new(0, 0.75, 0.15) * u)
	root.Color = breed.fur
	root.Material = breed.material or Enum.Material.SmoothPlastic
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true
	root.CastShadow = true
	local rootMesh = Instance.new("SpecialMesh")
	rootMesh.MeshType = Enum.MeshType.Sphere
	rootMesh.Parent = root
	root.Parent = model
	model.PrimaryPart = root

	local accessory = visual.accessory
	local b: Builder = {
		model = model,
		root = root,
		u = u,
		breed = breed,
		hideEars = accessory ~= nil and CatModels.HOOD_ACCESSORIES[accessory] == true,
	}
	buildCat(b)
	if breed.special and SPECIALS[breed.special] then
		SPECIALS[breed.special](b)
	end
	if accessory and ACCESSORIES[accessory] then
		ACCESSORIES[accessory](b, toColor(visual.accessoryColor))
	end
	decorate(b, tier)
	-- Pivot: ayak altı ortası (minderin altı)
	model.WorldPivot = CFrame.new(Vector3.new(0, -0.35, 0) * u)
	return model
end

-- Test ve denetim için: aksesuar ve özel ek adları
function CatModels.hasAccessory(name: string): boolean
	return ACCESSORIES[name] ~= nil
end

function CatModels.hasSpecial(name: string): boolean
	return SPECIALS[name] ~= nil
end

return CatModels
