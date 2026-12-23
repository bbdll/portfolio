--!strict
-- Eklemli kafe kedisi: CatMeshData'daki yüklenmiş parçalardan (kafa, gövde, kulak, bacak, kuyruk,
-- dış çizgi kabukları, desen kabukları) kurulur; kemik pozlarıyla hareket eder.
-- "Birim uzay": boyu 1.0 olan kedi; look.size tüm konum ve boyutları ölçekler (CatSize ile).
-- İleri = -Z. Parçalar anchored; pose() tek workspace:BulkMoveTo çağrısıyla yerleştirir.
-- Pozlar CatPoses'tan gelir; zamanlama ve davranış CatAnimator'dadır.

local CatMeshData = require(script.Parent.CatMeshData)

local CatRig = {}

export type Shell = { name: string, color: Color3 }
export type Look = {
	size: number,
	headScale: Vector3,
	torsoScale: Vector3,
	legScale: Vector3,
	ears: string, -- "normal" | "big" | "small" | "tuft" | "fold"
	tailSegments: number, -- uç hariç segment sayısı (2–5)
	tailThickness: number,
	fur: Color3,
	earColor: Color3?, -- siyam/ragdoll: koyu kulak
	earInner: Color3,
	nose: Color3,
	iris: Color3,
	outline: Color3,
	material: Enum.Material,
	shells: { Shell },
	tailColors: { Color3 }?,
	tipColor: Color3?,
}
export type Pose = {
	bodyY: number?,
	bodyZ: number?,
	bodyPitch: number?,
	bodyRoll: number?,
	headYaw: number?,
	headPitch: number?,
	headRoll: number?,
	earsBack: number?,
	fl: number?,
	fr: number?,
	hl: number?,
	hr: number?,
	lift: { [string]: number }?,
	tailPitch: { number },
	tailYaw: { number }?,
	eyesClosed: boolean?,
	tongue: boolean?,
	walking: boolean?,
}
type Bind = { part: BasePart, bone: string, offset: CFrame }
type Scales = { head: Vector3, torso: Vector3, leg: Vector3, tail: Vector3, ear: number, face: number }
export type Rig = {
	model: Model,
	look: Look,
	binds: { Bind },
	parts: { BasePart },
	cframes: { CFrame },
	eyes: { { part: BasePart, size: Vector3 } },
	openEyes: { BasePart },
	closedEyes: { BasePart },
	tongue: BasePart,
	root: BasePart,
	k: Scales,
	tailBones: number,
	standShift: number,
	eyesClosed: boolean,
	tongueOut: boolean,
	creature: { [string]: Vector3 }?, -- yaratık (Mythic+, tools/blender/creatures.py): kemik eklemleri, birim uzay
}
export type Kit = (name: string) -> MeshPart

local R = math.rad
local FIX = CFrame.Angles(0, R(CatMeshData.importRotationY), 0) -- içe aktarıcının Y dönüşünü geri al
local NECK = Vector3.new(0, 0.4, -0.88)
local HEAD_FROM_NECK = Vector3.new(0, 0.52, -0.22)
local HIP_F = Vector3.new(0.38, -0.22, -0.6)
local HIP_H = Vector3.new(0.44, -0.16, 0.66)
local TAIL_ROOT = Vector3.new(0, 0.22, 1.02)
local TAIL_STEP = 0.27
local PAW = Vector3.new(0, -0.95, -0.07)
local LEGS = { legFL = "fl", legFR = "fr", legHL = "hl", legHR = "hr" }

CatRig.STAND = { bodyY = 1.0, tailPitch = { -55, -22, -8, 12, 28 } } :: Pose

-- Parlak tüy (kullanıcı 2026-09-27: "parlak olsun"): düşük pürüzlülüklü MaterialVariant (Main kurar).
CatRig.GLOSS = "KK_Parlak"
CatRig.GLOSS_ROUGHNESS = "rbxassetid://97325120731317" -- tek renk pürüzlülük dokusu (~0.22)

