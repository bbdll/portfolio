--!strict

-- Catch card. Odds text and rarity colors are passed in from RevealView.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Presentation = require(script.Parent.Parent.Util.Presentation)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local UIKit = require(script.Parent.UIKit)

export type Hooks = {
	outside: () -> (),
	close: () -> (),
	place: () -> (),
	keep: () -> (),
	sell: () -> (),
	confirmPlace: () -> (),
	cancel: () -> (),
	confirmSell: () -> (),
	swap: () -> (),
	keepBucket: () -> (),
	replay: () -> (),
	odds: () -> (),
}

export type Handle = {
	root: ScreenGui,
	placeButton: TextButton,
	keepButton: TextButton,
	sellButton: TextButton,
	setGuide: (self: Handle, target: string, scale: number) -> (),
	setCard: (
		self: Handle,
		name: string,
		rarity: string,
		borderHex: string,
		fillHex: string,
		mutLine: string,
		odds: string,
		income: string,
		sell: string,
		sellAsk: string,
		tank: string,
		newIndex: string,
		autoText: string,
		canPlace: boolean,
		canSell: boolean,
		canSwap: boolean
	) -> (),
	setPage: (self: Handle, page: string) -> (),
	setReplay: (self: Handle, on: boolean) -> (),
	setTrueForm: (self: Handle, on: boolean) -> (),
	layout: (self: Handle, viewportX: number, viewportY: number) -> (),
	setCreature: (self: Handle, creatureId: number, huge: boolean, shiny: boolean?, muts: { number }?) -> (),
	destroy: (self: Handle) -> (),
}

local RevealScreen = {}

