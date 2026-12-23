--!strict

-- Coins, income, next goal, nine menu buttons, AUTO, chips, banner, and HUD toasts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local HudModel = require(script.Parent.Parent.Util.HudModel)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local UIKit = require(script.Parent.UIKit)

export type Hooks = {
	settings: () -> (),
	aquarium: () -> (),
	shop: () -> (),
	lakes: () -> (),
	quests: () -> (),
	index: () -> (),
	visit: () -> (),
	invite: () -> (),
	auto: () -> (),
	pets: () -> (),
	jobs: () -> (),
}

export type Handle = {
	showGain: (self: Handle, text: string, age: number) -> (),
	setBalances: (self: Handle, coins: string, income: string, goal: string, progress: number) -> (),
	setChips: (self: Handle, tide: string, weather: string, surging: string, boosts: string, night: string?) -> (),
	setAuto: (self: Handle, visible: boolean, on: boolean) -> (),
	setBanner: (self: Handle, text: string, tint: boolean) -> (),
	setToast: (self: Handle, text: string) -> (),
	step: (self: Handle, now: number, reduced: boolean, obscured: boolean) -> (),
	setShopScale: (self: Handle, scale: number, card: boolean) -> (),
	destroy: (self: Handle) -> (),
}

local HudScreen = {}

-- The two rails keep their source names so their art can be checked against the model.
function HudScreen.bindings(gui: ScreenGui, hooks: Hooks): { [string]: { panel: Frame, action: () -> () } }
	local left = gui.LeftMenu
	local right = gui.RightOffers
	return {
		Shop = { panel = left.ShopButton, action = hooks.shop },
		Aquarium = { panel = left.RewardsButton, action = hooks.aquarium },
		Quests = { panel = left.DailyButton, action = hooks.quests },
		Lakes = { panel = left.CodesButton, action = hooks.lakes },
		Jobs = { panel = left.LuckyWheelButton, action = hooks.jobs },
		Index = { panel = left.TimeButton, action = hooks.index },
		Pets = { panel = right.SpinsOffer, action = hooks.pets },
		Invite = { panel = right.SecretPackOffer, action = hooks.invite },
		Visit = { panel = right.CashOffer, action = hooks.visit },
		Settings = { panel = gui.SettingsButton, action = hooks.settings },
		Auto = { panel = gui.Auto, action = hooks.auto },
	}
end