-- Göz katmanları (tools/blender/cats.py önizlemesiyle aynı): { yüzey çerçevesinde konum, boyut } × E,
-- E = EYE_SCALE × yüz ölçeği. İri, alçak gözler; iris gözün alt yarısında, parıltı sol üstte.
CatRig.EYE_SCALE = 0.92
CatRig.EYE = {
	eye = { Vector3.zero, Vector3.new(0.46, 0.6, 0.1) },
	iris = { Vector3.new(0, -0.13, 0.03), Vector3.new(0.34, 0.26, 0.06) },
	shine = { Vector3.new(-0.1, 0.12, 0.06), Vector3.new(0.17, 0.21, 0.05) },
	spark = { Vector3.new(0.11, -0.17, 0.07), Vector3.new(0.07, 0.07, 0.04) },
} :: { [string]: { Vector3 } }

local function at(list: { number }?, i: number): number
	if list == nil or #list == 0 then
		return 0
	end
	return list[math.min(i, #list)]
end

-- Yaratık kemikleri: kedinin poz parametreleri yaratığın kendi eklemlerine uygulanır (gövde yüksekliği ve eğimi,
-- baş, kulaklar, bacak salınımı, kuyruk); kanatlar kendiliğinden çırpar (yürürken daha hızlı).
local function creatureBones(rig: Rig, root: CFrame, P: Pose): { [string]: CFrame }
	local J = rig.creature :: { [string]: Vector3 }
	local B: { [string]: CFrame } = {}
	local lift = P.lift or {}
	local jb = J.body
	local body = root
		* CFrame.new(jb + Vector3.new(0, (P.bodyY or 1.0) - 1.0, (P.bodyZ or 0.1) - 0.1))
		* CFrame.Angles(R(P.bodyPitch or 0), 0, R(P.bodyRoll or 0))
	B.body = body
	local head = body
		* CFrame.new((J.head or jb) - jb)
		* CFrame.Angles(0, R(P.headYaw or 0), 0)
		* CFrame.Angles(R(P.headPitch or 0), 0, R(P.headRoll or 0))
	B.head = head
	local back = CFrame.Angles(R(P.earsBack or 0) * 0.6, 0, 0)
	for _, ear in { "earL", "earR" } do
		B[ear] = head * CFrame.new((J[ear] or J.head or jb) - (J.head or jb)) * back
	end
	for bone, key in { legFL = "fl", legFR = "fr", legHL = "hl", legHR = "hr" } do
		local j = J[bone] or jb
		B[bone] = body * CFrame.new(j - jb + Vector3.new(0, ((lift :: any)[key] or 0) * 0.5, 0))
			* CFrame.Angles(R((P :: any)[key] or 0), 0, 0)
	end
	-- kuyruk: kedi pozlarının kıvrımı yaratık kuyruğunda yumuşatılır (dokuz kuyruk, alev kuyruğu savrulmasın)
	local tail = body
		* CFrame.new((J.tail1 or jb) - jb)
		* CFrame.Angles(0, R(at(P.tailYaw, 1) + at(P.tailYaw, 3)) * 0.5, 0)
		* CFrame.Angles(R(at(P.tailPitch, 1)) * 0.25, 0, 0)
	for i = 1, rig.tailBones do
		B["tail" .. i] = tail
	end
	local t = os.clock()
	local flap = math.sin(t * (if P.walking then 7 else 2.4)) * R(if P.walking then 22 else 10)
	B.wingL = body * CFrame.new((J.wingL or jb) - jb) * CFrame.Angles(0, R(8) * math.sin(t * 2.4), -flap)
	B.wingR = body * CFrame.new((J.wingR or jb) - jb) * CFrame.Angles(0, -R(8) * math.sin(t * 2.4), flap)
	return B
end

-- Birim uzayda kemik CFrame'leri (kök verilen CFrame)
local function bones(rig: Rig, root: CFrame, P: Pose): { [string]: CFrame }
	if rig.creature then
		return creatureBones(rig, root, P)
	end
	local k = rig.k
	local B: { [string]: CFrame } = {}
	local lift = P.lift or {}
	local body = root
		* CFrame.new(0, P.bodyY or 1.0, P.bodyZ or 0.1)
		* CFrame.Angles(R(P.bodyPitch or 0), 0, R(P.bodyRoll or 0))
	B.body = body
	local neck = body
		* CFrame.new(NECK * k.torso)
		* CFrame.Angles(0, R(P.headYaw or 0), 0)
		* CFrame.Angles(R(P.headPitch or 0), 0, R(P.headRoll or 0))
	local head = neck * CFrame.new(HEAD_FROM_NECK * k.head)
	B.head = head
	local tilt = R(CatMeshData.earTilt)
	local base = CatMeshData.earBase * k.head
	local fold = if rig.look.ears == "fold" then CFrame.Angles(R(-70), 0, 0) else CFrame.identity
	local back = CFrame.Angles(R(P.earsBack or 0), 0, 0)
	B.earR = head * CFrame.new(base) * CFrame.Angles(0, 0, -tilt) * fold * back
	B.earL = head * CFrame.new(-base.X, base.Y, base.Z) * CFrame.Angles(0, 0, tilt) * fold * back
	local hf, hh = HIP_F * k.torso, HIP_H * k.torso
	local ly = k.leg.Y
	B.legFL = body * CFrame.new(-hf.X, hf.Y + (lift.fl or 0) * ly, hf.Z) * CFrame.Angles(R(P.fl or 0), 0, 0)
	B.legFR = body * CFrame.new(hf.X, hf.Y + (lift.fr or 0) * ly, hf.Z) * CFrame.Angles(R(P.fr or 0), 0, 0)
	B.legHL = body * CFrame.new(-hh.X, hh.Y + (lift.hl or 0) * ly, hh.Z) * CFrame.Angles(R(P.hl or 0), 0, 0)
	B.legHR = body * CFrame.new(hh.X, hh.Y + (lift.hr or 0) * ly, hh.Z) * CFrame.Angles(R(P.hr or 0), 0, 0)
	local t = body * CFrame.new(TAIL_ROOT * k.torso)
	for i = 1, rig.tailBones do
		t = t * CFrame.Angles(0, R(at(P.tailYaw, i)), 0) * CFrame.Angles(R(at(P.tailPitch, i)), 0, 0)
		B["tail" .. i] = t
		t = t * CFrame.new(0, 0, TAIL_STEP * k.tail.Z)
	end
	return B
end

-- En alçak temas noktası (y). Yürürken sadece yere basan patiler sayılır.
local function lowestPoint(rig: Rig, B: { [string]: CFrame }, P: Pose): number
	local J = rig.creature
	if J then
		-- yaratık: ayaklar dinlenmede zeminde (eklemin tam altı); otururken gövdenin altı
		local lowest = math.huge
		local lift = P.lift or {}
		for bone, key in LEGS do
			local j = J[bone]
			if j and ((lift :: any)[key] or 0) <= 0 then
				lowest = math.min(lowest, (B[bone] * Vector3.new(0, -j.Y + 0.04, 0.05)).Y)
			end
		end
		if not P.walking then
			-- gövdenin gerçek alt noktası (tombul yaratıklar: J.bodyLow); eski modellerde eklemin 0.3 üstü
			local low = if J.bodyLow then J.bodyLow - J.body else Vector3.new(0, -J.body.Y + 0.3, 0)
			lowest = math.min(lowest, (B.body * low).Y)
		end
		return if lowest < math.huge then lowest else 0
	end
	local k = rig.k
	local lowest = math.huge
	local lift = P.lift or {}
	for bone, key in LEGS do
		if (lift[key] or 0) <= 0 then
			lowest = math.min(lowest, (B[bone] * (PAW * k.leg)).Y)
		end
	end
	if not P.walking then
		for _, offset in { Vector3.new(0, -0.7, 0), Vector3.new(0, -0.62, 0.9), Vector3.new(0, -0.6, -0.75) } do
			lowest = math.min(lowest, (B.body * (offset * k.torso)).Y)
		end
		for _, bone in { "legHL", "legHR" } do
			lowest = math.min(lowest, (B[bone] * (Vector3.new(0, -0.1, 0.02) * k.leg)).Y - 0.42 * k.leg.X)
		end
		for _, offset in { Vector3.new(0, -0.66, 0), Vector3.new(0, -0.45, -0.6) } do
			lowest = math.min(lowest, (B.head * (offset * k.head)).Y)
		end
	end
	return lowest
end

-- Birim uzayda, kök = orijin, zemine oturtulmuş kemikler. Yürürken kafa, gövdenin inip
-- kalkmasından arındırılır (kediler başını sabit tutar; "goofy değil" kuralı).
function CatRig.solve(rig: Rig, P: Pose): { [string]: CFrame }
	local B = bones(rig, CFrame.identity, P)
	local shift = -lowestPoint(rig, B, P)
	B = bones(rig, CFrame.new(0, shift, 0), P)
	if P.walking then
		local drop = Vector3.new(0, shift - rig.standShift, 0)
		B.head -= drop
		B.earL -= drop
		B.earR -= drop
	end
	B.ground = CFrame.identity -- zemin noktası (aura: büyü çemberi, ışık sütunu)
	return B
end

-- Poz uygula: kök CFrame dünya uzayında (zemin noktası, kedinin baktığı yön -Z)
function CatRig.pose(rig: Rig, root: CFrame, P: Pose)
	local B = CatRig.solve(rig, P)
	local s = rig.look.size
	for i, b in rig.binds do
		local rel = B[b.bone] * b.offset
		rig.cframes[i] = root * (rel.Rotation + rel.Position * s)
	end
	if rig.model:IsDescendantOf(workspace) then
		workspace:BulkMoveTo(rig.parts, rig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
	else -- ViewportFrame (paneller, kutu açılışı)
		for i, part in rig.parts do
			part.CFrame = rig.cframes[i]
		end
	end
	local closed = P.eyesClosed == true
	if closed ~= rig.eyesClosed then
		rig.eyesClosed = closed
		for _, p in rig.openEyes do
			p.Transparency = if closed then 1 else 0
		end
		for _, p in rig.closedEyes do
			p.Transparency = if closed then 0 else 1
		end
	end
	local tongue = P.tongue == true
	if tongue ~= rig.tongueOut then
		rig.tongueOut = tongue
		rig.tongue.Transparency = if tongue then 0 else 1
	end
end

-- Aksesuar (atkı, şapka…): parçayı bir kemiğe bağlar. offset birim uzayda; parça boyutunu çağıran
-- look.size ile ölçekler. Bundan sonraki her pose() onu da taşır.
function CatRig.attach(rig: Rig, part: BasePart, bone: string, offset: CFrame)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = rig.model
	table.insert(rig.binds, { part = part, bone = bone, offset = offset })
	table.insert(rig.parts, part)
	table.insert(rig.cframes, CFrame.identity)
end

-- Boyun noktası (gövde kemiğine göre, birim uzay): atkı ve tasma için.
function CatRig.neck(rig: Rig): Vector3
	return NECK * rig.k.torso
end

-- Göz kırpma: 0 = açık, 1 = kapalı (göz parçaları dikeyde ezilir)
function CatRig.setBlink(rig: Rig, amount: number)
	local factor = 1 - math.clamp(amount, 0, 1) * 0.88
	for _, eye in rig.eyes do
		eye.part.Size = Vector3.new(eye.size.X, eye.size.Y * factor, eye.size.Z)
	end
end

local function shellBones(name: string, tailSegments: number): (string?, { string })
	if string.sub(name, 1, 9) == "cat_head_" then
		return "head", { "head" }
	elseif string.sub(name, 1, 10) == "cat_torso_" then
		return "torso", { "body" }
	elseif string.sub(name, 1, 14) == "cat_leg_front_" then
		return "leg", { "legFL", "legFR" }
	elseif string.sub(name, 1, 13) == "cat_leg_hind_" then
		return "leg", { "legHL", "legHR" }
	elseif string.sub(name, 1, 13) == "cat_tail_seg_" then
		local list = {}
		for i = 1, tailSegments do
			table.insert(list, "tail" .. i)
		end
		return "tail", list
	end
	return nil, {}
end

function CatRig.build(look: Look, kit: Kit): Rig
	local model = Instance.new("Model")
	model.Name = "Cat"
	local s = look.size
	local earScale = (look.headScale.X + look.headScale.Y) / 2
	local k: Scales = {
		head = look.headScale,
		torso = look.torsoScale,
		leg = look.legScale,
		tail = Vector3.new(look.tailThickness, look.tailThickness, 1),
		ear = earScale,
		face = earScale,
	}
	local segments = math.clamp(math.floor(look.tailSegments), 2, 5)
	local rig = {
		model = model,
		look = look,
		binds = {},
		parts = {},
		cframes = {},
		eyes = {},
		openEyes = {},
		closedEyes = {},
		k = k,
		tailBones = segments + 1,
		standShift = 0,
		eyesClosed = false,
		tongueOut = false,
	} :: any

	local function bind(part: BasePart, bone: string, offset: CFrame)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Parent = model
		table.insert(rig.binds, { part = part, bone = bone, offset = offset })
		table.insert(rig.parts, part)
		table.insert(rig.cframes, CFrame.identity)
	end
	local function mesh(
		name: string,
		bone: string,
		scale: Vector3,
		color: Color3,
		material: Enum.Material,
		shadow: boolean
	): MeshPart
		local info = CatMeshData.meshes[name]
		assert(info, "CatMeshData'da yok: " .. name)
		local part = kit(name):Clone()
		-- İçe aktarıcı her parçaya sahne orijinine bakan bir PivotOffset yazar; Model:PivotTo'yu
		-- şaşırtmasın diye sıfırla (pivot = parçanın kendisi).
		part.PivotOffset = CFrame.identity
		part.Size = info.size * scale * s
		part.Color = color
		part.Material = material
		if material == Enum.Material.SmoothPlastic and not string.find(name, "_hull", 1, true) then
			part.MaterialVariant = CatRig.GLOSS -- parlak tüy (MaterialService; yoksa düz SmoothPlastic)
		end
		part.CastShadow = shadow
		bind(part, bone, CFrame.new(info.center * scale) * FIX)
		return part
	end
	local function withHull(name: string, bone: string, scale: Vector3, color: Color3): MeshPart
		local part = mesh(name, bone, scale, color, look.material, true)
		mesh(name .. "_hull", bone, scale, look.outline, Enum.Material.SmoothPlastic, false)
		return part
	end

	rig.root = withHull("cat_torso", "body", k.torso, look.fur)
	model.PrimaryPart = rig.root
	withHull("cat_head", "head", k.head, look.fur)
	withHull("cat_leg_front", "legFL", k.leg, look.fur)
	withHull("cat_leg_front", "legFR", k.leg, look.fur)
	withHull("cat_leg_hind", "legHL", k.leg, look.fur)
	withHull("cat_leg_hind", "legHR", k.leg, look.fur)
	local earMesh = "cat_ear_" .. (if look.ears == "fold" then "small" else look.ears)
	local earScale3 = Vector3.one * k.ear
	for _, bone in { "earL", "earR" } do
		withHull(earMesh, bone, earScale3, look.earColor or look.fur)
		mesh(earMesh .. "_inner", bone, earScale3, look.earInner, look.material, false)
	end
	local tailColors = look.tailColors or {}
	for i = 1, segments do
		withHull("cat_tail_seg", "tail" .. i, k.tail, tailColors[i] or look.fur)
	end
	withHull("cat_tail_tip", "tail" .. (segments + 1), k.tail, look.tipColor or tailColors[segments] or look.fur)
	for _, shell in look.shells do
		local scaleKey, boneList = shellBones(shell.name, segments)
		assert(scaleKey, "bilinmeyen desen kabuğu: " .. shell.name)
		local scale = (k :: any)[scaleKey] :: Vector3
		for _, bone in boneList do
			mesh(shell.name, bone, scale, shell.color, look.material, false)
		end
	end

	-- ── Yüz (kafaya bağlı). Bağlantı noktaları CatMeshData.face'ten; ölçü kafa ölçeğiyle. ──
	local u = k.face
	local F = CatMeshData.face
	local function anchor(key: string): (Vector3, Vector3)
		local a = F[key]
		return a[1] * k.head, a[2]
	end
	local function surface(key: string): CFrame
		local p, n = anchor(key)
		return CFrame.lookAt(p, p - n) -- +Z dışa: CFrame.new(0, 0, d) yüzeyden d kadar dışarı
	end
	local function ellipsoid(size: Vector3, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Size = size * s
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.CastShadow = false
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		return p
	end
	local function rod(a: Vector3, b: Vector3, thickness: number, color: Color3): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new((b - a).Magnitude, thickness, thickness) * s
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CastShadow = false
		bind(p, "head", CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, R(90), 0))
		return p
	end
	local dark = Color3.fromRGB(28, 22, 32)
	local white = Color3.new(1, 1, 1)
	local E = CatRig.EYE_SCALE * u
	local function layer(key: string): (CFrame, Vector3)
		local l = CatRig.EYE[key]
		return CFrame.new(l[1] * E), l[2] * E
	end
	for _, side in { "R", "L" } do
		local cf = surface("eye" .. side)
		local _, eyeSize = layer("eye")
		local eye = ellipsoid(eyeSize, dark)
		eye.Reflectance = 0.12
		bind(eye, "head", cf)
		local irisAt, irisSize = layer("iris")
		local iris = ellipsoid(irisSize, look.iris)
		bind(iris, "head", cf * irisAt)
		local shineAt, shineSize = layer("shine")
		local shine = ellipsoid(shineSize, white, Enum.Material.Neon)
		bind(shine, "head", cf * shineAt)
		local sparkAt, sparkSize = layer("spark")
		local spark = ellipsoid(sparkSize, white, Enum.Material.Neon)
		bind(spark, "head", cf * sparkAt)
		-- allık (yeni kütüphanede; eski veride bağlantı yoksa atlanır)
		if F["blush" .. side] then
			local blush = ellipsoid(Vector3.new(0.34, 0.2, 0.05) * E, Color3.fromRGB(255, 150, 175))
			blush.Transparency = 0.15
			bind(blush, "head", surface("blush" .. side) * CFrame.new(0, 0, 0.01 * u))
		end
		for _, part in { eye, iris, shine, spark } do
			table.insert(rig.openEyes, part)
			table.insert(rig.eyes, { part = part, size = part.Size })
		end
		-- kapalı göz: ︶ yay
		local lid1, n1 = anchor("lid" .. side .. "1")
		local lid2, n2 = anchor("lid" .. side .. "2")
		local lid3, n3 = anchor("lid" .. side .. "3")
		for _, seg in { { lid1 + n1 * 0.015, lid2 + n2 * 0.015 }, { lid2 + n2 * 0.015, lid3 + n3 * 0.015 } } do
			local r = rod(seg[1], seg[2], 0.05 * u, Color3.fromRGB(60, 40, 50))
			r.Transparency = 1
			table.insert(rig.closedEyes, r)
		end
		-- bıyık (kısa, yarı saydam)
		local sign = if side == "R" then 1 else -1
		for index = 1, 2 do
			local root, n = anchor("whisker" .. side .. index)
			local tip = root + Vector3.new(sign * 0.5, 0.05 - (index - 1) * 0.11, 0.1) * u
			local w = rod(root + n * 0.01, tip, 0.022 * u, white)
			w.Transparency = 0.35
		end
	end
	local mouthColor = Color3.fromRGB(90, 50, 60)
	local top, nTop = anchor("mouthTop")
	local mid, nMid = anchor("mouthMid")
	top += nTop * 0.012
	mid += nMid * 0.012
	rod(top, mid, 0.035 * u, mouthColor)
	for _, side in { "R", "L" } do
		local low, nLow = anchor("mouthLow" .. side)
		local up, nUp = anchor("mouthUp" .. side)
		low += nLow * 0.012
		up += nUp * 0.012
		rod(mid, low, 0.035 * u, mouthColor)
		rod(low, up, 0.035 * u, mouthColor)
	end
	local nose = ellipsoid(Vector3.new(0.18, 0.12, 0.08) * u, look.nose)
	bind(nose, "head", surface("nose"))
	local tongue = ellipsoid(Vector3.new(0.15, 0.06, 0.2) * 0.7 * u, Color3.fromRGB(255, 120, 150))
	tongue.Transparency = 1
	bind(tongue, "head", CFrame.new(mid + nMid * 0.05 * u - Vector3.new(0, 0.05 * u, 0)) * CFrame.Angles(R(-20), 0, 0))
	rig.tongue = tongue

	local standBones = bones(rig, CFrame.identity, CatRig.STAND)
	rig.standShift = -lowestPoint(rig, standBones, CatRig.STAND)
	return rig :: Rig
end

-- Yaratık (Mythic+): Blender şablonundan (YaratikKit/<kedi>; parçalar "Kemik" özniteliğiyle kemiğe bağlı, model
-- özniteliklerinde J_<kemik> eklemleri, şablon orijinde) kurulur. Pozlar, göz kırpma, uyku ve aura kedilerle aynı.
local EYE_KEYS = { eye = true, iris = true, shine = true }
function CatRig.buildCreature(template: Model, look: Look): Rig
	local model = Instance.new("Model")
	model.Name = "Cat"
	local s = look.size
	local joints: { [string]: Vector3 } = {}
	for name, value in template:GetAttributes() do
		local bone = string.match(name, "^J_(.+)$")
		if bone and typeof(value) == "Vector3" then
			joints[bone] = value
		end
	end
	joints.body = joints.body or Vector3.new(0, 1, 0)
	local one = Vector3.one
	local rig = {
		model = model,
		look = look,
		binds = {},
		parts = {},
		cframes = {},
		eyes = {},
		openEyes = {},
		closedEyes = {},
		k = { head = one, torso = one, leg = one, tail = one, ear = 1, face = 1 },
		tailBones = 1,
		standShift = 0,
		eyesClosed = false,
		tongueOut = false,
		creature = joints,
	} :: any
	local base = template:GetPivot()
	for _, src in template:GetChildren() do
		if src:IsA("BasePart") then
			local bone = src:GetAttribute("Kemik")
			local name = if type(bone) == "string" and joints[bone] then bone else "body"
			local part = src:Clone()
			part.Size = src.Size * s
			part.CastShadow = src.Name ~= "outline" and src.CastShadow
			local rel = base:ToObjectSpace(src.CFrame)
			CatRig.attach(rig, part, name, CFrame.new(joints[name]):ToObjectSpace(rel))
			if EYE_KEYS[src.Name] then
				table.insert(rig.eyes, { part = part, size = part.Size })
			end
			if name == "body" and not rig.root then
				rig.root = part
			end
		end
	end
	model.PrimaryPart = rig.root
	local tongue = Instance.new("Part")
	tongue.Size = Vector3.one * 0.05
	tongue.Transparency = 1
	CatRig.attach(rig, tongue, "head", CFrame.new())
	rig.tongue = tongue
	local standBones = bones(rig, CFrame.identity, CatRig.STAND)
	rig.standShift = -lowestPoint(rig, standBones, CatRig.STAND)
	return rig :: Rig
end

return CatRig
