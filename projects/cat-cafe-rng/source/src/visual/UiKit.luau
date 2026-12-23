--!strict
-- Ortak arayüz kiti (istemci): renkler, Fredoka, basılabilir düğme, ekran ölçeği ve tek panel kuralı.
-- Bütün istemci arayüzleri bunu kullanır; modül istemcide tek kopya olduğu için panel yöneticisi ve
-- sol menü sütunu paylaşılır. Kural: hiçbir öğe üst üste binmez (sabit bölgeler), aynı anda tek panel.
-- Tasarım 1280 × 720 referansında piksel ölçüsüyle; her bölgenin UIScale'i ekrana göre ayarlanır.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Icons = require(script.Parent:WaitForChild("UiIcons"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UiKit = {}

UiKit.C = {
	cream = Color3.fromRGB(255, 248, 236),
	plum = Color3.fromRGB(92, 58, 82),
	plumSoft = Color3.fromRGB(150, 110, 140),
	pink = Color3.fromRGB(255, 170, 190),
	hotPink = Color3.fromRGB(255, 120, 160),
	lavender = Color3.fromRGB(206, 190, 240),
	mint = Color3.fromRGB(176, 226, 200),
	baby = Color3.fromRGB(186, 222, 250),
	butter = Color3.fromRGB(255, 226, 150),
	peach = Color3.fromRGB(255, 205, 178),
	white = Color3.fromRGB(255, 255, 255),
	grey = Color3.fromRGB(205, 198, 204),
	gold = Color3.fromRGB(255, 200, 80),
}
UiKit.FONT = Enum.Font.FredokaOne
UiKit.REF = Vector2.new(1280, 720)

-- Nadirlik renkleri (kutu açılışı, bildirim)
UiKit.TIER = {
	Common = Color3.fromRGB(200, 196, 204),
	Uncommon = Color3.fromRGB(140, 214, 150),
	Rare = Color3.fromRGB(120, 180, 255),
	Epic = Color3.fromRGB(190, 130, 255),
	Legendary = Color3.fromRGB(255, 196, 70),
	Mythic = Color3.fromRGB(255, 110, 150),
	Secret = Color3.fromRGB(70, 60, 90),
	Divine = Color3.fromRGB(255, 240, 170),
	Celestial = Color3.fromRGB(130, 220, 255),
	Unique = Color3.fromRGB(255, 150, 230),
} :: { [string]: Color3 }

local player = Players.LocalPlayer