local function setText(label: TextLabel, shadow: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
		shadow.Text = text
	end
end

function HudScreen.mount(parent: Instance, hooks: Hooks): Handle
	local Motion = require(script.Parent.Motion)
	local gui = ReplicatedStorage:WaitForChild("MainHUD"):Clone() :: ScreenGui
	local stack = UIKit.statusStack()
	local slots = stack:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	local views: { [string]: GuiObject } = {
		Coins = gui.Coins,
		Income = gui.Income,
		Goal = gui.Goal,
		Tide = gui.Tide,
		Surging = gui.Surging,
		Boosts = gui.Boosts,
		Status = stack,
	}
	local buttons = {}
	for name, binding in HudScreen.bindings(gui, hooks) do
		views[name] = binding.panel
		buttons[name] = UIKit.hudButton(binding.panel, binding.action)
	end
	local left, right = gui.LeftMenu, gui.RightOffers
	local coins, income = gui.Coins.Amount, gui.Income.Amount
	local coinShadow, incomeShadow = gui.Coins.AmountShadow, gui.Income.AmountShadow
	local gain, fill = gui.Coins.GainPopup, gui.Goal.Progress
	local goal, event, boosts = gui.Goal, gui.Tide, gui.Boosts
	local auto, banner, toast = gui.Auto, gui.Banner, gui.Toast
	local surging, tint = gui.Surging, gui.SecretTint
	local reduced, shopScale = true, 1
	local handle = {} :: Handle
	-- TextScaled shrinks the glyphs on phones but leaves fixed-width outlines behind.
	-- The model uses font-relative strokes on both layers.
	-- Use the full-width slot for a single notice on phones.
	local function fitNotices()
		local count = 0
		for _, child in stack:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				count += 1
			end
		end
		local area = stack.Size
		local columns = if area.X.Offset >= 280 or count > 4 then 2 else 1
		local rows = math.max(1, math.ceil(count / columns))
		slots.CellSize = UDim2.fromOffset(
			math.floor((area.X.Offset + 8) / columns) - 8,
			math.min(54, math.floor((area.Y.Offset + 8) / rows) - 8)
		)
	end
	local function watchNotice(child: Instance)
		if child:IsA("GuiObject") then
			child:GetPropertyChangedSignal("Visible"):Connect(fitNotices)
			fitNotices()
		end
	end
	local root, resize = UIKit.canvas(gui, function(plan)
		local compact = plan.kind ~= "desktop"
		for name, view in views do
			local box = plan.boxes[name]
			if view.Parent == left then
				UIKit.place(view, box, 14, plan.height / 2 - 190)
			elseif view.Parent == right then
				UIKit.place(view, box, plan.width - 160, plan.height / 2 - 250)
				local offer = view :: Frame
				offer.Shine.Size = UDim2.fromScale(1, 1)
				offer.Icon.Size = UDim2.fromScale(78 / 140, 78 / 140)
			else
				UIKit.place(view, box)
			end
		end
		fitNotices()
		for _, counter in { views.Coins, views.Income } do
			local inset = if compact then 38 else 68
			counter.CashIcon.Size = if compact
				then UDim2.fromOffset(36, 36)
				elseif counter == views.Coins then UDim2.fromOffset(67, 65)
				else UDim2.fromOffset(62, 54)
			for _, amount in { counter.Amount, counter.AmountShadow } do
				amount.Position = UDim2.new(0, inset, 0.5, amount.Position.Y.Offset)
				amount.Size = UDim2.new(1, -inset, 1, 0)
			end
		end
		left.LuckyWheelButton.Icon.Size = if plan.kind == "desktop"
			then UDim2.fromOffset(74, 74)
			else UDim2.fromOffset(46, 46)
	end)
	for _, view in views do
		if view.Parent ~= left and view.Parent ~= right then
			view.Parent = root
		end
	end
	left.Parent = root
	right.Parent = root
	banner.LayoutOrder, toast.LayoutOrder = 1, 2
	banner.Parent, toast.Parent = stack, stack
	-- The original toast reserved 68 px for an icon that is hidden in this game.
	-- Both notices now share the same centered text box in MainHUD.
	for _, child in stack:GetChildren() do
		watchNotice(child)
	end
	stack.ChildAdded:Connect(watchNotice)
	stack.ChildRemoved:Connect(fitNotices)

	-- Keep each message in its grid slot until the close tween finishes.
	local function notice(panel: Frame)
		local label = panel:FindFirstChild("Message") :: TextLabel
		local scale = panel:FindFirstChild("ToastScale") :: UIScale
		local open = false
		local generation = 0
		return function(text: string)
			local show = text ~= ""
			if show then
				label.Text = text
			end
			if show == open then
				return
			end
			open = show
			generation += 1
			if show then
				panel.Visible = true
				scale.Scale = 0.88
				Motion.play(scale, { Scale = 1 }, MotionPlan.openSec, reduced)
			else
				Motion.play(scale, { Scale = 0.88 }, MotionPlan.closeSec, reduced)
				local closing = generation
				task.delay(MotionPlan.seconds(MotionPlan.closeSec, reduced), function()
					if generation == closing then
						panel.Visible = false
					end
				end)
			end
		end
	end
	local showBanner, showToast = notice(banner), notice(toast)

	function handle:step(now: number, still: boolean, obscured: boolean)
		reduced = still
		gui.Enabled = not obscured
		for name, button in buttons do
			button.animate(now, still or obscured, if name == "Shop" then shopScale else 1)
		end
	end

	function handle:showGain(text: string, age: number)
		gain.Visible = not reduced and text ~= "" and age < 1
		if gain.Visible then
			gain.Text = text
			gain.Size = UDim2.new(1, -10, 0.48, 0)
			gain.Position = UDim2.fromOffset(6, -2 - 8 * age)
		end
	end

	function handle:setBalances(coinText: string, incomeText: string, goalText: string, progress: number)
		setText(coins, coinShadow, coinText)
		setText(income, incomeShadow, incomeText)
		setText(goal.Message, goal.MessageShadow, goalText)
		goal.Visible = goalText ~= ""
		fill.Size = UDim2.new(if progress == progress then math.clamp(progress, 0, 1) else 0, 0, 0, 6)
	end

	function handle:setChips(
		tideText: string,
		weatherText: string,
		surgingText: string,
		boostText: string,
		nightText: string?
	)
		setText(event.Message, event.MessageShadow, tideText)
		event.Weather.Text = HudModel.weatherLine(weatherText, nightText or "")
		event.Visible = tideText ~= "" or event.Weather.Text ~= ""
		surging.Text = surgingText
		views.Surging.Visible = surgingText ~= ""
		setText(boosts.Message, boosts.MessageShadow, boostText)
		views.Boosts.Visible = boostText ~= ""
	end

	function handle:setAuto(visible: boolean, on: boolean)
		auto.Visible = visible
		setText(auto.Label, auto.LabelShadow, if on then Strings.hud.autoOn else Strings.hud.auto)
	end

	function handle:setBanner(text: string, showTint: boolean)
		showBanner(text)
		tint.BackgroundTransparency = if showTint and not reduced then 0.82 else 1
	end

	function handle:setToast(text: string)
		showToast(text)
	end

	function handle:setShopScale(scale: number, card: boolean)
		shopScale = scale
		stack.Visible = not card
	end

	function handle:destroy()
		gui:Destroy()
	end

	handle:setChips("", "", "", "", "")
	gui.Parent = parent
	resize()
	return handle
end

return HudScreen
