--!strict
-- Kedi kuklası (istemci): katalog kedisini eski iskelette kurar (CatRig + Blender parçaları,
-- tools/blender/cats.py; kullanıcı 2026-09-27: "minnoş, parlak, eski modele benzesin, yürüyüşünü taşısın")
-- ve canlandırır. Kafe (CatAnimator), paneller, kutu açılışı ve evcil kedi hep bunu kullanır.
-- İdle davranışları hareketlidir: yalanırken pati ve baş iner kalkar, uyurken nefes alır, el sallar,
-- başını yana eğer, dil çıkarır ("blep").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatAppearance = require(script.Parent:WaitForChild("CatAppearance"))
local CatKit = require(script.Parent:WaitForChild("CatKit"))
local CatPoses = require(script.Parent:WaitForChild("CatPoses"))
local CatRig = require(script.Parent:WaitForChild("CatRig"))
local AccessoryModels = require(script.Parent:WaitForChild("AccessoryModels"))

local CatCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CatCatalog"))

local CatPuppet = {}

type Pose = { [string]: any }

local MUTATION_COLOR: { [string]: Color3 } = {
	golden = Color3.fromRGB(255, 214, 90),
	rainbow = Color3.fromRGB(255, 150, 220),
	galaxy = Color3.fromRGB(150, 120, 255),
}

-- Mutasyon parıltısı (altın, gökkuşağı, galaksi): parçacık + hafif renkli kontur.
function CatPuppet.mutationFx(model: Model, mutation: string?)
	local color = mutation and MUTATION_COLOR[mutation]
	if not color then
		return
	end
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	p.Color = ColorSequence.new(color)
	p.LightEmission = 0.8
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	p.Lifetime = NumberRange.new(0.8, 1.4)
	p.Rate = 6
	p.Speed = NumberRange.new(0.5, 1.2)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Parent = root
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.85
	h.OutlineColor = color
	h.OutlineTransparency = 0.5
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
end

-- Nadirlik efektleri (kullanıcı 2026-09-27: "nadir kedilere efektler ekle"). Nadirlik arttıkça katlanır:
-- Rare mavi pırıltı · Epic mor pırıltı + hafif ışık · Legendary altın yıldızlar + sıcak ışık · Mythic kalpler +
-- gökkuşağı pırıltı · Secret yıldız tozu · Divine/Celestial başın üstünde hale · Unique hepsi, gökkuşağı.
local STAR = "rbxassetid://86911081123982" -- UiIcons.star
local HEART = "rbxassetid://136076701521312" -- UiIcons.heart
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
type Fx = {
	color: Color3,
	rate: number,
	texture: string,
	size: number,
	light: number?,
	hearts: boolean?,
	halo: Color3?,
	rainbow: boolean?,
}
local RARITY_FX: { [string]: Fx } = {
	Rare = { color = Color3.fromRGB(140, 200, 255), rate = 2, texture = SPARKLE, size = 0.3 },
	Epic = { color = Color3.fromRGB(200, 150, 255), rate = 3, texture = SPARKLE, size = 0.35, light = 0.35 },
	Legendary = { color = Color3.fromRGB(255, 210, 90), rate = 3, texture = STAR, size = 0.35, light = 0.55 },
	Mythic = {
		color = Color3.fromRGB(255, 140, 190),
		rate = 3,
		texture = STAR,
		size = 0.38,
		light = 0.55,
		hearts = true,
		rainbow = true,
	},
	Secret = { color = Color3.fromRGB(170, 130, 255), rate = 5, texture = SPARKLE, size = 0.4, light = 0.6 },
	Divine = {
		color = Color3.fromRGB(255, 244, 190),
		rate = 4,
		texture = STAR,
		size = 0.4,
		light = 0.7,
		halo = Color3.fromRGB(255, 236, 160),
	},
	Celestial = {
		color = Color3.fromRGB(150, 230, 255),
		rate = 5,
		texture = STAR,
		size = 0.42,
		light = 0.7,
		halo = Color3.fromRGB(170, 235, 255),
	},
	Unique = {
		color = Color3.fromRGB(255, 170, 230),
		rate = 6,
		texture = STAR,
		size = 0.45,
		light = 0.8,
		hearts = true,
		halo = Color3.fromRGB(255, 200, 240),
		rainbow = true,
	},
}
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 140, 170)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 130)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(160, 235, 180)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(150, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 160, 255)),
})

-- Nadirlik süsü: ViewportFrame'de de görünen kısım (başın üstünde neon hale). Dünyadaki parçacık, halka ve
-- ışık sütunları Aura modülünde (CatAnimator, cutscene ve petler çağırır; ViewportFrame parçacık çizmez).
function CatPuppet.rarityFx(rig: CatRig.Rig, tier: string?)
	local fx = tier and RARITY_FX[tier]
	if not fx or (rig :: any).creature then
		return -- yaratıkların kendi süsü var (hale, taç…); boncuk hale üst üste binmesin
	end
	local s = rig.look.size
	if fx.halo then
		-- hale: başın üstünde küçük neon boncuklardan halka
		local n = 12
		for i = 1, n do
			local a = i / n * math.pi * 2
			local b = Instance.new("Part")
			b.Name = "Hale"
			b.Shape = Enum.PartType.Ball
			b.Size = Vector3.new(0.13, 0.13, 0.13) * s
			b.Material = Enum.Material.Neon
			b.Color = fx.halo
			b.CastShadow = false
			CatRig.attach(rig, b, "head", CFrame.new(math.cos(a) * 0.42, 1.02, math.sin(a) * 0.42 + 0.05))
		end
	end
end

