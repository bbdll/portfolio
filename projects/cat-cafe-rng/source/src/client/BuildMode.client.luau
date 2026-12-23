--!strict
-- Yerleştirme modu (Adopt Me gibi; kullanıcı 2026-09-27: "cafenin içindeki her şeyi oyuncular satın alıp
-- yerleştirsin"). Kendi kafesinin içindeyken Café panelindeki Decorate düğmesiyle açılır:
--   * Alttaki raftan eşya seç: depoda varsa oradan, yoksa satın alınıp konur (fiyat kartta).
--   * Hayalet eşya imleci (dokunmatikte son dokunulan hücreyi) izler, ızgaraya oturur; yeşil = konabilir,
--     kırmızı = konamaz (neden yazılır). R ya da döndür düğmesi çevirir; tıkla/Place ile konur.
--   * Kafedeki bir eşyaya dokun: Move (yeniden taşı), Rotate, Store (depoya kaldır).
-- Kurallar Decor'da (saf modül; sunucu aynısını doğrular). Görseller DecorModels (sunucu çizimiyle aynı).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visual = ReplicatedStorage:WaitForChild("Visual")
local Decor = require(Shared:WaitForChild("Decor"))
local Economy = require(Shared:WaitForChild("Economy"))
local DecorModels = require(Visual:WaitForChild("DecorModels"))
local UiKit = require(Visual:WaitForChild("UiKit"))
local Icons = require(Visual:WaitForChild("UiIcons"))
local Sfx = require(Visual:WaitForChild("Sfx"))

local remotes = ReplicatedStorage:WaitForChild("Uzak")
local panelRequest = remotes:WaitForChild("PanelIste") :: RemoteEvent
local panelData = remotes:WaitForChild("PanelVeri") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Eylem") :: RemoteEvent
local resultRemote = remotes:WaitForChild("Sonuc") :: RemoteEvent
local travelRemote = remotes:WaitForChild("Isinla") :: RemoteEvent

local player = Players.LocalPlayer
local C = UiKit.C
local CELL = Decor.GRID.cell

local REASONS: { [string]: string } = {
	bounds = "Too close to the wall",
	reserved = "Keep the door, windows and counter clear",
	overlap = "Something is already there",
	wall = "Must go against a wall",
	tall = "Too tall for under that",
	front_blocked = "Needs free space in front",
	blocks_path = "That would block the way",
}

-- Durum -------------------------------------------------------------------------------------------

type Held = { item: string, rot: number, buy: boolean, index: number? }
type CatalogEntry = { [string]: any }

local active = false
local cafeModel: Model? = nil
local frame = CFrame.new()
local layout: { Decor.LayoutItem } = {}
local catalog: { CatalogEntry } = {}
local stored: { string } = {}
local cash = 0
local held: Held? = nil
local selected: number? = nil
local cursor: { x: number, z: number }? = nil
local valid = false
local reason: string? = nil
local lastDuzen: any = nil

local ghostFolder = Instance.new("Folder")
ghostFolder.Name = "YerlestirmeHayaleti"
local ghost: Model? = nil
local ghostKey = ""
local ghostOffset = CFrame.new()
local footprint = Instance.new("Part")
footprint.Name = "AyakIzi"
footprint.Anchored = true
footprint.CanCollide = false
footprint.CanQuery = false
footprint.CanTouch = false
footprint.Material = Enum.Material.Neon
footprint.Transparency = 0.55
footprint.Size = Vector3.new(2, 0.08, 2)
footprint.Parent = ghostFolder
-- ızgara: hücre sınırlarında ince çizgiler (yalnızca yerleştirme modunda görünür)
local gridModel = Instance.new("Model")
gridModel.Name = "Izgara"
gridModel.Parent = ghostFolder
local gridLines: { { part: BasePart, at: CFrame } } = {}
do
	local function line(size: Vector3, at: CFrame)
		local l = Instance.new("Part")
		l.Anchored = true
		l.CanCollide = false
		l.CanQuery = false
		l.CanTouch = false
		l.CastShadow = false
		l.Material = Enum.Material.Neon
		l.Color = Color3.fromRGB(255, 240, 246)
		l.Transparency = 0.55
		l.Size = size
		l.Parent = gridModel
		table.insert(gridLines, { part = l, at = at })
	end
	local W, D = Decor.BOUNDS.maxX, Decor.BOUNDS.maxZ
	for i = 0, Decor.GRID.w do
		line(Vector3.new(0.06, 0.04, D), CFrame.new(i * CELL, 0.04, D / 2))
	end
	for j = 0, Decor.GRID.d do
		line(Vector3.new(W, 0.04, 0.06), CFrame.new(W / 2, 0.04, j * CELL))
	end
end
local selectBox = Instance.new("SelectionBox")
selectBox.Color3 = Color3.fromRGB(255, 200, 80)
selectBox.LineThickness = 0.1
selectBox.SurfaceTransparency = 0.85
selectBox.SurfaceColor3 = Color3.fromRGB(255, 226, 150)
selectBox.Parent = ghostFolder

local function kitFind(name: string): Instance?
	local kit = ReplicatedStorage:FindFirstChild("DekorKit")
	return kit and kit:FindFirstChild(name)
end

local function ownCafe(): (Model?, CFrame?)
	local root = Workspace:FindFirstChild("KediAgaci")
	local cafes = root and root:FindFirstChild("Kafeler")
	if not cafes then
		return nil, nil
	end
	for _, cafe in cafes:GetChildren() do
		if cafe:IsA("Model") and cafe:GetAttribute("OwnerUserId") == player.UserId then
			local f = cafe:GetAttribute("InteriorFrame")
			if typeof(f) == "CFrame" then
				return cafe, f
			end
		end
	end
	return nil, nil
end

local function insideOwn(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cafe, f = ownCafe()
	if not root or not cafe or not f then
		return false
	end
	local p = f:PointToObjectSpace(root.Position)
	return p.X > -4
		and p.X < Decor.BOUNDS.maxX + 4
		and p.Z > -4
		and p.Z < Decor.BOUNDS.maxZ + 4
		and p.Y > -6
		and p.Y < 30
end

local function readLayout()
	local cafe = cafeModel
	if not cafe then
		return
	end
	local raw = cafe:GetAttribute("Duzen")
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			layout = decoded
		end
	end
end

local function itemDef(id: string): Decor.Item?
	return Decor.item(id)
end

-- Arayüz ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "YerlestirmeModu"
gui.ResetOnSpawn = false
gui.DisplayOrder = 12
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

-- üst şerit: başlık + ipucu + Done
local topBar = UiKit.surface(gui, "ui_ribbon", UDim2.fromOffset(560, 64), C.pink)
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 80) -- para göstergesinin altında
local title = UiKit.text(topBar, "Decorate Your Café", 26, C.white)
title.Size = UDim2.new(1, -40, 0, 34)
title.Position = UDim2.fromOffset(20, 4)
UiKit.whiteText(title, 2.5)
local hint = Instance.new("TextLabel")
hint.BackgroundTransparency = 1
hint.Font = UiKit.FONT
hint.TextSize = 15
hint.TextColor3 = C.white
hint.Size = UDim2.new(1, -40, 0, 20)
hint.Position = UDim2.fromOffset(20, 36)
hint.Text = "Pick something below, then tap the floor. Tap your furniture to move it."
hint.Parent = topBar
UiKit.whiteText(hint, 1.6)
local doneButton, doneHolder = UiKit.button(gui, "Done", C.mint, UDim2.fromOffset(130, 52), 22)
doneHolder.AnchorPoint = Vector2.new(1, 0)
doneHolder.Position = UDim2.new(1, -16, 0, 84)
-- şeridin sağ ucunda panellerdeki gibi pembe X: dekorasyon modundan çıkış (kullanıcı 2026-09-27)
local closeButton, closeHolder = UiKit.button(topBar, "X", C.hotPink, UDim2.fromOffset(58, 52), 30)
closeHolder.AnchorPoint = Vector2.new(1, 0.5)
closeHolder.Position = UDim2.new(1, 22, 0.5, -6)
closeHolder.ZIndex = 6
closeButton.ZIndex = 7

-- durum yazısı (neden konamaz)
local status = UiKit.surface(gui, "ui_plate", UDim2.fromOffset(380, 44), C.cream)
status.AnchorPoint = Vector2.new(0.5, 1)
status.Position = UDim2.new(0.5, 0, 1, -222)
status.Visible = false
local statusText = UiKit.text(status, "", 18)
statusText.Size = UDim2.new(1, -20, 1, -8)
statusText.Position = UDim2.fromOffset(10, 0)

-- tutma araçları (sağ alt): döndür, iptal, yerleştir (dokunmatik)
local tools = Instance.new("Frame")
tools.BackgroundTransparency = 1
tools.AnchorPoint = Vector2.new(1, 1)
tools.Position = UDim2.new(1, -16, 1, -222)
tools.Size = UDim2.fromOffset(150, 190)
tools.Visible = false
tools.Parent = gui
local toolsList = Instance.new("UIListLayout")
toolsList.Padding = UDim.new(0, 8)
toolsList.HorizontalAlignment = Enum.HorizontalAlignment.Right
toolsList.VerticalAlignment = Enum.VerticalAlignment.Bottom
toolsList.Parent = tools
local placeButton, placeHolder = UiKit.button(tools, "Place", C.mint, UDim2.fromOffset(140, 52), 22)
placeHolder.LayoutOrder = 3
local rotateButton, rotateHolder = UiKit.button(tools, "Rotate (R)", C.baby, UDim2.fromOffset(140, 48), 18)
rotateHolder.LayoutOrder = 1
local cancelButton, cancelHolder = UiKit.button(tools, "Cancel", C.pink, UDim2.fromOffset(140, 48), 18)
cancelHolder.LayoutOrder = 2

-- seçili eşya araçları (orta alt)
local selBar = Instance.new("Frame")
selBar.BackgroundTransparency = 1
selBar.AnchorPoint = Vector2.new(0.5, 1)
selBar.Position = UDim2.new(0.5, 0, 1, -222)
selBar.Size = UDim2.fromOffset(470, 56)
selBar.Visible = false
selBar.Parent = gui
local selList = Instance.new("UIListLayout")
selList.FillDirection = Enum.FillDirection.Horizontal
selList.HorizontalAlignment = Enum.HorizontalAlignment.Center
selList.Padding = UDim.new(0, 10)
selList.Parent = selBar
local moveButton, moveHolder = UiKit.button(selBar, "Move", C.butter, UDim2.fromOffset(140, 52), 20)
moveHolder.LayoutOrder = 1
local turnButton, turnHolder = UiKit.button(selBar, "Rotate", C.baby, UDim2.fromOffset(140, 52), 20)
turnHolder.LayoutOrder = 2
local storeButton, storeHolder = UiKit.button(selBar, "Store", C.pink, UDim2.fromOffset(140, 52), 20)
storeHolder.LayoutOrder = 3

-- alt raf: eşya kartları (yatay kaydırma)
local tray = UiKit.surface(gui, "ui_card", UDim2.new(1, -40, 0, 200), C.cream)
tray.AnchorPoint = Vector2.new(0.5, 1)
tray.Position = UDim2.new(0.5, 0, 1, -10)
-- sekmeler (rafın üstünde)
local tabRow = Instance.new("Frame")
tabRow.BackgroundTransparency = 1
tabRow.AnchorPoint = Vector2.new(0.5, 1)
tabRow.Position = UDim2.new(0.5, 0, 0, 4)
tabRow.Size = UDim2.new(1, -40, 0, 40)
tabRow.Parent = tray
local tabList = Instance.new("UIListLayout")
tabList.FillDirection = Enum.FillDirection.Horizontal
tabList.HorizontalAlignment = Enum.HorizontalAlignment.Left
tabList.Padding = UDim.new(0, 8)
tabList.Parent = tabRow
local tabButtons: { [string]: TextButton } = {}
local currentTab = "seat"
local renderTrayRef: () -> () = function() end
for i, c in DecorModels.CATEGORIES do
	local b, h = UiKit.button(tabRow, c.name, C.white, UDim2.fromOffset(118, 38), 16)
	h.LayoutOrder = i
	h.Rotation = if i % 2 == 0 then 1.5 else -1.5
	tabButtons[c.id] = b
	b.Activated:Connect(function()
		currentTab = c.id
		renderTrayRef()
	end)
end
local trayScroll = Instance.new("ScrollingFrame")
trayScroll.BackgroundTransparency = 1
trayScroll.BorderSizePixel = 0
trayScroll.Size = UDim2.new(1, -30, 1, -24)
trayScroll.Position = UDim2.fromOffset(15, 12)
trayScroll.ScrollingDirection = Enum.ScrollingDirection.X
trayScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
trayScroll.CanvasSize = UDim2.new()
trayScroll.ScrollBarThickness = 8
trayScroll.ScrollBarImageColor3 = C.pink
trayScroll.Parent = tray
local trayList = Instance.new("UIListLayout")
trayList.FillDirection = Enum.FillDirection.Horizontal
trayList.Padding = UDim.new(0, 10)
trayList.SortOrder = Enum.SortOrder.LayoutOrder
trayList.VerticalAlignment = Enum.VerticalAlignment.Center
trayList.Parent = trayScroll
local trayPad = Instance.new("UIPadding")
trayPad.PaddingLeft = UDim.new(0, 4)
trayPad.PaddingRight = UDim.new(0, 4)
trayPad.Parent = trayScroll

local function setStatus(text: string?, bad: boolean?)
	status.Visible = text ~= nil and text ~= ""
	statusText.Text = text or ""
	status.BackgroundColor3 = if bad then C.pink else C.cream
end

-- küçük 3B önizleme (kütüphane modeli ya da parça modeli)
local function thumb(parent: Instance, id: string, size: number): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = Color3.fromRGB(220, 210, 220)
	vp.LightColor = Color3.fromRGB(255, 250, 245)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.4)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	local def = itemDef(id)
	local m = def and DecorModels.create(id, def.w, def.d, kitFind)
	if m then
		m:PivotTo(CFrame.Angles(0, math.rad(200), 0))
		m.Parent = vp
		local cf, sz = m:GetBoundingBox()
		local r = sz.Magnitude / 2
		local dist = r / math.tan(math.rad(cam.FieldOfView / 2)) * 0.95
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.55, 0.6, -1).Unit * dist, cf.Position)
	end
	return vp
