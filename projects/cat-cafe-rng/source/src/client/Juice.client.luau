--!strict
-- Dopamin katmanı (kullanıcı 2026-09-27: "oyun olabildiğince dopamin salgılatsın, gerçek bir brainrot oyunu
-- olsun"). Yalnızca görsel ve ses; ekonomiye dokunmaz:
--   * Kendi kafende kedilerin üstünden sürekli "+X" altın baloncukları (saniyelik kazancın kedi payı)
--   * Seviye atlama kutlaması (dev yazı, ışınlar, konfeti, ses)
--   * Büyük kazançlarda (bahşiş, satış, çevrimdışı, ödül) ekrandan para sayacına uçan altınlar
--   * S5: pet bulma kutlaması ("Equip!"), çevrimdışı sürpriz kartı, Şanslı Saat altın çerçevesi

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visual = ReplicatedStorage:WaitForChild("Visual")
local Economy = require(Shared:WaitForChild("Economy"))
local UiKit = require(Visual:WaitForChild("UiKit"))
local Icons = require(Visual:WaitForChild("UiIcons"))
local Sfx = require(Visual:WaitForChild("Sfx"))
local Pets = require(Shared:WaitForChild("Pets"))
local Strings = require(Shared:WaitForChild("Strings"))
local HatchReveal = require(Visual:WaitForChild("HatchReveal"))
local Cutscene = require(Visual:WaitForChild("Cutscene"))
local PetModels = require(Visual:WaitForChild("PetModels"))
local CatRig = require(Visual:WaitForChild("CatRig"))
local CatPuppet = require(Visual:WaitForChild("CatPuppet"))

local remotes = ReplicatedStorage:WaitForChild("Uzak")
local actionRemote = remotes:WaitForChild("Eylem") :: RemoteEvent
local hudRemote = remotes:WaitForChild("Hud") :: RemoteEvent
local resultRemote = remotes:WaitForChild("Sonuc") :: RemoteEvent

local player = Players.LocalPlayer
local C = UiKit.C

local rate = 0
local cash = 0

local gui = Instance.new("ScreenGui")
gui.Name = "Dopamin"
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = player:WaitForChild("PlayerGui")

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

local function stroked(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = UiKit.FONT
	t.Text = text
	t.TextSize = size
	t.TextColor3 = color
	local s = Instance.new("UIStroke")
	s.Color = C.plum
	s.Thickness = math.max(2, size / 12)
	s.Parent = t
	t.Parent = parent
	return t
end

-- ── Kafe kedilerinden altın baloncukları ────────────────────────────────────────────────────────────

local function ownCafeInside(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tree = Workspace:FindFirstChild("KediAgaci")
	local cafes = tree and tree:FindFirstChild("Kafeler")
	if not root or not cafes then
		return false
	end
	for _, cafe in cafes:GetChildren() do
		if cafe:GetAttribute("OwnerUserId") == player.UserId then
			local f = cafe:GetAttribute("InteriorFrame")
			if typeof(f) == "CFrame" then
				local p = f:PointToObjectSpace(root.Position)
				return p.X > -4 and p.X < 60 and p.Z > -4 and p.Z < 48 and p.Y > -6 and p.Y < 30
			end
		end
	end
	return false
end

local popIndex = 0
local function coinPop(model: Model, amount: number)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	local b = Instance.new("BillboardGui")
	b.Adornee = root
	b.Size = UDim2.fromOffset(110, 40)
	b.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	b.LightInfluence = 0
	b.MaxDistance = 70
	b.AlwaysOnTop = false
	local coin = Instance.new("ImageLabel")
	coin.BackgroundTransparency = 1
	coin.Image = Icons.coin or ""
	coin.Size = UDim2.fromOffset(34, 34)
	coin.Position = UDim2.fromOffset(4, 3)
	coin.Parent = b
	local t = stroked(b, "+" .. Economy.format(amount), 24, C.butter)
	t.Size = UDim2.new(1, -40, 1, 0)
	t.Position = UDim2.fromOffset(38, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	b.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = coin
	tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / 1.2
		if k >= 1 or not b.Parent then
			conn:Disconnect()
			b:Destroy()
			return
		end
		b.StudsOffsetWorldSpace = Vector3.new(0, 3 + k * 3.2, 0)
		local fade = math.clamp((k - 0.6) / 0.4, 0, 1)
		t.TextTransparency = fade
		coin.ImageTransparency = fade
		local stroke = t:FindFirstChildWhichIsA("UIStroke")
		if stroke then
			stroke.Transparency = fade
		end
	end)
	popIndex += 1
	if popIndex % 4 == 0 then
		Sfx.playPitch("coin", 1.6 + math.random() * 0.5, 0.18)
	end
end

task.spawn(function()
	while true do
		task.wait(0.75)
		if rate > 0 and not UiKit.isPanelOpen() and ownCafeInside() then
			local folder = Workspace:FindFirstChild("KafeKedileri")
			local cats = folder and folder:GetChildren() or {}
			if #cats > 0 then
				local m = cats[math.random(1, #cats)]
				if m:IsA("Model") then
					coinPop(m, math.max(1, math.floor(rate / #cats + 0.5)))
				end
			end
		end
	end
end)

-- ── Seviye atlama kutlaması ───────────────────────────────────────────────────────────────────────

local function levelUp(level: number)
	Sfx.play("yay")
	task.delay(0.15, Sfx.play, "chime")
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.38)
	holder.Size = UDim2.fromOffset(600, 220)
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = holder
	-- dönen ışınlar
	local rays = Instance.new("Frame")
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(10, 10)
	rays.Parent = holder
	for i = 1, 12 do
		local a = i * 30
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.new(0.5, math.sin(math.rad(a)) * 170, 0.5, -math.cos(math.rad(a)) * 170)
		r.Size = UDim2.fromOffset(if i % 2 == 0 then 50 else 32, 340)
		r.Rotation = a
		r.BorderSizePixel = 0
		r.BackgroundColor3 = C.butter
		r.BackgroundTransparency = 0.45
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
		g.Parent = r
		r.Parent = rays
	end
	local heart = Instance.new("ImageLabel")
	heart.BackgroundTransparency = 1
	heart.Image = Icons.heart or ""
	heart.AnchorPoint = Vector2.new(0.5, 0.5)
	heart.Position = UDim2.fromScale(0.5, 0.42)
	heart.Size = UDim2.fromOffset(150, 150)
	heart.Parent = holder
	local num = stroked(heart, tostring(level), 54, C.white)
	num.Size = UDim2.fromScale(1, 0.6)
	num.Position = UDim2.fromScale(0, 0.22)
	local title = stroked(holder, "LEVEL UP!", 64, C.butter)
	title.Size = UDim2.new(1, 0, 0, 70)
	title.Position = UDim2.new(0, 0, 1, -64)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 190)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 226, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 210, 255)),
	})
	grad.Parent = title
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 60
		grad.Offset = Vector2.new(math.sin((os.clock() - t0) * 3) * 0.4, 0)
		heart.Rotation = math.sin((os.clock() - t0) * 6) * 6
	end)
	task.delay(2.2, function()
		tween(scale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.3)
		conn:Disconnect()
		holder:Destroy()
	end)
end

-- ── Para sayacına uçan altınlar ───────────────────────────────────────────────────────────────────

local function cashTarget(): Vector2?
	local root = player.PlayerGui:FindFirstChild("KediArayuz")
	local top = root and root:FindFirstChild("Para")
	local plate = top and top:FindFirstChild("Cash") :: GuiObject?
	if not plate then
		return nil
	end
	return plate.AbsolutePosition + plate.AbsoluteSize / 2 + Vector2.new(0, 58) -- IgnoreGuiInset = true katman
end

local function coinRain(count: number)
	local target = cashTarget()
	local cam = Workspace.CurrentCamera
	if not target or not cam then
		return
	end
	local v = cam.ViewportSize
	for i = 1, count do
		task.delay(i * 0.04, function()
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = Icons.coin or ""
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			local start = Vector2.new(v.X * (0.35 + math.random() * 0.3), v.Y * (0.45 + math.random() * 0.2))
			img.Position = UDim2.fromOffset(start.X, start.Y)
			img.Size = UDim2.fromOffset(42, 42)
			img.Rotation = math.random(-40, 40)
			img.Parent = gui
			local mid = (start + target) / 2 + Vector2.new(math.random(-160, 160), -120)
			local t0 = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local k = math.clamp((os.clock() - t0) / 0.7, 0, 1)
				local e = k * k * (3 - 2 * k)
				local a = start:Lerp(mid, e)
				local b = mid:Lerp(target, e)
				local p = a:Lerp(b, e)
				img.Position = UDim2.fromOffset(p.X, p.Y)
				img.Size = UDim2.fromOffset(42 - 16 * e, 42 - 16 * e)
				if k >= 1 then
					conn:Disconnect()
					img:Destroy()
					if i % 3 == 0 then
						Sfx.playPitch("coin", 1.7 + math.random() * 0.4, 0.22)
					end
				end
			end)
		end)
	end
	-- sayaç zıplaması
	local root = player.PlayerGui:FindFirstChild("KediArayuz")
	local top = root and root:FindFirstChild("Para")
	local plate = top and top:FindFirstChild("Cash") :: GuiObject?
	if plate then
		task.delay(0.7, UiKit.pop, plate, 1.18)
	end