-- Kataloğdaki kediyi kurar (kimlik ya da Cat tablosu). Başarısızsa nil.
function CatPuppet.build(cat: any, size: number, mutation: string?, parent: Instance): CatRig.Rig?
	local c = if type(cat) == "string" then CatCatalog.get(cat) else cat
	if not c then
		return nil
	end
	-- Mythic+ yaratık şablonu varsa (YaratikKit/<kedi>): kedi yerine kendine özgü yaratık
	local kit = ReplicatedStorage:FindFirstChild("YaratikKit")
	local template = kit and kit:FindFirstChild(c.id)
	local look = CatAppearance.look(c, size)
	local ok, rig
	if template and template:IsA("Model") then
		ok, rig = pcall(CatRig.buildCreature, template, look)
	else
		ok, rig = pcall(CatRig.build, look, CatKit.get)
	end
	if not ok then
		warn("[KK:Kukla] kurulamadı: " .. tostring(rig))
		return nil
	end
	AccessoryModels.attachLook(rig, c) -- katalog görünümü: şapka, kostüm, temalı dönüşüm (Mythic+ yaratıkta yok)
	CatPuppet.mutationFx(rig.model, mutation)
	CatPuppet.rarityFx(rig, c.tier)
	rig.model.Parent = parent
	return rig
end

-- İdle davranışları (kutu açılışı ve paneller rastgele birini seçer) ------------------------------

CatPuppet.IDLES = { "sit", "tilt", "blep", "groomFace", "groomFlank", "loaf", "sleep", "stretch", "wave", "lookUp" }

local function base(name: string): Pose
	local p = table.clone(CatPoses.POSES[name] or CatPoses.POSES.sit)
	return p
end

local function swayed(list: { number }?, t: number, strength: number): { number }
	local sway = CatPoses.tailSway(t, strength)
	local out = {}
	for i = 1, 5 do
		out[i] = (if list then list[math.min(i, #list)] else 0) + sway[i]
	end
	return out
end

-- kind: IDLES'ten biri; t: saniye. Dönen poz CatRig.pose'a verilir.
function CatPuppet.idlePose(kind: string, t: number): Pose
	local s = math.sin
	if kind == "groomFace" then
		local P = base("groomFace")
		P.fr = 118 + s(t * 5) * 16
		P.headPitch = -42 + s(t * 5 + 0.7) * 9
		P.headRoll = -10 + s(t * 2.5) * 4
		return P
	elseif kind == "groomFlank" then
		local P = base("groomFlank")
		P.headPitch = -40 + s(t * 4.5) * 8
		P.headRoll = 12 + s(t * 4.5 + 1) * 5
		return P
	elseif kind == "loaf" then
		local P = base("loaf")
		P.bodyY = 0.52 + s(t * 1.6) * 0.012
		P.headYaw = s(t * 0.5) * 14
		P.tailYaw = swayed(P.tailYaw, t, 0.4)
		return P
	elseif kind == "sleep" then
		local P = base("sleep")
		P.bodyY = 0.48 + s(t * 1.3) * 0.016
		P.headPitch = -12 + s(t * 1.3 + 0.5) * 2
		return P
	elseif kind == "stretch" then
		-- ayakta → uzun bir gerinme → ayakta (döngü)
		local k = (1 - math.cos(t * 1.1)) / 2
		local P = CatPoses.blend(base("stand"), base("stretch"), k)
		P.tailYaw = swayed(nil, t, 1)
		return P
	elseif kind == "wave" then
		local P = base("sit")
		P.fr = 100 + s(t * 7) * 22
		P.headRoll = 10 + s(t * 3.5) * 4
		P.headPitch = -18
		P.tailYaw = swayed(P.tailYaw, t, 0.6)
		return P
	elseif kind == "tilt" then
		local P = base("sit")
		P.headRoll = 20 + s(t * 1.4) * 6
		P.headYaw = 10 + s(t * 0.7) * 8
		P.earsBack = s(t * 1.4) * 6
		P.tailYaw = swayed(P.tailYaw, t, 0.6)
		return P
	elseif kind == "blep" then
		local P = base("sit")
		P.tongue = true
		P.headPitch = -22 + s(t * 2) * 3
		P.headYaw = s(t * 0.8) * 10
		P.tailYaw = swayed(P.tailYaw, t, 0.6)
		return P
	elseif kind == "lookUp" then
		local P = base("lookUp")
		P.headYaw = -20 + s(t * 0.9) * 22
		P.tailYaw = swayed(P.tailYaw, t, 0.6)
		return P
	end
	local P = base("sit")
	P.headYaw = s(t * 0.6) * 16
	P.tailYaw = swayed(P.tailYaw, t, 0.6)
	return P
end

-- Göz kırpma: ~3.5 sn'de bir, 0.16 sn (kapalı gözlü pozlarda dokunmaz).
function CatPuppet.blink(rig: CatRig.Rig, t: number, phase: number)
	local u = (t + phase) % 3.5
	CatRig.setBlink(rig, if u < 0.16 then math.sin(u / 0.16 * math.pi) else 0)
end

-- Kamera çerçevesi (ViewportFrame): kedinin önünden, biraz yandan ve yukarıdan.
function CatPuppet.frame(model: Model, camera: Camera, side: number?, fill: number?)
	local cf, sz = model:GetBoundingBox()
	local radius = sz.Magnitude / 2
	local dist = radius / math.tan(math.rad(camera.FieldOfView / 2)) * (fill or 1)
	local dir = Vector3.new(side or 0.3, 0.22, -1).Unit -- kedi -Z'ye bakar
	camera.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
end

return CatPuppet