end

local function money(n: number): string
	return Economy.format(math.max(0, n))
end

local function storedCount(id: string): number
	local n = 0
	for _, s in stored do
		if s == id then
			n += 1
		end
	end
	return n
end

local startHolding: (string, boolean, number?, number?) -> ()

local function renderTray()
	for _, c in trayScroll:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for id2, b in tabButtons do
		b.BackgroundColor3 = if id2 == currentTab then C.butter else C.white
	end
	for i, e in catalog do
		local spec = DecorModels.SPECS[e.id]
		if not spec or (spec.cat or "decor") ~= currentTab then
			continue
		end
		local id = e.id
		local have = storedCount(id)
		local card = UiKit.card(trayScroll, if have > 0 then C.mint else C.white, UDim2.fromOffset(128, 160))
		card.LayoutOrder = if have > 0 then i else 100 + i
		card.Rotation = if i % 3 == 0 then 1.5 elseif i % 3 == 1 then -1.5 else 0.5
		local vp = thumb(card, id, 92)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.Position = UDim2.new(0.5, 0, 0, 6)
		local name = UiKit.text(card, DecorModels.name(id), 15)
		name.Size = UDim2.new(1, -10, 0, 20)
		name.Position = UDim2.fromOffset(5, 98)
		local sub = UiKit.text(card, "", 15, C.plumSoft)
		sub.Size = UDim2.new(1, -10, 0, 20)
		sub.Position = UDim2.fromOffset(5, 120)
		local usable = true
		if have > 0 then
			sub.Text = ("Place  (x%d)"):format(have)
			sub.TextColor3 = C.plum
		elseif e.locked then
			sub.Text = if e.rebirth then ("Rebirth %d"):format(e.rebirth) else ("Café tier %d"):format(e.tier or 1)
			usable = false
			local lock = UiKit.icon(card, "lock", 40)
			lock.AnchorPoint = Vector2.new(0.5, 0.5)
			lock.Position = UDim2.new(1, -18, 0, 20)
			lock.Rotation = 10
		elseif (e.owned or 0) >= (e.max or 1) then
			sub.Text = ("Max %d"):format(e.max or 1)
			usable = false
		else
			sub.Text = money(e.price or 0)
			sub.TextColor3 = if cash >= (e.price or 0) then C.plum else Color3.fromRGB(210, 90, 120)
			local coin = UiKit.icon(card, "coin", 26)
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			coin.Position = UDim2.new(0, 16, 0, 130)
		end
		if not usable then
			card.ImageTransparency = 0.25
			vp.ImageTransparency = 0.4
		end
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = card
		hit.Activated:Connect(function()
			UiKit.pop(card, 0.9)
			Sfx.play("click")
			if not usable then
				setStatus(sub.Text, true)
				return
			end
			if have <= 0 and cash < (e.price or 0) then
				setStatus("Not enough coins yet!", true)
				return
			end
			startHolding(id, have <= 0, nil, 0)
		end)
	end
