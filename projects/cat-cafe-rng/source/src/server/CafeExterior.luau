--!strict
-- Kafenin dıştan görünen küçük kulübesi (Adopt Me evleri gibi): kapıya girilince büyük iç mekâna
-- ışınlanılır (CafeShell). Kedi kulaklı üçgen çatı, çatıdan kıvrılan kuyruk, sıcak ışıklı pencereler,
-- tabela ve veranda. Yerel eksen: x 0..22, z 0..16 (ön z = 0, gövdeye bakar), y 0 = platform üstü.

local MapKit = require(script.Parent:WaitForChild("MapKit"))

local CafeExterior = {}

CafeExterior.W = 22
CafeExterior.D = 16
CafeExterior.WALL_H = 9
CafeExterior.RIDGE_H = 16
CafeExterior.SCALE = 1.5 -- dev kedi ağacında küçük kalmasın; kurulumdan sonra Model:ScaleTo
-- Kafe basamağına göre üretilmiş kulübe modeli (HaritaKit). Model önü +Z (kapı). Yoksa basit kulübe kurulur.
CafeExterior.KIT_BY_TIER = {
	"Kafe_Kulube_1", -- Common: Corner Café
	"Kafe_Kulube_2", -- Uncommon: Cozy Café
	"Kafe_Kulube_3", -- Rare: Garden Café
	"Kafe_Kulube_4", -- Epic: Lavender Lounge
	"Kafe_Kulube_5", -- Legendary: Golden Parlour
	"Kafe_Kulube_6", -- Mythic: Sakura Salon
	"Kafe_Kulube_7", -- Secret: Moonlit Café
	"Kafe_Kulube_8", -- Divine: Porcelain Palace
	"Kafe_Kulube_9", -- Celestial: Aurora Observatory
	"Kafe_Kulube_10", -- Unique: Pawsocks' Dream
}
CafeExterior.KIT_HEIGHT = 34

export type Theme = {
	name: string,
	wall: Color3,
	wainscot: Color3,
	trim: Color3,
	roof: Color3,
	roofInner: Color3,
	door: Color3,
	awningA: Color3,
	awningB: Color3,
	sign: Color3,
	signText: Color3,
	glow: Color3,
}

-- Basamak 1 (Common): Corner Café. Diğer basamaklar S2.5 ile.
CafeExterior.THEMES = {
	{
		name = "Corner Café",
		wall = Color3.fromRGB(255, 244, 228),
		wainscot = Color3.fromRGB(176, 214, 196),
		trim = Color3.fromRGB(255, 255, 250),
		roof = Color3.fromRGB(246, 150, 170),
		roofInner = Color3.fromRGB(255, 214, 222),
		door = Color3.fromRGB(92, 58, 82),
		awningA = Color3.fromRGB(255, 176, 190),
		awningB = Color3.fromRGB(255, 250, 244),
		sign = Color3.fromRGB(255, 250, 240),
		signText = Color3.fromRGB(92, 58, 82),
		glow = Color3.fromRGB(255, 214, 160),
	},
} :: { Theme }

type Props = { [string]: any }

local function part(parent: Instance, frame: CFrame, at: CFrame, props: Props): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.CFrame = frame * at
	p.Parent = parent
	return p
end

local function box(
	parent: Instance,
	frame: CFrame,
	x: number,
	y: number,
	z: number,
	size: Vector3,
	props: Props
): BasePart
	props.Size = size
	return part(parent, frame, CFrame.new(x, y, z), props)
end

