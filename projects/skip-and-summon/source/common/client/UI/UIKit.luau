--!strict

-- Shared Fusion helpers. Screens built on this kit live beside it.

local Theme = require(script.Parent.Theme)

local LayoutPlan = require(script.Parent.Parent.Util.LayoutPlan)
local hud = Theme.hud
local UIKit = {}

function UIKit.fusion()
	return require(game:GetService("ReplicatedStorage").Packages.fusion)
end

function UIKit.createScope()
	local Fusion = UIKit.fusion()
	return Fusion.scoped(Fusion)
end

function UIKit.hex(hex: string): Color3
	return Color3.fromHex(string.gsub(hex, "^#", ""))
end

function UIKit.font(kind: string): Font
	local weight = if kind == "body" then Enum.FontWeight.Bold else Enum.FontWeight.Heavy
	return Font.new("rbxasset://fonts/families/Montserrat.json", weight, Enum.FontStyle.Normal)
end

function UIKit.place(view: GuiObject, box: LayoutPlan.Box, dx: number?, dy: number?)
	local anchor = view.AnchorPoint
	view.Position = UDim2.fromOffset(box.x + anchor.X * box.w - (dx or 0), box.y + anchor.Y * box.h - (dy or 0))
	view.Size = UDim2.fromOffset(box.w, box.h)
end

function UIKit.canvas(gui: ScreenGui, apply: (LayoutPlan.Hud) -> ()): (Frame, () -> ())
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	local safe = Instance.new("Frame")
	safe.Name = "DeviceSafe"
	safe.BackgroundTransparency = 1
	safe.Size = UDim2.fromScale(1, 1)
	safe.Parent = gui
	local root = Instance.new("Frame")
	root.Name = "Canvas"
	root.BackgroundTransparency = 1
	root.Parent = safe
	local fit = Instance.new("UIScale")
	fit.Name = "ScreenFit"
	fit.Parent = root
	local function resize()
		local size = safe.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			local plan = LayoutPlan.hud(size.X, size.Y)
			fit.Scale = plan.scale
			root.Size = UDim2.fromOffset(plan.width, plan.height)
			apply(plan)
		end
	end
	safe:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	return root, resize
end

function UIKit.round(view: GuiObject, px: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, px)
	round.Parent = view
end

local function edge(view: GuiObject): UIStroke
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Color = UIKit.hex(hud.ink)
	line.Thickness = hud.stroke
	line.Parent = view
	return line
end

function UIKit.textStroke(label: TextLabel | TextButton, thickness: number): UIStroke
	local line = Instance.new("UIStroke")
	line.Name = "HudStroke"
	line.Color = UIKit.hex(Theme.textStroke)
	line.Thickness = thickness
	line.LineJoinMode = Enum.LineJoinMode.Round
	line.Parent = label
	return line
end

function UIKit.outline(text: TextLabel | TextButton)
	for _, child in text:GetChildren() do
		if child:IsA("UIStroke") and child.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			return
		end
	end
	if text.FontFace.Weight == Enum.FontWeight.Heavy then
		local stroke = UIKit.textStroke(text, 0.1)
		stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
		return
	end
	text.TextStrokeColor3 = UIKit.hex(Theme.textStroke)
	text.TextStrokeTransparency = Theme.strokeTransparency
end

function UIKit.hudLabel(parent: Instance, name: string, size: number, title: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = ""
	label.FontFace = UIKit.font(if title then "event" else "number")
	label.TextScaled = true
	label.TextWrapped = false
	label.TextColor3 = UIKit.hex(hud.white)
	label.Position = UDim2.fromOffset(6, 3)
	label.Size = UDim2.new(1, -12, 1, -6)
	label.ZIndex = 3
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 1
	limit.MaxTextSize = size
	limit.Parent = label
	UIKit.outline(label)
	label.Parent = parent
	return label
end

function UIKit.gradient(parent: GuiObject, colors: { string }): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	local keys = {
		ColorSequenceKeypoint.new(0, UIKit.hex(colors[1])),
		ColorSequenceKeypoint.new(0.48, UIKit.hex(colors[2])),
		ColorSequenceKeypoint.new(1, UIKit.hex(colors[3])),
	}
	if colors == hud.prism then
		keys = {}
		for i, stop in { 1, 2, 3, 5, 6 } do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / 4, UIKit.hex(colors[stop])))
		end
	end
	gradient.Color = ColorSequence.new(keys)
	gradient.Parent = parent
	return gradient
end

