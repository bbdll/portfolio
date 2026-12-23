--!strict
-- Işınlanma paneli (taslak v2.2 stili: krem panel, mürdüm kontur, Fredoka, basılabilir düğmeler) ve
-- geçiş kararması. Sol menü sütununda "Travel" düğmesi; panelde Cloud Lounge, kendi kafen, meydan.
-- Kural: aynı anda tek panel, hiçbir öğe üst üste binmez.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Uzak")
local travelRemote = remotes:WaitForChild("Isinla") :: RemoteEvent
local transitionRemote = remotes:WaitForChild("Gecis") :: RemoteEvent

local UiKit = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("UiKit"))
local UI = UiKit.C

local travelButton = UiKit.menuButton("Travel", "cloud", UI.baby, 10)

-- Panel (ortada, tek panel kuralı UiKit'te)
local panel, options = UiKit.panel("SeyahatPanel", "Where to?", Vector2.new(480, 380), nil, "cloud", UI.baby)
local optionList = Instance.new("UIListLayout")
optionList.Padding = UDim.new(0, 12)
optionList.SortOrder = Enum.SortOrder.LayoutOrder
optionList.Parent = options

local destinations = {
	{ id = "top", text = "Cloud Lounge", icon = "cloud", color = UI.lavender, tilt = -1.5 },
	{ id = "cafe", text = "My Café", icon = "catface", color = UI.pink, tilt = 1.5 },
	{ id = "plaza", text = "Plaza", icon = "heart", color = UI.mint, tilt = -1 },
}
for order, d in destinations do
	local b, holder = UiKit.button(options, d.text, d.color, UDim2.new(1, -16, 0, 74), 28)
	holder.LayoutOrder = order
	holder.Rotation = d.tilt
	b.TextXAlignment = Enum.TextXAlignment.Left
	UiKit.pad(b, 0, 0);
	(b:FindFirstChildOfClass("UIPadding") :: UIPadding).PaddingLeft = UDim.new(0, 84)
	local ic = UiKit.icon(b, d.icon, 66)
	ic.AnchorPoint = Vector2.new(0, 0.5)
	ic.Position = UDim2.new(0, -70, 0.5, 0)
	b.Activated:Connect(function()
		UiKit.closePanel(panel)
		travelRemote:FireServer(d.id)
	end)
end

travelButton.Activated:Connect(function()
	UiKit.togglePanel(panel)
end)

local gui = UiKit.root()

-- Geçiş kararması: sunucu ışınlamadan hemen önce gönderir.
local fade = Instance.new("Frame")
fade.Name = "Gecis"
fade.BackgroundColor3 = Color3.fromRGB(255, 222, 232)
fade.BackgroundTransparency = 1
fade.Size = UDim2.fromScale(1, 1)
fade.ZIndex = 50
fade.Visible = false
fade.Parent = gui
local paw = UiKit.icon(fade, "paw", 140)
paw.AnchorPoint = Vector2.new(0.5, 0.5)
paw.Position = UDim2.fromScale(0.5, 0.5)
paw.ImageTransparency = 1
paw.ZIndex = 51

local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "GecisKatmani"
fadeGui.IgnoreGuiInset = true
fadeGui.ResetOnSpawn = false
fadeGui.DisplayOrder = 100
fadeGui.Parent = gui.Parent
fade.Parent = fadeGui

transitionRemote.OnClientEvent:Connect(function()
	fade.Visible = true
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad)
	TweenService:Create(fade, info, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(paw, info, { ImageTransparency = 0 }):Play()
	task.wait(0.75)
	local out = TweenInfo.new(0.4, Enum.EasingStyle.Quad)
	TweenService:Create(fade, out, { BackgroundTransparency = 1 }):Play()
	local t = TweenService:Create(paw, out, { ImageTransparency = 1 })
	t:Play()
	t.Completed:Wait()
	fade.Visible = false
end)
