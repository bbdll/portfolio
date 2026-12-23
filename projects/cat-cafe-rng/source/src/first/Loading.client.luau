--!strict
-- Yükleme ekranı (ReplicatedFirst): Roblox'un varsayılan ekranı yerine oyunun kendi görünümü. Ortada yeni Paw
-- görseli (kutudan fırlayan Paw, tools/blender/keyart.py icon3) beyaz çerçeveli kartta; arkada dönen ışık huzmeleri
-- ve nabız gibi parıltı, yukarı süzülen altın/pati/elmas/kalp ikonları; patili, parlayan ilerleme çubuğu ve yüzde;
-- yumuşak geçişli ipuçları. Oyun adı yazısı yok (kullanıcı kararı). En fazla 25 sn bekler; 6 sn sonra "Skip".

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local PAW_ART = "rbxassetid://107178144250925" -- keyart icon3 (2026-09-30, kutudan fırlayan Paw)
local RAYS = "rbxassetid://140094151632235" -- Aura.TEX.rays
local GLOW = "rbxassetid://80476192455775" -- Aura.TEX.glow
local PLUM = Color3.fromRGB(92, 58, 82)
local TIPS = {
	"Rarer boxes hide rarer cats!",
	"Pet the cats in your café for a little bonus.",
	"Turn on Auto-Sell in My Cats to keep storage tidy.",
	"Decorate your café to welcome more customers.",
	"Legendary and rarer cats get their own cinematic reveal.",
	"Only one Paw exists in the whole game...",
}

ReplicatedFirst:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui")
gui.Name = "YuklemeEkrani"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = color or PLUM
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
bg.BorderSizePixel = 0
bg.ClipsDescendants = true
bg.Parent = gui
local grad = Instance.new("UIGradient")
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 206, 230)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(226, 208, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 226, 255)),
})
grad.Rotation = 90
grad.Parent = bg

-- ortadaki sahne: huzmeler, parıltı, kart (yüksekliğe göre ölçeklenir, telefonda da sığar)
local stage = Instance.new("Frame")
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.Position = UDim2.fromScale(0.5, 0.42)
stage.Size = UDim2.fromScale(0.5, 0.5)
stage.SizeConstraint = Enum.SizeConstraint.RelativeYY
stage.ZIndex = 3 -- süzülen ikonlar (ZIndex 1) kartın arkasında kalsın
stage.Parent = bg

local rays = Instance.new("ImageLabel")
rays.BackgroundTransparency = 1
rays.Image = RAYS
rays.ImageColor3 = Color3.fromRGB(255, 255, 255)
rays.ImageTransparency = 0.35
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Position = UDim2.fromScale(0.5, 0.5)
rays.Size = UDim2.fromScale(2.6, 2.6)
rays.ZIndex = 1
rays.Parent = stage

local glow = Instance.new("ImageLabel")
glow.BackgroundTransparency = 1
glow.Image = GLOW
glow.ImageColor3 = Color3.fromRGB(255, 240, 200)
glow.ImageTransparency = 0.2
glow.AnchorPoint = Vector2.new(0.5, 0.5)
glow.Position = UDim2.fromScale(0.5, 0.5)
glow.Size = UDim2.fromScale(1.7, 1.7)
glow.ZIndex = 2
glow.Parent = stage

local shadow = Instance.new("Frame")
shadow.AnchorPoint = Vector2.new(0.5, 0.5)
shadow.Position = UDim2.new(0.5, 0, 0.5, 10)
shadow.Size = UDim2.fromScale(1.02, 1.02)
shadow.BackgroundColor3 = PLUM
shadow.BackgroundTransparency = 0.7
shadow.ZIndex = 3
shadow.Parent = stage
corner(shadow, 0.19)