local function ball(
	parent: Instance,
	frame: CFrame,
	pos: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material?
): BasePart
	return part(parent, frame, CFrame.new(pos), {
		Name = "Top",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * d,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
end

local function label(board: BasePart, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Name = "Yazi"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.9, 0.78)
	t.Position = UDim2.fromScale(0.05, 0.11)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = gui
end

-- Kare pencere: sıcak ışıklı cam, çerçeve, haç kayıt, altında çiçeklik, üstünde küçük tente.
local function window(m: Model, f: CFrame, cx: number, th: Theme)
	local y, z = 4.9, -0.1
	box(
		m,
		f,
		cx,
		y,
		z,
		Vector3.new(4.2, 3.6, 0.3),
		{ Name = "Pencere", Color = th.glow, Material = Enum.Material.Neon, Transparency = 0.15 }
	)
	box(m, f, cx, y, z - 0.2, Vector3.new(4.8, 0.4, 0.4), { Name = "Kayit", Color = th.trim })
	box(m, f, cx, y + 2, z - 0.2, Vector3.new(5, 0.45, 0.5), { Name = "Kayit", Color = th.trim })
	box(m, f, cx, y - 2, z - 0.2, Vector3.new(5, 0.45, 0.5), { Name = "Kayit", Color = th.trim })
	box(m, f, cx, y, z - 0.2, Vector3.new(0.4, 3.6, 0.4), { Name = "Kayit", Color = th.trim })
	for _, dx in { -2.4, 2.4 } do
		box(m, f, cx + dx, y, z - 0.2, Vector3.new(0.45, 4.4, 0.5), { Name = "Kayit", Color = th.trim })
	end
	-- çiçeklik
	box(
		m,
		f,
		cx,
		2.6,
		-0.8,
		Vector3.new(5, 1, 1.2),
		{ Name = "Ciceklik", Color = th.wainscot, Material = Enum.Material.WoodPlanks }
	)
	local colors = { th.awningA, Color3.fromRGB(255, 226, 150), th.roofInner, Color3.fromRGB(206, 190, 240) }
	for k = 0, 4 do
		ball(m, f, Vector3.new(cx - 2 + k, 3.3, -0.8), 0.9, Color3.fromRGB(140, 200, 140))
		ball(m, f, Vector3.new(cx - 2 + k, 3.75, -0.85), 0.6, colors[k % #colors + 1])
	end
	-- küçük tente
	for k = 0, 3 do
		part(m, f, CFrame.new(cx - 1.95 + k * 1.3, 7.55, -0.9) * CFrame.Angles(math.rad(-30), 0, 0), {
			Name = "Tente",
			Size = Vector3.new(1.3, 0.2, 2),
			Color = if k % 2 == 0 then th.awningA else th.awningB,
			Material = Enum.Material.Fabric,
			CastShadow = false,
			CanCollide = false,
		})
	end
end

-- Üretilmiş kulübe modeliyle kurulum (Adopt Me evi gibi): kapı gövdeye bakar, adı üstte süzülen tabelada.
local function buildFromKit(parent: Instance, f: CFrame, kitName: string, title: string?): (Model, BasePart, Attachment)
	local old = parent:FindFirstChild("Dis")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Dis"
	local W, D = CafeExterior.W * CafeExterior.SCALE, CafeExterior.D * CafeExterior.SCALE
	local house = MapKit.place(m, kitName, Vector3.zero, { height = CafeExterior.KIT_HEIGHT, collide = true }) :: Model
	house.Name = "Kulube"
	local box, size = house:GetBoundingBox()
	-- model önü (+Z) → kafe çerçevesinin -Z'si (gövde ve rampa tarafı)
	local target = f * CFrame.new(W / 2, size.Y / 2, D / 2) * CFrame.Angles(0, math.pi, 0)
	house:PivotTo(target * (box:Inverse() * house:GetPivot()))
	local zFront = D / 2 - size.Z / 2

	local trigger = Instance.new("Part")
	trigger.Name = "KapiTetik"
	trigger.Anchored = true
	trigger.CanCollide = false
	trigger.CanQuery = false
	trigger.Transparency = 1
	trigger.Size = Vector3.new(7, 9, 4)
	trigger.CFrame = f * CFrame.new(W / 2, 4.5, zFront - 1.2)
	trigger.Parent = m

	-- ad tabelası: çatının üstünde süzülür
	local holder = Instance.new("Part")
	holder.Name = "Tabela"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = f * CFrame.new(W / 2, size.Y + 5, D / 2)
	holder.Parent = m
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(280, 64)
	bb.MaxDistance = 320
	bb.LightInfluence = 0
	bb.Parent = holder
	local label = Instance.new("TextLabel")
	label.Name = "Yazi"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = title or ""
	bb.Enabled = title ~= nil and title ~= ""
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeColor3 = Color3.fromRGB(214, 90, 140)
	label.TextStrokeTransparency = 0
	label.Parent = bb

	-- veranda: fenerler, çiçekler, bank (üretilmiş objeler)
	local porch = f * CFrame.new(W / 2, 0, zFront - 7)
	for _, side in { -1, 1 } do
		MapKit.place(
			m,
			"Fener",
			(porch * CFrame.new(side * 9, 0, 0)).Position,
			{ height = 10, yaw = 0, collide = true }
		)
		MapKit.place(
			m,
			"Cicek_Kume",
			(porch * CFrame.new(side * 5, 0, 2.5)).Position,
			{ height = 2.8, yaw = side * 40 }
		)
		MapKit.place(
			m,
			"Cicek_Kume",
			(f * CFrame.new(W / 2 + side * (size.X / 2 + 2), 0, D / 2)).Position,
			{ height = 3, yaw = side * 70 }
		)
	end
	MapKit.place(
		m,
		"Bank",
		(f * CFrame.new(W / 2 + size.X / 2 + 4, 0, zFront + 2)).Position,
		{ height = 3.5, yaw = 90, collide = true }
	)

	-- vitrin kedisi minderi (sahibinin en iyi kedisi burada oturur; istemci çizer)
	local perchHolder = Instance.new("Part")
	perchHolder.Name = "VitrinNokta"
	perchHolder.Anchored = true
	perchHolder.CanCollide = false
	perchHolder.CanQuery = false
	perchHolder.Transparency = 1
	perchHolder.Size = Vector3.new(0.2, 0.2, 0.2)
	perchHolder.CFrame = f * CFrame.new(W / 2 - size.X / 2 - 3, 0.7, zFront - 2)
	perchHolder.Parent = m
	local perch = Instance.new("Attachment")
	perch.Name = "VitrinKedi"
	perch.CFrame = CFrame.Angles(0, math.pi, 0)
	perch.Parent = perchHolder

	m.Parent = parent
	return m, trigger, perch
end

-- Kulübeyi kurar; parent altında "Dis" modeli olur (eskisi silinir).
-- Dönen: model, kapı tetikleyicisi (dokununca iç mekâna), vitrin kedisi noktası (Attachment).
function CafeExterior.build(parent: Instance, f: CFrame, tier: number, title: string?): (Model, BasePart, Attachment)
	local kitName = CafeExterior.KIT_BY_TIER[math.clamp(tier, 1, #CafeExterior.KIT_BY_TIER)]
	if kitName and not MapKit.has(kitName) then
		kitName = CafeExterior.KIT_BY_TIER[1] -- o basamağın modeli yoksa temel kulübe
	end
	if kitName and MapKit.has(kitName) then
		return buildFromKit(parent, f, kitName, title)
	end
	local th = CafeExterior.THEMES[math.clamp(tier, 1, #CafeExterior.THEMES)]
	local old = parent:FindFirstChild("Dis")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Dis"
	local W, D, H, RH = CafeExterior.W, CafeExterior.D, CafeExterior.WALL_H, CafeExterior.RIDGE_H

	-- gövde: lambri + duvar, köşe dikmeleri
	box(
		m,
		f,
		W / 2,
		1.25,
		D / 2,
		Vector3.new(W, 2.5, D),
		{ Name = "Lambri", Color = th.wainscot, Material = Enum.Material.WoodPlanks }
	)
	box(
		m,
		f,
		W / 2,
		2.5 + (H - 2.5) / 2,
		D / 2,
		Vector3.new(W - 0.2, H - 2.5, D - 0.2),
		{ Name = "Duvar", Color = th.wall }
	)
	for _, x in { 0, W } do
		for _, z in { 0, D } do
			box(m, f, x, H / 2, z, Vector3.new(1, H, 1), { Name = "Dikme", Color = th.trim })
		end
	end
	box(m, f, W / 2, 2.55, -0.05, Vector3.new(W, 0.3, 0.4), { Name = "Kusak", Color = th.trim })

	-- kapı: kemerli, koyu, üstünde küçük lamba
	local dx = W / 2
	box(m, f, dx, 3.4, -0.1, Vector3.new(4.4, 6.8, 0.4), { Name = "Kapi", Color = th.door })
	part(m, f, CFrame.new(dx, 6.8, -0.1) * CFrame.Angles(0, math.rad(90), 0), {
		Name = "KapiKemer",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 4.4, 4.4),
		Color = th.door,
	})
	box(m, f, dx, 3.45, 0.05, Vector3.new(5.4, 6.9, 0.2), { Name = "KapiCerceve", Color = th.trim })
	ball(m, f, Vector3.new(dx + 1.5, 3.3, -0.45), 0.5, Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
	part(m, f, CFrame.new(dx, 5.6, -0.32) * CFrame.Angles(0, math.rad(90), 0), {
		Name = "KapiCam",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 1.5, 1.5),
		Color = th.glow,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local trigger = box(m, f, dx, 3.4, -1.3, Vector3.new(4, 6.8, 1.6), {
		Name = "KapiTetik",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})

	window(m, f, 4.8, th)
	window(m, f, W - 4.8, th)

	-- yan yuvarlak pencereler
	for _, side in { 0, W } do
		local sx = if side == 0 then -0.1 else W + 0.1
		part(m, f, CFrame.new(sx, 5.2, D / 2), {
			Name = "YuvarlakPencere",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 3.4, 3.4),
			Color = th.glow,
			Material = Enum.Material.Neon,
			Transparency = 0.15,
		})
		part(m, f, CFrame.new(sx + (if side == 0 then -0.1 else 0.1), 5.2, D / 2), {
			Name = "PencereHalka",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 4.2, 4.2),
			Color = th.trim,
		})
	end

	-- üçgen çatı: iki eğimli yüzey, alınlıklar, mahya
	local over = 1.4
	local run = D / 2 + over
	local rise = RH - H
	local slope = math.sqrt(run * run + rise * rise)
	local angle = math.atan2(rise, run)
	for _, dir in { -1, 1 } do
		local zc = D / 2 + dir * run / 2
		part(m, f, CFrame.new(W / 2, H + rise / 2 + 0.3, zc) * CFrame.Angles(dir * angle, 0, 0), {
			Name = "Cati",
			Size = Vector3.new(W + 2.4, 0.8, slope + 0.2),
			Color = th.roof,
		})
		-- saçak şeridi
		part(m, f, CFrame.new(W / 2, H - 0.25, D / 2 + dir * (D / 2 + over - 0.2)), {
			Name = "Sacak",
			Size = Vector3.new(W + 2.4, 0.5, 0.5),
			Color = th.trim,
			CanCollide = false,
		})
		-- alınlık üçgeni: iki kama sırt sırta
		for _, x in { 0, W } do
			part(
				m,
				f,
				CFrame.new(x, H + (RH - H) / 2, D / 2 + dir * (D / 4))
					* CFrame.Angles(0, if dir == -1 then 0 else math.pi, 0),
				{
					ClassName = "WedgePart",
					Name = "Alinlik",
					Size = Vector3.new(0.9, RH - H, D / 2),
					Color = th.wall,
				}
			)
		end
	end
	part(m, f, CFrame.new(W / 2, RH + 0.4, D / 2), {
		Name = "Mahya",
		Shape = Enum.PartType.Cylinder, -- silindir ekseni X: çatı boyunca
		Size = Vector3.new(W + 2.6, 1.1, 1.1),
		Color = th.trim,
	})

	-- çatıda kedi kulakları
	for _, side in { -1, 1 } do
		local ex = W / 2 + side * 6.5
		local ear = CFrame.new(ex, RH + 2.4, D / 2) * CFrame.Angles(0, math.rad(90 * side), 0)
		part(m, f, ear, { ClassName = "WedgePart", Name = "Kulak", Size = Vector3.new(1.2, 5, 4.4), Color = th.roof })
		part(
			m,
			f,
			ear * CFrame.new(0, -0.6, -0.35),
			{ ClassName = "WedgePart", Name = "KulakIc", Size = Vector3.new(1.3, 3.2, 2.6), Color = th.roofInner }
		)
	end
	-- çatının arkasından kıvrılan kuyruk
	for k = 0, 8 do
		local t = k / 8
		local a = t * math.pi * 0.9
		local pos =
			Vector3.new(W - 2.5 - math.sin(a) * 2.2, H + 1.5 + t * 8, D + 1.5 + math.cos(a) * 2.5 - 2.5 + t * 1.5)
		ball(m, f, pos, 2.2 - t * 0.8, th.roof)
	end

	-- tabela: çatının ön yüzünde, dik duran pano
	local signBoard = box(m, f, W / 2, H + 2.4, -0.6, Vector3.new(12, 3, 0.6), { Name = "Tabela", Color = th.sign })
	box(m, f, W / 2, H + 2.4, -0.35, Vector3.new(12.8, 3.8, 0.4), { Name = "TabelaCerceve", Color = th.roof })
	label(signBoard, title or th.name, th.signText)

	-- veranda: saksılar, fener, bank, tebeşir tahtası, paspas
	for _, x in { dx - 4, dx + 4 } do
		part(m, f, CFrame.new(x, 1, -2.2) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "Saksi",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, 1.8, 1.8),
			Color = th.wainscot,
		})
		ball(m, f, Vector3.new(x, 2.7, -2.2), 2.2, Color3.fromRGB(140, 200, 140))
		ball(m, f, Vector3.new(x + 0.5, 3.4, -2.5), 0.7, th.awningA)
	end
	box(
		m,
		f,
		dx,
		0.05,
		-2.6,
		Vector3.new(5, 0.1, 2.6),
		{ Name = "Paspas", Color = th.awningA, Material = Enum.Material.Fabric, CanCollide = false }
	)
	-- bank
	box(
		m,
		f,
		3.5,
		1.6,
		-3,
		Vector3.new(5, 0.4, 1.6),
		{ Name = "Bank", Color = th.wainscot, Material = Enum.Material.WoodPlanks }
	)
	box(
		m,
		f,
		3.5,
		2.6,
		-2.3,
		Vector3.new(5, 1.6, 0.3),
		{ Name = "BankSirt", Color = th.wainscot, Material = Enum.Material.WoodPlanks }
	)
	for _, x in { 1.4, 5.6 } do
		box(m, f, x, 0.7, -3, Vector3.new(0.4, 1.4, 1.4), { Name = "BankAyak", Color = th.trim })
	end
	-- vitrin kedisi minderi (sahibinin en iyi kedisi burada oturur; istemci çizer)
	part(m, f, CFrame.new(W - 3.8, 0.35, -3) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "VitrinMinder",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.7, 3.6, 3.6),
		Color = th.awningA,
		Material = Enum.Material.Fabric,
	})
	local perchHolder = box(
		m,
		f,
		W - 3.8,
		0.7,
		-3,
		Vector3.new(0.2, 0.2, 0.2),
		{ Name = "VitrinNokta", Transparency = 1, CanCollide = false, CanQuery = false }
	)
	local perch = Instance.new("Attachment")
	perch.Name = "VitrinKedi"
	perch.CFrame = CFrame.Angles(0, math.pi, 0) -- kedi gövdeye (rampaya) baksın
	perch.Parent = perchHolder

	m.WorldPivot = f
	m:ScaleTo(CafeExterior.SCALE)
	m.Parent = parent
	return m, trigger, perch
end

return CafeExterior