function UiKit.corner(parent: Instance, radius: number): UICorner
	local c = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner") -- varsa yeniden kullan
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function UiKit.stroke(parent: Instance, thickness: number, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UiKit.C.plum
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UiKit.pad(parent: Instance, x: number, y: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, x)
	p.PaddingRight = UDim.new(0, x)
	p.PaddingTop = UDim.new(0, y)
	p.PaddingBottom = UDim.new(0, y)
	p.Parent = parent
end

-- Metin: Fredoka, mürdüm, beyaz kontur (okunaklı). size: yazı boyu (px, ölçek öncesi).
function UiKit.text(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = UiKit.FONT
	t.Text = text
	t.TextSize = size
	t.TextColor3 = color or UiKit.C.plum
	t.TextWrapped = true
	t.Size = UDim2.fromScale(1, 1)
	t.Parent = parent
	return t
end

-- Rengin koyu tonu (kenar ve gölge için; mürdüme doğru).
function UiKit.darker(c: Color3, k: number): Color3
	return c:Lerp(Color3.fromRGB(78, 44, 76), k)
end

-- Beyaz, koyu konturlu yazı (Roblox simülatörlerindeki gibi her zeminde okunur).
function UiKit.whiteText(label: TextLabel | TextButton, thickness: number?)
	label.TextColor3 = UiKit.C.white
	local s = Instance.new("UIStroke")
	s.Name = "YaziKontur"
	s.Color = UiKit.C.plum
	s.Thickness = thickness or 2.4
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = label
end

-- Blender yüzeyleri (9-slice): görsel ölçüsü ve esneyen orta bölge. scale: köşelerin ekrandaki oranı.
UiKit.SLICES = {
	ui_btn = { center = Rect.new(80, 85, 304, 115), scale = 0.34 },
	ui_card = { center = Rect.new(70, 80, 250, 240), scale = 0.4 },
	ui_plate = { center = Rect.new(70, 70, 350, 80), scale = 0.36 },
	ui_ribbon = { center = Rect.new(120, 60, 360, 90), scale = 0.42 },
	ui_panel = { center = Rect.new(190, 260, 410, 560), scale = 0.5 },
} :: { [string]: { center: Rect, scale: number } }

-- Yüzey: esneyen Blender görseli, ImageColor3 ile boyanır. BackgroundColor3 atanırsa boya ona uyar
-- (eski Frame kodu da çalışsın diye).
function UiKit.surface(parent: Instance, name: string, size: UDim2, tint: Color3?, scale: number?): ImageLabel
	local spec = UiKit.SLICES[name]
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BackgroundColor3 = tint or Color3.new(1, 1, 1)
	i.Image = Icons[name] or ""
	i.ImageColor3 = tint or Color3.new(1, 1, 1)
	i.ScaleType = Enum.ScaleType.Slice
	i.SliceCenter = spec.center
	i.SliceScale = scale or spec.scale
	i.Size = size
	i:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		i.ImageColor3 = i.BackgroundColor3
	end)
	i.Parent = parent
	return i
end

-- Şeker düğme: Blender levhası (renkle boyanır), beyaz konturlu yazı, basınca küçülür ve iner.
-- Dönen: (düğme, tutucu). düğme.BackgroundColor3 atanınca levhanın rengi değişir.
function UiKit.button(
	parent: Instance,
	text: string,
	color: Color3,
	size: UDim2,
	textSize: number?
): (TextButton, Frame)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.BorderSizePixel = 0
	holder.Parent = parent
	local bg = UiKit.surface(holder, "ui_btn", UDim2.fromScale(1, 1), color)
	bg.Name = "Zemin"
	local b = Instance.new("TextButton")
	b.Name = "Dugme"
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BackgroundColor3 = color
	b.Size = UDim2.new(1, 0, 1, -7) -- alttaki kalınlık hariç üst yüz
	b.Font = UiKit.FONT
	b.Text = text
	b.TextSize = textSize or 22
	b.TextWrapped = true
	b.BorderSizePixel = 0
	b.ZIndex = 2
	UiKit.whiteText(b, 2.2)
	b.Parent = holder
	local press = Instance.new("UIScale")
	press.Name = "Basma"
	press.Parent = holder
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		bg.ImageColor3 = b.BackgroundColor3
	end)
	b:GetPropertyChangedSignal("ZIndex"):Connect(function()
		bg.ZIndex = math.max(1, b.ZIndex - 1)
	end)
	local function up()
		press.Scale = 1
	end
	b.MouseButton1Down:Connect(function()
		press.Scale = 0.93
		Sfx.play("click")
	end)
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
	b.MouseEnter:Connect(function()
		press.Scale = 1.04
	end)
	return b, holder
end

-- Kart: Blender kart yüzeyi (renkle boyanır). Dönen yüzey bir ImageLabel'dır; çocukları üstüne konur.
function UiKit.card(parent: Instance, color: Color3, size: UDim2): ImageLabel
	local height = size.Y.Offset
	return UiKit.surface(parent, if height > 0 and height <= 48 then "ui_plate" else "ui_card", size, color)
end