local card = Instance.new("ImageLabel")
card.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
card.Image = PAW_ART
card.ScaleType = Enum.ScaleType.Crop
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromScale(1, 1)
card.ZIndex = 4
card.Parent = stage
corner(card, 0.18)
local rim = stroke(card, 7, Color3.fromRGB(255, 255, 255))
local rimGrad = Instance.new("UIGradient") -- dönen gökkuşağı çerçeve
rimGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 200)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 214, 120)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(160, 235, 170)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(140, 205, 255)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(200, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 200)),
})
rimGrad.Parent = rim
local sheen = Instance.new("Frame") -- kartın üzerinden kayan parlama
sheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
sheen.BorderSizePixel = 0
sheen.AnchorPoint = Vector2.new(0.5, 0.5)
sheen.Size = UDim2.fromScale(0.28, 1.8)
sheen.Rotation = 20
sheen.ZIndex = 5
sheen.Parent = card
local sheenGrad = Instance.new("UIGradient")
sheenGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
sheenGrad.Parent = sheen
card.ClipsDescendants = true

-- alt bölüm: durum, çubuk, ipucu
local function label(text: string, y: number, h: number, color: Color3, strokeWidth: number?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, y)
	t.Size = UDim2.fromScale(0.8, h)
	t.ZIndex = 6
	t.Parent = bg
	if strokeWidth then
		local s = Instance.new("UIStroke")
		s.Color = PLUM
		s.Thickness = strokeWidth
		s.Parent = t
	end
	return t
end

local status = label("Loading...", 0.765, 0.042, Color3.fromRGB(255, 255, 255), 3)

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0.5)
bar.Position = UDim2.fromScale(0.5, 0.83)
bar.Size = UDim2.fromScale(0.44, 0.034)
bar.BackgroundColor3 = Color3.fromRGB(255, 250, 252)
bar.BorderSizePixel = 0
bar.ZIndex = 6
bar.Parent = bg
corner(bar, 1)
stroke(bar, 3)
local barLimit = Instance.new("UISizeConstraint")
barLimit.MaxSize = Vector2.new(620, 34)
barLimit.Parent = bar

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0.03, 1)
fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
fill.BorderSizePixel = 0
fill.ClipsDescendants = true
fill.ZIndex = 7
fill.Parent = bar
corner(fill, 1)
local fillGrad = Instance.new("UIGradient")
fillGrad.Color = ColorSequence.new(Color3.fromRGB(255, 130, 185), Color3.fromRGB(255, 205, 110))
fillGrad.Parent = fill
local shine = Instance.new("Frame")
shine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
shine.BackgroundTransparency = 0.55
shine.BorderSizePixel = 0
shine.Size = UDim2.fromScale(0.18, 1)
shine.Position = UDim2.fromScale(-0.3, 0)
shine.ZIndex = 8
shine.Parent = fill
local shineGrad = Instance.new("UIGradient")
shineGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.2),
	NumberSequenceKeypoint.new(1, 1),
})
shineGrad.Parent = shine

local pawRider = Instance.new("ImageLabel")
pawRider.BackgroundTransparency = 1
pawRider.AnchorPoint = Vector2.new(0.5, 0.5)
pawRider.Position = UDim2.fromScale(0.03, 0.5)
pawRider.Size = UDim2.fromScale(2.3, 2.3)
pawRider.SizeConstraint = Enum.SizeConstraint.RelativeYY
pawRider.ZIndex = 9
pawRider.Parent = bar

local percent = label("0%", 0.875, 0.028, PLUM)