end

-- ── Ortak: ortada kart, dönen ışınlar, kapanınca yok olur ─────────────────────────────────────────────

local cardBusy = false
local closeCurrent: (() -> ())? = nil

local function modal(width: number, height: number, rayColor: Color3): (Frame, Frame, () -> ())
	local dim = Instance.new("TextButton")
	dim.AutoButtonColor = false
	dim.Text = ""
	dim.BackgroundColor3 = Color3.fromRGB(40, 24, 44)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 5
	dim.Parent = gui
	tween(dim, 0.25, { BackgroundTransparency = 0.35 })
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(width, height)
	holder.ZIndex = 6
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = holder
	local rays = Instance.new("Frame")
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.new(0.5, 0, 0, height * 0.36)
	rays.Size = UDim2.fromOffset(10, 10)
	rays.ZIndex = 6
	rays.Parent = holder
	for i = 1, 12 do
		local a = i * 30
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.new(0.5, math.sin(math.rad(a)) * 190, 0.5, -math.cos(math.rad(a)) * 190)
		r.Size = UDim2.fromOffset(if i % 2 == 0 then 56 else 34, 380)
		r.Rotation = a
		r.BorderSizePixel = 0
		r.BackgroundColor3 = rayColor
		r.BackgroundTransparency = 0.4
		r.ZIndex = 6
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
		g.Parent = r
		r.Parent = rays
	end
	local spin = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 40
	end)
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		closeCurrent = nil
		tween(dim, 0.2, { BackgroundTransparency = 1 })
		tween(scale, 0.22, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(0.26, function()
			spin:Disconnect()
			holder:Destroy()
			dim:Destroy()
			cardBusy = false
		end)
	end
	closeCurrent = close
	return holder, rays, close
end

-- Kart sırası: açılış ekranı ve başka kart bitmeden yenisi açılmaz (üst üste binmesin).
local function whenFree(fn: () -> ())
	task.spawn(function()
		task.wait(0.8) -- aynı sonuçtaki Legendary+ cutscene'i önce başlasın (pet kartı üstüne binmesin)
		local t0 = os.clock()
		while (cardBusy or HatchReveal.isPlaying() or Cutscene.isPlaying()) and os.clock() - t0 < 60 do
			task.wait(0.2)
		end
		cardBusy = true
		local ok, err = pcall(fn)
		if not ok then
			warn("[KK:Juice] " .. tostring(err))
			if closeCurrent then
				closeCurrent() -- yarım kalan kart ekranı kilitlemesin
			else
				cardBusy = false
			end
		end
	end)
end

-- ── S5.4 pet bulundu: tam ekran kutlama + Equip! ──────────────────────────────────────────────────

local function petFound(e: { [string]: any })
	local def = Pets.get(e.id)
	if not def then
		cardBusy = false
		return
	end
	local color = UiKit.TIER[def.rarity] or C.butter
	local holder, _, close = modal(560, 520, color:Lerp(C.white, 0.3))
	Sfx.play("yay")
	task.delay(0.2, Sfx.play, "chime")
	task.delay(0.5, Sfx.playPitch, "yay", 1.2, 0.5)
	-- 3B pet
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.new(0.5, 0, 0, 190)
	view.Size = UDim2.fromOffset(300, 300)
	view.Ambient = Color3.fromRGB(200, 190, 210)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.4, -1, -0.6)
	view.ZIndex = 7
	view.Parent = holder
	local world = Instance.new("WorldModel")
	world.Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = view
	view.CurrentCamera = cam
	local model = PetModels.mesh(def.id, world)
	local rig = if model then nil else PetModels.puppet(def.id, 1, world)
	local framed = model or (rig and rig.model)
	if rig then
		CatRig.pose(rig, CFrame.new(), CatPuppet.idlePose("sit", 0) :: any)
	end
	if framed then
		CatPuppet.frame(framed, cam, 0.35, 1.1)
	end
	local title = stroked(holder, "LUCKY!", 60, C.butter)
	title.Size = UDim2.new(1, 0, 0, 64)
	title.Position = UDim2.fromOffset(0, -10)
	title.Rotation = -4
	title.ZIndex = 8
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 190)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 226, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 210, 255)),
	})
	grad.Parent = title
	local rarity = stroked(holder, string.upper(Strings.tier(def.rarity)) .. " PET", 22, color)
	rarity.Size = UDim2.new(1, 0, 0, 26)
	rarity.Position = UDim2.fromOffset(0, 338)
	rarity.ZIndex = 8
	local name = stroked(holder, Strings.get("pet_" .. def.id), 36, C.white)
	name.Size = UDim2.new(1, 0, 0, 40)
	name.Position = UDim2.fromOffset(0, 364)
	name.ZIndex = 8
	local stats = stroked(
		holder,
		("+%d%% income  •  +%s luck"):format(math.floor(def.income * 100 + 0.5), tostring(def.luck)),
		20,
		C.mint
	)
	stats.Size = UDim2.new(1, 0, 0, 24)
	stats.Position = UDim2.fromOffset(0, 406)
	stats.ZIndex = 8
	if e.seasonal or e.pass then
		local badge = UiKit.surface(holder, "ui_plate", UDim2.fromOffset(if e.pass then 230 else 150, 40), C.hotPink)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(0.5, 170, 0, 90)
		badge.Rotation = 12
		badge.ZIndex = 9
		local bt = UiKit.text(badge, if e.pass then "Starter Paws exclusive!" else "Season pet!", 18, C.white)
		bt.Size = UDim2.fromScale(1, 1)
		bt.ZIndex = 10
		UiKit.whiteText(bt, 2)
	end
	-- zaten takılıysa (Starter Paws peti) tek düğme
	local equipped = e.equipped == true
	local equip, equipHolder = UiKit.button(holder, if equipped then "Yay!" else "Equip!", C.mint, UDim2.fromOffset(170, 54), 26)
	equipHolder.AnchorPoint = Vector2.new(0.5, 0)
	equipHolder.Position = UDim2.new(0.5, if equipped then 0 else -92, 0, 446)
	local later, laterHolder = UiKit.button(holder, "Later", C.cream, UDim2.fromOffset(130, 54), 22)
	laterHolder.AnchorPoint = Vector2.new(0.5, 0)
	laterHolder.Position = UDim2.new(0.5, 100, 0, 446)
	laterHolder.Visible = not equipped
	for _, h in { equipHolder, laterHolder } do
		for _, d in h:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = math.max(d.ZIndex, 8)
			end
		end
		h.ZIndex = 8
	end
	equip.Activated:Connect(function()
		if not equipped then
			actionRemote:FireServer({ kind = "equipPet", id = def.id })
		end
		Sfx.play("pop")
		close()
	end)
	later.Activated:Connect(close)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		grad.Offset = Vector2.new(math.sin(t * 3) * 0.4, 0)
		if model then
			model:PivotTo(CFrame.Angles(0, math.sin(t * 0.9) * 0.6, 0) * CFrame.new(0, math.abs(math.sin(t * 2.4)) * 0.15, 0))
		elseif rig then
			CatRig.pose(rig, CFrame.Angles(0, math.sin(t * 0.9) * 0.5, 0), CatPuppet.idlePose("sit", t) :: any)
			CatPuppet.blink(rig, t, 0.4)
		end
		if not holder.Parent then
			conn:Disconnect()
		end
	end)
	task.delay(14, close)