end

renderTrayRef = renderTray

-- Hayalet ve seçim ---------------------------------------------------------------------------------

local function itemPrice(id: string): number
	for _, e in catalog do
		if e.id == id then
			return e.price or 0
		end
	end
	return 0
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	ghostKey = ""
	footprint.Parent = nil
end

local function footprintSize(item: Decor.Item, rot: number): (number, number)
	if rot % 2 == 1 then
		return item.d, item.w
	end
	return item.w, item.d
end

local function layoutWithout(index: number?): { Decor.LayoutItem }
	local out = {}
	for i, e in layout do
		if i ~= index then
			table.insert(out, { item = e.item, x = e.x, z = e.z, rot = e.rot })
		end
	end
	return out
end

local function updateGhost()
	local h = held
	local def = h and itemDef(h.item)
	local at = cursor
	if not h or not def or not at then
		clearGhost()
		return
	end
	local key = h.item .. ":" .. h.rot
	if ghostKey ~= key then
		if ghost then
			ghost:Destroy()
		end
		ghost = DecorModels.create(h.item, def.w, def.d, kitFind)
		ghostKey = key
		if ghost then
			ghostOffset = ghost:GetPivot()
			for _, d in ghost:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.Transparency = math.max(d.Transparency, 0.35)
				end
			end
			ghost.Parent = ghostFolder
		end
	end
	local fw, fd = footprintSize(def, h.rot)
	local placed, why = Decor.place(layoutWithout(h.index), h.item, at.x, at.z, h.rot)
	valid = placed ~= nil
	reason = why
	if ghost then
		local base = DecorModels.localFrame(at.x, at.z, h.rot, def.w, def.d)
		ghost:PivotTo(frame * base * ghostOffset) -- sunucu çizimiyle aynı (yükseklik, duvara yaslama)
	end
	if def.hang then
		-- duvar eşyası: duvarın üstünde ince bir pano
		local y = (DecorModels.SPECS[h.item] and DecorModels.SPECS[h.item].y) or 8
		local W, D = Decor.BOUNDS.maxX, Decor.BOUNDS.maxZ
		local cx, cz = (at.x + fw / 2) * CELL, (at.z + fd / 2) * CELL
		if h.rot == 0 then
			footprint.Size = Vector3.new(fw * CELL - 0.2, 3, 0.12)
			footprint.CFrame = frame * CFrame.new(cx, y, D - 0.1)
		elseif h.rot == 2 then
			footprint.Size = Vector3.new(fw * CELL - 0.2, 3, 0.12)
			footprint.CFrame = frame * CFrame.new(cx, y, 0.1)
		elseif h.rot == 1 then
			footprint.Size = Vector3.new(0.12, 3, fd * CELL - 0.2)
			footprint.CFrame = frame * CFrame.new(0.1, y, cz)
		else
			footprint.Size = Vector3.new(0.12, 3, fd * CELL - 0.2)
			footprint.CFrame = frame * CFrame.new(W - 0.1, y, cz)
		end
	else
		footprint.Size = Vector3.new(fw * CELL - 0.2, 0.08, fd * CELL - 0.2)
		footprint.CFrame = frame * CFrame.new((at.x + fw / 2) * CELL, 0.06, (at.z + fd / 2) * CELL)
	end
	footprint.Color = if valid then Color3.fromRGB(120, 230, 160) else Color3.fromRGB(255, 100, 120)
	footprint.Parent = ghostFolder
	if valid then
		setStatus(if h.buy then ("Buy & place: %s"):format(money(itemPrice(h.item))) else nil)
	else
		setStatus(REASONS[why or ""] or "Can't place here", true)
	end