function RevealScreen.mount(parent: Instance, hooks: Hooks): Handle
	local Fusion = UIKit.fusion()
	local scope = UIKit.createScope()
	local Children = Fusion.Children
	local OnEvent = Fusion.OnEvent

	local function button(text: string, onActivate: () -> (), order: number): TextButton
		return scope:New("TextButton")({
			LayoutOrder = order,
			Size = UDim2.fromOffset(Presentation.minTouchPx, Presentation.minTouchPx),
			BackgroundColor3 = UIKit.hex(Presentation.panel),
			AutoButtonColor = true,
			FontFace = UIKit.font("label"),
			TextSize = 14,
			TextWrapped = true,
			TextColor3 = UIKit.hex(Presentation.paper),
			Text = text,
			[OnEvent("Activated")] = onActivate,
			[Children] = {
				scope:New("UIStroke")({
					Name = "ButtonBorder",
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Color = UIKit.hex(Presentation.border),
					Thickness = Presentation.strokePx,
				}),
				scope:New("UICorner")({
					CornerRadius = UDim.new(0, 8),
				}),
			},
		})
	end

	local placeButton = button(Strings.reveal.place, hooks.place, 1)
	local keepButton = button(Strings.reveal.keep, hooks.keep, 2)
	local sellButton = button(Strings.reveal.sell, hooks.sell, 3)
	local confirmPlace = button(Strings.reveal.confirm, hooks.confirmPlace, 1)
	local cancelPlace = button(Strings.reveal.cancel, hooks.cancel, 2)
	local confirmSell = button(Strings.reveal.sellWord, hooks.confirmSell, 1)
	local cancelSell = button(Strings.reveal.cancel, hooks.cancel, 2)
	local swapButton = button(Strings.reveal.swap, hooks.swap, 1)
	local keepBucket = button(Strings.reveal.keepBucket, hooks.keepBucket, 2)

	local actionsLayout = scope:New("UIListLayout")({
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, Presentation.gapPx),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	local actions = scope:New("Frame")({
		Name = "Actions",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 0, Presentation.minTouchPx),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		[Children] = { actionsLayout, placeButton, keepButton, sellButton },
	})
	local placeAsk = scope:New("Frame")({
		Name = "PlaceAsk",
		BackgroundTransparency = 1,
		Visible = false,
		Size = UDim2.new(1, -24, 0, 120),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, Presentation.gapPx),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			scope:New("TextLabel")({
				LayoutOrder = 0,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 24),
				FontFace = UIKit.font("body"),
				TextSize = 16,
				TextColor3 = UIKit.hex(Presentation.paper),
				Text = Strings.reveal.placeAsk,
			}),
			scope:New("Frame")({
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, Presentation.minTouchPx),
				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0, Presentation.gapPx),
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
					}),
					confirmPlace,
					cancelPlace,
				},
			}),
		},
	})
	local sellAskLabel = scope:New("TextLabel")({
		LayoutOrder = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 36),
		FontFace = UIKit.font("body"),
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	local sellAsk = scope:New("Frame")({
		Name = "SellAsk",
		BackgroundTransparency = 1,
		Visible = false,
		Size = UDim2.new(1, -24, 0, 120),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, Presentation.gapPx),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			sellAskLabel,
			scope:New("Frame")({
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, Presentation.minTouchPx),
				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0, Presentation.gapPx),
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
					}),
					confirmSell,
					cancelSell,
				},
			}),
		},
	})
	local tankLabel = scope:New("TextLabel")({
		LayoutOrder = 0,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 48),
		FontFace = UIKit.font("body"),
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	local tankAsk = scope:New("Frame")({
		Name = "Tank",
		BackgroundTransparency = 1,
		Visible = false,
		Size = UDim2.new(1, -24, 0, 120),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		[Children] = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, Presentation.gapPx),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			tankLabel,
			scope:New("Frame")({
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, Presentation.minTouchPx),
				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0, Presentation.gapPx),
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
					}),
					swapButton,
					keepBucket,
				},
			}),
		},
	})

	local trueLabel = scope:New("TextLabel")({
		Name = "TrueForm",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 0),
		Size = UDim2.fromOffset(108, 22),
		FontFace = UIKit.font("label"),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = UIKit.hex("#B44CFF"),
		Text = Strings.reveal.trueForm,
		Visible = false,
	})
	local nameLabel = scope:New("TextLabel")({
		Name = "Name",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -32, 0, 36),
		FontFace = UIKit.font("label"),
		TextSize = 22,
		TextScaled = true,
		[Children] = scope:New("UITextSizeConstraint")({ MaxTextSize = 22 }),
		TextWrapped = true,
		TextColor3 = UIKit.hex(Presentation.paper),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	local rarityLabel = scope:New("TextLabel")({
		Name = "Rarity",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 40),
		Size = UDim2.new(1, -32, 0, 22),
		FontFace = UIKit.font("label"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	local mutLabel = scope:New("TextLabel")({
		Name = "Mutations",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 66),
		Size = UDim2.new(1, -32, 0, 22),
		FontFace = UIKit.font("body"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	local oddsLabel = scope:New("TextLabel")({
		Name = "Odds",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 96),
		Size = UDim2.new(1, -32, 0, 24),
		FontFace = UIKit.font("number"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	local incomeLabel = scope:New("TextLabel")({
		Name = "Income",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 124),
		Size = UDim2.new(1, -32, 0, 24),
		FontFace = UIKit.font("number"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = UIKit.hex(Presentation.good),
		Text = "",
	})
	local extraLabel = scope:New("TextLabel")({
		Name = "Extra",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 156),
		Size = UDim2.new(1, -32, 0, 48),
		FontFace = UIKit.font("body"),
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = "",
	})
	for _, label in { rarityLabel, mutLabel, oddsLabel, incomeLabel, extraLabel, sellAskLabel, tankLabel } do
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = label.TextSize
		limit.Parent = label
		label.TextScaled = true
	end
	local body = scope:New("ScrollingFrame")({
		Name = "Rewards",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.fromOffset(0, 204),
		[Children] = { trueLabel, nameLabel, rarityLabel, mutLabel, oddsLabel, incomeLabel, extraLabel },
	})
	local preview = scope:New("ViewportFrame")({
		Name = "Creature",
		Position = UDim2.fromOffset(114, 8),
		Size = UDim2.fromOffset(72, 44),
		BackgroundColor3 = UIKit.hex(Presentation.ink),
		BorderSizePixel = 0,
	}) :: ViewportFrame
	local cardStroke = scope:New("UIStroke")({
		Color = UIKit.hex(Presentation.border),
		Thickness = Presentation.strokePx,
	})
	local card = scope:New("Frame")({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(Presentation.revealLandscapeWidth, Presentation.revealHeight),
		BackgroundColor3 = UIKit.hex(Presentation.panel),
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 2,
		[Children] = {
			cardStroke,
			scope:New("UICorner")({
				CornerRadius = UDim.new(0, 12),
			}),
			scope:New("TextButton")({
				Name = "Odds",
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(98, Presentation.minTouchPx),
				BackgroundColor3 = UIKit.hex(Presentation.panel),
				FontFace = UIKit.font("label"),
				TextSize = 14,
				TextWrapped = true,
				TextColor3 = UIKit.hex(Presentation.paper),
				Text = Strings.odds.header,
				[OnEvent("Activated")] = hooks.odds,
				[Children] = {
					scope:New("UIStroke")({
						Name = "ButtonBorder",
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = UIKit.hex(Presentation.border),
						Thickness = Presentation.strokePx,
					}),
					scope:New("UICorner")({
						CornerRadius = UDim.new(0, 4),
					}),
				},
			}),
			preview,
			scope:New("TextButton")({
				Name = "Close",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 8),
				Size = UDim2.fromOffset(Presentation.minTouchPx, Presentation.minTouchPx),
				BackgroundTransparency = 1,
				FontFace = UIKit.font("label"),
				TextSize = 18,
				TextColor3 = UIKit.hex(Presentation.paper),
				Text = Strings.reveal.close,
				[OnEvent("Activated")] = hooks.close,
			}),
			body,
			actions,
			placeAsk,
			sellAsk,
			tankAsk,
		},
	})

	local replay = scope:New("TextButton")({
		Name = "Replay",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 8),
		Size = UDim2.fromOffset(70, Presentation.minTouchPx),
		BackgroundColor3 = UIKit.hex(Presentation.panel),
		FontFace = UIKit.font("label"),
		TextSize = 14,
		TextColor3 = UIKit.hex(Presentation.paper),
		Text = Strings.reveal.replay,
		Visible = false,
		Parent = card,
		[OnEvent("Activated")] = hooks.replay,
		[Children] = scope:New("UIStroke")({
			Name = "ButtonBorder",
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = UIKit.hex(Presentation.border),
			Thickness = Presentation.strokePx,
		}),
	})

	local root = scope:New("ScreenGui")({
		Name = "Reveal",
		ResetOnSpawn = false,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = 30,
		Parent = parent,
		[Children] = {
			scope:New("TextButton")({
				Name = "Outside",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				ZIndex = 1,
				[OnEvent("Activated")] = hooks.outside,
			}),
			card,
		},
	})

	for _, control in { confirmPlace, cancelPlace, confirmSell, cancelSell, swapButton, keepBucket } do
		control.Size = UDim2.new(0.5, -4, 0, Presentation.minTouchPx)
	end
	local pageName = "actions"
	local compact = false
	local handle = {
		root = root,
		placeButton = placeButton,
		keepButton = keepButton,
	} :: Handle

	function handle:setCard(
		creatureName: string,
		rarity: string,
		borderHex: string,
		fillHex: string,
		mutLine: string,
		odds: string,
		income: string,
		sell: string,
		sellAskText: string,
		tank: string,
		newIndex: string,
		autoText: string,
		canPlace: boolean,
		canSell: boolean,
		canSwap: boolean
	)
		body.CanvasPosition = Vector2.zero
		nameLabel.Text = creatureName
		rarityLabel.Text = rarity
		rarityLabel.TextColor3 = UIKit.hex(fillHex)
		cardStroke.Color = UIKit.hex(borderHex)
		mutLabel.Text = mutLine
		oddsLabel.Text = odds
		incomeLabel.Text = income
		sellButton.Text = sell
		sellAskLabel.Text = sellAskText
		tankLabel.Text = tank
		local extra = newIndex
		if autoText ~= "" then
			extra = if extra == "" then autoText else extra .. "\n" .. autoText
		end
		extraLabel.Text = extra
		placeButton.Active = canPlace or tank ~= ""
		placeButton.AutoButtonColor = placeButton.Active
		placeButton.TextTransparency = if placeButton.Active then 0 else 0.45
		sellButton.Active = canSell
		sellButton.AutoButtonColor = canSell
		sellButton.TextTransparency = if canSell then 0 else 0.45
		swapButton.Active = canSwap
		swapButton.AutoButtonColor = canSwap
		swapButton.Visible = canSwap
	end

	function handle:setPage(page: string)
		pageName = page
		actions.Visible = page == "actions"
		placeAsk.Visible = page == "place"
		sellAsk.Visible = page == "sell"
		tankAsk.Visible = page == "tank"
	end

	function handle:setReplay(on: boolean)
		replay.Visible = on
	end

	function handle:setTrueForm(on: boolean)
		trueLabel.Visible = on
		nameLabel.Size = UDim2.new(1, if on then -144 else -32, 0, 36)
	end

	function handle:setCreature(creatureId: number, huge: boolean, shiny: boolean?, muts: { number }?)
		local CreatureStage = require(script.Parent.CreatureStage)
		CreatureStage.fillViewport(preview, creatureId, huge, shiny, muts)
	end

	function handle:layout(viewportX: number, viewportY: number)
		local RevealView = require(script.Parent.Parent.Util.RevealView)
		local safe = root.AbsoluteSize
		local plan = RevealView.layout(
			if safe.X > 0 then safe.X else viewportX,
			if safe.Y > 0 then safe.Y else viewportY,
			pageName
		)
		card.Size = UDim2.fromOffset(plan.width, plan.height)
		preview.Size = UDim2.fromOffset(math.min(72, plan.width - 252), 44)
		if plan.compact ~= compact then
			compact = plan.compact
			body.CanvasSize = UDim2.fromOffset(0, if compact then 124 else 204)
			for _, label in { rarityLabel, mutLabel, oddsLabel, incomeLabel } do
				label.Size = UDim2.new(if compact then 0.5 else 1, if compact then -24 else -32, 0, label.Size.Y.Offset)
			end
			oddsLabel.Position = if compact then UDim2.new(0.5, 8, 0, 40) else UDim2.fromOffset(16, 96)
			incomeLabel.Position = if compact then UDim2.new(0.5, 8, 0, 66) else UDim2.fromOffset(16, 124)
			extraLabel.Position = UDim2.fromOffset(16, if compact then 92 else 156)
			extraLabel.Size = UDim2.new(1, -32, 0, if compact then 32 else 48)
		end
		body.Position = UDim2.fromOffset(0, plan.bodyY)
		body.Size = UDim2.new(1, 0, 0, plan.bodyH)
		actionsLayout.FillDirection = if plan.stack then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		actions.Size = UDim2.new(1, -24, 0, plan.actions)
		for _, control in { placeButton, keepButton, sellButton } do
			control.Size = UDim2.fromOffset(plan.buttonW, plan.buttonH)
		end
	end

	function handle:setGuide(target: string, nextScale: number)
		local function mark(control: TextButton, on: boolean)
			local line = control:FindFirstChild("ButtonBorder")
			if line ~= nil and line:IsA("UIStroke") then
				line.Color = UIKit.hex(if on then Presentation.paper else Presentation.border)
				line.Thickness = if on then 3 else Presentation.strokePx
			end
			local found = control:FindFirstChildOfClass("UIScale")
			local uiScale = if found ~= nil and found:IsA("UIScale") then found else Instance.new("UIScale")
			if uiScale.Parent == nil then
				uiScale.Parent = control
			end
			uiScale.Scale = if on then nextScale else 1
		end
		mark(placeButton, target == "place")
		mark(confirmPlace, target == "confirm")
	end

	function handle:destroy()
		Fusion.doCleanup(scope)
	end

	return handle
end

return RevealScreen