end

-- ── S5.5 çevrimdışı sürpriz: "sen yokken nadir bir müşteri hediye bıraktı" ──────────────────────────

local function offlineSurprise(e: { [string]: any })
	local holder, _, close = modal(520, 330, C.pink)
	Sfx.play("chime")
	task.delay(0.2, Sfx.play, "yay")
	local card = UiKit.surface(holder, "ui_card", UDim2.fromOffset(460, 250), C.cream)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 60)
	card.ZIndex = 7
	local gift = UiKit.icon(holder, "gift", 120)
	gift.AnchorPoint = Vector2.new(0.5, 0.5)
	gift.Position = UDim2.new(0.5, 0, 0, 56)
	gift.Rotation = -8
	gift.ZIndex = 9
	UiKit.float(gift, 4, 1.6, 0, 8)
	local text = UiKit.text(card, Strings.get("offline_surprise"), 22)
	text.Size = UDim2.new(1, -40, 0, 60)
	text.Position = UDim2.fromOffset(20, 64)
	text.TextWrapped = true
	text.ZIndex = 8
	UiKit.whiteText(text, 2.2)
	local parts = {}
	for boxId, count in (if type(e.boxes) == "table" then e.boxes else {}) :: { [string]: number } do
		table.insert(parts, ("+%d %s box%s"):format(count, boxId:sub(1, 1):upper() .. boxId:sub(2), if count > 1 then "es" else ""))
	end
	if type(e.diamonds) == "number" and e.diamonds > 0 then
		table.insert(parts, ("+%d diamonds"):format(e.diamonds))
	end
	local gifts = UiKit.text(card, table.concat(parts, "   "), 24, C.hotPink)
	gifts.Size = UDim2.new(1, -40, 0, 30)
	gifts.Position = UDim2.fromOffset(20, 128)
	gifts.ZIndex = 8
	UiKit.whiteText(gifts, 2.2)
	local ok, okHolder = UiKit.button(card, "Yay!", C.mint, UDim2.fromOffset(150, 50), 24)
	okHolder.AnchorPoint = Vector2.new(0.5, 1)
	okHolder.Position = UDim2.new(0.5, 0, 1, -16)
	for _, d in okHolder:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = math.max(d.ZIndex, 8)
		end
	end
	okHolder.ZIndex = 8
	ok.Activated:Connect(close)
	task.delay(10, close)