end

local function decorFolder(): Instance?
	local cafe = cafeModel
	local interior = cafe and cafe:FindFirstChild("Ic")
	return interior and interior:FindFirstChild("Dekor")
end

local function decorModel(index: number): Model?
	local folder = decorFolder()
	if not folder then
		return nil
	end
	for _, d in folder:GetChildren() do
		if d:IsA("Model") and d:GetAttribute("DecorIndex") == index then
			return d
		end
	end
	return nil
end

local function selectItem(index: number?)
	selected = index
	local m = index and decorModel(index)
	selectBox.Adornee = m
	selBar.Visible = index ~= nil and held == nil
	if index then
		local e = layout[index]
		setStatus(e and DecorModels.name(e.item) or nil)
	else
		setStatus(nil)
	end
end

startHolding = function(id: string, buy: boolean, index: number?, rot: number?)
	held = { item = id, rot = rot or 0, buy = buy, index = index }
	selectItem(nil)
	tools.Visible = true
	placeHolder.Visible = UserInputService.TouchEnabled
	if index then
		local m = decorModel(index)
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0.7
				end
			end
		end
	end
	if not cursor then
		-- ekranın ortasına bakan hücreden başla
		cursor = { x = math.floor(Decor.GRID.w / 2) - 1, z = math.floor(Decor.GRID.d / 2) - 1 }
	end
	updateGhost()
