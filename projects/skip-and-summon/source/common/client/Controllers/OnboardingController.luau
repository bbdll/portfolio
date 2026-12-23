--!strict

-- Hand, arrow, and pulse for the server onboarding step. No dim layer, and nothing here eats taps.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Config.Strings)

local HUDController = require(script.Parent.HUDController)
local MenuController = require(script.Parent.MenuController)
local RevealController = require(script.Parent.RevealController)
local SkipController = require(script.Parent.SkipController)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local LayoutPlan = require(script.Parent.Parent.Util.LayoutPlan)
local OnboardingPlan = require(script.Parent.Parent.Util.OnboardingPlan)
local Presentation = require(script.Parent.Parent.Util.Presentation)
local PixelIcon = require(script.Parent.Parent.UI.PixelIcon)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local OnboardingController = {}

local beatKey = ""
local beatAt = 0
local lastInput = 0
local lastShow = 0
local replays = 0
local misses = 0
local hand: Frame? = nil
local handOrigin = UDim2.new()
local arrowGui: BillboardGui? = nil
local shopCard: Frame? = nil
local shopDismissed = false

local function cueNow()
	local state = ClientStore.get()
	local now = os.clock()
	local phase = SkipController.phase()
	local key = `{state.onboardingStep}:{phase}:{state.throwsDone}`
	if key ~= beatKey then
		beatKey = key
		beatAt = now
		replays = 0
		misses = 0
		lastShow = now
		shopDismissed = false
	end
	local paused = HUDController.windowOpen() or phase == "Flight" or phase == "Await" or phase == "Reveal"
	local idle = now - lastInput
	if OnboardingPlan.shouldReplay(idle, now - lastShow, replays, misses, paused) then
		replays += 1
		lastShow = now
		beatAt = now
	end
	local ageMs = (now - beatAt) * 1000
	return OnboardingPlan.cue({
		step = state.onboardingStep,
		throwsDone = state.throwsDone,
		phase = phase,
		coins = state.coins,
		reduced = HUDController.reduced(),
		ageMs = ageMs,
		menuOpen = HUDController.windowOpen(),
		revealOpen = RevealController.isOpen(),
		confirm = RevealController.confirming(),
	})
end

local function placeCue(gui: ScreenGui, cue: OnboardingPlan.Cue)
	local pointer = hand
	local marker = arrowGui
	if pointer == nil or marker == nil then
		return
	end
	local pulse = if cue.target == "skip" and cue.pulse then cue.pulseScale else 1
	local showShop = cue.target == "shop" and not shopDismissed
	local hint = if showShop then "" else cue.text
	SkipController.applyCue(hint, pulse, cue.highlight == "skip")
	local shopScale = if cue.target == "shop" and cue.pulse then cue.pulseScale else 1
	HUDController.setShopScale(shopScale, showShop)
	local revealScale = if cue.target == "place" or cue.target == "confirm" then cue.pulseScale else 1
	RevealController.setGuide(cue.highlight, revealScale)
	pointer.Visible = cue.hand
	if cue.hand then
		pointer.Position = handOrigin + UDim2.fromOffset(cue.handOffset, 0)
	end
	local tank: BasePart? = nil
	if cue.arrow then
		local plotId = ClientStore.get().plotId
		local map = Workspace:FindFirstChild("Map")
		local hub = if map ~= nil then map:FindFirstChild("Hub") else nil
		local houses = if hub ~= nil then hub:FindFirstChild("Plots") else nil
		local plot = if houses ~= nil then houses:FindFirstChild(`Plot{plotId}`) else nil
		local origin = if plot ~= nil then plot:FindFirstChild("TankOrigin") else nil
		if origin ~= nil and origin:IsA("BasePart") then
			tank = origin
		end
	end
	marker.Adornee = tank
	marker.Enabled = tank ~= nil
	marker.StudsOffset = Vector3.new(0, 6 + cue.arrowBob * 0.02, 0)
	local card = shopCard
	if card ~= nil then
		card.Visible = showShop
	end
	gui.Enabled = cue.hand or cue.arrow or hint ~= "" or showShop
end

function OnboardingController.init() end

