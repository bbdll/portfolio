--!strict
-- Cutscene'ler (kullanıcı 2026-09-27: "Sol's RNG gibi çok sağlam kutu açılış ve nadir kedi gelişi animasyonları",
-- "oyuna cutsceneler de ekle"). Hepsi istemcide, yalnızca o oyuncuya; sunucu durumu değişmez.
--   * rareReveal: Legendary+ (ya da hype 3) kedi. Karanlık yıldızlı sahne, kaide, dönen büyü çemberi; kutu
--     titrerken ışıltılar merkeze akar ve alt yazıda nadirlik çarkı döner (Sol's RNG), patlama, gökten ışık
--     sütunu, kedi aurasıyla belirir, kamera etrafında döner; dev nadirlik yazısı + "1 in N" + kedi adı.
--     Nadirliğe göre ek sahne: Mythic şimşek, Secret karartma ve "???", Divine tüy ve sihirli çan,
--     Celestial galaksi, Unique gökkuşağı + "oyunda tek".
--   * intro: ilk girişte kedi ağacının çevresinde uçuş, Cloud Lounge, oyuncunun kafesine iniş.
--   * tierUp: kafe basamağı atlayınca odanın üstünden süzülen kamera + konfeti + basamak adı.
--   * rebirth: beyaz patlama, ağacın dibinden tepesine yükselen kamera, "REBIRTH".
-- Her cutscene: sinema şeritleri, HUD ve Roblox çekirdek arayüzü gizlenir, kontroller kilitlenir, müzik
-- kısılır; dokununca geçilir (nadir kedide patlamadan sonra).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Economy = require(Shared:WaitForChild("Economy"))
local Strings = require(Shared:WaitForChild("Strings"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Icons = require(script.Parent:WaitForChild("UiIcons"))
local CatRig = require(script.Parent:WaitForChild("CatRig"))
local CatPuppet = require(script.Parent:WaitForChild("CatPuppet"))
local Aura = require(script.Parent:WaitForChild("Aura"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local PropMeshData = require(script.Parent:WaitForChild("PropMeshData"))
local AssetService = game:GetService("AssetService")

local Cutscene = {}

local player = Players.LocalPlayer
local C = UiKit.C
local RANK: { [string]: number } = {}
local ONE_IN: { [string]: number } = {}
for i, t in CatCatalog.TIERS do
	RANK[t.id] = i
	ONE_IN[t.id] = (t :: any).oneIn or 1
end
local LEGENDARY = RANK.Legendary or 5
local STAGE = Vector3.new(-9000, 2600, 0) -- sahne haritadan ve iç mekânlardan uzakta
local RAINBOW = {
	Color3.fromRGB(255, 140, 170),
	Color3.fromRGB(255, 220, 130),
	Color3.fromRGB(160, 235, 180),
	Color3.fromRGB(150, 200, 255),
	Color3.fromRGB(210, 160, 255),
}

-- Yardımcılar ------------------------------------------------------------------------------------------------

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function comma(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function part(props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	return p
end

-- Ekran katmanı (tek sefer) ----------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "Cutscene"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local tap = Instance.new("TextButton")
tap.Name = "Dokun"
tap.Text = ""
tap.AutoButtonColor = false
tap.BackgroundTransparency = 1
tap.Size = UDim2.fromScale(1, 1)
tap.Parent = gui

local bars: { Frame } = {}
for i, anchor in { 0, 1 } do
	local b = Instance.new("Frame")
	b.BorderSizePixel = 0
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.AnchorPoint = Vector2.new(0, anchor)
	b.Position = UDim2.fromScale(0, anchor)
	b.Size = UDim2.new(1, 0, 0, 0)
	b.ZIndex = 5
	b.Parent = gui
	bars[i] = b
end

-- kenarlarda nabız atan vinyet ve merkeze akan hız çizgileri (şeritlerin altında)
local vignette = Instance.new("ImageLabel")
vignette.BackgroundTransparency = 1
vignette.Image = Aura.TEX.vignette
vignette.ImageColor3 = Color3.new(0, 0, 0)
vignette.ImageTransparency = 1
vignette.AnchorPoint = Vector2.new(0.5, 0.5)
vignette.Position = UDim2.fromScale(0.5, 0.5)
vignette.Size = UDim2.fromScale(1.1, 1.1)
vignette.ZIndex = 2
vignette.Parent = gui
local speedLines = Instance.new("ImageLabel")
speedLines.BackgroundTransparency = 1
speedLines.Image = Aura.TEX.speedlines
speedLines.ImageTransparency = 1
speedLines.AnchorPoint = Vector2.new(0.5, 0.5)
speedLines.Position = UDim2.fromScale(0.5, 0.5)
speedLines.Size = UDim2.fromScale(1.6, 1.6)
speedLines.SizeConstraint = Enum.SizeConstraint.RelativeXX
speedLines.ZIndex = 3
speedLines.Parent = gui

local fader = Instance.new("Frame")
fader.BorderSizePixel = 0
fader.BackgroundColor3 = Color3.new(0, 0, 0)
fader.BackgroundTransparency = 1
fader.Size = UDim2.fromScale(1, 1)
fader.ZIndex = 20
fader.Parent = gui

local flash = Instance.new("Frame")
flash.BorderSizePixel = 0
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.Size = UDim2.fromScale(1, 1)
flash.ZIndex = 19
flash.Parent = gui

local function stroked(text: string, size: number, color: Color3, thickness: number): TextLabel
	local t = UiKit.text(gui, text, size, color)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.TextWrapped = false
	local s = Instance.new("UIStroke")
	s.Color = C.plum
	s.Thickness = thickness
	s.Parent = t
	t.ZIndex = 10
	return t
end

-- Başlık bloğu (ekranın alt üçte biri, şeridin üstünde)
local titleText = stroked("", 84, C.white, 6)
titleText.Position = UDim2.new(0.5, 0, 0.68, 0)
titleText.Size = UDim2.new(1, 0, 0, 96)
local titleGrad = Instance.new("UIGradient")
titleGrad.Parent = titleText
local titleScale = Instance.new("UIScale")
titleScale.Parent = titleText
-- arkasında nadirlik renginde kalın parlama, üstünde kayan beyaz parıltı
local titleGlow = stroked("", 84, C.white, 10)
titleGlow.Position = titleText.Position
titleGlow.Size = titleText.Size
titleGlow.TextTransparency = 1
titleGlow.ZIndex = 9
local glowStroke = titleGlow:FindFirstChildOfClass("UIStroke") :: UIStroke
glowStroke.Transparency = 0.62
local glowScale = Instance.new("UIScale")
glowScale.Parent = titleGlow
local titleShine = stroked("", 84, C.white, 0)
titleShine.Position = titleText.Position
titleShine.Size = titleText.Size
titleShine.ZIndex = 11
local shineStroke = titleShine:FindFirstChildOfClass("UIStroke") :: UIStroke
shineStroke.Enabled = false
local shineGrad = Instance.new("UIGradient")
shineGrad.Rotation = 20
shineGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.42, 1),
	NumberSequenceKeypoint.new(0.5, 0.15),
	NumberSequenceKeypoint.new(0.58, 1),
	NumberSequenceKeypoint.new(1, 1),
})
shineGrad.Parent = titleShine
local shineScale = Instance.new("UIScale")
shineScale.Parent = titleShine
local chanceText = stroked("", 30, C.white, 3)
chanceText.Position = UDim2.new(0.5, 0, 0.68, 62)
chanceText.Size = UDim2.new(1, 0, 0, 36)
local nameText = stroked("", 38, C.white, 3.5)
nameText.Position = UDim2.new(0.5, 0, 0.68, 104)
nameText.Size = UDim2.new(1, 0, 0, 44)
local tagText = stroked("", 22, C.butter, 2.5)
tagText.Position = UDim2.new(0.5, 0, 0.68, 142)
tagText.Size = UDim2.new(1, 0, 0, 28)
local topText = stroked("", 30, C.white, 3)
topText.Position = UDim2.new(0.5, 0, 0.18, 0)
topText.Size = UDim2.new(1, 0, 0, 40)
local hintText = stroked("Tap to continue", 18, C.white, 2)
hintText.Position = UDim2.new(0.5, 0, 0.94, 0)
hintText.Size = UDim2.new(1, 0, 0, 22)
local reelText = stroked("", 56, C.white, 5) -- nadirlik çarkı
reelText.Position = UDim2.new(0.5, 0, 0.74, 0)
reelText.Size = UDim2.new(1, 0, 0, 64)
local reelScale = Instance.new("UIScale")
reelScale.Parent = reelText

local screenScale = Instance.new("UIScale")
screenScale.Parent = gui
local function fitScreen()
	local cam = Workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		screenScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.5, 1.4)
	end
end

local cardBand: Frame -- aşağıda kurulur (Genshin kartı)
local starsRow: Frame

local function clearText()
	for _, t in { titleText, titleGlow, titleShine, chanceText, nameText, tagText, topText, hintText, reelText } do
		t.Text = ""
		t.Visible = false
	end
	titleGrad.Enabled = false
	vignette.ImageTransparency = 1
	speedLines.ImageTransparency = 1
	if cardBand and starsRow then
		cardBand.Visible = false
		starsRow.Visible = false
		for _, c in starsRow:GetChildren() do
			if c:IsA("ImageLabel") then
				c:Destroy()
			end
		end
	end
end

-- Genshin tarzı kart: sağ yarıda eğik renkli bant, yıldız sırası; kedi solda (3B, kamera kadrajı kaydırır).
cardBand = Instance.new("Frame")
cardBand.BorderSizePixel = 0
cardBand.AnchorPoint = Vector2.new(0.5, 0.5)
cardBand.Position = UDim2.new(0.72, 0, 0.5, 20)
cardBand.Size = UDim2.new(0.66, 0, 0, 250)
cardBand.Rotation = -6
cardBand.ZIndex = 7
cardBand.Visible = false
cardBand.Parent = gui
local bandGrad = Instance.new("UIGradient")
bandGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.18, 0.25),
	NumberSequenceKeypoint.new(0.85, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
bandGrad.Parent = cardBand
local bandEdge = Instance.new("Frame")
bandEdge.BorderSizePixel = 0
bandEdge.BackgroundColor3 = C.white
bandEdge.AnchorPoint = Vector2.new(0, 1)
bandEdge.Position = UDim2.fromScale(0, 1)
bandEdge.Size = UDim2.new(1, 0, 0, 4)
bandEdge.ZIndex = 7
bandEdge.Parent = cardBand
local edgeGrad = bandGrad:Clone()
edgeGrad.Parent = bandEdge
starsRow = Instance.new("Frame")
starsRow.BackgroundTransparency = 1
starsRow.AnchorPoint = Vector2.new(0.5, 0.5)
starsRow.Size = UDim2.new(0.5, 0, 0, 44)
starsRow.ZIndex = 10
starsRow.Visible = false
starsRow.Parent = gui
local starsList = Instance.new("UIListLayout")
starsList.FillDirection = Enum.FillDirection.Horizontal
starsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
starsList.VerticalAlignment = Enum.VerticalAlignment.Center
starsList.Padding = UDim.new(0, 6)
starsList.Parent = starsRow

-- Yazı düzeni: "card" sağ yarı (nadir kedi), "bottom" alt orta (basamak, rebirth)
local LAYOUT = {
	{ label = titleText, dy = 0, h = 96 },
	{ label = titleGlow, dy = 0, h = 96 },
	{ label = titleShine, dy = 0, h = 96 },
	{ label = chanceText, dy = 62, h = 36 },
	{ label = nameText, dy = 104, h = 44 },
	{ label = tagText, dy = 142, h = 28 },
}
local function layout(card: boolean)
	local x = if card then 0.72 else 0.5
	local y = if card then 0.44 else 0.68
	local w = if card then 0.54 else 1
	for _, l in LAYOUT do
		l.label.Position = UDim2.new(x, 0, y, l.dy)
		l.label.Size = UDim2.new(w, 0, 0, l.h)
	end
	starsRow.Position = UDim2.new(x, 0, y, -74)
	cardBand.Visible = false
	starsRow.Visible = false
end

-- Başlığı parlama ve parıltı katmanlarıyla gösterir (çarpma animasyonu).
local function showTitle(text: string, color: Color3)
	for _, t in { titleText, titleGlow, titleShine } do
		t.Text = text
		t.Visible = true
	end
	glowStroke.Color = color
	titleScale.Scale = 2.6
	glowScale.Scale = 3.2
	shineScale.Scale = 2.6
	tween(titleScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(shineScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(glowScale, 0.6, { Scale = 1.04 }, Enum.EasingStyle.Back)
	-- harf harf yazılır (her harfte tık)
	task.spawn(function()
		local n = utf8.len(text) or #text
		for i = 0, n do
			for _, t in { titleText, titleGlow, titleShine } do
				t.MaxVisibleGraphemes = i
			end
			if i > 0 then
				Sfx.playPitch("click", 1.5 + i * 0.05, 0.2)
			end
			task.wait(0.035)
		end
		for _, t in { titleText, titleGlow, titleShine } do
			t.MaxVisibleGraphemes = -1
		end
	end)
end

local function setGradient(tier: string?, color: Color3)
	if tier == "Unique" or tier == "Mythic" then
		local keys = {}
		for i, c in RAINBOW do
			keys[i] = ColorSequenceKeypoint.new((i - 1) / (#RAINBOW - 1), c)
		end
		titleGrad.Color = ColorSequence.new(keys)
	else
		titleGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color:Lerp(C.white, 0.55)),
			ColorSequenceKeypoint.new(0.5, color),
			ColorSequenceKeypoint.new(1, color:Lerp(C.white, 0.35)),
		})
	end
	titleGrad.Enabled = true
end

-- Oturum: kamera, HUD, kontroller, müzik -------------------------------------------------------------------

local playing = false
local skipRequested = false
tap.Activated:Connect(function()
	skipRequested = true
end)

type Saved = { cameraType: Enum.CameraType, cframe: CFrame, fov: number, guis: { ScreenGui }, core: { Enum.CoreGuiType } }
local saved: Saved? = nil
local cameraFn: ((number) -> ())? = nil
local shake = 0

local savedAnchor: boolean? = nil
local function controls(enable: boolean)
	local scripts = player:FindFirstChild("PlayerScripts")
	local moduleScript = scripts and scripts:FindFirstChild("PlayerModule")
	if moduleScript and moduleScript:IsA("ModuleScript") then
		pcall(function()
			local c = (require(moduleScript) :: any):GetControls()
			if enable then
				c:Enable()
			else
				c:Disable()
			end
		end)
		return
	end
	-- PlayerModule yoksa: karakter yerinde sabitlenir
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		if enable then
			if savedAnchor ~= nil then
				root.Anchored = savedAnchor
			end
			savedAnchor = nil
		else
			savedAnchor = root.Anchored
			root.Anchored = true
		end
	end
end

local function begin()
	fitScreen()
	local cam = Workspace.CurrentCamera
	local guis = {}
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
			g.Enabled = false
			table.insert(guis, g)
		end
	end
	local core = {}
	for _, t in { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
		local ok, on = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, t)
		if ok and on then
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
			table.insert(core, t)
		end
	end
	saved = { cameraType = cam.CameraType, cframe = cam.CFrame, fov = cam.FieldOfView, guis = guis, core = core }
	controls(false)
	Sfx.duck(true)
	clearText()
	gui.Enabled = true
	for _, b in bars do
		tween(b, 0.5, { Size = UDim2.new(1, 0, 0.1, 0) })
	end
	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("KKCutscene", Enum.RenderPriority.Camera.Value + 5, function(dt)
		local fn = cameraFn
		if fn then
			fn(dt)
		end
		if shake > 0.02 then
			local c = Workspace.CurrentCamera
			c.CFrame *= CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
			shake *= math.exp(-dt * 6)
		end
	end)
end

local cleanup: (() -> ())? = nil -- karanlıkta çalışacak temizlik (sahne, kedi)

local function restore()
	RunService:UnbindFromRenderStep("KKCutscene")
	cameraFn = nil
	shake = 0
	local s = saved
	local cam = Workspace.CurrentCamera
	if s then
		cam.CameraType = s.cameraType
		cam.FieldOfView = s.fov
		if s.cameraType == Enum.CameraType.Scriptable then
			cam.CFrame = s.cframe
		end
		for _, g in s.guis do
			if g.Parent then
				g.Enabled = true
			end
		end
		for _, t in s.core do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, true)
		end
	end
	saved = nil
	controls(true)
	Sfx.duck(false)
	for _, b in bars do
		b.Size = UDim2.new(1, 0, 0, 0)
	end
	clearText()
end

-- Karartarak sahne değiştir: fn karanlıkta çalışır.
local function cut(fn: () -> (), color: Color3?, t: number?)
	fader.BackgroundColor3 = color or Color3.new(0, 0, 0)
	tween(fader, t or 0.25, { BackgroundTransparency = 0 }).Completed:Wait()
	fn()
	tween(fader, (t or 0.25) * 1.3, { BackgroundTransparency = 1 })
end

local function whiteFlash(strength: number, t: number)
	flash.BackgroundTransparency = 1 - strength
	tween(flash, t, { BackgroundTransparency = 1 })
end

-- Beklerken iptal edilebilir: dokunulursa true.
local function waitSkippable(seconds: number): boolean
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		if skipRequested then
			skipRequested = false
			return true
		end
		task.wait()
	end
	return false
end

-- Blender sahne eşyası (Import 3D MeshId'si varsa): şablon bir kez yüklenir, klonlanır. İçe aktarıcının
-- mesh'e uyguladığı Y dönüşü geri alınır (PROP_ROT).
local PROP_ROT = CFrame.Angles(0, -math.rad(PropMeshData.importRotationY), 0)
local propCache: { [string]: MeshPart } = {}
local function prop(name: string): (MeshPart?, Vector3)
	local info = PropMeshData.meshes[name]
	if not info or info.id == "" then
		return nil, Vector3.zero
	end
	local t = propCache[name]
	if not t then
		local ok, p = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(info.id), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		if not ok or not p then
			return nil, Vector3.zero
		end
		propCache[name] = p
		t = p
	end
	local c = (t :: MeshPart):Clone()
	c.Anchored = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.Size = info.size
	return c, info.center
end

-- Sahne (tek sefer kurulur, kullanılmazken dünyadan çıkarılır) ------------------------------------------------

type Stage = {
	folder: Folder,
	walls: { BasePart },
	wallTex: { Texture },
	floorCircle: BasePart,
	floorDecal: Decal,
	padCircle: BasePart,
	padDecal: Decal,
	rim: BasePart,
	light: PointLight,
	spot: SpotLight,
	boxAnchor: BasePart,
	boxGui: BillboardGui,
	boxImage: ImageLabel,
	boxGlow: ImageLabel,
	converge: ParticleEmitter,
	backAnchor: BasePart,
	backGui: BillboardGui,
	rays: ImageLabel,
	swirl: ImageLabel,
	sky: Attachment,
	padTop: Attachment,
	pillar: Beam,
	lightning: ParticleEmitter,
	embers: ParticleEmitter,
	risingRings: ParticleEmitter,
	floorShock: ParticleEmitter,
	starRain: ParticleEmitter,
	meteors: ParticleEmitter,
	fireworks: { ParticleEmitter },
	godRays: { { beam: Beam, tip: Attachment } },
	gems: BasePart?,
	box3d: { { part: BasePart, rel: CFrame, lid: boolean, name: string } }?,
	star: BasePart,
	starTrail: Trail,
	starSparks: ParticleEmitter,
	starLight: PointLight,
	crackDecal: Decal,
	dust: ParticleEmitter,
	powerShell: BasePart,
	bolts: ParticleEmitter,
	arcs: { { beam: Beam, a0: Attachment, a1: Attachment } },
}
local stage: Stage? = nil
local PAD_TOP = STAGE + Vector3.new(0, 1.9, 0)

local function buildStage(): Stage
	local folder = Instance.new("Folder")
	folder.Name = "CutsceneSahnesi"
	-- kubbe yok: gökyüzü cutscene boyunca yıldızlı geceye döner (nightSky), platform uzayda süzülür
	local walls, wallTex = {}, {}
	-- zemin diski ve kaide
	local floor = part({
		Name = "Zemin",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 64, 64),
		CFrame = CFrame.new(STAGE) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(28, 22, 44),
	})
	floor.Parent = folder
	local pad = part({
		Name = "Kaide",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6, 9, 9),
		CFrame = CFrame.new(STAGE + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(52, 42, 78), -- koyu kaide: kedi ve parlayan bant öne çıkar
		CastShadow = true,
	})
	pad.Parent = folder
	-- kaidenin yanında parlayan bant (üstü beyaz kalır, büyü çemberi görünsün)
	local rim = part({
		Name = "KaideHalka",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 9.25, 9.25),
		CFrame = CFrame.new(STAGE + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Color = C.butter,
	})
	rim.Parent = folder
	-- Blender kaidesi (Import 3D ile yüklendiyse): koyu taş, altın kornişler, nadirlik renginde parlayan kristaller
	local gems: BasePart? = nil
	do
		local model = Instance.new("Model")
		model.Name = "KaideBlender"
		for _, spec in {
			{ "Kaide_Tas", Color3.fromRGB(52, 42, 78), Enum.Material.SmoothPlastic },
			{ "Kaide_Altin", Color3.fromRGB(255, 204, 96), Enum.Material.Metal },
			{ "Kaide_Mucevher", C.butter, Enum.Material.Neon },
		} do
			local p, center = prop(spec[1] :: string)
			if p then
				p.Color = spec[2] :: Color3
				p.Material = spec[3] :: Enum.Material
				p.CastShadow = spec[1] == "Kaide_Tas"
				p.CFrame = CFrame.new(STAGE + center) * PROP_ROT
				p.Parent = model
			end
		end
		if #model:GetChildren() == 3 then
			pad.Transparency = 1
			rim.Transparency = 1
			model.Parent = folder
			gems = model:FindFirstChild("Kaide_Mucevher") :: BasePart
		else
			model:Destroy()
		end
	end
	local function circle(name: string, size: number, y: number): (BasePart, Decal)
		local p = part({ Name = name, Size = Vector3.new(size, 0.05, size), CFrame = CFrame.new(STAGE + Vector3.new(0, y, 0)), Transparency = 1 })
		local d = Instance.new("Decal")
		d.Texture = Aura.TEX.circle
		d.Face = Enum.NormalId.Top
		d.Parent = p
		p.Parent = folder
		return p, d
	end
	local floorCircle, floorDecal = circle("ZeminCemberi", 30, 0.34)
	local padCircle, padDecal = circle("KaideCemberi", 8.4, 1.93)
	-- ışıklar
	local lamp = part({ Name = "Lamba", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(STAGE + Vector3.new(0, 28, 0)), Transparency = 1 })
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 36
	spot.Range = 40
	spot.Brightness = 2
	spot.Color = Color3.fromRGB(255, 248, 236)
	spot.Parent = lamp
	lamp.Parent = folder
	local glow = part({ Name = "Parlama", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 3, 0)), Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = glow
	glow.Parent = folder
	-- kutu (kameraya bakan resim) ve merkeze akan ışıltılar
	local boxAnchor = part({ Name = "Kutu", Size = Vector3.new(16, 16, 16), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 3.6, 0)), Transparency = 1 })
	boxAnchor.Parent = folder
	local boxGui = Instance.new("BillboardGui")
	boxGui.Size = UDim2.fromScale(7, 7)
	boxGui.LightInfluence = 0
	boxGui.Adornee = boxAnchor
	boxGui.Parent = boxAnchor
	local boxGlow = Instance.new("ImageLabel")
	boxGlow.BackgroundTransparency = 1
	boxGlow.Image = Aura.TEX.glow
	boxGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	boxGlow.Position = UDim2.fromScale(0.5, 0.5)
	boxGlow.Size = UDim2.fromScale(2.2, 2.2)
	boxGlow.ImageTransparency = 0.4
	boxGlow.Parent = boxGui
	local boxImage = Instance.new("ImageLabel")
	boxImage.BackgroundTransparency = 1
	boxImage.AnchorPoint = Vector2.new(0.5, 0.5)
	boxImage.Position = UDim2.fromScale(0.5, 0.5)
	boxImage.Size = UDim2.fromScale(1, 1)
	boxImage.Parent = boxGui
	boxGui.ClipsDescendants = false
	local converge = Instance.new("ParticleEmitter")
	converge.Name = "Toplanma"
	converge.Texture = Aura.TEX.sparkle
	converge.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	converge.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	converge.Shape = Enum.ParticleEmitterShape.Sphere
	converge.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	converge.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	converge.Speed = NumberRange.new(10, 13)
	converge.Lifetime = NumberRange.new(0.6, 0.7)
	converge.Size = NumberSequence.new(0.9, 0.4)
	converge.LightEmission = 1
	converge.LightInfluence = 0
	converge.Rate = 0
	converge.Parent = boxAnchor
	-- arka fon: kameranın karşı tarafında dönen ışınlar ve galaksi (her kare kameradan uzağa itilir)
	local backAnchor = part({ Name = "Fon", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 4, 0)), Transparency = 1 })
	backAnchor.Parent = folder
	local backGui = Instance.new("BillboardGui")
	backGui.Size = UDim2.fromScale(46, 46)
	backGui.LightInfluence = 0
	backGui.Adornee = backAnchor
	backGui.Parent = backAnchor
	local swirl = Instance.new("ImageLabel")
	swirl.BackgroundTransparency = 1
	swirl.Image = Aura.TEX.swirl
	swirl.AnchorPoint = Vector2.new(0.5, 0.5)
	swirl.Position = UDim2.fromScale(0.5, 0.5)
	swirl.Size = UDim2.fromScale(1.2, 1.2)
	swirl.ImageTransparency = 1
	swirl.Parent = backGui
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = Aura.TEX.rays
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(1, 1)
	rays.ImageTransparency = 1
	rays.Parent = backGui
	-- gökten inen ışık sütunu
	local skyPart = part({ Name = "Gok", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 70, 0)), Transparency = 1 })
	skyPart.Parent = folder
	local sky = Instance.new("Attachment")
	sky.Parent = skyPart
	local padTop = Instance.new("Attachment")
	padTop.Parent = glow
	padTop.WorldPosition = PAD_TOP
	local pillar = Instance.new("Beam")
	pillar.Attachment0 = padTop
	pillar.Attachment1 = sky
	pillar.Texture = Aura.TEX.pillar
	pillar.TextureMode = Enum.TextureMode.Stretch
	pillar.TextureSpeed = 0.8
	pillar.FaceCamera = true
	pillar.Width0 = 9
	pillar.Width1 = 5
	pillar.LightEmission = 1
	pillar.LightInfluence = 0
	pillar.Segments = 1
	pillar.Enabled = false
	pillar.Parent = glow
	local lightning = Instance.new("ParticleEmitter")
	lightning.Texture = Aura.TEX.lightning
	lightning.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	lightning.FlipbookMode = Enum.ParticleFlipbookMode.Random
	lightning.Size = NumberSequence.new(9)
	lightning.Lifetime = NumberRange.new(0.1, 0.16)
	lightning.Speed = NumberRange.new(0)
	lightning.LightEmission = 1
	lightning.LightInfluence = 0
	lightning.Rate = 0
	lightning.Shape = Enum.ParticleEmitterShape.Box
	lightning.Parent = boxAnchor
	-- közler: sahne tabanından yavaşça yükselen ışık noktaları
	local emberPart = part({ Name = "Kor", Size = Vector3.new(56, 1, 56), CFrame = CFrame.new(STAGE + Vector3.new(0, 0.6, 0)), Transparency = 1 })
	emberPart.Parent = folder
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = Aura.TEX.glow
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Speed = NumberRange.new(1.5, 3.5)
	embers.SpreadAngle = Vector2.new(12, 12)
	embers.Lifetime = NumberRange.new(3, 5)
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(1, 0) })
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Rate = 0
	embers.Parent = emberPart
	-- kutunun çevresinde yükselen enerji halkaları
	local ringAt = Instance.new("Attachment")
	ringAt.Parent = glow
	ringAt.WorldPosition = PAD_TOP + Vector3.new(0, 0.2, 0)
	local risingRings = Instance.new("ParticleEmitter")
	risingRings.Texture = Aura.TEX.ring
	risingRings.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	risingRings.EmissionDirection = Enum.NormalId.Top
	risingRings.SpreadAngle = Vector2.new(0, 0)
	risingRings.Speed = NumberRange.new(4.5)
	risingRings.Size = NumberSequence.new(4.5, 2.5)
	risingRings.Transparency = NumberSequence.new(0.2, 1)
	risingRings.Lifetime = NumberRange.new(1.3)
	risingRings.LightEmission = 1
	risingRings.LightInfluence = 0
	risingRings.Rate = 0
	risingRings.Parent = ringAt
	-- yerde yayılan şok dalgası
	local floorShock = risingRings:Clone()
	floorShock.Speed = NumberRange.new(0.001)
	floorShock.Size = NumberSequence.new(2, 46)
	floorShock.Transparency = NumberSequence.new(0, 1)
	floorShock.Lifetime = NumberRange.new(1.1)
	floorShock.Parent = ringAt
	-- yukarıdan yağan yıldızlar
	local rainPart = part({ Name = "YildizYagmuru", Size = Vector3.new(34, 1, 34), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 24, 0)), Transparency = 1 })
	rainPart.Parent = folder
	local starRain = Instance.new("ParticleEmitter")
	starRain.Texture = Aura.TEX.sparkle
	starRain.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	starRain.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	starRain.FlipbookFramerate = NumberRange.new(10, 16)
	starRain.EmissionDirection = Enum.NormalId.Bottom
	starRain.Speed = NumberRange.new(5, 9)
	starRain.Lifetime = NumberRange.new(2.5, 3.5)
	starRain.Size = NumberSequence.new(0.9, 0.5)
	starRain.LightEmission = 1
	starRain.LightInfluence = 0
	starRain.Rate = 0
	starRain.Parent = rainPart
	-- meteorlar (Celestial): çapraz düşen uzun ışık izleri
	local meteorPart = part({ Name = "Meteor", Size = Vector3.new(60, 1, 20), CFrame = CFrame.new(PAD_TOP + Vector3.new(-10, 55, 0)) * CFrame.Angles(0, 0, math.rad(-35)), Transparency = 1 })
	meteorPart.Parent = folder
	local meteors = Instance.new("ParticleEmitter")
	meteors.Texture = Aura.TEX.glow
	meteors.Orientation = Enum.ParticleOrientation.VelocityParallel
	meteors.Squash = NumberSequence.new(4)
	meteors.EmissionDirection = Enum.NormalId.Bottom
	meteors.Speed = NumberRange.new(55, 75)
	meteors.Lifetime = NumberRange.new(1, 1.4)
	meteors.Size = NumberSequence.new(1.4, 0.4)
	meteors.LightEmission = 1
	meteors.LightInfluence = 0
	meteors.Rate = 0
	meteors.Parent = meteorPart
	-- havai fişek noktaları (kubbenin üst kısmı)
	local fireworks = {}
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local fp = part({ Name = "HavaiFisek", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(PAD_TOP + Vector3.new(math.cos(a) * 26, 22 + (i % 2) * 8, math.sin(a) * 26)), Transparency = 1 })
		fp.Parent = folder
		local fw = Instance.new("ParticleEmitter")
		fw.Texture = Aura.TEX.sparkle
		fw.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		fw.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		fw.Speed = NumberRange.new(14, 20)
		fw.Drag = 2.2
		fw.Acceleration = Vector3.new(0, -5, 0)
		fw.SpreadAngle = Vector2.new(180, 180)
		fw.Lifetime = NumberRange.new(1.1, 1.7)
		fw.Size = NumberSequence.new(1.3, 0.5)
		fw.LightEmission = 1
		fw.LightInfluence = 0
		fw.Rate = 0
		fw.Parent = fp
		table.insert(fireworks, fw)
	end
	-- kaideden dışa ve yukarı açılan, dönen ışık huzmeleri
	local godRays: { { beam: Beam, tip: Attachment } } = {}
	for i = 1, 6 do
		local tipPart = part({ Name = "HuzmeUcu", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(PAD_TOP), Transparency = 1 })
		tipPart.Parent = folder
		local tip = Instance.new("Attachment")
		tip.Parent = tipPart
		local b = Instance.new("Beam")
		b.Attachment0 = padTop
		b.Attachment1 = tip
		b.Texture = Aura.TEX.pillar
		b.TextureMode = Enum.TextureMode.Stretch
		b.FaceCamera = true
		b.Width0 = 0.8
		b.Width1 = 9
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(0.7)
		b.Segments = 1
		b.Enabled = false
		b.Parent = tipPart
		godRays[i] = { beam = b, tip = tip }
	end
	-- 1. perde (Genshin dileği): gökten kayan yıldız, uzun kuyruk
	local star = part({ Name = "KayanYildiz", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), CFrame = CFrame.new(STAGE + Vector3.new(0, 80, 0)), Material = Enum.Material.Neon, Transparency = 1 })
	star.Parent = folder
	local ta0 = Instance.new("Attachment")
	ta0.Position = Vector3.new(0, 0.65, 0)
	ta0.Parent = star
	local ta1 = Instance.new("Attachment")
	ta1.Position = Vector3.new(0, -0.65, 0)
	ta1.Parent = star
	local starTrail = Instance.new("Trail")
	starTrail.Attachment0 = ta0
	starTrail.Attachment1 = ta1
	starTrail.FaceCamera = true
	starTrail.Lifetime = 0.55
	starTrail.WidthScale = NumberSequence.new(1, 0)
	starTrail.Transparency = NumberSequence.new(0, 1)
	starTrail.LightEmission = 1
	starTrail.LightInfluence = 0
	starTrail.Enabled = false
	starTrail.Parent = star
	local starSparks = Instance.new("ParticleEmitter")
	starSparks.Texture = Aura.TEX.sparkle
	starSparks.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	starSparks.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	starSparks.Speed = NumberRange.new(0.5, 2)
	starSparks.SpreadAngle = Vector2.new(180, 180)
	starSparks.Lifetime = NumberRange.new(0.5, 0.8)
	starSparks.Size = NumberSequence.new(1, 0.3)
	starSparks.LightEmission = 1
	starSparks.LightInfluence = 0
	starSparks.Rate = 0
	starSparks.Parent = star
	local starLight = Instance.new("PointLight")
	starLight.Range = 24
	starLight.Brightness = 2
	starLight.Shadows = false
	starLight.Enabled = false
	starLight.Parent = star
	-- 3. perde (güçlenme): zeminde çatlaklar, savrulan toz, gövdeyi saran enerji arkları, şimşek kabuğu
	local crackPart = part({ Name = "Catlak", Size = Vector3.new(24, 0.05, 24), CFrame = CFrame.new(STAGE + Vector3.new(0, 0.38, 0)), Transparency = 1 })
	local crackDecal = Instance.new("Decal")
	crackDecal.Texture = Aura.TEX.cracks
	crackDecal.Face = Enum.NormalId.Top
	crackDecal.Transparency = 1
	crackDecal.Parent = crackPart
	crackPart.Parent = folder
	local dustPart = part({ Name = "Toz", Size = Vector3.new(5, 0.2, 5), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 0.2, 0)), Transparency = 1 })
	dustPart.Parent = folder
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = Aura.TEX.glow
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(85, 85)
	dust.Speed = NumberRange.new(10, 18)
	dust.Drag = 2.5
	dust.Acceleration = Vector3.new(0, -3, 0)
	dust.Lifetime = NumberRange.new(0.7, 1.1)
	dust.Size = NumberSequence.new(0.8, 2.4)
	dust.Transparency = NumberSequence.new(0.55, 1)
	dust.LightEmission = 0.4
	dust.LightInfluence = 0
	dust.Rate = 0
	dust.Parent = dustPart
	local powerShell = part({ Name = "GucKabugu", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 2, 0)), Transparency = 1 })
	powerShell.Parent = folder
	local bolts = Instance.new("ParticleEmitter")
	bolts.Texture = Aura.TEX.lightning
	bolts.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	bolts.FlipbookMode = Enum.ParticleFlipbookMode.Random
	bolts.Shape = Enum.ParticleEmitterShape.Sphere
	bolts.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	bolts.Speed = NumberRange.new(0)
	bolts.Lifetime = NumberRange.new(0.06, 0.12)
	bolts.Size = NumberSequence.new(2.6)
	bolts.Rotation = NumberRange.new(0, 360)
	bolts.LightEmission = 1
	bolts.LightInfluence = 0
	bolts.Rate = 0
	bolts.Parent = powerShell
	local arcs: { { beam: Beam, a0: Attachment, a1: Attachment } } = {}
	for i = 1, 7 do
		local a0 = Instance.new("Attachment")
		a0.Parent = powerShell
		local a1 = Instance.new("Attachment")
		a1.Parent = powerShell
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Texture = Aura.TEX.energy
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 1.4
		b.TextureSpeed = 5 + i
		b.FaceCamera = true
		b.Width0 = 0.3
		b.Width1 = 0.3
		b.Segments = 12
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Enabled = false
		b.Parent = powerShell
		arcs[i] = { beam = b, a0 = a0, a1 = a1 }
	end
	-- 3B kutu (Blender, Import 3D): kapağı ayrı; patlamada fırlar
	local box3d: { { part: BasePart, rel: CFrame, lid: boolean, name: string } }? = nil
	do
		local list = {}
		local S = 1.35
		for _, name in { "Kutu_Govde", "Kutu_Kapak", "Kutu_Kurdele", "Kutu_KapakKurdele", "Kutu_Goz", "Kutu_Parlak", "Kutu_Allik", "Kutu_Burun" } do
			local p, center = prop(name)
			if p then
				p.Size *= S
				p.Material = Enum.Material.SmoothPlastic
				p.Transparency = 1
				p.Parent = folder
				table.insert(list, { part = p, rel = CFrame.new(center * S) * PROP_ROT, lid = name == "Kutu_Kapak" or name == "Kutu_KapakKurdele", name = name })
			end
		end
		if #list == 8 then
			box3d = list
		else
			for _, e in list do
				e.part:Destroy()
			end
		end
	end
	return {
		gems = gems,
		box3d = box3d,
		star = star,
		starTrail = starTrail,
		starSparks = starSparks,
		starLight = starLight,
		crackDecal = crackDecal,
		dust = dust,
		powerShell = powerShell,
		bolts = bolts,
		arcs = arcs,
		embers = embers,
		risingRings = risingRings,
		floorShock = floorShock,
		starRain = starRain,
		meteors = meteors,
		fireworks = fireworks,
		godRays = godRays,
		folder = folder,
		walls = walls,
		wallTex = wallTex,
		floorCircle = floorCircle,
		floorDecal = floorDecal,
		padCircle = padCircle,
		padDecal = padDecal,
		rim = rim,
		light = light,
		spot = spot,
		boxAnchor = boxAnchor,
		boxGui = boxGui,
		boxImage = boxImage,
		boxGlow = boxGlow,
		converge = converge,
		backAnchor = backAnchor,
		backGui = backGui,
		rays = rays,
		swirl = swirl,
		sky = sky,
		padTop = padTop,
		pillar = pillar,
		lightning = lightning,
	}