end

-- ── S5.6 AUTO açıldı: 30 dakikalık oynamanın büyük ödülü ─────────────────────────────────────────────

local function autoUnlocked()
	local holder, _, close = modal(560, 360, C.mint)
	Sfx.play("yay")
	task.delay(0.2, Sfx.play, "chime")
	task.delay(0.45, Sfx.playPitch, "yay", 1.25, 0.5)
	local icon = UiKit.icon(holder, "rebirth", 150)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0.5, 0, 0, 120)
	icon.ZIndex = 8
	local spin = RunService.RenderStepped:Connect(function(dt)
		icon.Rotation += dt * 90
	end)
	local title = stroked(holder, "AUTO UNLOCKED!", 54, C.butter)
	title.Size = UDim2.new(1, 0, 0, 60)
	title.Position = UDim2.fromOffset(0, 212)
	title.ZIndex = 8
	local sub = stroked(holder, "Boxes open by themselves, forever. Tap AUTO!", 20, C.white)
	sub.Size = UDim2.new(1, 0, 0, 26)
	sub.Position = UDim2.fromOffset(0, 274)
	sub.ZIndex = 8
	local ok, okHolder = UiKit.button(holder, "Yay!", C.mint, UDim2.fromOffset(150, 50), 24)
	okHolder.AnchorPoint = Vector2.new(0.5, 0)
	okHolder.Position = UDim2.new(0.5, 0, 0, 310)
	okHolder.ZIndex = 8
	for _, d in okHolder:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = math.max(d.ZIndex, 8)
		end
	end
	local function done()
		spin:Disconnect()
		close()
	end
	ok.Activated:Connect(done)
	task.delay(9, done)