end

local function restoreMoved()
	local h = held
	if h and h.index then
		local m = decorModel(h.index)
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0
				end
			end
		end
	end
end

local function stopHolding()
	restoreMoved()
	held = nil
	tools.Visible = false
	clearGhost()
	setStatus(nil)
end

local function confirmPlace()
	local h = held
	local at = cursor
	if not h or not at then
		return
	end
	updateGhost()
	if not valid then
		Sfx.play("click", 0.3)
		return
	end
	if h.index then
		actionRemote:FireServer({ kind = "moveDecor", index = h.index, x = at.x, z = at.z, rot = h.rot })
	else
		if h.buy then
			actionRemote:FireServer({ kind = "buyDecor", item = h.item })
		end
		actionRemote:FireServer({ kind = "placeDecor", item = h.item, x = at.x, z = at.z, rot = h.rot })
	end
	Sfx.play("pop")
	-- aynı eşyadan depoda daha varsa elde kalsın (art arda koymak kolay olsun); yoksa bırak
	local keep = not h.index and not h.buy and storedCount(h.item) > 1
	if keep then
		table.remove(stored, table.find(stored, h.item) :: number)
		held = { item = h.item, rot = h.rot, buy = false, index = nil }
	else
		stopHolding()
	end
end

local function rotateHeld()
	local h = held
	local def = h and itemDef(h.item)
	if h and not (def and def.hang) then
		h.rot = (h.rot + 1) % 4
		updateGhost()
	end