-- Kısa "zıplama" (ölçek 0.85 → 1).
function UiKit.pop(object: GuiObject, from: number?)
	local scale = object:FindFirstChild("PopScale") :: UIScale?
	if not scale then
		local made = Instance.new("UIScale")
		made.Name = "PopScale"
		made.Parent = object
		scale = made
	end
	local s = scale :: UIScale
	s.Scale = from or 0.85
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- İkon (Blender render'ı). size: kenar (px, ölçek öncesi).
function UiKit.icon(parent: Instance, name: string, size: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = Icons[name] or ""
	i.ScaleType = Enum.ScaleType.Fit
	i.Size = UDim2.fromOffset(size, size)
	i.Parent = parent
	return i
end

-- Kedi kulakları: gövdenin arkasında iki yuvarlatılmış eşkenar dörtgen (üst yarısı görünür) + pembe iç.
-- body ile aynı kapta, body'den önce çizilir (ZIndex bir eksik). spread: kulakların kenardan uzaklığı.
function UiKit.ears(body: GuiObject, size: number, color: Color3?, inner: Color3?, spread: number?)
	local parent = body.Parent :: Instance
	local z = body.ZIndex
	for _, side in { -1, 1 } do
		local e = Instance.new("Frame")
		e.Name = "Kulak"
		e.BackgroundColor3 = color or body.BackgroundColor3
		e.AnchorPoint = Vector2.new(0.5, 0.5)
		e.Size = UDim2.fromOffset(size, size)
		e.Rotation = 45 + side * 12
		e.ZIndex = z - 1
		local x = if side < 0 then 0 else 1
		local off = (spread or size * 0.9) * -side
		e.Position = UDim2.new(
			body.Position.X.Scale + (x - body.AnchorPoint.X) * body.Size.X.Scale,
			body.Position.X.Offset + (x - body.AnchorPoint.X) * body.Size.X.Offset + off,
			body.Position.Y.Scale - body.AnchorPoint.Y * body.Size.Y.Scale,
			body.Position.Y.Offset - body.AnchorPoint.Y * body.Size.Y.Offset + size * 0.18
		)
		UiKit.corner(e, math.floor(size * 0.28))
		UiKit.stroke(e, 3)
		local i = Instance.new("Frame")
		i.Name = "Ic"
		i.BackgroundColor3 = inner or UiKit.C.pink
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.Position = UDim2.fromScale(0.42, 0.42)
		i.Size = UDim2.fromScale(0.5, 0.5)
		i.ZIndex = z - 1
		UiKit.corner(i, math.floor(size * 0.14))
		i.Parent = e
		e.Parent = parent
	end
end

-- Süzülme: nesne taban konumu çevresinde yavaşça iner kalkar (ve hafif sallanır). Canlı, dağınık his.
type Floater = { obj: GuiObject, base: UDim2, rot: number, amp: number, speed: number, phase: number, sway: number }
local floaters: { Floater } = {}

function UiKit.float(obj: GuiObject, amp: number?, speed: number?, phase: number?, sway: number?)
	table.insert(floaters, {
		obj = obj,
		base = obj.Position,
		rot = obj.Rotation,
		amp = amp or 3,
		speed = speed or 1.6,
		phase = phase or math.random() * math.pi * 2,
		sway = sway or 0,
	})
end

-- Taban konumu değişince (yeniden yerleşim) güncelle.
function UiKit.rebase(obj: GuiObject, position: UDim2)
	for _, f in floaters do
		if f.obj == obj then
			f.base = position
		end
	end
	obj.Position = position
end

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i = #floaters, 1, -1 do
		local f = floaters[i]
		if f.obj.Parent == nil then
			table.remove(floaters, i)
		else
			local y = math.sin(t * f.speed + f.phase) * f.amp
			f.obj.Position = f.base + UDim2.fromOffset(0, y)
			if f.sway ~= 0 then
				f.obj.Rotation = f.rot + math.sin(t * f.speed * 0.7 + f.phase) * f.sway
			end
		end
	end
end)

-- Ekran ölçeği ------------------------------------------------------------------------------------

local scales: { UIScale } = {}
local current = 1

local function viewportScale(): number
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else UiKit.REF
	return math.clamp(math.min(size.X / UiKit.REF.X, size.Y / UiKit.REF.Y), 0.5, 1.5)
end

local fitLeftMenu: () -> () = function() end

local function refresh()
	current = viewportScale()
	for _, s in scales do
		s.Scale = current
	end
	fitLeftMenu()
end

-- Bölge: ekranın bir noktasına sabitlenmiş, kendi UIScale'i olan kap (bölgeler çakışmaz).
function UiKit.zone(parent: Instance, name: string, anchor: Vector2, position: UDim2, size: Vector2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = anchor
	f.Position = position
	f.Size = UDim2.fromOffset(size.X, size.Y)
	local s = Instance.new("UIScale")
	s.Scale = current
	s.Parent = f
	table.insert(scales, s)
	f.Parent = parent
	return f
end

do
	local function bind()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
		end
		refresh()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bind)
	bind()
end

-- Ortak kök ve sol menü ---------------------------------------------------------------------------

local root: ScreenGui? = nil
local leftMenu: Frame? = nil

-- Sol menü, sol üstteki müzik/hediye bölgeleri (y 6 + 80) ile sol alttaki Decorate düğmesi (118 + 10) arasına
-- sığdırılır: kısa ekranlarda (telefon yatay, Studio) kendi ölçeği küçülür, hiçbir öğe üst üste binmez.
local MENU_H = 470
fitLeftMenu = function()
	local menu = leftMenu
	local gui = root
	if not menu or not gui then
		return
	end
	local h = gui.AbsoluteSize.Y
	if h <= 0 then
		return
	end
	local s = current
	local top = 6 + 80 * s + 6
	local bottom = h - 10 - 118 * s - 6
	local avail = math.max(bottom - top, 120)
	local ms = math.min(s, avail / MENU_H)
	local scale = menu:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = ms
	end
	menu.AnchorPoint = Vector2.new(0, 0)
	menu.Position = UDim2.new(0, 8, 0, top + math.max(0, (avail - MENU_H * ms) / 2))
end

function UiKit.root(): ScreenGui
	if root then
		return root
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "KediArayuz"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	root = gui
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLeftMenu)
	return gui
