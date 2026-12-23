--!strict
-- Nadirlik auraları (kullanıcı 2026-09-27: "tüm visuallar Sol's RNG'deki gibi", "nadir kedi efektlerini hallet").
-- Katmanlar nadirlikle birikir: ışıltı (flipbook), yükselen ruhlar, yerde dönen büyü çemberi, halka dalgası,
-- yörünge halkası (kayan ışık noktaları), gökyüzüne ışık sütunu, kalpler, tüyler, şimşek, galaksi.
-- Dokular tools/blender/vfx.py (beyaz + alfa; renk buradan). Yalnızca dünyada görünür (ViewportFrame
-- parçacık ve Beam çizmez). Kök: zemin noktasında görünmez bir çapa parçası; kedi iskeletinde "ground"
-- kemiğine bağlanır (CatRig.attach), pet modelinde modelle birlikte taşınır.

local CatRig = require(script.Parent:WaitForChild("CatRig"))

local Aura = {}

Aura.TEX = {
	sparkle = "rbxassetid://76824811998172", -- 4×4 flipbook, parıldayıp söner
	glow = "rbxassetid://80476192455775",
	ring = "rbxassetid://100965771155418",
	circle = "rbxassetid://109383996824756", -- büyü çemberi (pati ve çiçek desenli)
	pillar = "rbxassetid://107520375331410", -- ışık sütunu (Beam)
	wisp = "rbxassetid://134032383126741", -- 4×4 flipbook, yükselen ruh
	lightning = "rbxassetid://133249366059363", -- 2×2 flipbook
	heart = "rbxassetid://90725020006343",
	feather = "rbxassetid://129895714100105",
	starfield = "rbxassetid://119389930024051",
	swirl = "rbxassetid://107913866214777",
	rays = "rbxassetid://140094151632235",
	dots = "rbxassetid://118349403910516", -- yörünge halkası (Beam, Wrap)
	vignette = "rbxassetid://81429329549230", -- ekran kenarı kararması (cutscene)
	speedlines = "rbxassetid://73367252326769", -- merkeze akan hız çizgileri (cutscene)
	energy = "rbxassetid://130531245619333", -- çatırdayan enerji çizgisi (Beam, güçlenme)
	cracks = "rbxassetid://79722882715031", -- zeminde parlayan çatlaklar (güçlenme)
	nightsky = "rbxassetid://95868222880247", -- opak nebulalı gece gökyüzü (Sky yüzleri)
}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 140, 170)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 130)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(160, 235, 180)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(150, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 160, 255)),
})
Aura.RAINBOW = RAINBOW

export type Style = {
	color: Color3,
	color2: Color3?, -- ikinci ton (ruhlar, halka)
	rainbow: boolean?,
	sparkle: number?, -- ışıltı hızı (sn başına)
	wisp: number?,
	circle: boolean?,
	pulse: boolean?, -- yerden yayılan halka
	orbit: boolean?,
	pillar: number?, -- ışık sütunu yüksekliği (kedi boyu katı)
	hearts: boolean?,
	feathers: boolean?,
	lightning: boolean?,
	swirl: boolean?,
	orbs: number?, -- yükselen ışık küreleri
	dark: boolean?, -- ruhlar karanlık (Secret)
	light: number?,
}