end

-- Aç / kapa --------------------------------------------------------------------------------------

local function setEnabled(on: boolean)
	if on == active then
		return
	end
	if on then
		local cafe, f = ownCafe()
		if not cafe or not f then
			return
		end
		cafeModel = cafe
		frame = f
		readLayout()
		active = true
		gui.Enabled = true
		UiKit.setBuilding(true)
		local menu = UiKit.root():FindFirstChild("SolMenu")
		if menu then
			(menu :: GuiObject).Visible = false
		end
		for _, g in gridLines do
			g.part.CFrame = f * g.at
		end
		ghostFolder.Parent = Workspace
		panelRequest:FireServer("decor")
		setStatus(nil)
	else
		stopHolding()
		selectItem(nil)
		active = false
		gui.Enabled = false
		UiKit.setBuilding(false)
		local menu = UiKit.root():FindFirstChild("SolMenu")
		if menu then
			(menu :: GuiObject).Visible = true
		end
		ghostFolder.Parent = nil
	end
end

-- Kendi kafesindeyken sol alt köşede kanepe ikonu (Decorate); menü ve kutu rafı arasındaki boşluk.
local decorZone =
	UiKit.zone(UiKit.root(), "DuzenleDugmesi", Vector2.new(0, 1), UDim2.new(0, 14, 1, -10), Vector2.new(110, 118))