-- The rim sits inside the outline so a depressed face can cover the lip.
function UIKit.plate(
	parent: Instance,
	name: string,
	colors: { string },
	lip: number?,
	radius: number?
): (Frame, UIStroke, Frame)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BorderSizePixel = 0
	panel.BackgroundColor3 = UIKit.hex(colors[4])
	panel.Parent = parent
	local r = radius or hud.radius
	UIKit.round(panel, r)
	local border = edge(panel)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BorderSizePixel = 0
	face.Position = UDim2.fromOffset(2, 2)
	face.Size = UDim2.new(1, -4, 1, -4 - (lip or 0))
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Parent = panel
	UIKit.round(face, r - 2)
	UIKit.gradient(face, colors)
	local rim = edge(face)
	rim.Thickness = 2
	rim.Color = UIKit.hex(hud.white)
	local highlight = Instance.new("UIGradient")
	highlight.Rotation = -90
	highlight.Color = ColorSequence.new(UIKit.hex(colors[2]), UIKit.hex(hud.white))
	highlight.Parent = rim
	return panel, border, face
end

function UIKit.panelFocus(frame: Frame, close: TextButton)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		local guiService = game:GetService("GuiService")
		if frame.Visible and string.find(game:GetService("UserInputService"):GetLastInputType().Name, "Gamepad") then
			guiService.SelectedObject = close
		elseif not frame.Visible and guiService.SelectedObject and guiService.SelectedObject:IsDescendantOf(frame) then
			guiService.SelectedObject = nil
		end
	end)
end

-- The model owns the art, strokes, hit target and scale. Only animate the live clone.
function UIKit.hudButton(panel: Frame, activate: () -> ())
	local hit = panel:FindFirstChild("HitTarget") :: TextButton
	local pop = panel:FindFirstChild("ButtonScale") :: UIScale
	local glow = panel:FindFirstChild("Shine") :: ImageLabel?
	local face = panel:FindFirstChild("ButtonBackground") :: ImageLabel?
	local skip = panel.Name == "Skip"
	hit:SetAttribute("HudPop", true)
	hit.Selectable = false
	local held, hover = false, false
	hit.InputBegan:Connect(function(input)
		if
			hit.Interactable
			and (
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			held = true
		end
	end)
	local function release()
		held = false
	end
	hit.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			release()
		end
	end)
	hit.MouseEnter:Connect(function()
		hover = true
	end)
	hit.MouseLeave:Connect(function()
		hover = false
		release()
	end)
	hit.Activated:Connect(activate)
	local target, startScale, changed = 1, 1, 0
	local function animate(now: number, still: boolean, cue: number)
		local disabled = not hit.Interactable or not panel.Visible
		if disabled or still then
			held, hover = false, false
		end
		if glow then
			glow.Rotation = if still then 0 else (now * 35) % 360
		end
		if face then
			face.BackgroundColor3 = UIKit.hex(if disabled then "#AEAABD" elseif held then "#CBC2DF" else hud.white)
		end
		if still or disabled then
			target, startScale, changed = 1, 1, 0
			pop.Scale = 1
			return
		end
		local nextScale = if held then 0.94 elseif hover then 1.025 else 1
		if target ~= nextScale then
			target, startScale, changed = nextScale, pop.Scale, now
		end
		local u = math.clamp((now - changed) / (if held then 0.08 else 0.18), 0, 1)
		local idle = if skip then 1 + 0.016 * (1 - math.cos(now * 3)) else 1
		local scale = target + (startScale - target) * (1 - u) ^ 2
		pop.Scale = if held or scale < 1 then scale else math.max(scale, cue, idle)
	end
	return { hit = hit, animate = animate }
end

-- Eight bounded slots: banner, night event, streak, three dock notices, HUD toast and skip guidance.
local stack: Frame? = nil
function UIKit.statusStack(): Frame
	if stack then
		return stack
	end
	local frame = Instance.new("Frame")
	frame.Name = "Status"
	frame.BackgroundTransparency = 1
	local grid = Instance.new("UIGridLayout")
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.Parent = frame
	stack = frame
	return frame
end

function UIKit.status(name: string, order: number, title: boolean?): TextLabel
	local line = UIKit.hudLabel(UIKit.statusStack(), name, if title then 22 else 18, title)
	line.LayoutOrder = order
	line.BackgroundColor3 = UIKit.hex(hud.moon[2])
	line.BackgroundTransparency = 0.08
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingRight = padding.PaddingLeft
	padding.PaddingTop = UDim.new(0, 2)
	padding.PaddingBottom = padding.PaddingTop
	padding.Parent = line
	line.TextWrapped = true
	line.Visible = false
	UIKit.round(line, 10)
	edge(line)
	return line
end

return UIKit