end

local function getStage(): Stage
	local st = stage or buildStage()
	stage = st
	st.folder.Parent = Workspace
	return st
end

-- Nadir kedi --------------------------------------------------------------------------------------------------

export type Entry = { [string]: any }

-- Bu açılış cutscene ister mi? (Legendary ve üstü ya da Şanslı Pati / hype 3)
function Cutscene.wants(e: Entry): boolean
	local rank = RANK[e.tier] or 1
	return rank >= LEGENDARY or (tonumber(e.hype) or 0) >= 3
end

local function reelColor(id: string): Color3
	return UiKit.TIER[id] or C.white
end

-- Yalnızca bu istemcide: gökyüzü yıldızlı gece, sis ve atmosfer kapalı; dönen fonksiyon eski hâline getirir.
local function nightSky(tint: Color3): () -> ()
	local saved = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation,
	}
	local hidden = {}
	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") or c:IsA("Atmosphere") or c:IsA("SunRaysEffect") or c:IsA("Clouds") then
			table.insert(hidden, c)
			c.Parent = nil
		end
	end
	local sky = Instance.new("Sky")
	for _, face in { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" } do
		(sky :: any)[face] = Aura.TEX.nightsky
	end
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = Lighting
	-- gündüz saati + güneş kapalı: gökyüzü kutusu tam parlaklıkta görünür, sahneyi yalnız bizim ışıklar aydınlatır
	Lighting.ClockTime = 12
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(70, 62, 96):Lerp(tint, 0.15)
	Lighting.OutdoorAmbient = Color3.fromRGB(40, 34, 62)
	Lighting.ExposureCompensation = 0
	return function()
		sky:Destroy()
		for _, c in hidden do
			c.Parent = Lighting
		end
		for k, v in saved do
			(Lighting :: any)[k] = v
		end
	end
end

-- 3B kutunun renkleri (gövde, kapak, kurdele) kutu türüne göre
local BOX_COLORS: { [string]: { Color3 } } = {
	basic = { Color3.fromRGB(232, 184, 136), Color3.fromRGB(205, 150, 105), Color3.fromRGB(255, 240, 210) },
	cozy = { Color3.fromRGB(255, 196, 210), Color3.fromRGB(255, 160, 186), Color3.fromRGB(255, 255, 255) },
	fancy = { Color3.fromRGB(216, 198, 246), Color3.fromRGB(190, 166, 236), Color3.fromRGB(255, 215, 120) },
	royal = { Color3.fromRGB(255, 248, 236), Color3.fromRGB(255, 208, 110), Color3.fromRGB(255, 120, 160) },
	cosmic = { Color3.fromRGB(110, 92, 196), Color3.fromRGB(78, 62, 150), Color3.fromRGB(255, 215, 120) },
	wish = { Color3.fromRGB(255, 232, 160), Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 255, 255) },
}
local FACE_COLORS: { [string]: Color3 } = {
	Kutu_Goz = Color3.fromRGB(40, 30, 40),
	Kutu_Parlak = Color3.fromRGB(255, 255, 255),
	Kutu_Allik = Color3.fromRGB(255, 150, 170),
	Kutu_Burun = Color3.fromRGB(255, 130, 160),
}

