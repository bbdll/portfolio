--!strict

-- Aiming meters and the SKIP button. The controller fills the bars each frame.

local Presentation = require(script.Parent.Parent.Util.Presentation)
local MeterView = require(script.Parent.Parent.Util.MeterView)
local hud = require(script.Parent.Theme).hud
local UIKit = require(script.Parent.UIKit)

export type Handle = {
	setAiming: (self: Handle, aiming: boolean) -> (),
	setHint: (self: Handle, text: string) -> (),
	setFlash: (self: Handle, text: string, hex: string) -> (),
	setMeters: (
		self: Handle,
		power: number,
		angle: number,
		powerHex: string,
		angleHex: string,
		angleLabel: string
	) -> (),
	setFlight: (
		self: Handle,
		skips: string,
		chain: string,
		luck: string,
		zone: string,
		chainScale: number,
		chainGold: boolean
	) -> (),
	setAuto: (self: Handle, text: string) -> (),
	setToast: (self: Handle, text: string) -> (),
	setPulse: (self: Handle, scale: number) -> (),
	setOutline: (self: Handle, on: boolean) -> (),
	step: (self: Handle, still: boolean, obscured: boolean, reveal: boolean, enabled: boolean) -> (),
	destroy: (self: Handle) -> (),
}

local SkipHud = {}

local function part(parent: Instance, name: string, color: string): Frame
	local view = Instance.new("Frame")
	view.Name = name
	view.BackgroundColor3 = UIKit.hex(color)
	view.BorderSizePixel = 0
	view.Parent = parent
	return view
end