-- Nadirlik → aura (Sol's RNG gibi: her basamak bir öncekinden belirgin biçimde daha gösterişli)
Aura.STYLES = {
	Rare = { color = Color3.fromRGB(140, 200, 255), sparkle = 2 },
	Epic = { color = Color3.fromRGB(196, 150, 255), sparkle = 3, orbs = 1.2, light = 0.4 },
	Legendary = {
		color = Color3.fromRGB(255, 208, 90),
		color2 = Color3.fromRGB(255, 160, 60),
		sparkle = 4,
		wisp = 3,
		circle = true,
		light = 0.7,
	},
	Mythic = {
		color = Color3.fromRGB(255, 130, 200),
		color2 = Color3.fromRGB(190, 120, 255),
		sparkle = 5,
		wisp = 4,
		circle = true,
		orbit = true,
		hearts = true,
		light = 0.8,
	},
	Secret = {
		color = Color3.fromRGB(150, 90, 255),
		color2 = Color3.fromRGB(255, 70, 110),
		sparkle = 4,
		wisp = 6,
		dark = true,
		circle = true,
		pulse = true,
		lightning = true,
		light = 0.6,
	},
	Divine = {
		color = Color3.fromRGB(255, 244, 200),
		color2 = Color3.fromRGB(255, 214, 120),
		sparkle = 5,
		wisp = 4,
		circle = true,
		pulse = true,
		pillar = 7,
		feathers = true,
		light = 0.9,
	},
	Celestial = {
		color = Color3.fromRGB(140, 220, 255),
		color2 = Color3.fromRGB(120, 130, 255),
		sparkle = 7,
		orbs = 2,
		swirl = true,
		orbit = true,
		pulse = true,
		pillar = 9,
		light = 0.9,
	},
	Unique = {
		color = Color3.fromRGB(255, 170, 230),
		rainbow = true,
		sparkle = 8,
		wisp = 6,
		circle = true,
		orbit = true,
		pulse = true,
		pillar = 11,
		hearts = true,
		light = 1,
	},
} :: { [string]: Style }

local function seq(color: Color3, rainbow: boolean?): ColorSequence
	return if rainbow then RAINBOW else ColorSequence.new(color)
end

local function ns(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

local function attachment(anchor: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = anchor
	return a
end

local function emitter(at: Attachment, name: string, props: { [string]: any }): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name = name
	p.LightInfluence = 0
	p.LightEmission = 1
	p.LockedToPart = false
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = at
	return p
end

-- Yörünge halkası: iki Beam'den yatay çember; kayan nokta dokusu "yörüngede dönen ışıklar" gibi görünür.
local function orbitRing(anchor: BasePart, height: number, r: number, color: ColorSequence, width: number)
	local k = 4 / 3 * r -- yarım daire için kübik Bezier kolu
	for side = -1, 1, 2 do
		local a0 = attachment(anchor, "Yorunge0", Vector3.new(-r, height, 0))
		local a1 = attachment(anchor, "Yorunge1", Vector3.new(r, height, 0))
		-- Attachment ekseni (Axis) +X; eğri kolu yönü için Z'ye çevir
		a0.Axis, a0.SecondaryAxis = Vector3.new(0, 0, 1), Vector3.new(0, 1, 0)
		a1.Axis, a1.SecondaryAxis = Vector3.new(0, 0, 1), Vector3.new(0, 1, 0)
		local b = Instance.new("Beam")
		b.Name = "YorungeHalkasi"
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.CurveSize0 = side * k
		b.CurveSize1 = -side * k
		b.Segments = 24
		b.FaceCamera = true
		b.Width0 = width
		b.Width1 = width
		b.Texture = Aura.TEX.dots
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = r * 1.6
		b.TextureSpeed = side * 0.5
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = color
		b.Transparency = NumberSequence.new(0)
		b.Parent = anchor
	end
end

export type Parts = {
	anchor: BasePart, -- zemin noktası (çember, halka dalgası, sütun, yörünge)
	ring: BasePart, -- ayak çevresinde ince disk: ruhlar ve küreler kenarından yükselir (kedinin içinden değil)
	shell: BasePart, -- gövdeyi saran küre: ışıltılar kabuğun üstünde doğar
}

-- Aura parçaları: görünmez, çarpışmasız. ring ve shell parçacık hacmi için gerçek boyutta.
local function hidden(name: string, size: Vector3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Aurayı kurar. s: ölçek (kedi boyu); body: gövde merkezinin zeminden yüksekliği.
function Aura.build(parts: Parts, tier: string?, s: number, body: number): boolean
	local st = tier and Aura.STYLES[tier]
	if not st then
		return false
	end
	local anchor = parts.anchor
	local c1 = st.color
	local c2 = st.color2 or c1
	local ground = attachment(anchor, "AuraZemin", Vector3.new(0, 0.06, 0))
	local mid = attachment(parts.shell, "AuraGovde", Vector3.zero)
	if st.sparkle then
		local sp = emitter(mid, "Isilti", {
			Texture = Aura.TEX.sparkle,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = seq(c1, st.rainbow),
			Size = NumberSequence.new(0.55 * s, 0.9 * s),
			Transparency = NumberSequence.new(0),
			Lifetime = NumberRange.new(0.7, 1.1),
			Rate = st.sparkle,
			Speed = NumberRange.new(0.1, 0.4),
			SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			Rotation = NumberRange.new(-20, 20),
			ZOffset = 0.5,
		})
		sp.Parent = parts.shell -- küre kabuğunun yüzeyinde doğar
		sp.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	if st.wisp then
		local w = emitter(ground, "Ruh", {
			Texture = Aura.TEX.wisp,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
			FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Color = if st.rainbow then RAINBOW else ColorSequence.new(c1, c2),
			LightEmission = if st.dark then 0 else 0.9,
			Brightness = if st.dark then 1 else 1.5,
			Size = ns({ { 0, 0.5 * s }, { 0.5, 1.1 * s }, { 1, 0.7 * s } }),
			Transparency = ns({ { 0, 0.35 }, { 0.6, 0.35 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.2, 1.8),
			Rate = st.wisp,
			Speed = NumberRange.new(0.6 * s, 1.2 * s),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(8, 8),
			Acceleration = Vector3.new(0, 0.8 * s, 0),
			Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
		})
		w.Parent = parts.ring -- diskin kenarından (kedinin çevresinden) yükselir
		w.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	if st.circle or st.swirl then
		local tex = if st.swirl then Aura.TEX.swirl else Aura.TEX.circle
		emitter(ground, "BuyuCemberi", {
			Texture = tex,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.001),
			SpreadAngle = Vector2.new(0, 0),
			Color = seq(if st.dark then c2 else c1, st.rainbow),
			LightEmission = 1,
			Size = NumberSequence.new((if st.swirl then 4.2 else 3.4) * s),
			Transparency = ns({ { 0, 1 }, { 0.2, 0.3 }, { 0.8, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(4),
			Rate = 0.5,
			RotSpeed = NumberRange.new(24),
			Rotation = NumberRange.new(0, 360),
			LockedToPart = true,
		})
	end
	if st.pulse then
		emitter(ground, "HalkaDalgasi", {
			Texture = Aura.TEX.ring,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.001),
			SpreadAngle = Vector2.new(0, 0),
			Color = seq(c2, st.rainbow),
			Size = ns({ { 0, 0.6 * s }, { 1, 4.6 * s } }),
			Transparency = ns({ { 0, 0.2 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.6),
			Rate = 0.6,
			LockedToPart = true,
		})
	end
	if st.orbs then
		local o = emitter(ground, "IsikKuresi", {
			Texture = Aura.TEX.glow,
			Color = seq(c2, st.rainbow),
			Size = ns({ { 0, 0 }, { 0.2, 0.28 * s }, { 1, 0 } }),
			Transparency = NumberSequence.new(0.1),
			Lifetime = NumberRange.new(1.6, 2.4),
			Rate = st.orbs,
			Speed = NumberRange.new(0.8 * s, 1.4 * s),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(25, 25),
			Shape = Enum.ParticleEmitterShape.Disc,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		o.Parent = parts.ring
	end
	if st.hearts then
		local h = emitter(mid, "Kalp", {
			Texture = Aura.TEX.heart,
			Color = ColorSequence.new(Color3.fromRGB(255, 160, 200)),
			LightEmission = 0.6,
			Size = ns({ { 0, 0 }, { 0.2, 0.35 * s }, { 1, 0.1 * s } }),
			Transparency = ns({ { 0, 0.1 }, { 1, 0.9 } }),
			Lifetime = NumberRange.new(1.4, 2),
			Rate = 1,
			Speed = NumberRange.new(0.6, 1),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(40, 40),
			RotSpeed = NumberRange.new(-30, 30),
		})
		h.Parent = parts.shell -- kabuğun yüzeyinden yükselir
		h.Shape = Enum.ParticleEmitterShape.Sphere
		h.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	if st.feathers then
		local top = attachment(anchor, "AuraTepe", Vector3.new(0, body + 3.5 * s, 0))
		emitter(top, "Tuy", {
			Texture = Aura.TEX.feather,
			Color = ColorSequence.new(Color3.fromRGB(255, 252, 240)),
			LightEmission = 0.5,
			Size = NumberSequence.new(0.35 * s),
			Transparency = ns({ { 0, 1 }, { 0.15, 0.1 }, { 0.8, 0.1 }, { 1, 1 } }),
			Lifetime = NumberRange.new(2.5, 3.5),
			Rate = 1.2,
			Speed = NumberRange.new(0.1, 0.3),
			Acceleration = Vector3.new(0, -0.5 * s, 0),
			Drag = 0.8,
			SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Disc,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-60, 60),
		})
	end
	if st.lightning then
		emitter(mid, "Simsek", {
			Texture = Aura.TEX.lightning,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
			FlipbookMode = Enum.ParticleFlipbookMode.Random,
			Color = ColorSequence.new(c2, c1),
			Size = NumberSequence.new(1.6 * s),
			Transparency = NumberSequence.new(0),
			Lifetime = NumberRange.new(0.08, 0.14),
			Rate = 1.6,
			Speed = NumberRange.new(0),
			Shape = Enum.ParticleEmitterShape.Sphere,
			Rotation = NumberRange.new(-30, 30),
		})
	end
	if st.orbit then
		orbitRing(anchor, body, 1.3 * s, seq(c2:Lerp(Color3.new(1, 1, 1), 0.35), st.rainbow), 0.12 * s)
	end
	if st.pillar then
		local topA = attachment(anchor, "SutunTepe", Vector3.new(0, st.pillar * s, 0))
		local b = Instance.new("Beam")
		b.Name = "IsikSutunu"
		b.Attachment0 = ground
		b.Attachment1 = topA
		b.FaceCamera = true
		b.Width0 = 1.9 * s
		b.Width1 = 0.9 * s
		b.Texture = Aura.TEX.pillar
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureSpeed = 0.4
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = seq(c1, st.rainbow)
		b.Transparency = NumberSequence.new(0.35)
		b.Segments = 1
		b.Parent = anchor
	end
	if st.light then
		local l = Instance.new("PointLight")
		l.Color = c1
		l.Range = 7 * s
		l.Brightness = st.light
		l.Shadows = false
		l.Parent = mid
	end
	return true
end

-- Kedi iskeletine aura: parçalar zemin kemiğine bağlı (kediyle yürür, döner). CatRig ofseti birim uzayda.
function Aura.attach(rig: CatRig.Rig, tier: string?): boolean
	if not (tier and Aura.STYLES[tier]) then
		return false
	end
	local s = rig.look.size
	local body = 1.1
	local anchor = hidden("AuraCapa", Vector3.new(0.1, 0.1, 0.1))
	local ring = hidden("AuraHalka", Vector3.new(2.8 * s, 0.05, 2.8 * s))
	local shell = hidden("AuraKabuk", Vector3.new(2.4 * s, 2.4 * s, 2.4 * s))
	CatRig.attach(rig, anchor, "ground", CFrame.identity)
	CatRig.attach(rig, ring, "ground", CFrame.identity)
	CatRig.attach(rig, shell, "ground", CFrame.new(0, body, 0))
	return Aura.build({ anchor = anchor, ring = ring, shell = shell }, tier, s, body * s)
end

-- Pet modeline aura (yapay zekâ modeli): tabanında görünmez parçalar; PivotTo ile birlikte taşınır.
function Aura.attachModel(model: Model, tier: string?, height: number): boolean
	if not (tier and Aura.STYLES[tier]) then
		return false
	end
	local base = model:GetPivot().Position
	local s = height / 2.2
	local anchor = hidden("AuraCapa", Vector3.new(0.1, 0.1, 0.1))
	anchor.CFrame = CFrame.new(base)
	local ring = hidden("AuraHalka", Vector3.new(2.6 * s, 0.05, 2.6 * s))
	ring.CFrame = CFrame.new(base)
	local shell = hidden("AuraKabuk", Vector3.new(2.2 * s, 2.2 * s, 2.2 * s))
	shell.CFrame = CFrame.new(base + Vector3.new(0, height * 0.45, 0))
	for _, p in { anchor, ring, shell } do
		p.Parent = model
	end
	return Aura.build({ anchor = anchor, ring = ring, shell = shell }, tier, s, height * 0.45)
end

-- Tek seferlik patlama (cutscene, açılış): verilen noktada ışıltı + halka + ışınlar. parent: dünya.
function Aura.burst(parent: Instance, at: Vector3, color: Color3, scale: number, rainbow: boolean?)
	local p = Instance.new("Part")
	p.Name = "AuraPatlama"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.1, 0.1, 0.1)
	p.CFrame = CFrame.new(at)
	p.Parent = parent
	local a = attachment(p, "Merkez", Vector3.zero)
	local sp = emitter(a, "PatlamaIsilti", {
		Texture = Aura.TEX.sparkle,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = seq(color, rainbow),
		Size = NumberSequence.new(1.2 * scale, 2 * scale),
		Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(8 * scale, 18 * scale),
		Drag = 3,
		SpreadAngle = Vector2.new(180, 180),
		Rate = 0,
	})
	local ring = emitter(a, "PatlamaHalka", {
		Texture = Aura.TEX.ring,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(0.001),
		SpreadAngle = Vector2.new(0, 0),
		Color = seq(color, rainbow),
		Size = ns({ { 0, 1 * scale }, { 1, 16 * scale } }),
		Transparency = ns({ { 0, 0 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.8),
		Rate = 0,
	})
	local glow = emitter(a, "PatlamaParlama", {
		Texture = Aura.TEX.glow,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Size = ns({ { 0, 2 * scale }, { 1, 10 * scale } }),
		Transparency = ns({ { 0, 0 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5),
		Speed = NumberRange.new(0),
		Rate = 0,
	})
	sp:Emit(40)
	ring:Emit(1)
	task.delay(0.12, function()
		ring:Emit(1)
	end)
	glow:Emit(1)
	task.delay(2, function()
		p:Destroy()
	end)
end

return Aura
