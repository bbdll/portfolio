--!strict
-- Kutu açılışı (Pet Simulator tarzı, kart yok): ekran kararır, nadirlik renginde dönen ışınlar, kutu
-- nadirliğe göre giderek sallanır, patlar ve kedi rastgele bir idle hareketiyle (yalanma, uyuma,
-- el sallama, baş eğme, dil çıkarma, gerinme…) büyük olarak ortaya çıkar (kullanıcı 2026-09-27).
-- Efektler nadirlikle katlanır:
--   Common/Uncommon: pıt, birkaç yıldız · Rare: şok dalgası, zil · Epic: renkli parlama, konfeti,
--   ekran sarsıntısı · Legendary: nabız gibi atan bekleyiş, yazı çarpması, yörüngede yıldızlar ·
--   Mythic+: gökkuşağı ışınlar, çift patlama, yoğun konfeti · Secret+: ekran tamamen kararır, dörtlü dalga.
-- Altında nadirlik (Mythic ve üstü gökkuşağı), isim, saniyelik kazanç ve küçük yazıyla boyut.
-- Dokununca geçilir; sıradaki açılışlar kuyrukta bekler (en fazla 3, fazlası Common/Uncommon atlanır).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Economy = require(Shared:WaitForChild("Economy"))
local Strings = require(Shared:WaitForChild("Strings"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Icons = require(script.Parent:WaitForChild("UiIcons"))
local CatRig = require(script.Parent:WaitForChild("CatRig"))
local CatPuppet = require(script.Parent:WaitForChild("CatPuppet"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local HatchReveal = {}

local C = UiKit.C
local RANK: { [string]: number } = {}
for i, t in CatCatalog.TIERS do
	RANK[t.id] = i
end
local EPIC, LEGENDARY, MYTHIC, SECRET = RANK.Epic or 4, RANK.Legendary or 5, RANK.Mythic or 6, RANK.Secret or 7
local MUTATION_TEXT: { [string]: string } = { golden = "Golden x2", rainbow = "Rainbow x5", galaxy = "Galaxy x10" }
local RAINBOW = {
	Color3.fromRGB(255, 140, 170),
	Color3.fromRGB(255, 220, 130),
	Color3.fromRGB(160, 235, 180),
	Color3.fromRGB(150, 200, 255),
	Color3.fromRGB(210, 160, 255),
}
local CENTER_Y = 230 -- sahnede kutunun ve kedinin merkezi

-- Nadirliğe göre: sallanma süresi, ekranda kalma
local function timing(rank: number): (number, number)
	local shake = 0.55 + math.min(rank - 1, 7) * 0.24 -- Common 0.55 sn … Secret+ 2.2 sn
	local hold = 1.9 + math.min(rank - 1, 7) * 0.4
	return shake, hold
end

-- Arayüz (tek sefer kurulur) --------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "KutuAcilisi"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local dim = Instance.new("TextButton")
dim.Name = "Karartma"
dim.AutoButtonColor = false
dim.Text = ""
dim.BackgroundColor3 = Color3.fromRGB(40, 24, 44)
dim.BackgroundTransparency = 1
dim.Size = UDim2.fromScale(1, 1)
dim.Parent = gui

local stage = Instance.new("Frame")
stage.Name = "Sahne"
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.Position = UDim2.fromScale(0.5, 0.46)
stage.Size = UDim2.fromOffset(700, 620)
stage.Parent = gui
local stageScale = Instance.new("UIScale")
stageScale.Parent = stage

-- dönen ışınlar
local rays = Instance.new("Frame")
rays.Name = "Isinlar"
rays.BackgroundTransparency = 1
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Position = UDim2.new(0.5, 0, 0, CENTER_Y)
rays.Size = UDim2.fromOffset(10, 10)
rays.Parent = stage
local raysScale = Instance.new("UIScale")
raysScale.Parent = rays
local rayParts: { Frame } = {}
for i = 1, 16 do
	-- GUI döndürme nesnenin kendi merkezi etrafında: ışın merkezden dışa, ortası 290 px uzakta
	local angle = i * (360 / 16)
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.new(0.5, math.sin(math.rad(angle)) * 290, 0.5, -math.cos(math.rad(angle)) * 290)
	r.Size = UDim2.fromOffset(if i % 2 == 0 then 70 else 44, 580)
	r.Rotation = angle
	r.BorderSizePixel = 0
	r.BackgroundColor3 = C.white
	r.BackgroundTransparency = 0.55
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 0.35),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	g.Parent = r
	r.Parent = rays
	rayParts[i] = r
end
-- yumuşak parıltı dairesi
local glow = Instance.new("Frame")
glow.AnchorPoint = Vector2.new(0.5, 0.5)
glow.Position = UDim2.new(0.5, 0, 0, CENTER_Y)
glow.Size = UDim2.fromOffset(380, 380)
glow.BackgroundColor3 = C.white
glow.BackgroundTransparency = 0.5
UiKit.corner(glow, 190)
local glowGrad = Instance.new("UIGradient")
glowGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
glowGrad.Parent = glow
glow.Parent = stage
local glowScale = Instance.new("UIScale")
glowScale.Parent = glow

-- şok dalgaları (halka)
local rings: { Frame } = {}
for i = 1, 4 do
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.new(0.5, 0, 0, CENTER_Y)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	UiKit.corner(ring, 1000)
	local st = Instance.new("UIStroke")
	st.Name = "Halka"
	st.Thickness = 10
	st.Color = C.white
	st.Parent = ring
	ring.Parent = stage
	rings[i] = ring
end

-- kutu (+ son anda beyazlaşan parıltı)
local box = Instance.new("ImageLabel")
box.BackgroundTransparency = 1
box.AnchorPoint = Vector2.new(0.5, 0.5)
box.Position = UDim2.new(0.5, 0, 0, CENTER_Y)
box.Size = UDim2.fromOffset(250, 250)
box.ScaleType = Enum.ScaleType.Fit
box.Parent = stage
local boxScale = Instance.new("UIScale")
boxScale.Parent = box
local boxGlow = Instance.new("Frame")
boxGlow.AnchorPoint = Vector2.new(0.5, 0.5)
boxGlow.Position = UDim2.fromScale(0.5, 0.5)
boxGlow.Size = UDim2.fromScale(0.9, 0.9)
boxGlow.BackgroundColor3 = C.white
boxGlow.BackgroundTransparency = 1
UiKit.corner(boxGlow, 120)
local boxGlowGrad = Instance.new("UIGradient")
boxGlowGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
boxGlowGrad.Parent = boxGlow
boxGlow.Parent = box

-- kedi (şeffaf zeminli 3B görünüm)
local view = Instance.new("ViewportFrame")
view.BackgroundTransparency = 1
view.AnchorPoint = Vector2.new(0.5, 0.5)
view.Position = UDim2.new(0.5, 0, 0, CENTER_Y - 5)
view.Size = UDim2.fromOffset(420, 420)
view.Ambient = Color3.fromRGB(215, 205, 220)
view.LightColor = Color3.fromRGB(255, 250, 245)
view.LightDirection = Vector3.new(-0.5, -1, 0.6)
view.Parent = stage
local viewScale = Instance.new("UIScale")
viewScale.Parent = view
local camera = Instance.new("Camera")
camera.FieldOfView = 28
camera.Parent = view
view.CurrentCamera = camera

-- yörüngede yıldızlar (Legendary+)
local orbit: { ImageLabel } = {}
for i = 1, 7 do
	local s = UiKit.icon(stage, if i % 2 == 0 then "heart" else "star", 40)
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Visible = false
	orbit[i] = s
end

-- yazılar
local info = Instance.new("Frame")
info.BackgroundTransparency = 1
info.AnchorPoint = Vector2.new(0.5, 0)
info.Position = UDim2.new(0.5, 0, 0, 430)
info.Size = UDim2.fromOffset(620, 200)
info.Parent = stage
local infoScale = Instance.new("UIScale")
infoScale.Parent = info

local function stroked(parent: Instance, text: string, size: number, color: Color3, thickness: number): TextLabel
	local t = UiKit.text(parent, text, size, color)
	local s = Instance.new("UIStroke")
	s.Color = C.plum
	s.Thickness = thickness
	s.Parent = t
	return t
end

local rarity = stroked(info, "", 52, C.white, 4)
rarity.Size = UDim2.new(1, 0, 0, 60)
local rarityGrad = Instance.new("UIGradient")
rarityGrad.Parent = rarity
local rarityScale = Instance.new("UIScale")
rarityScale.Parent = rarity
local name = stroked(info, "", 30, C.white, 3)
name.Size = UDim2.new(1, 0, 0, 36)
name.Position = UDim2.fromOffset(0, 60)
local incomePill = Instance.new("Frame")
incomePill.AnchorPoint = Vector2.new(0.5, 0)
incomePill.Position = UDim2.new(0.5, 0, 0, 104)
incomePill.Size = UDim2.fromOffset(220, 44)
incomePill.BackgroundColor3 = C.mint
incomePill.Rotation = -2
UiKit.corner(incomePill, 22)
UiKit.stroke(incomePill, 3)
incomePill.Parent = info
local coin = UiKit.icon(incomePill, "coin", 58)
coin.AnchorPoint = Vector2.new(0.5, 0.5)
coin.Position = UDim2.new(0, 8, 0.5, 0)
coin.Rotation = -10
local income = UiKit.text(incomePill, "", 26)
income.Size = UDim2.new(1, -40, 1, 0)
income.Position = UDim2.fromOffset(34, 0)
local size = stroked(info, "", 17, C.white, 2)
size.Size = UDim2.new(1, 0, 0, 22)
size.Position = UDim2.fromOffset(0, 154)
local tags = stroked(info, "", 20, C.butter, 2.5)
tags.Size = UDim2.new(1, 0, 0, 24)
tags.Position = UDim2.fromOffset(0, 178)

local newBadge = Instance.new("Frame")
newBadge.AnchorPoint = Vector2.new(0.5, 0.5)
newBadge.Position = UDim2.new(0.5, 160, 0, 70)
newBadge.Size = UDim2.fromOffset(110, 46)
newBadge.Rotation = 14
newBadge.BackgroundColor3 = C.hotPink
UiKit.corner(newBadge, 20)
UiKit.stroke(newBadge, 4)
newBadge.Parent = stage
local newText = stroked(newBadge, "NEW!", 28, C.white, 2.5)
newText.Size = UDim2.fromScale(1, 1)
local newStar = UiKit.icon(newBadge, "star", 52)
newStar.AnchorPoint = Vector2.new(0.5, 0.5)
newStar.Position = UDim2.new(0, -6, 0, 4)

-- Nadirlik çarkı (Sol's RNG): kutu sallanırken altında nadirlik adları hızla döner, yavaşlar, gerçekte durur
local reel = stroked(stage, "", 40, C.white, 4)
reel.AnchorPoint = Vector2.new(0.5, 0.5)
reel.Position = UDim2.new(0.5, 0, 0, CENTER_Y + 150)
reel.Size = UDim2.fromOffset(600, 48)
reel.ZIndex = 6
reel.Visible = false
local reelScale = Instance.new("UIScale")
reelScale.Parent = reel
local REEL_ORDER: { string } = {}
for _, t in CatCatalog.TIERS do
	table.insert(REEL_ORDER, t.id)
end

-- S5.4 hype 3: sahnenin tepesinde dev "LUCKY!" (Şanslı Pati anında "LUCKY PAW!")
local luckyText = stroked(stage, "LUCKY!", 64, C.white, 5)
luckyText.AnchorPoint = Vector2.new(0.5, 0)
luckyText.Position = UDim2.new(0.5, 0, 0, -6)
luckyText.Size = UDim2.fromOffset(460, 72)
luckyText.Rotation = -5
luckyText.ZIndex = 6
luckyText.Visible = false
local luckyGrad = Instance.new("UIGradient")
luckyGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 190)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 226, 130)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(160, 235, 180)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 200, 255)),
})
luckyGrad.Parent = luckyText
local luckyScale = Instance.new("UIScale")
luckyScale.Parent = luckyText

