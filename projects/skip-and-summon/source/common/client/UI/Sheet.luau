--!strict

-- One modal shell. Index and Shop use a card grid. Settings sliders drag. Outside tap and ✕ close the top layer.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FocusPlan = require(script.Parent.Parent.Util.FocusPlan)
local LayoutPlan = require(script.Parent.Parent.Util.LayoutPlan)
local MenuRow = require(script.Parent.Parent.Util.MenuRow)
local TextScale = require(script.Parent.Parent.Util.TextScale)
local RowReuse = require(script.Parent.Parent.Util.RowReuse)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local Presentation = require(script.Parent.Parent.Util.Presentation)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local CreatureStage = require(script.Parent.CreatureStage)
local Motion = require(script.Parent.Motion)
local PixelIcon = require(script.Parent.PixelIcon)
local Theme = require(script.Parent.Theme)
local UIKit = require(script.Parent.UIKit)

export type Tab = {
	id: string,
	text: string,
}

export type Spec = {
	title: string,
	tabs: { Tab },
	tab: string,
	rows: { MenuRow.Row },
	footer: string,
	panelSX: number?,
	panelOX: number?,
	panelSY: number?,
	panelOY: number?,
	rowMin: number?,
	layout: string?,
	columns: number?,
	cardH: number?,
	artPx: number?,
	stacked: boolean?,
	uiScale: number?,
	touch: number?,
	detailSide: boolean?,
	detailTitle: string?,
	detailBody: string?,
	detailId: string?,
	detailLabel: string?,
	detailOn: boolean?,
	focus: string?,
	refocus: boolean?,
	anchorX: number?,
	anchorY: number?,
	posX: number?,
	posOX: number?,
	posY: number?,
	posOY: number?,
	accent: string?,
}

export type Handle = {
	show: (self: Handle, spec: Spec, reduced: boolean, animate: boolean) -> (),
	close: (self: Handle, reduced: boolean, done: () -> ()) -> (),
	isOpen: (self: Handle) -> boolean,
	step: (self: Handle, direction: string) -> (),
	selected: (self: Handle) -> string,
	dragging: (self: Handle) -> boolean,
	destroy: (self: Handle) -> (),
}

local Sheet = {}