end

-- ── S5.5 Şanslı Saat: ekran kenarında altın çerçeve (geri sayım etkinlik kartında) ──────────────────

local goldFrame = Instance.new("Frame")
goldFrame.Name = "SansliSaat"
goldFrame.BackgroundTransparency = 1
goldFrame.AnchorPoint = Vector2.new(0.5, 0.5)
goldFrame.Position = UDim2.fromScale(0.5, 0.5)
goldFrame.Size = UDim2.new(1, -14, 1, -14)
goldFrame.Visible = false
goldFrame.Parent = gui
UiKit.corner(goldFrame, 26)
local goldStroke = Instance.new("UIStroke")
goldStroke.Thickness = 7
goldStroke.Color = Color3.new(1, 1, 1)
goldStroke.Parent = goldFrame
local goldGrad = Instance.new("UIGradient")
goldGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 102)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 246, 196)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 190, 80)),
})
goldGrad.Parent = goldStroke
RunService.RenderStepped:Connect(function()
	if goldFrame.Visible then
		local t = os.clock()
		goldGrad.Rotation = (t * 40) % 360
		goldStroke.Transparency = 0.25 + math.sin(t * 3) * 0.2
	end
end)

-- ── Cutscene yardımcıları ─────────────────────────────────────────────────────────────────────────────