function OnboardingController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	lastInput = os.clock()
	beatAt = lastInput
	lastShow = lastInput
	local gui = Instance.new("ScreenGui")
	gui.Name = "Guide"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	local card = Instance.new("Frame")
	local actions = Instance.new("Frame")
	local row = Instance.new("UIListLayout")
	local canvas, resize = UIKit.canvas(gui, function(plan)
		local box = plan.boxes.Hand
		handOrigin = UDim2.fromOffset(box.x, box.y)
		local area = plan.boxes.Status
		local layout = LayoutPlan.slate(plan)
		card.Size = UDim2.fromOffset(layout.width, 0)
		row.FillDirection = if layout.stack then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		actions.Size = UDim2.new(1, 0, 0, layout.height)
		for _, control in actions:GetChildren() do
			if control:IsA("TextButton") then
				control.Size = UDim2.fromOffset(layout.buttonW, layout.buttonH)
			end
		end
		card.Position = UDim2.fromOffset(area.x + area.w / 2, math.min(area.y, plan.height - layout.height - 96))
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	local pointer = Instance.new("Frame")
	pointer.Name = "Hand"
	pointer.Size = UDim2.fromOffset(32, 32)
	pointer.AnchorPoint = Vector2.new(0, 0)
	pointer.BackgroundTransparency = 1
	pointer.BorderSizePixel = 0
	pointer.Active = false
	pointer.Visible = false
	pointer.ZIndex = 2
	pointer.Parent = canvas
	PixelIcon.draw(pointer, "item_pointer", 32)
	local marker = Instance.new("BillboardGui")
	marker.Name = "TankArrow"
	marker.Size = UDim2.fromOffset(32, 32)
	marker.AlwaysOnTop = false
	marker.LightInfluence = 0
	marker.MaxDistance = 80
	marker.Enabled = false
	marker.Active = false
	marker.Parent = gui
	local arrowFace = Instance.new("Frame")
	arrowFace.Name = "Face"
	arrowFace.BackgroundTransparency = 1
	arrowFace.Size = UDim2.fromScale(1, 1)
	arrowFace.Parent = marker
	PixelIcon.draw(arrowFace, "item_arrow", 32)
	hand = pointer
	arrowGui = marker
	card.Name = "ShopCard"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = UIKit.hex(Presentation.paper)
	card.BorderSizePixel = 0
	card.Active = false
	card.Visible = false
	card.Parent = canvas
	resize()
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = UIKit.hex(Presentation.ink)
	cardStroke.Thickness = 2
	cardStroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.FillDirection = Enum.FillDirection.Vertical
	stack.Padding = UDim.new(0, 8)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Parent = card
	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.FontFace = UIKit.font("body")
	body.TextSize = 16
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextColor3 = UIKit.hex(Presentation.ink)
	body.Text = Strings.onboard.flatSlate
	body.Active = false
	body.LayoutOrder = 1
	body.Parent = card

	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 52)
	actions.Active = false
	actions.LayoutOrder = 2
	actions.Parent = card

	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 8)
	row.Parent = actions
	local function cardButton(label: string, order: number): TextButton
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0.5, -4, 0, 52)
		button.BackgroundColor3 = UIKit.hex(Presentation.ink)
		button.BorderSizePixel = 0
		button.FontFace = UIKit.font("label")
		button.TextSize = 16
		button.TextWrapped = true
		button.TextColor3 = UIKit.hex(Presentation.paper)
		button.Text = label
		button.AutoButtonColor = true
		button.LayoutOrder = order
		button.Parent = actions
		return button
	end
	local open = cardButton(Strings.shop.open, 1)
	local dismiss = cardButton(Strings.shop.close, 2)
	open.Activated:Connect(function()
		shopDismissed = true
		card.Visible = false
		MenuController.open("Shop")
	end)
	dismiss.Activated:Connect(function()
		shopDismissed = true
		card.Visible = false
	end)
	shopCard = card
	resize()
	SkipController.bindMiss(function()
		misses += 1
	end)
	UserInputService.InputBegan:Connect(function()
		lastInput = os.clock()
	end)
	RunService.Heartbeat:Connect(function()
		placeCue(gui, cueNow())
	end)
end

return OnboardingController