function Sheet.mount(
	parent: Instance,
	onClose: () -> (),
	onTab: (string) -> (),
	onActivate: (string) -> (),
	onHold: (string, boolean) -> (),
	onSlide: (string, number, boolean) -> ()
): Handle
	local gui = Instance.new("ScreenGui")
	gui.Name = "Menu"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 32

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Outside"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = UIKit.hex(Presentation.ink)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Selectable = false
	backdrop.Parent = gui
	backdrop.Activated:Connect(onClose)

	local scale = Instance.new("UIScale")
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.92, 0.88)
	panel.BackgroundColor3 = UIKit.hex(Theme.panel)
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.SelectionGroup = true
	panel.Parent = gui
	scale.Parent = panel
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = UIKit.hex(Theme.border)
	border.Thickness = Presentation.strokePx
	border.Parent = panel
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, Theme.corner)
	round.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(Theme.pad, 8)
	title.Size = UDim2.new(1, -64, 0, 36)
	title.FontFace = UIKit.font("label")
	title.TextSize = 20
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = UIKit.hex(Presentation.paper)
	title.Text = ""
	title.Parent = panel

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(Presentation.minTouchPx, Presentation.minTouchPx)
	close.BackgroundTransparency = 1
	close.FontFace = UIKit.font("label")
	close.TextSize = 18
	close.TextColor3 = UIKit.hex(Presentation.paper)
	close.Text = Strings.shop.close
	close.Parent = panel
	close.Activated:Connect(onClose)

	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Tabs"
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(Theme.pad, 52)
	tabs.Size = UDim2.new(1, -24, 0, Presentation.minTouchPx)
	tabs.CanvasSize = UDim2.new()
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabs.ScrollBarThickness = 0
	tabs.ScrollingDirection = Enum.ScrollingDirection.X
	tabs.Parent = panel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, Presentation.gapPx)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabs

	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(Theme.pad, 104)
	list.Size = UDim2.new(1, -24, 1, -160)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	list.Parent = panel
	local codeBox = Instance.new("TextBox")
	codeBox.Name = "Code"
	codeBox.Size = UDim2.new(1, -8, 0, 48)
	codeBox.FontFace = UIKit.font("body")
	codeBox.TextSize = 18
	codeBox.Text = ""
	codeBox.PlaceholderText = Strings.quests.codeHint
	codeBox.TextColor3 = UIKit.hex(Presentation.paper)
	codeBox.BackgroundColor3 = UIKit.hex(Theme.panel)
	codeBox.ClearTextOnFocus = false
	local function redeem()
		local text = codeBox.Text:upper():match("^%s*(.-)%s*$") or ""
		onActivate("redeem:" .. (if text:match("^[A-Z0-9]+$") then text else ""))
	end
	codeBox.FocusLost:Connect(function(enter)
		if enter then
			redeem()
		end
	end)
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.Padding = UDim.new(0, Presentation.gapPx)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = list
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = nil

	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.BackgroundColor3 = UIKit.hex(Theme.panel)
	detail.BorderSizePixel = 0
	detail.Visible = false
	detail.Parent = panel
	local detailStroke = Instance.new("UIStroke")
	detailStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	detailStroke.Color = UIKit.hex(Theme.border)
	detailStroke.Thickness = Presentation.strokePx
	detailStroke.Parent = detail
	local detailTitle = Instance.new("TextLabel")
	detailTitle.Name = "Title"
	detailTitle.BackgroundTransparency = 1
	detailTitle.Position = UDim2.fromOffset(12, 8)
	detailTitle.Size = UDim2.new(1, -24, 0, 28)
	detailTitle.FontFace = UIKit.font("label")
	detailTitle.TextSize = 16
	detailTitle.TextXAlignment = Enum.TextXAlignment.Left
	detailTitle.TextColor3 = UIKit.hex(Presentation.paper)
	detailTitle.Text = ""
	detailTitle.Parent = detail
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 40)
	body.Size = UDim2.new(1, -24, 1, -96)
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollBarThickness = 6
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Parent = detail
	local detailBody = Instance.new("TextLabel")
	detailBody.Name = "Copy"
	detailBody.BackgroundTransparency = 1
	detailBody.Size = UDim2.new(1, -8, 0, 0)
	detailBody.AutomaticSize = Enum.AutomaticSize.Y
	detailBody.FontFace = UIKit.font("body")
	detailBody.TextSize = 14
	detailBody.TextWrapped = true
	detailBody.TextXAlignment = Enum.TextXAlignment.Left
	detailBody.TextYAlignment = Enum.TextYAlignment.Top
	detailBody.TextColor3 = UIKit.hex(Theme.muted)
	detailBody.Text = ""
	detailBody.Parent = body
	local detailButton = Instance.new("TextButton")
	detailButton.Name = "Action"
	detailButton.AnchorPoint = Vector2.new(0, 1)
	detailButton.Position = UDim2.new(0, 12, 1, -8)
	detailButton.Size = UDim2.new(1, -24, 0, Presentation.minTouchPx)
	detailButton.BackgroundColor3 = UIKit.hex(Theme.primary)
	detailButton.FontFace = UIKit.font("label")
	detailButton.TextSize = 16
	detailButton.TextColor3 = UIKit.hex(Presentation.paper)
	detailButton.Text = ""
	detailButton.Parent = detail
	local detailLimit = Instance.new("UISizeConstraint")
	detailLimit.MinSize = Vector2.new(80, 44)
	detailLimit.Parent = detailButton

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, Theme.pad, 1, -8)
	footer.Size = UDim2.new(1, -24, 0, 40)
	footer.FontFace = UIKit.font("body")
	footer.TextSize = 14
	footer.TextWrapped = true
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.TextYAlignment = Enum.TextYAlignment.Top
	footer.TextColor3 = UIKit.hex(Theme.muted)
	footer.Text = ""
	footer.Parent = panel

	local buttons: { [string]: TextButton } = {}
	local order: { string } = {}
	local rowButtons: { [string]: TextButton } = {}
	local rowText: { [string]: string } = {}
	local liveSpec: Spec? = nil
	local liveReduced = false

	local function applyRing(button: TextButton, on: boolean)
		local host = button:FindFirstChild("Focus")
		if not on then
			if host ~= nil then
				host:Destroy()
			end
			return
		end
		local ring = MenuRow.selectionRing(button.Name, true)
		if ring == nil then
			if host ~= nil then
				host:Destroy()
			end
			return
		end
		local frame: Frame? = nil
		if host ~= nil and host:IsA("Frame") then
			frame = host
		end
		if frame == nil then
			if host ~= nil then
				host:Destroy()
			end
			local created = Instance.new("Frame")
			created.Name = "Focus"
			created.BackgroundTransparency = 1
			created.BorderSizePixel = 0
			created.Active = false
			created.Size = UDim2.new(1, -(ring.px * 2), 1, -(ring.px * 2))
			created.Position = UDim2.fromOffset(ring.px, ring.px)
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = UIKit.hex(ring.color)
			stroke.Thickness = ring.px
			stroke.Parent = created
			created.Parent = button
			return
		end
		frame.Size = UDim2.new(1, -(ring.px * 2), 1, -(ring.px * 2))
		frame.Position = UDim2.fromOffset(ring.px, ring.px)
		local stroke = frame:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = UIKit.hex(ring.color)
			stroke.Thickness = ring.px
		end
	end

	local function paintRings(pointed: string)
		for name, button in buttons do
			if button.Parent == nil then
				continue
			end
			local specOn = button:GetAttribute("SpecFocus") == true
			local pointedOn = name == pointed and MenuRow.selectionRing(name, true) ~= nil
			applyRing(button, specOn or pointedOn)
		end
	end

	local function placeInspect(button: TextButton, id: string)
		local which = if id == "inspect:next" then 1 else 0
		button.AnchorPoint = Vector2.new(0, 1)
		button.Position = UDim2.new(which * 0.5, 8, 1, -8)
		button.Size = UDim2.new(0.5, -16, 0, 44)
		button.AutomaticSize = Enum.AutomaticSize.None
		button.Parent = panel
	end
	local generation = 0
	local open = false
	local reduced = false
	local columns = 1
	local dragActive = false
	local slideConsumed = false
	local dragMove: RBXScriptConnection? = nil
	local dragEnd: RBXScriptConnection? = nil
	local lastFit = 1

	local function stopDrag()
		dragActive = false
		if dragMove ~= nil then
			dragMove:Disconnect()
			dragMove = nil
		end
		if dragEnd ~= nil then
			dragEnd:Disconnect()
			dragEnd = nil
		end
	end

	local function clear(frame: Instance)
		for _, child in frame:GetChildren() do
			if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
	end

	local function focus(id: string?)
		if id == nil then
			return
		end
		local last = UserInputService:GetLastInputType()
		if string.find(last.Name, "Gamepad") == nil then
			return
		end
		local button = buttons[id]
		if button == nil then
			return
		end
		task.defer(function()
			if button.Parent ~= nil then
				GuiService.SelectedObject = button
			end
		end)
	end

	local handle = {} :: Handle

	local function bindSlide(
		button: TextButton,
		rowId: string,
		anchor: number,
		track: GuiObject,
		fill: Frame,
		readout: TextLabel
	)
		track.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch
			then
				return
			end
			stopDrag()
			dragActive = true
			local origin = input.Position.X
			local start = anchor
			local function preview(x: number, commit: boolean)
				local width = track.AbsoluteSize.X
				local value = start + ((x - origin) / math.max(width, 1)) * 100
				local snapped = math.clamp(math.floor(value / 10 + 0.5) * 10, 0, 100)
				fill.Size = UDim2.fromScale(snapped / 100, 1)
				readout.Text = tostring(snapped)
				onSlide(rowId, snapped, commit)
			end
			dragMove = UserInputService.InputChanged:Connect(function(changed: InputObject)
				if
					changed.UserInputType == Enum.UserInputType.MouseMovement
					or changed.UserInputType == Enum.UserInputType.Touch
				then
					preview(changed.Position.X, false)
				end
			end)
			dragEnd = UserInputService.InputEnded:Connect(function(ended: InputObject)
				if
					ended.UserInputType ~= Enum.UserInputType.MouseButton1
					and ended.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end
				slideConsumed = true
				preview(ended.Position.X, true)
				stopDrag()
				task.defer(function()
					slideConsumed = false
				end)
			end)
		end)
		button.Activated:Connect(function()
			if dragActive or slideConsumed then
				return
			end
			onActivate(rowId)
		end)
	end

	function handle:show(spec: Spec, nextReduced: boolean, animate: boolean)
		local previousFocus = if GuiService.SelectedObject then GuiService.SelectedObject.Name else ""
		local samePage = liveSpec ~= nil and liveSpec.tab == spec.tab and liveSpec.title == spec.title
		stopDrag()
		liveSpec = spec
		liveReduced = nextReduced
		reduced = nextReduced
		generation += 1
		open = true
		local scroll = list.CanvasPosition
		title.Text = spec.title
		footer.Text = spec.footer
		if spec.panelSX ~= nil and spec.panelOX ~= nil and spec.panelSY ~= nil and spec.panelOY ~= nil then
			panel.Size = UDim2.new(spec.panelSX, spec.panelOX, spec.panelSY, spec.panelOY)
		end
		if spec.anchorX ~= nil and spec.anchorY ~= nil and spec.posX ~= nil and spec.posY ~= nil then
			panel.AnchorPoint = Vector2.new(spec.anchorX, spec.anchorY)
			panel.Position = UDim2.new(spec.posX, spec.posOX or 0, spec.posY, spec.posOY or 0)
		else
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.Position = UDim2.fromScale(0.5, 0.5)
		end
		local touch = if spec.touch ~= nil then spec.touch else Presentation.minTouchPx
		close.Size = UDim2.fromOffset(touch, touch)
		local rowMin = math.max(if spec.rowMin ~= nil then spec.rowMin else touch, touch)
		local fit = if spec.uiScale ~= nil then spec.uiScale else 1
		lastFit = fit
		local layout = spec.layout or "list"
		local useGrid = layout == "grid" or layout == "split"
		columns = if useGrid and spec.columns ~= nil and spec.columns > 0 then spec.columns else 1
		if useGrid then
			rowLayout.Parent = nil
			grid.Parent = list
			grid.FillDirection = Enum.FillDirection.Horizontal
			grid.CellPadding = UDim2.fromOffset(Presentation.gapPx, Presentation.gapPx)
			local cardH = if spec.cardH ~= nil then spec.cardH else 85
			local factor = TextScale.current()
			if LayoutPlan.bodyScrolls(cardH, cardH, factor) then
				cardH = LayoutPlan.grown(cardH, factor)
			end
			grid.CellSize = UDim2.new(1 / columns, -Presentation.gapPx, 0, math.max(cardH, touch))
		else
			grid.Parent = nil
			rowLayout.Parent = list
		end
		clear(tabs)
		buttons = {}
		order = {}
		buttons.Close = close
		for index, tab in spec.tabs do
			local button = Instance.new("TextButton")
			button.Name = `tab:{tab.id}`
			button.LayoutOrder = index
			button.Size = UDim2.fromOffset(math.max(64, 24 + #tab.text * 8), touch)
			button.BackgroundColor3 = UIKit.hex(if tab.id == spec.tab then Theme.primary else Theme.panel)
			button.AutoButtonColor = true
			button.FontFace = UIKit.font("label")
			button.TextSize = 14
			button.TextColor3 = UIKit.hex(Presentation.paper)
			button.Text = tab.text
			button.Parent = tabs
			local line = Instance.new("UIStroke")
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color = UIKit.hex(if tab.id == spec.tab then Theme.primaryEdge else Theme.border)
			line.Thickness = Presentation.strokePx
			line.Parent = button
			local tabId = tab.id
			button.Activated:Connect(function()
				onTab(tabId)
			end)
			buttons[`tab:{tab.id}`] = button
			table.insert(order, `tab:{tab.id}`)
		end
		tabs.Visible = #spec.tabs > 0
		local top = if #spec.tabs > 0 then 104 else 56
		local showDetail = (spec.detailTitle or "") ~= "" or (spec.detailBody or "") ~= ""
		detail.Visible = showDetail and layout == "split"
		local inspect = layout == "inspect"
		list.Visible = not inspect
		if inspect then
			title.Position = UDim2.fromOffset(Theme.pad, 4)
			title.Size = UDim2.new(1, -64, 0, 22)
			footer.AnchorPoint = Vector2.new(0, 0)
			footer.Position = UDim2.fromOffset(Theme.pad, 28)
			footer.Size = UDim2.new(1, -24, 0, 44)
			if spec.accent ~= nil and spec.accent ~= "" then
				footer.TextColor3 = UIKit.hex(spec.accent)
			else
				footer.TextColor3 = UIKit.hex(Theme.muted)
			end
		else
			title.Position = UDim2.fromOffset(Theme.pad, 8)
			title.Size = UDim2.new(1, -64, 0, 36)
			footer.AnchorPoint = Vector2.new(0, 1)
			footer.Position = UDim2.new(0, Theme.pad, 1, -8)
			footer.Size = UDim2.new(1, -24, 0, 40)
			footer.TextColor3 = UIKit.hex(Theme.muted)
		end
		if detail.Visible and spec.detailSide == false then
			local scaleY, offsetY = LayoutPlan.portraitDetailSize(top)
			list.Position = UDim2.fromOffset(Theme.pad, top)
			list.Size = UDim2.new(1, -24, 0.42, 0)
			detail.Position = UDim2.new(0, Theme.pad, 0.42, top)
			detail.Size = UDim2.new(1, -24, scaleY, offsetY)
		elseif detail.Visible then
			list.Position = UDim2.fromOffset(Theme.pad, top)
			list.Size = UDim2.new(0.64, -Theme.pad, 1, -(top + 56))
			detail.Position = UDim2.new(0.64, 0, 0, top)
			detail.Size = UDim2.new(0.36, -Theme.pad, 1, -(top + 56))
		else
			list.Position = UDim2.fromOffset(Theme.pad, top)
			list.Size = UDim2.new(1, -24, 1, -(top + 56))
		end
		detailTitle.Text = spec.detailTitle or ""
		detailBody.Text = spec.detailBody or ""
		local actionId = spec.detailId or ""
		detailButton.Visible = actionId ~= ""
		detailButton.Text = spec.detailLabel or ""
		detailButton.Active = spec.detailOn == true
		detailButton.AutoButtonColor = spec.detailOn == true
		detailButton.Name = if actionId ~= "" then actionId else "Action"
		if actionId ~= "" then
			buttons[actionId] = detailButton
			table.insert(order, actionId)
		end
		local artPx = if spec.artPx ~= nil then spec.artPx else 32
		local keepRows: { [string]: boolean } = {}
		local seen: { [Instance]: boolean } = {}
		for index, row in spec.rows do
			if row.id == "code:input" then
				codeBox.Parent = list
				codeBox.LayoutOrder = index
				seen[codeBox] = true
				continue
			end
			if row.id == "index:bar" then
				if footer.Text == "" then
					footer.Text = if row.detail ~= "" then `{row.text}  {row.detail}` else row.text
				end
				continue
			end
			if row.kind == "header" then
				local label = Instance.new("TextLabel")
				label.Name = row.id
				label.LayoutOrder = index
				label.BackgroundTransparency = 1
				label.Size = UDim2.new(1, 0, 0, 28)
				label.FontFace = UIKit.font("label")
				label.TextSize = 14
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.TextColor3 = UIKit.hex(Theme.muted)
				label.TextWrapped = true
				label.TextScaled = useGrid
				label.Text = if row.detail ~= "" then row.text .. "\n" .. row.detail else row.text
				label.Parent = list
				seen[label] = true
				continue
			end
			local shownText = if row.id == spec.detailId or (row.status == "open" and layout == "split")
				then row.text
				elseif row.detail ~= "" then `{row.text}\n{row.detail}`
				else row.text
			if row.saved then
				shownText = `{shownText}  {Strings.settings.saved}`
			end
			local signature = `{artPx}:{row.art}:{shownText}\n{if row.enabled then "1" else "0"}`
			if row.kind == "slider" then
				signature = `{signature}\n{row.value}`
			end
			keepRows[row.id] = true
			local existing = rowButtons[row.id]
			if RowReuse.keep(rowText[row.id], signature) and existing ~= nil and existing.Parent ~= nil then
				existing.LayoutOrder = index
				existing.Active = row.enabled
				existing.AutoButtonColor = row.enabled
				existing.TextColor3 = UIKit.hex(
					if not row.enabled then Theme.muted elseif row.danger then Theme.danger else Presentation.paper
				)
				local stroke = existing:FindFirstChildOfClass("UIStroke")
				if stroke ~= nil and stroke:IsA("UIStroke") then
					stroke.Color = UIKit.hex(
						if row.highlight then Presentation.paper elseif row.goal then Theme.primary else Theme.border
					)
					stroke.Thickness = if row.highlight
							or row.goal
							or row.status == "open"
						then 3
						else Presentation.strokePx
				end
				local ringOn = MenuRow.selectionRing(row.id, row.focus) ~= nil
				existing:SetAttribute("SpecFocus", ringOn)
				applyRing(existing, ringOn)
				if inspect then
					placeInspect(existing, row.id)
				else
					existing.Parent = list
				end
				seen[existing] = true
				if row.enabled then
					buttons[row.id] = existing
					table.insert(order, row.id)
				end
				continue
			end
			if existing ~= nil then
				existing:Destroy()
				rowButtons[row.id] = nil
			end
			local button = Instance.new("TextButton")
			button.Name = row.id
			button.LayoutOrder = index
			button.Size = if useGrid then UDim2.fromScale(1, 1) else UDim2.fromScale(1, 0)
			button.AutomaticSize = if useGrid then Enum.AutomaticSize.None else Enum.AutomaticSize.Y
			button.BackgroundColor3 = UIKit.hex(Theme.panel)
			button.AutoButtonColor = row.enabled
			button.Active = row.enabled
			button.Selectable = row.enabled
			button.FontFace = UIKit.font("body")
			button.TextSize = 16
			button.TextWrapped = true
			button.TextScaled = useGrid
			if useGrid then
				local limitText = Instance.new("UITextSizeConstraint")
				limitText.MaxTextSize = 16
				limitText.Parent = button
			end
			button.TextXAlignment = Enum.TextXAlignment.Left
			button.TextYAlignment = Enum.TextYAlignment.Center
			button.Text = shownText
			button.TextColor3 = UIKit.hex(
				if not row.enabled then Theme.muted elseif row.danger then Theme.danger else Presentation.paper
			)
			button.Parent = list
			local padLeft = 8
			local padTop = 8
			if row.art ~= "" then
				local artSize = artPx
				local art = Instance.new("Frame")
				art.Name = "Art"
				art.Size = UDim2.fromOffset(artSize, artSize)
				art.Position = UDim2.fromOffset(-artSize - 12, 0)
				art.BorderSizePixel = 0
				art.Parent = button
				local iconKey = if string.sub(row.art, 1, 5) == "icon:" then string.sub(row.art, 6) else ""
				if iconKey ~= "" then
					art.BackgroundTransparency = 1
					PixelIcon.draw(art, iconKey, artSize)
				elseif row.art == "icon" and string.sub(row.id, 1, 6) == "index:" then
					local id = tonumber(string.match(row.id, "^index:(%d+)"))
					if id then
						art.BackgroundTransparency = 1
						local viewport = Instance.new("ViewportFrame")
						viewport.Size = UDim2.fromScale(1, 1)
						viewport.BackgroundTransparency = 1
						viewport.Parent = art
						CreatureStage.fillViewport(viewport, id, false, false, nil)
						if viewport.CurrentCamera then
							viewport.CurrentCamera.FieldOfView = 32
						end
					end
				elseif row.art == "silhouette" then
					art.BackgroundColor3 = UIKit.hex("C9D9EA")
					local creatureId = tonumber(string.match(row.id, "^index:(%d+)"))
					if creatureId ~= nil then
						PixelIcon.silhouette(art, creatureId)
					end
				else
					art.BackgroundColor3 = UIKit.hex(if row.accent ~= "" then row.accent else Theme.primary)
				end
				local aspect = Instance.new("UIAspectRatioConstraint")
				aspect.AspectRatio = 1
				aspect.Parent = art
				if useGrid then
					art.AnchorPoint = Vector2.new(0.5, 0)
					art.Position = UDim2.new(0.5, 0, 0, -artSize - 4)
					padTop = artSize + 10
					button.TextXAlignment = Enum.TextXAlignment.Center
				else
					padLeft = artPx + 16
				end
			end
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, padTop)
			pad.PaddingBottom = UDim.new(0, 8)
			pad.PaddingLeft = UDim.new(0, padLeft)
			pad.PaddingRight = UDim.new(0, 8)
			pad.Parent = button
			local limit = Instance.new("UISizeConstraint")
			limit.MinSize = Vector2.new(touch, math.max(rowMin, touch))
			limit.Parent = button
			local line = Instance.new("UIStroke")
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color =
				UIKit.hex(if row.highlight then Presentation.paper elseif row.goal then Theme.primary else Theme.border)
			line.Thickness = if row.highlight or row.goal or row.status == "open" then 3 else Presentation.strokePx
			line.Parent = button
			local ringOn = MenuRow.selectionRing(row.id, row.focus) ~= nil
			button:SetAttribute("SpecFocus", ringOn)
			applyRing(button, ringOn)
			if row.kind == "slider" then
				local track = Instance.new("Frame")
				track.Name = "Track"
				track.Active = true
				track.BackgroundTransparency = 1
				if spec.stacked == true then
					track.AnchorPoint = Vector2.new(0, 1)
					track.Position = UDim2.new(0, 0, 1, -4)
					track.Size = UDim2.new(1, 0, 0, touch)
				else
					track.AnchorPoint = Vector2.new(1, 0.5)
					track.Position = UDim2.new(1, -8, 0.5, 0)
					track.Size = UDim2.fromOffset(math.max(144, touch), touch)
				end
				track.Parent = button
				local groove = Instance.new("Frame")
				groove.AnchorPoint = Vector2.new(0, 0.5)
				groove.Position = UDim2.fromScale(0, 0.5)
				groove.Size = UDim2.new(1, 0, 0, 8)
				groove.BackgroundColor3 = UIKit.hex(Theme.border)
				groove.BorderSizePixel = 0
				groove.Parent = track
				local value = math.clamp(if row.value >= 0 then row.value else 0, 0, 100)
				local fill = Instance.new("Frame")
				fill.Size = UDim2.fromScale(value / 100, 1)
				fill.BackgroundColor3 = UIKit.hex(Theme.primary)
				fill.BorderSizePixel = 0
				fill.Parent = groove
				local readout = Instance.new("TextLabel")
				readout.BackgroundTransparency = 1
				readout.AnchorPoint = Vector2.new(1, 0)
				readout.Position = UDim2.fromScale(1, 0)
				readout.Size = UDim2.fromOffset(48, 20)
				readout.FontFace = UIKit.font("number")
				readout.TextSize = 14
				readout.TextXAlignment = Enum.TextXAlignment.Right
				readout.TextColor3 = UIKit.hex(Presentation.paper)
				readout.Text = tostring(value)
				readout.Parent = track
				bindSlide(button, row.id, value, track, fill, readout)
			else
				local rowId = row.id
				if string.sub(rowId, 1, 5) == "gift:" and string.find(rowId, "hold", 1, true) ~= nil then
					button.MouseButton1Down:Connect(function()
						onHold(rowId, true)
					end)
					button.MouseButton1Up:Connect(function()
						onHold(rowId, false)
					end)
				end
				button.Activated:Connect(function()
					if rowId == "code:submit" then
						redeem()
					elseif row.enabled then
						onActivate(rowId)
					end
				end)
			end
			if row.enabled then
				buttons[row.id] = button
				table.insert(order, row.id)
			end
			rowButtons[row.id] = button
			rowText[row.id] = signature
			seen[button] = true
			if inspect then
				placeInspect(button, row.id)
			end
		end
		local drop: { string } = {}
		for id in rowButtons do
			if keepRows[id] ~= true then
				table.insert(drop, id)
			end
		end
		for _, id in drop do
			local old = rowButtons[id]
			if old ~= nil then
				old:Destroy()
			end
			rowButtons[id] = nil
			rowText[id] = nil
		end
		for _, child in list:GetChildren() do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") then
				continue
			end
			if child == codeBox and not seen[child] then
				codeBox.Parent = nil
			elseif seen[child] ~= true then
				child:Destroy()
			end
		end
		table.insert(order, "Close")
		gui.Enabled = true
		if not animate and samePage then
			list.CanvasPosition = scroll
		else
			list.CanvasPosition = Vector2.zero
		end
		local function aim()
			focus(FocusPlan.initial(spec.focus or "default", order))
		end
		if animate then
			scale.Scale = if reduced then fit else fit * MotionPlan.openFrom
			Motion.play(scale, { Scale = fit }, MotionPlan.openSec, reduced)
			aim()
		else
			scale.Scale = fit
			if previousFocus == "bulk:ask" and buttons["bulk:cancel"] then
				focus("bulk:cancel")
			elseif (previousFocus == "bulk:cancel" or previousFocus == "bulk:confirm") and buttons["bulk:ask"] then
				focus("bulk:ask")
			elseif spec.refocus == true then
				aim()
			end
		end
		local pointed = ""
		local selectedNow = GuiService.SelectedObject
		if selectedNow ~= nil then
			pointed = selectedNow.Name
		end
		paintRings(pointed)
	end

	function handle:close(nextReduced: boolean, done: () -> ())
		if not open then
			done()
			return
		end
		stopDrag()
		reduced = nextReduced
		generation += 1
		local token = generation
		open = false
		local goal = if reduced then lastFit else lastFit * MotionPlan.openFrom
		Motion.play(scale, { Scale = goal }, MotionPlan.closeSec, reduced)
		task.delay(MotionPlan.seconds(MotionPlan.closeSec, reduced), function()
			if token ~= generation then
				return
			end
			gui.Enabled = false
			done()
		end)
	end

	function handle:isOpen(): boolean
		return open
	end

	function handle:step(direction: string)
		local current = ""
		local selected = GuiService.SelectedObject
		if selected ~= nil then
			current = selected.Name
		end
		local nextId = FocusPlan.step(order, current, direction, columns)
		focus(nextId)
	end

	function handle:selected(): string
		local selected = GuiService.SelectedObject
		if selected == nil then
			return ""
		end
		return selected.Name
	end

	function handle:dragging(): boolean
		return dragActive
	end

	function handle:destroy()
		codeBox:Destroy()
		stopDrag()
		gui:Destroy()
	end

	detailButton.Activated:Connect(function()
		if detailButton.Active and detailButton.Visible then
			onActivate(detailButton.Name)
		end
	end)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local selected = GuiService.SelectedObject
		local pointed = if selected ~= nil then selected.Name else ""
		paintRings(pointed)
	end)
	TextScale.onChanged(function()
		local spec = liveSpec
		if spec == nil or not open then
			return
		end
		handle:show(spec, liveReduced, false)
	end)

	gui.Parent = parent
	return handle
end

return Sheet