-- Kendi kafemin iç mekânının ortası (basamak cutscene'i) ve kulübemin kapısı (tanıtım inişi).
local function ownCafe(): Model?
	local tree = Workspace:FindFirstChild("KediAgaci")
	local cafes = tree and tree:FindFirstChild("Kafeler")
	for _, cafe in (if cafes then cafes:GetChildren() else {}) do
		if cafe:GetAttribute("OwnerUserId") == player.UserId and cafe:IsA("Model") then
			return cafe
		end
	end
	return nil
end

local function ownRoom(): CFrame?
	local cafe = ownCafe()
	local room = cafe and cafe:FindFirstChild("Ic")
	if room and room:IsA("Model") then
		local cf, _ = room:GetBoundingBox()
		return CFrame.new(cf.Position.X, cf.Position.Y - 7, cf.Position.Z)
	end
	return nil
end

local function ownPorch(): CFrame?
	local cafe = ownCafe()
	local outside = cafe and cafe:FindFirstChild("Dis")
	if outside and outside:IsA("Model") then
		return outside:GetPivot()
	end
	return nil
end

-- İlk giriş tanıtımı: sunucu "Tanitim" özniteliğini yeni oyuncuya koyar; oturumda bir kez.
task.spawn(function()
	local t0 = os.clock()
	while player:GetAttribute("Tanitim") == nil and os.clock() - t0 < 20 do
		task.wait(0.5)
	end
	if player:GetAttribute("Tanitim") == true then
		-- önce cihaz seçimi (DeviceChoice): seçilince "Cihaz" dolar
		local t1 = os.clock()
		while player:GetAttribute("Cihaz") == "" and os.clock() - t1 < 120 do
			task.wait(0.25)
		end
		task.wait(2)
		Cutscene.intro(ownPorch())
	end
end)

-- ── Sunucudan ─────────────────────────────────────────────────────────────────────────────────────

hudRemote.OnClientEvent:Connect(function(h)
	if type(h) == "table" then
		rate = tonumber(h.rate) or rate
		cash = tonumber(h.cash) or cash
		goldFrame.Visible = type(h.eventTimer) == "table" and h.eventTimer.id == "lucky_hour"
	end
end)

resultRemote.OnClientEvent:Connect(function(r)
	if type(r) ~= "table" or not r.ok or type(r.events) ~= "table" then
		return
	end
	for _, e in r.events do
		if e.kind == "pet_found" and type(e.id) == "string" then
			whenFree(function()
				petFound(e)
			end)
		elseif e.kind == "tier_up" then
			Cutscene.tierUp(e, ownRoom())
		elseif e.kind == "rebirth" then
			Cutscene.rebirth(e)
		elseif e.kind == "playtime_claimed" and e.autoUnlocked then
			whenFree(autoUnlocked)
		elseif e.kind == "offline_surprise" then
			task.delay(2.5, whenFree, function()
				offlineSurprise(e)
			end)
		elseif e.kind == "level_up" and type(e.level) == "number" then
			task.delay(0.4, levelUp, e.level)
		elseif e.kind == "cash_changed" and type(e.delta) == "number" and e.delta > 0 then
			-- anlamlı kazanç: 20 sn'lik gelirden büyükse altın yağmuru (boyutu kazançla)
			if r.action ~= "income" and e.delta >= math.max(10, rate * 20) then
				coinRain(math.clamp(math.floor(math.log10(e.delta + 1) * 3), 6, 18))
			end
		end
	end
end)