end

-- Sol menü: ikonun kendisi düğmedir (kutu/çerçeve yok); altında beyaz konturlu yazı. İki sütun, dört sıra.
local menuCount = 0
function UiKit.menuButton(text: string, icon: string, _color: Color3, order: number): (ImageButton, Frame)
	if not leftMenu then
		local zone =
			UiKit.zone(UiKit.root(), "SolMenu", Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, -20), Vector2.new(188, 470))
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(90, 88) -- 5 satır (Pets eklendi)
		grid.CellPadding = UDim2.fromOffset(4, 4)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.VerticalAlignment = Enum.VerticalAlignment.Center
		grid.FillDirectionMaxCells = 2
		grid.Parent = zone
		leftMenu = zone
		fitLeftMenu()
	end
	menuCount += 1
	local slot = Instance.new("Frame")
	slot.Name = text
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = order
	slot.Parent = leftMenu :: Frame
	local b = Instance.new("ImageButton")
	b.Name = "Dugme"
	b.BackgroundTransparency = 1
	b.Image = Icons[icon] or ""
	b.ScaleType = Enum.ScaleType.Fit
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(0.5, 0, 0, 34)
	b.Size = UDim2.fromOffset(74, 74)
	b.Parent = slot
	local press = Instance.new("UIScale")
	press.Parent = b
	b.MouseEnter:Connect(function()
		TweenService:Create(press, TweenInfo.new(0.15), { Scale = 1.12 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(press, TweenInfo.new(0.15), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		press.Scale = 0.9
		Sfx.play("click")
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(press, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	local tag = Instance.new("TextLabel")
	tag.Name = "Etiket"
	tag.BackgroundTransparency = 1
	tag.AnchorPoint = Vector2.new(0.5, 1)
	tag.Position = UDim2.new(0.5, 0, 1, 0)
	tag.Size = UDim2.fromOffset(94, 22)
	tag.Font = UiKit.FONT
	tag.Text = text
	tag.TextSize = 17
	UiKit.whiteText(tag, 2.4)
	tag.Parent = slot
	UiKit.float(b, 2.5, 1.3 + menuCount * 0.17, menuCount * 1.3, 3)
	return b, slot
end

-- Tek panel kuralı --------------------------------------------------------------------------------

local openPanel: GuiObject? = nil
local panelListeners: { () -> () } = {}

function UiKit.isPanelOpen(): boolean
	return openPanel ~= nil and (openPanel :: GuiObject).Visible
end

-- Yerleştirme modu açıkken HUD'un alt kısmı (raf, sağ sütun, sol menü) gizlenir.
local building = false
function UiKit.isBuilding(): boolean
	return building
end

function UiKit.onPanelChanged(callback: () -> ())
	table.insert(panelListeners, callback)
end

local function notify()
	for _, cb in panelListeners do
		task.spawn(cb)
	end
end

function UiKit.setBuilding(on: boolean)
	building = on
	notify()
end

function UiKit.openPanel(panel: GuiObject)
	if openPanel and openPanel ~= panel then
		(openPanel :: GuiObject).Visible = false
	end
	openPanel = panel
	panel.Visible = true
	UiKit.pop(panel, 0.9)
	notify()
end

-- İstemci betikleri arası sinyal (aynı modül örneği paylaşılır): ör. "Yerlestir" → yerleştirme modu.
local signals: { [string]: BindableEvent } = {}
function UiKit.signal(name: string): BindableEvent
	local s = signals[name]
	if not s then
		s = Instance.new("BindableEvent")
		signals[name] = s
	end
	return s :: BindableEvent
end

function UiKit.closePanel(panel: GuiObject)
	panel.Visible = false
	if openPanel == panel then
		openPanel = nil
	end
	notify()
end

function UiKit.togglePanel(panel: GuiObject)
	if panel.Visible then
		UiKit.closePanel(panel)
	else
		UiKit.openPanel(panel)
	end
end

-- Ortada panel kabuğu (krem, mürdüm kontur, başlık, kapat düğmesi). Dönen: (panel, içerik).
-- Karartma: panel açıkken arkası loşlaşır; dışına dokununca panel kapanır.
local dimmer: TextButton? = nil
local function ensureDimmer(): TextButton
	if dimmer then
		return dimmer
	end
	local d = Instance.new("TextButton")
	d.Name = "PanelKarartma"
	d.AutoButtonColor = false
	d.Text = ""
	d.BackgroundColor3 = Color3.fromRGB(60, 36, 62)
	d.BackgroundTransparency = 0.55
	d.Size = UDim2.new(1, 0, 1, 120) -- üst çubuğun arkası da kararsın
	d.Position = UDim2.fromOffset(0, -120)
	d.Visible = false
	d.ZIndex = 4 -- HUD bölgelerinin (1) üstünde, açık panelin (5) altında
	d.Parent = UiKit.root()
	d.Activated:Connect(function()
		if openPanel then
			UiKit.closePanel(openPanel :: GuiObject)
		end
	end)
	dimmer = d
	return d
end
UiKit.onPanelChanged(function()
	local d = ensureDimmer()
	d.Visible = UiKit.isPanelOpen() and (openPanel :: GuiObject).Name ~= "Cevrimdisi"
end)

-- Panel kabuğu: Blender kulaklı panel yüzeyi (9-slice), ikonlu başlık kurdelesi (panel rengiyle boyanır),
-- kapat düğmesi. Dönen: (panel, içerik). Büyük paneller ekranın çoğunu kaplar.
function UiKit.panel(
	name: string,
	title: string,
	size: Vector2,
	position: UDim2?,
	icon: string?,
	color: Color3?
): (Frame, Frame)
	ensureDimmer()
	local zone = UiKit.zone(UiKit.root(), name, Vector2.new(0.5, 0.5), position or UDim2.fromScale(0.5, 0.5), size)
	zone.Visible = false
	zone.ZIndex = 5
	-- yüzey kulaklarla birlikte panelin biraz dışına taşar (kulaklar üstte)
	local body = UiKit.surface(zone, "ui_panel", UDim2.new(1, 24, 1, 70), nil)
	body.Name = "Govde"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.new(0.5, 0, 1, 14)
	body.ZIndex = 2
	local ribbon =
		UiKit.surface(zone, "ui_ribbon", UDim2.fromOffset(math.max(300, #title * 19 + 170), 84), color or UiKit.C.pink)
	ribbon.Name = "Kurdele"
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.new(0.5, 0, 0, 2)
	ribbon.ZIndex = 4
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Font = UiKit.FONT
	head.Text = title
	head.TextSize = 34
	head.Size = UDim2.new(1, -150, 1, -16)
	head.Position = UDim2.fromOffset(if icon then 104 else 60, 4)
	head.TextXAlignment = Enum.TextXAlignment.Center
	head.ZIndex = 5
	UiKit.whiteText(head, 3)
	head.Parent = ribbon
	if icon then
		local ic = UiKit.icon(ribbon, icon, 96)
		ic.Name = "BaslikIkon"
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.new(0, 70, 0.5, -6)
		ic.Rotation = -10
		ic.ZIndex = 6
		UiKit.float(ic, 2.5, 1.6, 0.7, 5)
	end
	local close, closeHolder = UiKit.button(zone, "X", UiKit.C.hotPink, UDim2.fromOffset(62, 56), 30)
	closeHolder.ZIndex = 6
	close.ZIndex = 7
	closeHolder.AnchorPoint = Vector2.new(1, 0.5)
	closeHolder.Position = UDim2.new(1, 6, 0, 10)
	close.Activated:Connect(function()
		UiKit.closePanel(zone)
	end)
	local content = Instance.new("Frame")
	content.Name = "Icerik"
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(34, 56)
	content.Size = UDim2.new(1, -68, 1, -80)
	content.ZIndex = 3
	content.Parent = zone
	return zone, content
end

return UiKit