local tipPill = Instance.new("Frame")
tipPill.AnchorPoint = Vector2.new(0.5, 0.5)
tipPill.Position = UDim2.fromScale(0.5, 0.935)
tipPill.Size = UDim2.fromScale(0.62, 0.05)
tipPill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
tipPill.BackgroundTransparency = 0.35
tipPill.ZIndex = 6
tipPill.Parent = bg
corner(tipPill, 1)
local tipLimit = Instance.new("UISizeConstraint")
tipLimit.MaxSize = Vector2.new(760, 48)
tipLimit.Parent = tipPill
local tip = Instance.new("TextLabel")
tip.BackgroundTransparency = 1
tip.Font = Enum.Font.FredokaOne
tip.TextScaled = true
tip.TextColor3 = PLUM
tip.Text = TIPS[math.random(1, #TIPS)]
tip.AnchorPoint = Vector2.new(0.5, 0.5)
tip.Position = UDim2.fromScale(0.5, 0.5)
tip.Size = UDim2.fromScale(0.92, 0.62)
tip.ZIndex = 7
tip.Parent = tipPill

local skip = Instance.new("TextButton")
skip.AnchorPoint = Vector2.new(1, 1)
skip.Position = UDim2.new(1, -24, 1, -24)
skip.Size = UDim2.fromOffset(130, 46)
skip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
skip.Font = Enum.Font.FredokaOne
skip.Text = "Skip"
skip.TextSize = 24
skip.TextColor3 = PLUM
skip.Visible = false
skip.ZIndex = 10
skip.Parent = bg
corner(skip, 0.5)
stroke(skip, 3)

-- yumuşak ışık benekleri (bokeh)
local bokeh: { { f: Frame, x: number, y: number, r: number, phase: number } } = {}
for i = 1, 14 do
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	local r = 0.03 + math.random() * 0.07
	f.Size = UDim2.fromScale(r, r)
	f.SizeConstraint = Enum.SizeConstraint.RelativeYY
	f.ZIndex = 0
	f.Parent = bg
	corner(f, 1)
	bokeh[i] = { f = f, x = math.random(), y = math.random() * 0.75, r = r, phase = math.random() * 6.28 }
end

-- altta akan bulutlar (UiIcons.cloud gelince görsel atanır)
local clouds: { { img: ImageLabel, x: number, speed: number } } = {}
for i = 1, 6 do
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 1)
	local w = 0.16 + math.random() * 0.1
	img.Size = UDim2.fromScale(w, w * 0.6)
	img.SizeConstraint = Enum.SizeConstraint.RelativeXX
	img.ImageTransparency = 0.3
	img.ZIndex = 2
	img.Parent = bg
	clouds[i] = { img = img, x = (i - 1) / 5, speed = 0.008 + math.random() * 0.01 }
end

-- ekrandan geçen pati izleri
local prints: { ImageLabel } = {}
for i = 1, 10 do
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Size = UDim2.fromScale(0.035, 0.035)
	img.SizeConstraint = Enum.SizeConstraint.RelativeYY
	img.ImageColor3 = Color3.fromRGB(255, 170, 205)
	img.ImageTransparency = 1
	img.ZIndex = 2
	img.Parent = bg
	prints[i] = img
end

gui.Parent = player:WaitForChild("PlayerGui")

-- kart görsel inene dek görünmez (bembeyaz kutu olmasın); inince "pop" ile belirir.
card.ImageTransparency = 1
card.BackgroundTransparency = 1
rim.Transparency = 1
shadow.BackgroundTransparency = 1
stage.Size = UDim2.fromScale(0.4, 0.4)
task.spawn(function()
	local t0 = os.clock()
	while not card.IsLoaded and os.clock() - t0 < 25 do
		task.wait(0.05)
	end
	if not card.IsLoaded then
		return -- inmediyse kart gizli kalır (yalnız huzme ve parıltı)
	end
	local pop = TweenInfo.new(0.55, Enum.EasingStyle.Back)
	TweenService:Create(stage, pop, { Size = UDim2.fromScale(0.5, 0.5) }):Play()
	TweenService:Create(card, TweenInfo.new(0.35), { ImageTransparency = 0, BackgroundTransparency = 0 }):Play()
	TweenService:Create(rim, TweenInfo.new(0.35), { Transparency = 0 }):Play()
	TweenService:Create(shadow, TweenInfo.new(0.35), { BackgroundTransparency = 0.7 }):Play()
end)

-- kartın köşelerinde parıldayan yıldızlar (UiIcons gelince görseli atanır)
local twinkles: { ImageLabel } = {}
for i, p in { Vector2.new(-0.06, 0.12), Vector2.new(1.05, 0.2), Vector2.new(0.98, 0.95), Vector2.new(-0.02, 0.86) } do
	local st = Instance.new("ImageLabel")
	st.BackgroundTransparency = 1
	st.AnchorPoint = Vector2.new(0.5, 0.5)
	st.Position = UDim2.fromScale(p.X, p.Y)
	st.Size = UDim2.fromScale(0.16, 0.16)
	st.ZIndex = 5
	st.Parent = stage
	twinkles[i] = st
end

-- süzülen ikonlar (UiIcons gelince)
local floaters: { { img: ImageLabel, x: number, speed: number, sway: number, phase: number, y: number } } = {}
local icons: { [string]: any } = {}
task.spawn(function()
	local ok, mod = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Visual", 10):WaitForChild("UiIcons", 10) :: ModuleScript)
	end)
	if not ok or type(mod) ~= "table" then
		return
	end
	icons = mod
	if type(icons.paw) == "string" then
		pawRider.Image = icons.paw
	end
	for _, st in twinkles do
		st.Image = if type(icons.star) == "string" then icons.star else ""
	end
	for _, c in clouds do
		c.img.Image = if type(icons.cloud) == "string" then icons.cloud else ""
	end
	for _, pr in prints do
		pr.Image = if type(icons.paw) == "string" then icons.paw else ""
	end
	local kinds = { "coin", "paw", "diamond", "heart", "star", "coin", "fish" }
	for i = 1, 16 do
		local id = icons[kinds[(i - 1) % #kinds + 1]]
		if type(id) == "string" then
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = id
			img.ImageTransparency = 0.25
			local s = math.random(34, 70)
			img.Size = UDim2.fromOffset(s, s)
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.ZIndex = 1
			img.Parent = bg
			table.insert(floaters, {
				img = img,
				x = math.random(),
				speed = 0.035 + math.random() * 0.05,
				sway = 0.01 + math.random() * 0.02,
				phase = math.random() * 6.28,
				y = math.random() * 1.2,
			})
		end
	end
end)

local progress = 0.03
local function setProgress(p: number, text: string?)
	progress = math.max(progress, math.clamp(p, 0, 1))
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
	TweenService:Create(fill, info, { Size = UDim2.fromScale(progress, 1) }):Play()
	TweenService:Create(pawRider, info, { Position = UDim2.fromScale(progress, 0.5) }):Play()
	percent.Text = ("%d%%"):format(math.floor(progress * 100 + 0.5))
	if text then
		status.Text = text
	end
end

-- canlandırma: huzme dönüşü, parıltı nabzı, kart süzülmesi, ikonlar, çubuk parlaması
local started = os.clock()
local done = false
local anim = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - started
	rays.Rotation = (t * 9) % 360
	glow.ImageTransparency = 0.25 + math.sin(t * 2.4) * 0.12
	local bob = math.sin(t * 1.8)
	card.Position = UDim2.new(0.5, 0, 0.5, bob * 8)
	shadow.Position = UDim2.new(0.5, 0, 0.5, 12 + bob * 4)
	card.Rotation = math.sin(t * 1.1) * 2.5
	shine.Position = UDim2.fromScale(((t * 0.6) % 1.6) - 0.3, 0)
	pawRider.Rotation = math.sin(t * 6) * 10
	rimGrad.Rotation = (t * 60) % 360
	sheen.Position = UDim2.fromScale(((t * 0.35) % 1.8) - 0.4, 0.5)
	for _, b in bokeh do
		b.f.Position = UDim2.fromScale(b.x + math.sin(t * 0.3 + b.phase) * 0.02, b.y + math.cos(t * 0.25 + b.phase) * 0.02)
		b.f.BackgroundTransparency = 0.72 + math.sin(t * 0.9 + b.phase) * 0.12
	end
	for _, c in clouds do
		c.x += c.speed * dt
		if c.x > 1.15 then
			c.x = -0.15
		end
		c.img.Position = UDim2.fromScale(c.x, 1.07)
	end
	-- pati izleri: soldan sağa, sırayla belirip söner (sağ-sol adım)
	local walk = (t * 1.6) % 14
	for i, pr in prints do
		local age = walk - i
		local x = 0.08 + (i - 1) * 0.095
		pr.Position = UDim2.fromScale(x, 0.705 + (if i % 2 == 0 then 0.018 else -0.018))
		pr.Rotation = 90
		pr.ImageTransparency = if age >= 0 and age < 4 then 0.35 + age * 0.16 else 1
	end
	for i, st in twinkles do
		local k = math.max(0, math.sin(t * 2.2 + i * 1.7))
		st.Size = UDim2.fromScale(0.05 + 0.13 * k, 0.05 + 0.13 * k)
		st.Rotation = t * 40 + i * 30
		st.ImageTransparency = 1 - k
	end
	for _, f in floaters do
		f.y -= f.speed * dt
		if f.y < -0.1 then
			f.y = 1.1
			f.x = math.random()
		end
		f.img.Position = UDim2.fromScale(f.x + math.sin(t * 1.3 + f.phase) * f.sway, f.y)
		f.img.Rotation = math.sin(t + f.phase) * 15
	end
	if t > 6 then
		skip.Visible = true
	end
end)

task.spawn(function()
	while not done do
		task.wait(3.5)
		if done then
			break
		end
		TweenService:Create(tip, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
		task.wait(0.25)
		tip.Text = TIPS[math.random(1, #TIPS)]
		TweenService:Create(tip, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	end
end)
skip.Activated:Connect(function()
	done = true
end)

local function finish()
	done = true
	setProgress(1, "Let's play!")
	task.wait(0.35)
	-- kart hafifçe büyüyüp kaybolur, her şey solar
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad)
	TweenService:Create(stage, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.fromScale(0.62, 0.62) }):Play()
	TweenService:Create(bg, info, { BackgroundTransparency = 1 }):Play()
	for _, d in bg:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			TweenService:Create(d, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, info, { ImageTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif d:IsA("Frame") then
			TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		end
	end
	task.wait(0.65)
	anim:Disconnect()
	gui:Destroy()
end

local deadline = started + 25
local function waitUntil(cond: () -> boolean)
	while not done and not cond() and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- 1) oyun
setProgress(0.08, "Waking up the cats...")
waitUntil(function()
	return game:IsLoaded()
end)
setProgress(0.2, "Brewing lattes...")
-- 2) arayüz görselleri, auralar (dokular)
local assets: { string } = { PAW_ART, RAYS, GLOW }
local ok, Icons = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Visual", 10):WaitForChild("UiIcons", 10) :: ModuleScript)
end)
if ok and type(Icons) == "table" then
	for _, id in Icons do
		if type(id) == "string" then
			table.insert(assets, id)
		end
	end
end
local total = #assets
if not done and total > 0 then
	local loaded = 0
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, assets, function()
			loaded += 1
			setProgress(0.2 + 0.5 * loaded / total)
		end)
		loaded = total
	end)
	waitUntil(function()
		return loaded >= total
	end)
end
-- 3) karakter ve çevresi
setProgress(0.75, "Opening the café...")
waitUntil(function()
	local c = player.Character
	return c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil
end)
local character = player.Character
local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
if root and not done then
	pcall(function()
		player:RequestStreamAroundAsync(root.Position, 8)
	end)
end
setProgress(0.95, "Almost there...")
task.wait(0.4)
finish()