local function playRare(e: Entry)
	local tier = tostring(e.tier)
	local rank = math.max(RANK[tier] or 1, LEGENDARY)
	local color = UiKit.TIER[tier] or C.butter
	local rainbow = tier == "Unique"
	local k = rank - LEGENDARY -- 0 Legendary … 5 Unique
	local charge = 1.5 + k * 0.3
	local hold = tonumber(e.debugHold) or (4.2 + k * 0.5) -- debugHold: yalnızca Studio testi (sunucu göndermez)
	local st = getStage()
	-- nadirliğe göre sahne rengi
	st.rim.Color = color
	st.light.Color = color
	st.floorDecal.Color3 = color
	st.padDecal.Color3 = color:Lerp(C.white, 0.4)
	st.floorDecal.Transparency = 0.75
	st.padDecal.Transparency = 0.6
	st.boxGlow.ImageColor3 = color
	st.converge.Color = if rainbow then Aura.RAINBOW else ColorSequence.new(color)
	st.rays.ImageColor3 = color
	st.rays.ImageTransparency = 1
	st.swirl.ImageColor3 = color:Lerp(Color3.fromRGB(120, 130, 255), 0.4)
	st.swirl.ImageTransparency = 1
	st.pillar.Color = if rainbow then Aura.RAINBOW else ColorSequence.new(color:Lerp(C.white, 0.35))
	st.pillar.Transparency = NumberSequence.new(1)
	st.pillar.Enabled = false
	st.lightning.Color = ColorSequence.new(if tier == "Secret" then Color3.fromRGB(255, 70, 110) else color)
	for _, tx in st.wallTex do
		tx.Color3 = if tier == "Celestial" then Color3.fromRGB(200, 230, 255) else color:Lerp(C.white, 0.6)
		tx.Transparency = if tier == "Celestial" or tier == "Unique" then 0 else 0.35
	end
	local seqColor = if rainbow then Aura.RAINBOW else ColorSequence.new(color)
	st.embers.Color = seqColor
	st.risingRings.Color = seqColor
	st.floorShock.Color = seqColor
	st.starRain.Color = if rainbow then Aura.RAINBOW else ColorSequence.new(color:Lerp(C.white, 0.5), color)
	st.meteors.Color = ColorSequence.new(color:Lerp(C.white, 0.6))
	for i, fw in st.fireworks do
		fw.Color = if rainbow then ColorSequence.new(RAINBOW[(i - 1) % #RAINBOW + 1]) else ColorSequence.new(color:Lerp(C.white, (i % 3) * 0.25))
	end
	for _, gr in st.godRays do
		gr.beam.Color = seqColor
		gr.beam.Enabled = false
	end
	st.embers.Rate = 18 + k * 6
	vignette.ImageColor3 = color:Lerp(Color3.new(0, 0, 0), 0.75)
	vignette.ImageTransparency = 0.45
	local fovPunch = 0
	if st.gems then
		st.gems.Color = color
	end
	local box3d = st.box3d
	if box3d then
		local bc = BOX_COLORS[tostring(e.box)] or BOX_COLORS.basic
		for _, b in box3d do
			b.part.Color = if b.name == "Kutu_Govde" then bc[1]
				elseif b.name == "Kutu_Kapak" then bc[2]
				elseif b.name == "Kutu_Kurdele" or b.name == "Kutu_KapakKurdele" then bc[3]
				else FACE_COLORS[b.name] or C.white
			b.part.Transparency = 1
		end
	end
	st.boxImage.Image = Icons["box_" .. tostring(e.box)] or Icons.box_basic or ""
	st.boxImage.Visible = true
	st.boxGlow.Visible = true
	st.boxGui.StudsOffset = Vector3.zero
	st.boxImage.Size = UDim2.fromScale(1, 1)
	local rig: CatRig.Rig? = nil
	-- gösteride yüzü kameraya dönük, gözleri açık pozlar
	local FACING = { "sit", "tilt", "blep", "wave", "lookUp", "loaf" }
	local idleKind = FACING[math.random(1, #FACING)]
	local t0 = os.clock()
	local phase = "charge"
	local burstAt = math.huge
	local orbitA = math.random() * math.pi * 2
	local cs = math.clamp((tonumber(e.size) or 1) * 1.5, 1.2, 2.6) -- kedinin sahnedeki ölçeği: kadraj buna göre
	local LAND = 1.15 -- kedi ışık sütununun içinde dönerek kaideye iner
	local starPos = PAD_TOP + Vector3.new(0, 60, 0) -- 1. perde: kayan yıldızın konumu
	local lookAt = starPos
	local powerT0 = 0
	local POWER = 1.7 + k * 0.3 -- 3. perde süresi
	local nextArc = 0
	local cardOn = false -- 4. perde: kedi solda, kart sağda
	local whip = tier == "Mythic" or tier == "Secret" or rainbow -- patlamada kırbaç gibi dönen kamera
	local lowAngle = tier == "Divine" -- alçak açı, yukarı bakış
	-- sinematik renk ve alan derinliği (yalnızca bu istemcinin kamerasında)
	local cam0 = Workspace.CurrentCamera
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Contrast = 0.12
	grade.Saturation = 0.2
	grade.TintColor = C.white:Lerp(color, 0.08)
	grade.Parent = cam0
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 24
	bloom.Threshold = 0.96
	bloom.Parent = cam0
	local dayBack: (() -> ())? = nil -- gece gökyüzü kesmenin karanlığında açılır
	local dof = Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.45
	dof.NearIntensity = 0
	dof.InFocusRadius = 6
	dof.FocusDistance = 12
	dof.Parent = cam0
	-- çıkışta (karanlıkta) temizlik: hata olsa da çalışsın diye en başta tanımlanır
	cleanup = function()
		cameraFn = nil
		local r = rig
		if r then
			r.model:Destroy()
		end
		rig = nil
		local back = dayBack
		if back then
			back()
		end
		grade:Destroy()
		bloom:Destroy()
		dof:Destroy()
		st.pillar.Enabled = false
		if st.box3d then
			for _, b in st.box3d do
				b.part.Transparency = 1
			end
		end
		st.dust.Rate = 0
		st.bolts.Rate = 0
		st.crackDecal.Transparency = 1
		for _, a in st.arcs do
			a.beam.Enabled = false
		end
		st.embers.Rate = 0
		st.starRain.Rate = 0
		st.meteors.Rate = 0
		for _, gr in st.godRays do
			gr.beam.Enabled = false
		end
		st.folder.Parent = nil
	end

	-- 3B kutu: her kare kameraya dönük konum; kapak patlamada ayrı yükselir ve döner
	local boxCF = CFrame.new(PAD_TOP)
	local lidLift, lidSpin = 0, 0
	local function placeBox()
		if not box3d then
			return
		end
		for _, b in box3d do
			b.part.CFrame = if b.lid
				then boxCF * CFrame.new(0, lidLift, 0) * b.rel * CFrame.Angles(lidSpin * 0.6, lidSpin, 0)
				else boxCF * b.rel
		end
	end
	local function boxVisible(on: boolean)
		if box3d then
			for _, b in box3d do
				b.part.Transparency = if on then 0 else 1
			end
		end
	end

	-- kamera: yaklaşma (charge), patlamada geri sıçrama, sonra kedinin etrafında yavaş dönüş
	local stageCam = function(dt: number)
		local cam = Workspace.CurrentCamera
		local now = os.clock()
		-- açılışta kamera kedinin altına nişan alır: kedi kadrajın üst yarısında, yazılar altta boş kalır
		local tt = now - burstAt
		local drop = if phase == "charge" then 0 else (1 - ease(math.clamp(tt / LAND, 0, 1))) * 9 -- kedinin yüksekliği
		-- açılışta kamera kedinin gövde ortasına bakar: kedi dikeyde ortada, başı üst şeride değmez (kullanıcı)
		local focus = PAD_TOP + Vector3.new(0, if phase == "charge" then 3.4 else 1.05 * cs + drop * 0.8, 0)
		local dist, height
		if phase == "wish" then
			-- kayan yıldızı izleyen kamera (hafif gecikmeli bakış)
			lookAt = lookAt:Lerp(starPos, math.min(1, dt * 7))
			local pos = PAD_TOP + Vector3.new(math.sin(orbitA) * 26, 4, math.cos(orbitA) * 26)
			cam.FieldOfView = 64 - fovPunch
			fovPunch *= math.exp(-dt * 7)
			cam.CFrame = CFrame.lookAt(pos, lookAt)
			st.rays.Rotation += dt * 14
			st.floorCircle.CFrame = CFrame.new(st.floorCircle.Position) * CFrame.Angles(0, now * 0.25, 0)
			return
		elseif phase == "power" then
			-- yüze yakın çekim, yavaş itme; enerji arkları titrer
			local r = rig
			local p = math.clamp((now - powerT0) / POWER, 0, 1)
			local head = PAD_TOP + Vector3.new(0, 1.3 * cs, 0)
			if r and r.eyes[1] and r.eyes[2] then
				head = (r.eyes[1].part.Position + r.eyes[2].part.Position) / 2
			end
			local toCam = Vector3.new(math.sin(orbitA), 0, math.cos(orbitA))
			local pos = head + toCam * (2.6 - 0.9 * ease(p)) * cs + Vector3.new(0, 0.25 * cs, 0)
			cam.FieldOfView = 50 - p * 8 - fovPunch
			fovPunch *= math.exp(-dt * 7)
			shake = math.max(shake, 0.08 + p * 0.3)
			cam.CFrame = CFrame.lookAt(pos, head)
			dof.FocusDistance = (pos - head).Magnitude
			if now >= nextArc then
				nextArc = now + 0.06
				local R = 1.25 * cs
				local center = st.powerShell.Position
				for _, a in st.arcs do
					local d0 = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
					local d1 = (d0 + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6).Unit
					a.a0.WorldPosition = center + d0 * R
					a.a1.WorldPosition = center + d1 * R
					a.beam.CurveSize0 = (math.random() - 0.5) * 2 * cs
					a.beam.CurveSize1 = (math.random() - 0.5) * 2 * cs
				end
			end
			if r then
				CatRig.pose(r, CFrame.new(PAD_TOP) * CFrame.Angles(0, orbitA + math.pi, 0), CatPuppet.idlePose("sit", now - powerT0) :: any)
			end
			st.rays.Rotation += dt * 40
			st.floorCircle.CFrame = CFrame.new(st.floorCircle.Position) * CFrame.Angles(0, now * 1.2, 0)
			return
		elseif phase == "charge" then
			local p = ease((now - t0) / charge)
			local far = if tier == "Celestial" or rainbow then 38 else 20 -- Celestial: uzaydan hızla yaklaşma
			dist = far - p * (far - 12)
			height = 5 - p * 2
			orbitA += dt * 0.18
			cam.FieldOfView = 60 - p * 8 - fovPunch
		else
			local p = math.clamp((now - burstAt) / 0.5, 0, 1)
			dist = (9.8 - 1.2 * ease(math.clamp((now - burstAt - 0.5) / hold, 0, 1))) * cs + (1 - p) * 4
			height = (if lowAngle then 0 else 0.55 * cs) + (1 - p) * 1.5
			orbitA += dt * (0.35 + (if whip then 5 * math.exp(-tt * 2.2) else 0))
			cam.FieldOfView = 52 + (1 - p) * 10 - fovPunch
			for i, gr in st.godRays do
				local a = now * 0.45 + i * math.pi / 3
				gr.tip.WorldPosition = PAD_TOP + Vector3.new(math.cos(a) * 28, 26 + math.sin(now * 1.3 + i) * 6, math.sin(a) * 28)
			end
		end
		fovPunch *= math.exp(-dt * 7)
		local pos = focus + Vector3.new(math.sin(orbitA) * dist, height, math.cos(orbitA) * dist)
		dof.FocusDistance = (pos - focus).Magnitude
		if cardOn then
			-- kedi ekranın sol üçte birinde: kamera kedinin sağındaki noktaya bakar
			local right = Vector3.new(math.cos(orbitA), 0, -math.sin(orbitA))
			focus += right * dist * 0.3
			pos += right * dist * 0.3
		end
		cam.CFrame = CFrame.lookAt(pos, focus)
		-- fon kameranın karşısında
		local away = (focus - pos) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0 then
			st.backGui.StudsOffsetWorldSpace = away.Unit * 24
		end
		st.rays.Rotation += dt * 14
		st.swirl.Rotation -= dt * 9
		st.floorCircle.CFrame = CFrame.new(st.floorCircle.Position) * CFrame.Angles(0, now * 0.25, 0)
		st.padCircle.CFrame = CFrame.new(st.padCircle.Position) * CFrame.Angles(0, -now * 0.6, 0)
		if phase == "charge" then
			local p = math.clamp((now - t0) / charge, 0, 1)
			local amp = 0.05 + p * p * 0.45
			st.boxGui.StudsOffset = Vector3.new((math.random() - 0.5) * amp, (math.random() - 0.5) * amp, 0)
			st.boxImage.Rotation = math.sin(now * (20 + p * 30)) * (4 + p * 14)
			st.boxImage.Size = UDim2.fromScale(1 + p * 0.25 + math.sin(now * 18) * 0.03 * p, 1 + p * 0.25)
			if box3d then
				-- kameraya dönük, gittikçe sertleşen titreme ve küçük zıplamalar
				local toCam = Vector3.new(math.sin(orbitA), 0, math.cos(orbitA))
				local base = PAD_TOP + Vector3.new(0, math.abs(math.sin(now * (7 + p * 14))) * 0.35 * p, 0)
				local j = 4 + p * 12
				boxCF = CFrame.lookAt(base, base - toCam)
					* CFrame.Angles(
						math.rad((math.random() - 0.5) * j * p),
						math.rad(math.sin(now * (18 + p * 30)) * j),
						math.rad((math.random() - 0.5) * j * p)
					)
				placeBox()
			end
			st.boxGlow.ImageTransparency = 0.7 - p * 0.5
			st.converge.Rate = 12 + p * 70
			st.risingRings.Rate = 1.2 + p * 6
			st.floorDecal.Transparency = 0.75 - p * 0.45
			-- son %45'te merkeze akan hız çizgileri
			local q = math.clamp((p - 0.55) / 0.45, 0, 1)
			speedLines.ImageTransparency = 1 - q * 0.65
			speedLines.ImageColor3 = color:Lerp(C.white, 0.5)
			speedLines.Rotation += dt * 25
			speedLines.Size = UDim2.fromScale(1.6 - q * 0.25 + math.sin(now * 30) * 0.02 * q, 1.6)
		end
		local r = rig
		if r then
			local spin = (1 - ease(math.clamp(tt / LAND, 0, 1))) * 7
			CatRig.pose(
				r,
				CFrame.new(PAD_TOP + Vector3.new(0, drop, 0)) * CFrame.Angles(0, orbitA + math.pi + spin, 0),
				CatPuppet.idlePose(idleKind, tt) :: any
			)
			if not r.eyesClosed then
				CatPuppet.blink(r, tt, 0.7)
			end
		end
		titleGrad.Offset = Vector2.new(math.sin(now * 1.6) * 0.5, 0)
	end

	-- 1) karanlığa kesme, sahneye geçiş
	Sfx.play("whoosh")
	phase = "wish"
	st.boxImage.Visible = false
	st.boxGlow.Visible = false
	cut(function()
		cameraFn = stageCam
		dayBack = nightSky(color)
	end)
	-- 1. perde (Genshin dileği): uzaktan beyaz bir yıldız kayar, yolun yarısında nadirlik rengine döner, kaideye çakılır
	do
		local toCam = Vector3.new(math.sin(orbitA), 0, math.cos(orbitA))
		local right = Vector3.new(math.cos(orbitA), 0, -math.sin(orbitA))
		local P0 = PAD_TOP - right * 75 - toCam * 45 + Vector3.new(0, 70, 0)
		local P1 = PAD_TOP - right * 18 - toCam * 12 + Vector3.new(0, 48, 0)
		local P2 = PAD_TOP + Vector3.new(0, 3.6, 0)
		local white = ColorSequence.new(Color3.new(1, 1, 1))
		st.star.Color = C.white
		st.star.Transparency = 0
		st.star.CFrame = CFrame.new(P0)
		starPos = P0
		lookAt = P0
		st.starTrail.Color = white
		st.starTrail.Enabled = true
		st.starSparks.Color = white
		st.starSparks.Rate = 70
		st.starLight.Color = C.white
		st.starLight.Enabled = true
		topText.Text = "A shooting star..."
		topText.TextColor3 = C.white
		topText.Visible = true
		Sfx.playFor("whoosh", 2, 0.7, 0.45)
		local WISH = 1.9
		local w0 = os.clock()
		local turned = false
		while os.clock() - w0 < WISH do
			local u = (os.clock() - w0) / WISH
			local q = u * u -- hızlanarak düşer
			starPos = P0:Lerp(P1, q):Lerp(P1:Lerp(P2, q), q)
			st.star.CFrame = CFrame.new(starPos)
			if not turned and u > 0.55 then
				turned = true -- renk nadirliğe döner (Genshin'deki altın an)
				st.star.Color = color
				st.starTrail.Color = seqColor
				st.starSparks.Color = seqColor
				st.starLight.Color = color
				whiteFlash(0.35, 0.3)
				Sfx.playPitch("chime", 1.35, 0.7)
				topText.Text = string.upper(Strings.tier(tier)) .. "!?"
				topText.TextColor3 = color:Lerp(C.white, 0.3)
				UiKit.pop(topText, 0.7)
			end
			task.wait()
		end
		st.star.Transparency = 1
		st.starTrail.Enabled = false
		st.starSparks.Rate = 0
		st.starLight.Enabled = false
		Aura.burst(st.folder, P2, color, 0.9, rainbow)
		st.floorShock:Emit(1)
		Sfx.play("subboom")
		shake = 0.9
		fovPunch = 5
		st.boxImage.Visible = box3d == nil
		st.boxGlow.Visible = true
		lidLift, lidSpin = 0, 0
		boxVisible(true)
	end
	phase = "charge"
	t0 = os.clock()
	Sfx.playFor("riser", charge + 0.4, 0.95 + k * 0.03, 0.3)
	topText.Text = if type(e.guarantee) == "string" and e.guarantee:sub(1, 6) == "lucky_" then "LUCKY PAW!" else "Something rare is coming..."
	topText.TextColor3 = color:Lerp(C.white, 0.5)
	topText.Visible = true
	-- 2) çark: nadirlik adları hızla döner, yavaşlar (Sol's RNG)
	reelText.Visible = true
	local order = {}
	for _, t in CatCatalog.TIERS do
		table.insert(order, t.id)
	end
	local nextFlip = os.clock()
	local nextBeat = os.clock() + 0.3
	local blackout = tier == "Secret"
	local blackoutDone = false
	while os.clock() - t0 < charge do
		local now = os.clock()
		local p = (now - t0) / charge
		if now >= nextFlip then
			local pick = order[math.random(1, math.min(#order, rank + 2))]
			reelText.Text = string.upper(Strings.tier(pick))
			reelText.TextColor3 = reelColor(pick)
			reelScale.Scale = 1.12
			tween(reelScale, 0.08, { Scale = 1 })
			Sfx.playPitch("click", 1.2 + p * 0.8, 0.18)
			nextFlip = now + 0.05 + p * p * 0.22
		end
		-- kalp atışı: hızlanır; her vuruşta FOV yumruğu, vinyet nabzı, alçak "güm"
		if now >= nextBeat then
			nextBeat = now + math.max(0.18, 0.62 - p * 0.45)
			fovPunch = 2 + p * 4
			vignette.ImageTransparency = 0.05
			tween(vignette, 0.35, { ImageTransparency = 0.45 - p * 0.2 })
			Sfx.playPitch("subboom", 1.7, 0.18 + p * 0.2)
		end
		if blackout and not blackoutDone and p > 0.55 then
			-- Secret: her şey kararır, kırmızı "???" titrer
			blackoutDone = true
			fader.BackgroundColor3 = Color3.new(0, 0, 0)
			fader.BackgroundTransparency = 0
			reelText.Text = "???"
			reelText.TextColor3 = Color3.fromRGB(255, 70, 110)
			Sfx.play("thunder")
			for _ = 1, 8 do
				reelText.Visible = not reelText.Visible
				reelText.Rotation = (math.random() - 0.5) * 8
				task.wait(0.07)
			end
			reelText.Visible = true
			reelText.Rotation = 0
			tween(fader, 0.2, { BackgroundTransparency = 1 })
			t0 += 0.6
		end
		task.wait()
	end
	-- 3) patlama
	Sfx.play("suck")
	reelText.Text = string.upper(Strings.tier(tier))
	reelText.TextColor3 = color
	reelScale.Scale = 1.5
	tween(reelScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	task.wait(0.28)
	phase = "reveal"
	burstAt = os.clock()
	st.converge.Rate = 0
	st.risingRings.Rate = 0
	speedLines.ImageTransparency = 1
	fovPunch = 8
	for i = 0, 2 do
		task.delay(i * 0.16, function()
			st.floorShock:Emit(1)
		end)
	end
	vignette.ImageColor3 = color
	vignette.ImageTransparency = 0.2
	tween(vignette, 1.2, { ImageTransparency = 0.7 })
	for _, gr in st.godRays do
		gr.beam.Enabled = true
	end
	st.starRain.Rate = 16 + k * 6
	st.meteors.Rate = if tier == "Celestial" then 9 elseif rainbow then 5 else 0
	-- havai fişekler: nadirlik arttıkça çok
	task.spawn(function()
		for n = 1, 3 + k * 2 do
			if phase ~= "reveal" then
				break
			end
			local fw = st.fireworks[math.random(1, #st.fireworks)]
			fw:Emit(36)
			Sfx.playPitch("pop", 0.6 + math.random() * 0.3, 0.3)
			task.wait(0.35 + math.random() * 0.4)
		end
	end)
	st.boxImage.Visible = false
	st.boxGlow.Visible = false
	if box3d then
		task.spawn(function()
			local tb = os.clock()
			while os.clock() - tb < 0.8 do
				local u = (os.clock() - tb) / 0.8
				lidLift = u * 10
				lidSpin = u * 7
				placeBox()
				for _, b in box3d do
					b.part.Transparency = if b.lid then math.clamp((u - 0.45) / 0.55, 0, 1) else math.clamp(u * 5, 0, 1)
				end
				task.wait()
			end
			boxVisible(false)
		end)
	end
	reelText.Visible = false
	topText.Visible = false
	whiteFlash(if rank >= (RANK.Divine or 8) then 1 else 0.85, 0.7)
	Sfx.play("boom")
	Sfx.play("subboom")
	shake = 1.2 + k * 0.25
	Aura.burst(st.folder, PAD_TOP + Vector3.new(0, 2.5, 0), color, 1 + k * 0.15, rainbow)
	st.pillar.Enabled = true
	st.pillar.Transparency = NumberSequence.new(0.15)
	task.delay(LAND + 0.25, function() -- sütun kedi inene dek parlak kalır
		for i = 1, 20 do
			st.pillar.Transparency = NumberSequence.new(0.15 + i / 20 * 0.85)
			task.wait(0.05)
		end
	end)
	tween(st.rays, 0.6, { ImageTransparency = 0.35 })
	if tier == "Celestial" or tier == "Mythic" or rainbow then
		tween(st.swirl, 0.8, { ImageTransparency = 0.3 })
	end
	if tier == "Mythic" or tier == "Secret" or rainbow then
		task.spawn(function()
			for _ = 1, 4 do
				st.lightning:Emit(1)
				Sfx.playPitch("thunder", 0.9 + math.random() * 0.3, 0.35)
				shake = math.max(shake, 0.8)
				task.wait(0.25 + math.random() * 0.3)
			end
		end)
	end
	-- kedi
	local cat = CatCatalog.get(e.catId)
	if cat then
		rig = CatPuppet.build(cat, cs, e.mutation, st.folder) -- aura 3. perdenin doruğunda gelir
	end
	-- 4) iniş: kedi sütunun içinde döne döne kaideye konar → çarpma dalgası
	Sfx.playPitch("whoosh", 0.8, 0.4)
	task.wait(LAND)
	st.floorShock:Emit(1)
	task.delay(0.12, function()
		st.floorShock:Emit(1)
	end)
	Aura.burst(st.folder, PAD_TOP + Vector3.new(0, 0.5, 0), color, 0.7, rainbow)
	Sfx.playPitch("subboom", 1.1, 0.5)
	shake = math.max(shake, 0.9)
	fovPunch = 6
	-- 3. perde (One For All): yüze yakın çekim, gözde parıltı, çatırdayan şimşek ve enerji arkları, yerde
	-- çatlaklar, savrulan toz → doruk: beyaz patlama, aura kedinin üstünde uyanır
	task.wait(0.35)
	phase = "power"
	powerT0 = os.clock()
	st.powerShell.Size = Vector3.one * (2.8 * cs)
	st.powerShell.CFrame = CFrame.new(PAD_TOP + Vector3.new(0, 1.1 * cs, 0))
	st.bolts.Color = ColorSequence.new(color:Lerp(C.white, 0.3))
	st.bolts.Size = NumberSequence.new(1.5 * cs)
	st.bolts.Rate = 10 + k * 3
	for _, a in st.arcs do
		a.beam.Color = ColorSequence.new(color:Lerp(C.white, 0.45))
		a.beam.Width0 = 0.14 * cs
		a.beam.Width1 = 0.14 * cs
		a.beam.Enabled = true
	end
	st.dust.Color = ColorSequence.new(C.white:Lerp(color, 0.25))
	st.dust.Rate = 40
	st.crackDecal.Color3 = color
	st.crackDecal.Transparency = 1
	tween(st.crackDecal, POWER * 0.8, { Transparency = 0.05 })
	local r0 = rig
	if r0 then
		for i = 1, math.min(2, #r0.eyes) do
			local glint = Instance.new("ParticleEmitter")
			glint.Texture = Aura.TEX.sparkle
			glint.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			glint.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			glint.Size = NumberSequence.new(0.9 * cs)
			glint.Lifetime = NumberRange.new(0.6)
			glint.Speed = NumberRange.new(0)
			glint.LightEmission = 1
			glint.LightInfluence = 0
			glint.Color = ColorSequence.new(color:Lerp(C.white, 0.5))
			glint.Rate = 0
			glint.Parent = r0.eyes[i].part
			task.delay(0.15 + i * 0.08, function()
				glint:Emit(1)
			end)
			task.delay(1.5, function()
				glint:Destroy()
			end)
		end
	end
	Sfx.playPitch("chime", 1.8, 0.6)
	Sfx.playFor("riser", POWER + 0.3, 1.15, 0.35)
	task.spawn(function()
		while phase == "power" do
			Sfx.playPitch("thunder", 1.1 + math.random() * 0.5, 0.22)
			task.wait(0.22 + math.random() * 0.2)
		end
	end)
	task.wait(POWER)
	-- doruk
	whiteFlash(1, 0.7)
	Sfx.play("boom")
	Sfx.playPitch("subboom", 0.9, 0.6)
	shake = 1.6
	fovPunch = 10
	for i = 0, 2 do
		task.delay(i * 0.14, function()
			st.floorShock:Emit(1)
		end)
	end
	st.dust:Emit(60)
	st.dust.Rate = 0
	st.bolts.Rate = 0
	for _, a in st.arcs do
		a.beam.Enabled = false
	end
	tween(st.crackDecal, 1.6, { Transparency = 1 })
	local r1 = rig
	if r1 then
		Aura.attach(r1, tier)
		-- sahnede zaten güçlü ışık var: kedinin kendi sütunu ve ışığı yumuşak kalsın (beyaz kedi parlamada kaybolmasın)
		for _, d in r1.model:GetDescendants() do
			if d:IsA("Beam") and d.Name == "IsikSutunu" then
				d.Transparency = NumberSequence.new(0.78)
				d.Width0 *= 0.6
				d.Width1 *= 0.6
			elseif d:IsA("PointLight") then
				d.Brightness *= 0.5
			end
		end
	end
	st.pillar.Enabled = false
	Aura.burst(st.folder, PAD_TOP + Vector3.new(0, 1.1 * cs, 0), color, 1.4, rainbow)
	phase = "reveal"
	burstAt = os.clock() - LAND
	-- 4. perde (Genshin kartı): kedi solda, sağda eğik bant; yıldızlar tek tek yanar, ad ve şans
	task.wait(0.25)
	cardOn = true
	layout(true)
	cardBand.BackgroundColor3 = color
	cardBand.Visible = true
	cardBand.Position = UDim2.new(1.5, 0, 0.5, 20)
	tween(cardBand, 0.45, { Position = UDim2.new(0.72, 0, 0.5, 20) }, Enum.EasingStyle.Quart)
	Sfx.playPitch("whoosh", 1.3, 0.35)
	local nStars = math.clamp(rank - LEGENDARY + 3, 3, 8)
	starsRow.Visible = true
	for i = 1, nStars do
		local sImg = Instance.new("ImageLabel")
		sImg.BackgroundTransparency = 1
		sImg.Image = Icons.star or ""
		sImg.Size = UDim2.fromOffset(40, 40)
		sImg.ImageColor3 = if rainbow then RAINBOW[(i - 1) % #RAINBOW + 1] else color:Lerp(C.white, 0.25)
		sImg.ZIndex = 10
		sImg.LayoutOrder = i
		sImg.ImageTransparency = 1
		sImg.Parent = starsRow
		task.delay(0.3 + i * 0.11, function()
			sImg.ImageTransparency = 0
			UiKit.pop(sImg, 1.8)
			Sfx.playPitch("chime", 1 + i * 0.1, 0.3)
		end)
	end
	task.wait(0.3 + nStars * 0.11)
	-- 5) yazılar
	task.delay(0.15, function()
		Sfx.play(if rank >= (RANK.Divine or 8) then "magic" else "fanfare")
	end)
	titleText.TextColor3 = C.white
	setGradient(tier, color)
	showTitle(string.upper(Strings.tier(tier)), color)
	-- parıltı süpürmesi ve parlama nabzı
	task.spawn(function()
		while phase == "reveal" do
			shineGrad.Offset = Vector2.new(-1, 0)
			tween(shineGrad, 0.7, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine)
			tween(glowScale, 0.35, { Scale = 1.1 }, Enum.EasingStyle.Sine).Completed:Wait()
			tween(glowScale, 0.35, { Scale = 1.02 }, Enum.EasingStyle.Sine)
			task.wait(1.4)
		end
	end)
	chanceText.Text = if rainbow then "ONLY ONE EXISTS IN THE WHOLE GAME!" else ("1 in %s"):format(comma(ONE_IN[tier] or 1))
	chanceText.TextColor3 = color:Lerp(C.white, 0.45)
	nameText.Text = if cat then Strings.catName(cat) else ""
	local tags = {}
	if e.newSpecies then
		table.insert(tags, "NEW!")
	end
	if e.mutation and e.mutation ~= "none" then
		table.insert(tags, string.upper(tostring(e.mutation)))
	end
	table.insert(tags, "+" .. Economy.format(math.max(0, e.value or 0)) .. "/s")
	if e.autoSold then
		table.insert(tags, "Auto-sold")
	end
	tagText.Text = table.concat(tags, "   ")
	for i, t in { chanceText, nameText, tagText } do
		task.delay(0.25 + i * 0.18, function()
			if phase == "reveal" then
				t.Visible = true
				UiKit.pop(t, 0.6)
			end
		end)
	end
	task.delay(1.2, function()
		if phase == "reveal" then
			hintText.Visible = true
		end
	end)
	skipRequested = false
	waitSkippable(hold)
	phase = "done"
end

-- Tanıtım (ilk giriş) ---------------------------------------------------------------------------------------

local function playIntro(target: CFrame?)
	local treeCenter = Vector3.new(0, 300, 0)
	local shots = {
		-- { süre, başlangıç, bitiş, bakış noktası }
		{ 4.2, Vector3.new(-520, 640, 380), Vector3.new(-120, 560, 560), treeCenter },
		{ 3.2, Vector3.new(160, 470, 330), Vector3.new(180, 580, 60), Vector3.new(0, 530, 0) },
	}
	local shotIndex = 1
	local shotT0 = os.clock()
	local introCam = function()
		local cam = Workspace.CurrentCamera
		local s = shots[shotIndex]
		if not s then
			return
		end
		local p = ease((os.clock() - shotT0) / s[1])
		cam.FieldOfView = 55
		cam.CFrame = CFrame.lookAt(s[2]:Lerp(s[3], p), s[4])
	end
	cut(function()
		shotT0 = os.clock()
		cameraFn = introCam
	end, nil, 0.4)
	topText.Text = "Welcome to"
	topText.TextColor3 = C.white
	topText.Visible = true
	UiKit.pop(topText, 0.6)
	setGradient("Mythic", C.pink)
	showTitle(Strings.get("game_title"), C.pink) -- oyunun adı büyük başlık
	Sfx.play("fanfare")
	if waitSkippable(shots[1][1]) then
		return
	end
	cut(function()
		shotIndex = 2
		shotT0 = os.clock()
		for _, t in { titleText, titleGlow, titleShine } do
			t.Visible = false
		end
		topText.Text = "Open boxes, collect cats, grow your café"
	end, nil, 0.3)
	Sfx.play("whoosh")
	if waitSkippable(shots[2][1]) then
		return
	end
	-- kafenin önüne iniş
	if target then
		local from = Workspace.CurrentCamera.CFrame
		local landT0 = os.clock()
		cameraFn = function()
			local p = ease((os.clock() - landT0) / 2.4)
			local goal = target * CFrame.new(0, 14, 34)
			local pos = from.Position:Lerp(goal.Position, p)
			local look = from.Position + from.LookVector * 40
			Workspace.CurrentCamera.CFrame = CFrame.lookAt(pos, look:Lerp(target.Position + Vector3.new(0, 6, 0), p))
		end
		topText.Text = "This café is yours!"
		UiKit.pop(topText, 0.6)
		Sfx.play("whoosh")
		waitSkippable(2.6)
	end
end

-- Kafe basamağı ------------------------------------------------------------------------------------------------

local function playTierUp(e: Entry, room: CFrame?)
	layout(false)
	local color = UiKit.TIER[tostring(e.rarity)] or C.butter
	local t0 = os.clock()
	local roomCam = function()
		if room then
			local p = (os.clock() - t0) / 4
			local a = p * 1.4
			local pos = room.Position + Vector3.new(math.sin(a) * 24, 13 - p * 3, math.cos(a) * 18)
			Workspace.CurrentCamera.FieldOfView = 65
			Workspace.CurrentCamera.CFrame = CFrame.lookAt(pos, room.Position + Vector3.new(0, 2, 0))
		end
	end
	cut(function()
		t0 = os.clock()
		cameraFn = roomCam
	end, Color3.new(1, 1, 1), 0.3)
	Sfx.play("magic")
	Sfx.play("boom")
	shake = 0.6
	if room then
		Aura.burst(Workspace, room.Position + Vector3.new(0, 4, 0), color, 1.6, e.rarity == "Unique")
	end
	topText.Text = "CAFÉ UPGRADED!"
	topText.TextColor3 = C.white
	topText.Visible = true
	setGradient(tostring(e.rarity), color)
	showTitle(Strings.get("cafe_tier_" .. tostring(e.id)), color)
	chanceText.Text = ("New customers • %d seats"):format(tonumber(e.seats) or 0)
	chanceText.TextColor3 = C.white
	chanceText.Visible = true
	task.delay(1, function()
		hintText.Visible = true
	end)
	waitSkippable(4)
end

-- Rebirth ------------------------------------------------------------------------------------------------------

local function playRebirth(e: Entry)
	layout(false)
	local t0 = os.clock()
	local treeCam = function()
		local p = ease((os.clock() - t0) / 4.5)
		local a = p * 1.8
		local y = 120 + p * 520
		local pos = Vector3.new(math.sin(a) * 230, y, math.cos(a) * 230)
		Workspace.CurrentCamera.FieldOfView = 70
		Workspace.CurrentCamera.CFrame = CFrame.lookAt(pos, Vector3.new(0, y + 60, 0))
	end
	cut(function()
		t0 = os.clock()
		cameraFn = treeCam
	end, Color3.new(1, 1, 1), 0.4)
	Sfx.playFor("riser", 3, 1.1, 0.25)
	Sfx.play("magic")
	topText.Text = "Your café is reborn..."
	topText.TextColor3 = C.white
	topText.Visible = true
	if waitSkippable(2) then
		return
	end
	whiteFlash(1, 0.9)
	Sfx.play("boom")
	shake = 1
	setGradient("Unique", C.pink)
	showTitle(("REBIRTH %d"):format(tonumber(e.count) or 1), C.pink)
	chanceText.Text = "+10% income  •  +luck  •  new rewards"
	chanceText.TextColor3 = C.white
	chanceText.Visible = true
	hintText.Visible = true
	waitSkippable(3)
end

-- Sıra: cutscene'ler üst üste binmez ---------------------------------------------------------------------

local queue: { () -> () } = {}

local function run()
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1) :: () -> ()
			skipRequested = false
			begin()
			local ok, err = pcall(job)
			if not ok then
				warn("[KK:Cutscene] " .. tostring(err))
			end
			-- çıkış: karart → temizle ve oyuncu kamerasına dön → aç
			fader.BackgroundColor3 = Color3.new(0, 0, 0)
			tween(fader, 0.3, { BackgroundTransparency = 0 }).Completed:Wait()
			local c = cleanup
			cleanup = nil
			if c then
				pcall(c)
			end
			restore()
			task.wait(0.05)
			tween(fader, 0.4, { BackgroundTransparency = 1 }).Completed:Wait()
			gui.Enabled = false
		end
		playing = false
	end)
end

function Cutscene.rareReveal(e: Entry)
	table.insert(queue, function()
		playRare(e)
	end)
	run()
end

function Cutscene.intro(target: CFrame?)
	table.insert(queue, 1, function()
		playIntro(target)
	end)
	run()
end

function Cutscene.tierUp(e: Entry, room: CFrame?)
	table.insert(queue, function()
		playTierUp(e, room)
	end)
	run()
end

function Cutscene.rebirth(e: Entry)
	table.insert(queue, function()
		playRebirth(e)
	end)
	run()
end

function Cutscene.isPlaying(): boolean
	return playing
end

return Cutscene