function SkipHud.mount(parent: Instance, onSkip: () -> ()): Handle
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkipHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20

	local views: { [string]: GuiObject } = {}
	local readout = part(gui, "Flight", hud.ink)
	readout.BackgroundTransparency = 1
	local root, resize = UIKit.canvas(gui, function(plan)
		local b = plan.boxes
		for name, view in views do
			UIKit.place(view, b[name])
		end
		readout.Position = UDim2.fromOffset(b.Dial.x, b.Dial.y)
		readout.Size = UDim2.fromOffset(b.Hand.x + b.Hand.w - b.Dial.x, b.Dial.h)
	end)
	readout.Parent = root
	-- HUDController mounts the template before SkipController starts.
	local panel = parent:WaitForChild("MainHUD"):WaitForChild("Skip") :: Frame
	local border = panel:FindFirstChild("OuterStroke") :: UIStroke
	local skip = UIKit.hudButton(panel, onSkip)
	panel.Parent = root
	panel.Visible = true
	views.Skip = panel
	local power = UIKit.plate(root, "Power", hud.dusk)
	views.Power = power
	local track = part(power, "Track", hud.ink)
	track.Position = UDim2.fromOffset(4, 5)
	track.Size = UDim2.new(1, -8, 1, -10)
	UIKit.round(track, 6)
	local fill = part(track, "Fill", hud.mint)
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	UIKit.round(fill, 4)
	local lo, hi = MeterView.perfectSpan("power")
	local perfect = part(track, "Perfect", Presentation.perfect)
	perfect.Position = UDim2.new(0, -2, 1 - hi, 0)
	perfect.Size = UDim2.new(1, 4, hi - lo, 0)
	perfect.BackgroundTransparency = 0.18
	UIKit.round(perfect, 3)

	local dial = UIKit.plate(root, "Dial", hud.dusk)
	views.Dial = dial
	local start, finish = MeterView.perfectSpan("angle")
	for i = 0, 24 do
		local t = i / 24
		local a = math.pi * t
		local good = t >= start and t <= finish
		local tickMark = part(dial, "Tick", if good then Presentation.perfect else hud.white)
		tickMark.AnchorPoint = Vector2.new(0.5, 0.5)
		tickMark.Position = UDim2.fromScale(0.5 - 0.41 * math.cos(a), 0.62 - 0.49 * math.sin(a))
		tickMark.Size = UDim2.fromOffset(if good then 5 else 3, if good then 10 else 6)
		tickMark.Rotation = 180 * t - 90
		UIKit.round(tickMark, 2)
	end
	-- Rotation pivots around the center of the GuiObject, so rotate a transparent axle.
	local axle = part(dial, "Pivot", hud.ink)
	axle.BackgroundTransparency = 1
	axle.AnchorPoint = Vector2.new(0.5, 0.5)
	axle.Position = UDim2.fromScale(0.5, 0.62)
	axle.Size = UDim2.fromScale(0.75, 0.84)
	local needle = part(axle, "Needle", hud.gold)
	needle.Position = UDim2.new(0.5, -2, 0, 0)
	needle.Size = UDim2.new(0, 4, 0.5, 0)
	UIKit.round(needle, 2)
	local pin = part(dial, "Pin", hud.gold)
	pin.Size = UDim2.fromOffset(10, 10)
	pin.Position = UDim2.new(0.5, -5, 0.62, -5)
	UIKit.round(pin, 5)
	local zoneChip = UIKit.hudLabel(dial, "Zone", 20)
	zoneChip.Position = UDim2.fromScale(0.05, 0.70)
	zoneChip.Size = UDim2.fromScale(0.90, 0.26)

	local guidance = part(root, "Guidance", hud.ink)
	views.Hint = guidance
	guidance.BackgroundTransparency = 1
	local hint = UIKit.hudLabel(guidance, "Hint", 22)
	hint.TextWrapped = true
	hint.Size = UDim2.new(1, -12, 0.53, -3)
	local flash = UIKit.hudLabel(guidance, "Grade", 22, true)
	flash.Position = UDim2.fromScale(0, 0.61)
	flash.Size = UDim2.fromScale(1, 0.36)
	local note = UIKit.status("SkipNotice", 3)
	local autoText = ""

	local function flightLine(name: string, x: number, y: number): TextLabel
		local line = UIKit.hudLabel(readout, name, 23, name == "ZoneBanner")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(x, y)
		line.Size = UDim2.fromScale(0.46, 0.40)
		return line
	end
	local skips = flightLine("Skips", 0.25, 0.25)
	local chain = flightLine("Chain", 0.75, 0.25)
	local luck = flightLine("Luck", 0.25, 0.75)
	local zone = flightLine("ZoneBanner", 0.75, 0.75)
	zone.TextWrapped = true
	zone.TextColor3 = UIKit.hex(hud.gold)

	local reduced, cue = true, 1
	local handle = {} :: Handle
	function handle:step(still: boolean, obscured: boolean, reveal: boolean, enabled: boolean)
		reduced = still
		gui.Enabled = not obscured
		panel.Visible = not reveal
		skip.hit.Interactable = enabled
		readout.Visible = not reveal
		skip.animate(os.clock(), still or obscured, cue)
	end

	function handle:setAiming(aiming: boolean)
		power.Visible = aiming
		dial.Visible = aiming
		if not aiming then
			flash.Text = ""
		end
	end

	function handle:setHint(text: string)
		hint.Text = text
	end

	function handle:setFlash(text: string, hex: string)
		flash.Text = text
		flash.TextColor3 = UIKit.hex(if reduced then hud.white else hex)
	end

	function handle:setMeters(powerValue: number, angle: number, powerHex: string, angleHex: string, angleLabel: string)
		fill.Size = UDim2.fromScale(1, MeterView.powerFill(powerValue))
		fill.BackgroundColor3 = UIKit.hex(if reduced then hud.mint else powerHex)
		axle.Rotation = MeterView.needleDegrees(angle)
		needle.BackgroundColor3 = UIKit.hex(if reduced then hud.gold else angleHex)
		zoneChip.Text = angleLabel
		zoneChip.TextColor3 = needle.BackgroundColor3
	end

	function handle:setFlight(
		skipsText: string,
		chainText: string,
		luckText: string,
		zoneText: string,
		scale: number,
		chainGold: boolean
	)
		skips.Text = skipsText
		chain.Text = chainText
		luck.Text = luckText
		zone.Text = zoneText
		local boost = if reduced then 1 else math.clamp(scale, 1, 1.12)
		chain.Size = UDim2.fromScale(0.43 * boost, 0.40 * boost)
		chain.TextColor3 = UIKit.hex(if chainGold then hud.gold else hud.white)
	end

	function handle:setAuto(text: string)
		autoText = text
	end

	function handle:setToast(text: string)
		note.Text = if text ~= "" then text else autoText
		note.Visible = note.Text ~= ""
	end

	function handle:setPulse(scale: number)
		cue = scale
	end

	function handle:setOutline(on: boolean)
		border.Color = UIKit.hex(if on then hud.white else hud.ink)
	end

	function handle:destroy()
		note:Destroy()
		gui:Destroy()
	end

	handle:setAiming(false)
	gui.Parent = parent
	resize()
	return handle
end

return SkipHud
