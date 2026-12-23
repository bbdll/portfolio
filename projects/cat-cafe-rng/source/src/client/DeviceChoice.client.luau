--!strict
-- Oyun başı cihaz seçimi: ilk girişte "Phone" / "Computer" kartları (cihaza göre önerilen parlar). Seçim
-- hemen uygulanır (Graphics) ve kaydedilir (setDevice → "Cihaz" özniteliği); sol menüdeki "Graphics"
-- düğmesiyle sonradan değişir. Tanıtım cutscene'i seçim yapılınca başlar (Juice).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Uzak")
local actionRemote = remotes:WaitForChild("Eylem") :: RemoteEvent

local Visual = ReplicatedStorage:WaitForChild("Visual")
local UiKit = require(Visual:WaitForChild("UiKit"))
local Graphics = require(Visual:WaitForChild("Graphics"))
local Icons = require(Visual:WaitForChild("UiIcons"))
local C = UiKit.C

local CHOICES = {
	{ id = "phone", title = "Phone", note = "Light graphics,\nsmooth on mobile", color = C.pink, tilt = -2 },
	{ id = "pc", title = "Computer", note = "Full graphics,\nall the sparkle", color = C.lavender, tilt = 2 },
}

local panel, content = UiKit.panel("CihazPanel", "How do you play?", Vector2.new(600, 400), nil, nil, C.lavender)
local row = Instance.new("UIListLayout")
row.FillDirection = Enum.FillDirection.Horizontal
row.HorizontalAlignment = Enum.HorizontalAlignment.Center
row.VerticalAlignment = Enum.VerticalAlignment.Center
row.Padding = UDim.new(0, 26)
row.SortOrder = Enum.SortOrder.LayoutOrder
row.Parent = content

local cards: { [string]: { card: ImageLabel, ring: UIStroke, badge: TextLabel } } = {}
local chosen = false
local asking = false -- ilk giriş seçimi ekranda

local function refresh()
	local suggested = Graphics.suggest()
	for id, c in cards do
		c.ring.Enabled = id == Graphics.profile
		c.badge.Visible = id == suggested
	end
end

local function choose(id: string)
	chosen = true
	Graphics.set(id)
	if player:GetAttribute("Cihaz") ~= id then
		actionRemote:FireServer({ kind = "setDevice", device = id })
	end
	refresh()
	UiKit.closePanel(panel)
end

for i, choice in CHOICES do
	local card = UiKit.card(content, choice.color, UDim2.fromOffset(240, 290))
	card.LayoutOrder = i
	card.Rotation = choice.tilt
	local ring = Instance.new("UIStroke")
	ring.Thickness = 5
	ring.Color = C.hotPink
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Enabled = false
	ring.Parent = card
	local icon = UiKit.icon(card, choice.id, 150)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 14)
	icon.ZIndex = card.ZIndex + 1
	UiKit.float(icon, 3, 1.5, i * 1.7, 4)
	local title = UiKit.text(card, choice.title, 34, C.white)
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 168)
	title.Size = UDim2.new(1, -20, 0, 40)
	title.ZIndex = card.ZIndex + 1
	UiKit.whiteText(title, 3)
	local note = UiKit.text(card, choice.note, 19)
	note.AnchorPoint = Vector2.new(0.5, 0)
	note.Position = UDim2.new(0.5, 0, 0, 210)
	note.Size = UDim2.new(1, -24, 0, 52)
	note.ZIndex = card.ZIndex + 1
	local badge = UiKit.text(card, "Recommended", 18, C.white)
	badge.BackgroundColor3 = C.hotPink
	badge.BackgroundTransparency = 0
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(0.5, 0, 0, 0)
	badge.Size = UDim2.fromOffset(150, 30)
	badge.ZIndex = card.ZIndex + 3
	badge.Visible = false
	UiKit.corner(badge, 15)
	UiKit.stroke(badge, 2.5)
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = card.ZIndex + 4
	hit.Parent = card
	hit.Activated:Connect(function()
		UiKit.pop(card, 0.9)
		choose(choice.id)
	end)
	cards[choice.id] = { card = card, ring = ring, badge = badge }
end

-- Sol menü: "Graphics" (ikon seçili profili gösterir; ızgaradaki boş onuncu yuva)
local button = UiKit.menuButton("Graphics", "pc", C.lavender, 90)
button.Activated:Connect(function()
	refresh()
	UiKit.togglePanel(panel)
end)
Graphics.changed:Connect(function(profile: string)
	button.Image = Icons[profile] or ""
	refresh()
end)

-- Kapat (X / karartma) ile seçmeden çıkılırsa öneri kaydedilir; bir daha sorulmaz, menüden değişir. Başka bir
-- panel (ör. depo dolu → My Cats) öne geçtiyse o kapanınca seçim ekranı geri gelir.
local displaced = false
UiKit.onPanelChanged(function()
	if not asking or chosen or panel.Visible then
		return
	end
	if UiKit.isPanelOpen() then
		displaced = true
		return
	end
	if displaced then
		displaced = false
		task.defer(UiKit.openPanel, panel)
		return
	end
	choose(Graphics.suggest())
end)

-- Açılış: kayıttaki seçim ya da (ilk giriş) öneriyle başla ve seçtir.
local t0 = os.clock()
while player:GetAttribute("Cihaz") == nil and os.clock() - t0 < 20 do
	task.wait(0.25)
end
local saved = player:GetAttribute("Cihaz")
if saved == "phone" or saved == "pc" then
	chosen = true
	Graphics.set(saved)
else
	Graphics.set(Graphics.suggest())
	if saved == "" then
		refresh()
		asking = true
		UiKit.openPanel(panel)
	end
end