decorZone.Visible = false
local decorIcon = Instance.new("ImageButton")
decorIcon.BackgroundTransparency = 1
decorIcon.Image = Icons.sofa or Icons.house or ""
decorIcon.Size = UDim2.fromOffset(100, 100)
decorIcon.Position = UDim2.fromOffset(5, 0)
decorIcon.Parent = decorZone
local decorLabel = UiKit.text(decorZone, "Decorate", 18, C.white)
decorLabel.Size = UDim2.new(1, 0, 0, 22)
decorLabel.Position = UDim2.fromOffset(0, 94)
UiKit.whiteText(decorLabel, 2.4)
UiKit.float(decorIcon, 3, 1.6, 0.7, 5)
decorIcon.Activated:Connect(function()
	UiKit.pop(decorIcon, 0.8)
	UiKit.signal("Yerlestir"):Fire()
end)

UiKit.signal("Yerlestir").Event:Connect(function()
	if insideOwn() then
		setEnabled(true)
	else
		-- önce kendi kafesine ışınla, sonra aç
		travelRemote:FireServer("cafe")
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 6 do
				task.wait(0.25)
				if insideOwn() then
					task.wait(0.4)
					setEnabled(true)
					return
				end
			end
		end)
	end
end)

doneButton.Activated:Connect(function()
	setEnabled(false)
end)
closeButton.Activated:Connect(function()
	Sfx.play("pop")
	setEnabled(false)
end)
cancelButton.Activated:Connect(function()
	stopHolding()
end)
rotateButton.Activated:Connect(rotateHeld)
placeButton.Activated:Connect(confirmPlace)
moveButton.Activated:Connect(function()
	local index = selected
	local e = index and layout[index]
	if index and e then
		startHolding(e.item, false, index, e.rot)
		cursor = { x = e.x, z = e.z }
		updateGhost()
	end
end)
turnButton.Activated:Connect(function()
	local index = selected
	local e = index and layout[index]
	if not index or not e then
		return
	end
	local rot = (e.rot + 1) % 4
	-- aynı yerde döndür; ayak izi değişirse (2 × 1) geçerli ilk kaydırmayı dene
	local without = layoutWithout(index)
	for _, off in { { 0, 0 }, { -1, 0 }, { 0, -1 }, { 1, 0 }, { 0, 1 } } do
		if Decor.place(without, e.item, e.x + off[1], e.z + off[2], rot) then
			actionRemote:FireServer({ kind = "moveDecor", index = index, x = e.x + off[1], z = e.z + off[2], rot = rot })
			Sfx.play("pop")
			selectItem(nil)
			return
		end
	end
	setStatus("No room to turn it here", true)
end)
storeButton.Activated:Connect(function()
	local index = selected
	if index then
		actionRemote:FireServer({ kind = "removeDecor", index = index })
		Sfx.play("click")
		selectItem(nil)
	end
end)

-- Girdi -----------------------------------------------------------------------------------------------

local function floorCell(screen: Vector2): ({ x: number, z: number }?, Vector3?)
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil, nil
	end
	local ray = camera:ScreenPointToRay(screen.X, screen.Y) -- girdi konumu üst çubuk hariç (GuiInset)
	-- zemin düzlemi (iç mekân y = 0)
	local o = frame:PointToObjectSpace(ray.Origin)
	local d = frame:VectorToObjectSpace(ray.Direction)
	if math.abs(d.Y) < 1e-4 then
		return nil, nil
	end
	local t = -o.Y / d.Y
	if t <= 0 then
		return nil, nil
	end
	local hit = o + d * t
	local h = held
	local def = h and itemDef(h.item)
	if h and def and def.hang then
		-- duvar eşyası: imlece en yakın duvar; eşya o duvara dayanır ve odaya bakar
		local W, D = Decor.GRID.w, Decor.GRID.d
		local cx, cz = math.clamp(hit.X / CELL, 0, W), math.clamp(hit.Z / CELL, 0, D)
		local dists = { D - cz, cx, cz, W - cx } -- rot 0 arka, 1 sol, 2 ön, 3 sağ
		local rot, best = 0, math.huge
		for r = 0, 3 do
			if dists[r + 1] < best then
				rot, best = r, dists[r + 1]
			end
		end
		h.rot = rot
		local along = if rot % 2 == 0 then cx else cz
		local len = if rot % 2 == 0 then W else D
		local a = math.clamp(math.floor(along - (def.w - 1) / 2), 0, len - def.w)
		if rot == 0 then
			return { x = a, z = D - 1 }, hit
		elseif rot == 1 then
			return { x = 0, z = a }, hit
		elseif rot == 2 then
			return { x = a, z = 0 }, hit
		end
		return { x = W - 1, z = a }, hit
	end
	local fw, fd = 1, 1
	if def and h then
		fw, fd = footprintSize(def, h.rot)
	end
	-- imleç ayak izinin ortasında
	local x = math.floor(hit.X / CELL - (fw - 1) / 2)
	local z = math.floor(hit.Z / CELL - (fd - 1) / 2)
	x = math.clamp(x, 0, Decor.GRID.w - fw)
	z = math.clamp(z, 0, Decor.GRID.d - fd)
	return { x = x, z = z }, hit