local flash = Instance.new("Frame")
flash.BackgroundColor3 = C.white
flash.BackgroundTransparency = 1
flash.Size = UDim2.fromScale(1, 1)
flash.ZIndex = 20
flash.Parent = gui

-- Patlama yıldızları (sahnede)
local sparkles: { ImageLabel } = {}
for i = 1, 18 do
	local s = UiKit.icon(stage, if i % 3 == 0 then "heart" else "star", 44)
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Visible = false
	sparkles[i] = s
end

-- Konfeti (tüm ekran): ikonlar yukarıdan salınarak düşer
type Confetti = { label: ImageLabel, x: number, y: number, vx: number, vy: number, spin: number, life: number }
local CONFETTI_ICONS = { "star", "heart", "paw", "fish", "coin" }
local confettiLayer = Instance.new("Frame")
confettiLayer.BackgroundTransparency = 1
confettiLayer.Size = UDim2.fromScale(1, 1)
confettiLayer.ZIndex = 15
confettiLayer.Parent = gui
local confetti: { Confetti } = {}
for i = 1, 48 do
	local l = UiKit.icon(confettiLayer, CONFETTI_ICONS[(i - 1) % #CONFETTI_ICONS + 1], 34)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = 15
	l.Visible = false
	confetti[i] = { label = l, x = 0, y = 0, vx = 0, vy = 0, spin = 0, life = 0 }
end

-- Oynatma ------------------------------------------------------------------------------------------

type Entry = { [string]: any }
local queue: { Entry } = {}
local playing = false
local skip = false
local rig: CatRig.Rig? = nil
local idleKind = "sit"
local idleT0 = 0
local shakeAmp = 0 -- sahne sarsıntısı (piksel), sönümlenir
local orbitOn = false
local rainbowRays = false

dim.Activated:Connect(function()
	skip = true
end)

local function tween(
	obj: Instance,
	t: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local tw = TweenService:Create(
		obj,
		TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
end

local function wait(seconds: number)
	local t0 = os.clock()
	while os.clock() - t0 < seconds and not skip do
		task.wait()
	end
end

local function setRarityLook(tier: string)
	local color = UiKit.TIER[tier] or C.grey
	for _, r in rayParts do
		r.BackgroundColor3 = color:Lerp(C.white, 0.35)
	end
	glow.BackgroundColor3 = color
	rarity.Text = Strings.tier(tier)
	local r = RANK[tier] or 1
	rainbowRays = r >= MYTHIC
	if r >= MYTHIC then
		rarityGrad.Enabled = true
		local keys = {}
		for i, c in RAINBOW do
			keys[i] = ColorSequenceKeypoint.new((i - 1) / (#RAINBOW - 1), c)
		end
		rarityGrad.Color = ColorSequence.new(keys)
		rarity.TextColor3 = C.white
	else
		rarityGrad.Enabled = false
		rarity.TextColor3 = color
	end
end

local function clearCat()
	if rig then
		rig.model:Destroy()
		rig = nil
	end
end

local function buildCat(e: Entry)
	clearCat()
	local cat = CatCatalog.get(e.catId)
	if not cat then
		return
	end
	local r = CatPuppet.build(cat, e.size or 1, e.mutation, view)
	if not r then
		return
	end
	rig = r
	idleKind = CatPuppet.IDLES[math.random(1, #CatPuppet.IDLES)]
	idleT0 = os.clock()
	-- çerçeve: seçilen hareketin geniş anına göre (gerinme uzun, uyku alçak)
	local t = if idleKind == "stretch" then math.pi / 1.1 else 0
	CatRig.pose(r, CFrame.new(), CatPuppet.idlePose(idleKind, t) :: any)
	CatPuppet.frame(r.model, camera, 0.28, if idleKind == "stretch" then 1.08 else 0.98)
end

local function burst(color: Color3, count: number)
	for i = 1, math.min(count, #sparkles) do
		local s = sparkles[i]
		s.Visible = true
		s.ImageColor3 = C.white:Lerp(color, 0.3)
		s.ImageTransparency = 0
		s.Position = UDim2.new(0.5, 0, 0, CENTER_Y)
		s.Rotation = math.random(-30, 30)
		s.Size = UDim2.fromOffset(34 + math.random(0, 26), 34 + math.random(0, 26))
		local a = (i / count) * math.pi * 2 + math.random() * 0.4
		local d = 200 + math.random(0, 140)
		tween(s, 0.9, {
			Position = UDim2.new(0.5, math.cos(a) * d, 0, CENTER_Y + math.sin(a) * d * 0.8),
			ImageTransparency = 1,
			Rotation = s.Rotation + math.random(-90, 90),
		})
	end
end

local function shockwave(color: Color3, index: number, delay: number)
	local ring = rings[index]
	if not ring then
		return
	end
	task.delay(delay, function()
		local st = ring:FindFirstChild("Halka") :: UIStroke
		ring.Visible = true
		ring.Size = UDim2.fromOffset(80, 80)
		st.Color = color:Lerp(C.white, 0.25)
		st.Transparency = 0
		st.Thickness = 14
		tween(ring, 0.7, { Size = UDim2.fromOffset(1100, 1100) }, Enum.EasingStyle.Quart)
		tween(st, 0.7, { Transparency = 1, Thickness = 2 })
		task.delay(0.72, function()
			ring.Visible = false
		end)
	end)
end

local function rainConfetti(count: number, color: Color3, rainbow: boolean)
	local cam = workspace.CurrentCamera
	local w = if cam then cam.ViewportSize.X else 1280
	for i = 1, math.min(count, #confetti) do
		local c = confetti[i]
		c.x = math.random() * w
		c.y = -40 - math.random() * 260
		c.vx = (math.random() - 0.5) * 120
		c.vy = 180 + math.random() * 220
		c.spin = (math.random() - 0.5) * 400
		c.life = 3.2
		local tint = if rainbow then RAINBOW[math.random(1, #RAINBOW)] else color:Lerp(C.white, math.random() * 0.5)
		c.label.ImageColor3 = tint
		c.label.ImageTransparency = 0
		c.label.Size = UDim2.fromOffset(26 + math.random(0, 20), 26 + math.random(0, 20))
		c.label.Visible = true
	end
end

local function playOne(e: Entry)
	skip = false
	-- S5.4 hype (0 sade, 1 parıltı, 2 büyük kutlama, 3 ekran dolusu): kutlama en az o düzeyin nadirliği kadar
	local hype = tonumber(e.hype) or 0
	local luckyPaw = type(e.guarantee) == "string" and string.sub(e.guarantee, 1, 6) == "lucky_"
	local rank = math.max(
		RANK[e.tier] or 1,
		if hype >= 3 then LEGENDARY elseif hype >= 2 then EPIC elseif hype >= 1 then (RANK.Rare or 3) else 1
	)
	local shakeTime, hold = timing(rank)
	if hype >= 3 then
		shakeTime *= 1.3 -- kısa ağır çekim
	end
	local color = UiKit.TIER[e.tier] or C.grey
	setRarityLook(e.tier)
	local cat = CatCatalog.get(e.catId)
	name.Text = if cat then Strings.catName(cat) else ""
	income.Text = "+" .. Economy.format(math.max(0, e.value or 0)) .. "/s"
	size.Text = ("Size %.2fx"):format(e.size or 1)
	local tagList = {}
	if e.mutation and e.mutation ~= "none" then
		table.insert(tagList, MUTATION_TEXT[e.mutation] or e.mutation)
	end
	if (e.fusedCount or 0) > 0 then
		table.insert(tagList, "Fused!")
	end
	if e.autoSold then
		table.insert(tagList, "Auto-sold +" .. Economy.format(math.max(0, e.soldFor or 0)))
	else
		table.insert(tagList, if e.placed == "cafe" then "Joined your café!" else "Sent to storage")
	end
	tags.Text = table.concat(tagList, "  •  ")
	-- başlangıç
	gui.Enabled = true
	dim.BackgroundTransparency = 1
	tween(dim, 0.25, { BackgroundTransparency = if rank >= SECRET then 0.15 elseif rank >= EPIC then 0.3 else 0.4 })
	box.Image = Icons["box_" .. tostring(e.box)] or Icons.box_basic
	box.Visible = true
	box.Rotation = 0
	boxScale.Scale = 0.3
	boxGlow.BackgroundTransparency = 1
	tween(boxScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	view.Visible = false
	info.Visible = false
	newBadge.Visible = false
	orbitOn = false
	rays.Visible = true
	raysScale.Scale = if rank >= EPIC then 0.6 else 1
	glow.Visible = true
	glow.BackgroundTransparency = 0.8
	glowScale.Scale = 1
	for _, r in rayParts do
		r.BackgroundTransparency = 0.85
	end
	-- bekleyiş: nadirlik arttıkça uzun ve şiddetli; Epic+ nabız, Legendary+ sahne titrer, kutu beyazlaşır
	local t0 = os.clock()
	local lastBeat = 0
	local nextFlip = t0
	reel.Visible = true
	while os.clock() - t0 < shakeTime and not skip do
		if os.clock() >= nextFlip then
			local k0 = (os.clock() - t0) / shakeTime
			local pick = REEL_ORDER[math.random(1, math.min(#REEL_ORDER, rank + 2))]
			reel.Text = string.upper(Strings.tier(pick))
			reel.TextColor3 = UiKit.TIER[pick] or C.white
			reelScale.Scale = 1.12
			tween(reelScale, 0.08, { Scale = 1 })
			Sfx.playPitch("click", 1.2 + k0 * 0.8, 0.12)
			nextFlip = os.clock() + 0.05 + k0 * k0 * 0.2
		end
		local k = (os.clock() - t0) / shakeTime
		local now = os.clock()
		box.Rotation = math.sin(now * (18 + k * 30)) * (6 + k * (10 + rank * 2))
		boxScale.Scale = 1 + k * 0.2 + math.sin(now * 25) * 0.02 * k
		glow.BackgroundTransparency = 0.8 - k * 0.4
		if rank >= EPIC then
			raysScale.Scale = 0.6 + k * 0.5
			for _, r in rayParts do
				r.BackgroundTransparency = 0.85 - k * 0.35
			end
			-- kalp atışı: hızlanan nabız
			local period = 0.55 - k * 0.3
			if now - lastBeat > period then
				lastBeat = now
				glowScale.Scale = 1.18
				tween(glowScale, period * 0.8, { Scale = 1 })
				if rank >= LEGENDARY then
					Sfx.play("click", 0.02)
				end
			end
		end
		if rank >= LEGENDARY then
			shakeAmp = math.max(shakeAmp, k * (4 + (rank - LEGENDARY) * 3))
			boxGlow.BackgroundTransparency = 1 - k * k * 0.85
		end
		task.wait()
	end
	-- patlama: çark gerçek nadirlikte durur ve kaybolur
	reel.Text = string.upper(Strings.tier(e.tier))
	reel.TextColor3 = color
	task.delay(0.35, function()
		reel.Visible = false
	end)
	-- patlama
	Sfx.play("pop")
	if rank >= (RANK.Rare or 3) then
		Sfx.play("chime")
	end
	if rank >= EPIC or e.newSpecies then
		task.delay(0.25, Sfx.play, "yay")
	end
	if rank >= MYTHIC then
		task.delay(0.6, Sfx.play, "chime")
		task.delay(0.9, Sfx.play, "yay")
	end
	box.Visible = false
	flash.BackgroundColor3 = if rank >= EPIC then color:Lerp(C.white, 0.55) else C.white
	flash.BackgroundTransparency = if rank >= EPIC then 0 else 0.05
	tween(flash, if rank >= LEGENDARY then 0.8 else 0.45, { BackgroundTransparency = 1 })
	raysScale.Scale = 1.15
	tween(raysScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	for _, r in rayParts do
		tween(r, 0.4, { BackgroundTransparency = if rank >= EPIC then 0.3 else 0.45 })
	end
	tween(glow, 0.4, { BackgroundTransparency = 0.35 })
	burst(color, 6 + math.min(rank * 2, 12))
	-- şok dalgaları: Rare 1, Epic 2, Legendary 3, Mythic+ 4
	local waves = math.clamp(rank - 2, 0, 4)
	for i = 1, waves do
		shockwave(if rank >= MYTHIC then RAINBOW[(i - 1) % #RAINBOW + 1] else color, i, (i - 1) * 0.16)
	end
	if rank >= EPIC then
		shakeAmp = 10 + (rank - EPIC) * 5
		rainConfetti(18 + (rank - EPIC) * 10, color, rank >= MYTHIC)
	end
	if rank >= MYTHIC then
		-- çift patlama
		task.delay(0.45, function()
			burst(RAINBOW[math.random(1, #RAINBOW)], 18)
			flash.BackgroundColor3 = C.white
			flash.BackgroundTransparency = 0.4
			tween(flash, 0.5, { BackgroundTransparency = 1 })
		end)
	end
	buildCat(e)
	view.Visible = true
	viewScale.Scale = 0.2
	tween(viewScale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
	orbitOn = rank >= LEGENDARY
	for _, s in orbit do
		s.Visible = orbitOn
		s.ImageColor3 = if rank >= MYTHIC then C.white else C.white:Lerp(color, 0.35)
	end
	info.Visible = true
	infoScale.Scale = 0.6
	tween(infoScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	if rank >= LEGENDARY then
		-- yazı çarpması
		rarityScale.Scale = 2.6
		tween(rarityScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.4, function()
			shakeAmp = math.max(shakeAmp, 8)
		end)
	else
		rarityScale.Scale = 1
	end
	if e.newSpecies then
		newBadge.Visible = true
		UiKit.pop(newBadge, 0.3)
	end
	if hype >= 3 then
		luckyText.Text = if luckyPaw then "LUCKY PAW!" else "LUCKY!"
		luckyText.Visible = true
		luckyScale.Scale = 3
		tween(luckyScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.35, function()
			shakeAmp = math.max(shakeAmp, 12)
			Sfx.playPitch("yay", 1.15, 0.6)
		end)
	end
	skip = false
	wait(hold)
	-- kapanış
	tween(dim, 0.25, { BackgroundTransparency = 1 })
	tween(viewScale, 0.2, { Scale = 0.6 })
	tween(infoScale, 0.2, { Scale = 0.6 })
	task.wait(0.22)
	gui.Enabled = false
	orbitOn = false
	shakeAmp = 0
	luckyText.Visible = false
	clearCat()
	for _, s in sparkles do
		s.Visible = false
	end
	for _, c in confetti do
		c.life = 0
		c.label.Visible = false
	end
end

-- Kare döngüsü: ışınlar döner, kedi idle hareketini yapar ve yavaşça sağa sola döner, gökkuşağı akar,
-- konfeti düşer, sahne titrer, yıldızlar kedinin çevresinde döner.
RunService.RenderStepped:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	local now = os.clock()
	rays.Rotation += dt * (if rainbowRays then 40 else 22)
	rarityGrad.Offset = Vector2.new(math.sin(now * 1.5) * 0.5, 0)
	if luckyText.Visible then
		luckyGrad.Offset = Vector2.new(math.sin(now * 2.5) * 0.5, 0)
		luckyText.Rotation = -5 + math.sin(now * 5) * 3
	end
	if rainbowRays then
		for i, r in rayParts do
			local u = (now * 0.6 + i / #rayParts) % 1 * #RAINBOW
			local a = RAINBOW[math.floor(u) % #RAINBOW + 1]
			local b = RAINBOW[(math.floor(u) + 1) % #RAINBOW + 1]
			r.BackgroundColor3 = a:Lerp(b, u % 1)
		end
	end
	local r = rig
	if r then
		local t = now - idleT0
		CatRig.pose(r, CFrame.Angles(0, math.sin(now * 0.8) * 0.45, 0), CatPuppet.idlePose(idleKind, t) :: any)
		if not r.eyesClosed then
			CatPuppet.blink(r, t, 0.7)
		end
	end
	-- sahne sarsıntısı
	if shakeAmp > 0.2 then
		stage.Position =
			UDim2.new(0.5, (math.random() - 0.5) * 2 * shakeAmp, 0.46, (math.random() - 0.5) * 2 * shakeAmp)
		shakeAmp *= math.exp(-dt * 5)
	else
		shakeAmp = 0
		stage.Position = UDim2.fromScale(0.5, 0.46)
	end
	-- yörünge
	if orbitOn then
		for i, s in orbit do
			local a = now * 1.6 + i / #orbit * math.pi * 2
			s.Position = UDim2.new(0.5, math.cos(a) * 190, 0, CENTER_Y + math.sin(a) * 70 - 10)
			s.Rotation = now * 90 + i * 30
			s.ZIndex = if math.sin(a) > 0 then 3 else 1
			local k = 0.75 + math.sin(a) * 0.25
			s.Size = UDim2.fromOffset(40 * k, 40 * k)
		end
	end
	-- konfeti
	local cam = workspace.CurrentCamera
	local h = if cam then cam.ViewportSize.Y else 720
	for _, c in confetti do
		if c.life > 0 then
			c.life -= dt
			c.vx += math.sin(now * 3 + c.x * 0.01) * 60 * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			c.label.Position = UDim2.fromOffset(c.x, c.y)
			c.label.Rotation += c.spin * dt
			if c.life < 0.6 then
				c.label.ImageTransparency = 1 - c.life / 0.6
			end
			if c.life <= 0 or c.y > h + 60 then
				c.life = 0
				c.label.Visible = false
			end
		end
	end
	-- ekran ölçeği (1280 × 720 referans)
	if cam then
		local v = cam.ViewportSize
		stageScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.5, 1.5)
	end
end)

-- Açılışı sıraya ekler.
function HatchReveal.play(e: Entry)
	if #queue >= 3 then
		-- kalabalıkta sıradan kedileri atla, nadir olanı kaçırma
		if (RANK[e.tier] or 1) <= 2 then
			return
		end
		table.remove(queue, 1)
	end
	table.insert(queue, e)
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local nextEntry = table.remove(queue, 1) :: Entry
			local ok, err = pcall(playOne, nextEntry)
			if not ok then
				warn("[KK:Acilis] " .. tostring(err))
				gui.Enabled = false
				clearCat()
			end
		end
		playing = false
	end)
end

function HatchReveal.isPlaying(): boolean
	return playing
end

return HatchReveal