end

local function pickFurniture(screen: Vector2): number?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local ray = camera:ScreenPointToRay(screen.X, screen.Y) -- girdi konumu üst çubuk hariç (GuiInset)
	local folder = decorFolder()
	if not folder then
		return nil
	end
	-- yalnızca kafenin eşyaları (üstlerinde oturan kediler ve müşteriler seçimi engellemesin)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	local inst = result and result.Instance
	while inst and inst ~= Workspace do
		local index = inst:GetAttribute("DecorIndex")
		if type(index) == "number" and inst.Parent and inst.Parent.Name == "Dekor" then
			return index
		end
		inst = inst.Parent
	end
	return nil
end

UserInputService.InputChanged:Connect(function(input, processed)
	if not active or not held or processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local cell = floorCell(Vector2.new(input.Position.X, input.Position.Y))
		if cell and (not cursor or cell.x ~= cursor.x or cell.z ~= cursor.z) then
			cursor = cell
			updateGhost()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not active then
		return
	end
	if input.KeyCode == Enum.KeyCode.R and not processed then
		rotateHeld()
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Q then
		if held then
			stopHolding()
		end
		return
	end
	if processed then
		return
	end
	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
	local isTouch = input.UserInputType == Enum.UserInputType.Touch
	if not isClick and not isTouch then
		return
	end
	local screen = Vector2.new(input.Position.X, input.Position.Y)
	if held then
		local cell = floorCell(screen)
		if cell then
			cursor = cell
			updateGhost()
			if isClick then
				confirmPlace() -- fare: tıkla ve koy; dokunmatik: Place düğmesiyle onay
			end
		end
		return
	end
	selectItem(pickFurniture(screen))
end)

-- Sunucudan ----------------------------------------------------------------------------------------

panelData.OnClientEvent:Connect(function(kind: any, payload: any)
	if kind ~= "decor" or type(payload) ~= "table" then
		return
	end
	catalog = payload.catalog or {}
	stored = payload.stored or {}
	cash = payload.cash or 0
	if active then
		renderTray()
	end
end)

resultRemote.OnClientEvent:Connect(function(r)
	if not active or type(r) ~= "table" or r.action == "income" then
		return
	end
	if not r.ok and r.reason and REASONS[r.reason] then
		setStatus(REASONS[r.reason], true)
	elseif not r.ok and r.reason == "not_enough_cash" then
		setStatus("Not enough coins yet!", true)
	end
	panelRequest:FireServer("decor")
end)

local nextCheck = 0
RunService.Heartbeat:Connect(function()
	if not active then
		-- Decorate düğmesi yalnızca kendi kafesinde (saniyede 4 kontrol)
		local now = os.clock()
		if now > nextCheck then
			nextCheck = now + 0.25
			decorZone.Visible = insideOwn() and not UiKit.isPanelOpen()
		end
		return
	end
	decorZone.Visible = false
	local cafe = cafeModel
	if not cafe or not cafe.Parent or not insideOwn() then
		setEnabled(false)
		return
	end
	-- yerleşim değişti mi (sunucu "Duzen" özniteliği)
	local raw = cafe:GetAttribute("Duzen")
	if raw ~= lastDuzen then
		lastDuzen = raw
		readLayout()
		if held then
			updateGhost()
		end
		if selected and not layout[selected] then
			selectItem(nil)
		end
	end
	local cam = Workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		uiScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.2)
	end
end)
