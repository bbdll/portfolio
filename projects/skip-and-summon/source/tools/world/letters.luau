--!strict

-- Raised toy type for static copy. Only live data uses SurfaceGui.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Brick = require("./v7/brick")
local V7 = require("./v7/palette")
local Palette = require("./palette")

local Letters = {}

type Inst = Dom.Inst

local BUILDER = roblox.Font.fromName("FredokaOne")
local PIXEL = BUILDER

Letters.builder = BUILDER
Letters.pixel = PIXEL

-- Cap height is ten. Each stroke has a centre, size and optional rotation.
-- Curved bowls and their ink counters share the same ellipse in both exporters.
type Stroke = { x: number, y: number, w: number, h: number, angle: number, oval: boolean, ink: boolean }
local function bar(x: number, y: number, w: number, h: number, angle: number?, oval: boolean?, ink: boolean?): Stroke
	return { x = x, y = y, w = w, h = h, angle = angle or 0, oval = oval == true, ink = ink == true }
end
local function disc(x: number, y: number, w: number, h: number, ink: boolean?): Stroke
	return bar(x, y, w, h, 0, true, ink)
end
local function cut(x: number, y: number, w: number, h: number): Stroke
	return bar(x, y, w, h, 0, false, true)
end
local stem = bar(1.55, 5, 3.1, 10)
local bowl = disc(4.6, 5, 9.2, 10.2)
local hole = disc(4.6, 5, 3, 4.8, true)
local cap = disc(4, 6.45, 8, 7.1)
local eye = disc(4.1, 6.5, 2.25, 2.45, true)
local top = bar(3.6, 8.6, 7.2, 2.8)
local foot = bar(3.6, 1.4, 7.2, 2.8)
local waist = bar(3.2, 5, 6.4, 2.35)
local sCurve =
	{ disc(3.78, 6.94, 7.52, 6.3), disc(4.18, 3.06, 7.6, 6.3), cut(5.4, 7.05, 5.2, 1.56), cut(2.55, 2.95, 5.3, 1.56) }
local glyphs: { [string]: { Stroke } } = {
	A = {
		bar(2.64, 4.88, 2.98, 9.4, -18),
		bar(6.76, 4.88, 2.98, 9.4, 18),
		bar(4.7, 2.65, 5, 2.1),
		disc(4.7, 8.68, 4.2, 2.85),
	},
	B = {
		stem,
		disc(3.7, 7.1, 7.4, 5.9),
		disc(4.05, 3, 8.1, 6.1),
		disc(3.95, 7.1, 2, 1.85, true),
		disc(4.2, 3, 2.3, 1.9, true),
	},
	C = { bowl, hole, cut(7.75, 5, 3.8, 2.3) },
	D = { stem, disc(3.75, 5, 8.9, 10), disc(3.98, 5, 2.75, 4.6, true) },
	E = { stem, top, foot, waist },
	F = { stem, top, waist },
	G = { bowl, hole, cut(7.7, 6.35, 4, 1.5), bar(6.7, 4.1, 4.2, 2) },
	H = { stem, bar(6.85, 5, 3.1, 10), bar(4.2, 5, 6, 2.7) },
	I = { stem },
	J = { disc(3.7, 3.4, 7.4, 6.8), bar(5.85, 6.65, 3.1, 6.7), cut(3.45, 5.3, 1.7, 5.1), cut(1.4, 5.7, 3.2, 3.1) },
	K = { stem, bar(5, 6.8, 3.3, 6.5, -38), bar(5, 3.2, 3.3, 6.5, 38) },
	L = { stem, foot },
	M = { stem, bar(9.05, 5, 3.1, 10), bar(3.72, 6.53, 2.72, 6.48, 32), bar(6.88, 6.53, 2.72, 6.48, -32) },
	N = { stem, bar(7.1, 5, 3.1, 10), bar(4.35, 5, 2.72, 9.95, 33) },
	O = { bowl, hole },
	P = { stem, cap, eye },
	Q = { bowl, hole, bar(7.45, 1.75, 2.2, 5, 42) },
	R = { stem, cap, bar(6.05, 2.9, 3.15, 6, 31), eye },
	S = sCurve,
	T = { bar(4.1, 8.55, 8.2, 2.9), bar(4.1, 4.5, 3.25, 9) },
	U = { disc(4.2, 4.2, 8.4, 8.4), bar(4.2, 7.2, 8.4, 5.6), cut(4.2, 6.5, 2.5, 7.3) },
	V = { bar(2.85, 5, 3.3, 9.8, 16), bar(6.35, 5, 3.3, 9.8, -16) },
	W = {
		bar(2.25, 5, 2.87, 9.8, 10),
		bar(9.75, 5, 2.87, 9.8, -10),
		bar(4.55, 3.95, 2.72, 7.52, -21),
		bar(7.45, 3.95, 2.72, 7.52, 21),
	},
	X = { bar(4.2, 5, 3.2, 10, 32), bar(4.2, 5, 3.2, 10, -32) },
	Y = { bar(2.8, 6.8, 3.35, 6, 33), bar(6.2, 6.8, 3.35, 6, -33), bar(4.5, 2.7, 3.1, 5.4) },
	Z = { top, foot, bar(3.6, 5, 3.1, 8, -36) },
	["0"] = { bowl, hole },
	["1"] = { bar(3, 5, 3.25, 10), bar(1.8, 8, 3.6, 2.8, 25) },
	["2"] = { disc(3.8, 7, 7.6, 6), cut(2.55, 6.85, 5.2, 1.55), bar(3.7, 3.85, 2.65, 7.8, -48), foot },
	["3"] = { disc(3.6, 7.1, 7.2, 5.9), disc(3.8, 3, 7.6, 6.1), cut(1.9, 7.1, 4.5, 1.5), cut(1.9, 3, 4.8, 1.5) },
	["4"] = { bar(1.4, 6.8, 2.8, 6.4), bar(6, 5, 3, 10), bar(4.2, 4.1, 8.4, 2.6) },
	["5"] = { top, bar(1.5, 6.4, 3, 4.8), disc(3.62, 3.34, 7.24, 6.68), cut(1.83, 3.32, 5, 1.72) },
	["6"] = { disc(4, 3.6, 8, 7.2), bar(3.3, 6.6, 3.45, 6.8, -33), disc(4, 3.45, 2.25, 2.3, true) },
	["7"] = { top, bar(3.8, 4.7, 3.35, 9, -23) },
	["8"] = {
		disc(3.9, 7, 7.4, 6),
		disc(3.9, 3.1, 7.8, 6.2),
		disc(3.9, 7.15, 2, 1.8, true),
		disc(3.9, 3, 2.2, 2, true),
	},
	["9"] = { disc(4, 6.4, 8, 7.2), bar(4.7, 3.4, 3.45, 6.8, -33), disc(4, 6.55, 2.25, 2.3, true) },
	["+"] = { bar(3.55, 5, 7.1, 2.6), bar(3.55, 5, 2.6, 7.1) },
	["/"] = { bar(3.25, 5, 2.4, 10, -25) },
	[","] = { bar(1.5, 0.9, 2.35, 3.4, -24) },
	[":"] = { disc(1.5, 7.1, 3, 3), disc(1.5, 2.9, 3, 3) },
	[" "] = {},
}

local widths = {
	A = 9.4,
	B = 8.1,
	C = 9.2,
	D = 8.2,
	E = 7.2,
	F = 7.2,
	G = 9.2,
	H = 8.4,
	I = 3.1,
	J = 7.4,
	K = 8.35,
	L = 7.2,
	M = 10.6,
	N = 8.65,
	O = 9.2,
	P = 8,
	Q = 9.8,
	R = 9,
	S = 8,
	T = 8.2,
	U = 8.4,
	V = 9.2,
	W = 12,
	X = 8.4,
	Y = 9,
	Z = 7.2,
	["0"] = 9.2,
	["1"] = 4.65,
	["2"] = 7.6,
	["3"] = 7.6,
	["4"] = 8.4,
	["+"] = 7.1,
	["/"] = 6.5,
	[","] = 3,
	[":"] = 3,
	[" "] = 3.4,
}
-- Extend the decoration back to the face without moving its front plane.
local function layer(
	model: Inst,
	frame: any,
	step: number,
	name: string,
	dx: number,
	dy: number,
	depth: number,
	w: number,
	height: number,
	angle: number,
	round: boolean,
	color: any
)
	local f = frame * Dom.cf(dx, dy, depth * step) * roblox.CFrame.Angles(0, 0, math.rad(angle))
	local size = Dom.v3(w, height, step)
	if round then
		f *= roblox.CFrame.Angles(math.pi / 2, 0, 0)
		size = Dom.v3(w, step, height)
	end
	local p = Brick.stud(model, name, f, size, color)
	local extra = if name == "Glyph"
			or name == "Digit"
			or name == "Moon"
		then depth
		elseif name == "Glint" then 2
		elseif name == "Trim" or name == "Outline" then 1
		else 0
	if round or extra > 0 then
		local mesh = roblox.Instance.new(if round then "CylinderMesh" else "BlockMesh")
		local axis = if round then Dom.v3(0, 1, 0) else Dom.v3(0, 0, 1)
		mesh.Scale = Dom.v3(1, 1, 1) + axis * extra
		mesh.Offset = axis * (-step * extra / 2)
		mesh.Parent = p
	end
end

local function glyph(
	model: Inst,
	frame: any,
	step: number,
	name: string,
	ch: string,
	x: number,
	unit: number,
	h: number,
	title: any
)
	for j, part in glyphs[ch] do
		-- Preserve the run and rise of diagonals when condensing a long title.
		local angle = math.rad(part.angle)
		local rise, run = math.cos(angle) * h, math.sin(angle) * unit
		local length = math.sqrt(rise * rise + run * run)
		layer(
			model,
			frame,
			step,
			name,
			x + part.x * unit,
			(part.y - 5) * h,
			j,
			part.w * unit,
			part.h * length,
			math.deg(math.atan2(run, rise)),
			part.oval,
			if part.ink then V7.day.ink else title
		)
	end
end

function Letters.digit(model: Inst, frame: any, index: number)
	local ch = tostring(index)
	glyph(model, frame, 0.16, "Digit", ch, -widths[ch] / 2, 1, 1, V7.day.pearl)
end

function Letters.word(
	parent: Inst,
	text: string,
	x: number,
	y: number,
	z: number,
	opts: { maxWidth: number?, cellW: number?, cellH: number?, toward: number? }?
)
	local chars = string.upper(text)
	local gap = 1.65
	local width = -gap
	for i = 1, #chars do
		width += (widths[chars:sub(i, i)] or 8) + gap
	end
	local direction = if opts and opts.toward then opts.toward else 1
	local zone = chars:find("LAKE") ~= nil or chars:find("POND") ~= nil or direction == -1
	local featured = zone or chars == "AQUARIUM" or chars == "STONES" or chars == "TANK" or chars == "LAUNCHERS"
	local pad = if featured then 21 else 11
	local unit = math.min(((opts and opts.cellW) or 0.55) * 0.5, ((opts and opts.maxWidth) or 25) / (width + pad + 1))
	local h = math.min(((opts and opts.cellH) or 1) * 0.205, unit * 1.32)
	unit = math.min(unit, h * 1.12)
	local model = Dom.model("Lettering", parent)
	model:SetAttribute("Inscription", text)
	model:SetAttribute("WorldModel", "sign_" .. text:lower():gsub("[^a-z0-9]+", "_"))
	model:SetAttribute("Front", direction)
	local frame = Dom.cf(x, y, z) * roblox.CFrame.Angles(0, if direction == 1 then 0 else math.pi, 0)
	local day = V7.day
	local step = math.max(0.07, h * 0.29)
	local length = (width + pad) * unit
	local corner = math.min(h * 5.85, length * 0.23)
	local function band(name: string, d: number, inset: number, color: any, dy: number)
		local size = 16 * h - 2 * inset
		local r = corner - inset
		layer(model, frame, step, name, 0, dy, d, length - 2 * corner, size, 0, false, color)
		for _, side in { -1, 1 } do
			layer(model, frame, step, name, side * (length / 2 - corner), dy, d + 1, 2 * r, size, 0, true, color)
		end
	end
	local title = if zone then day.gold else day.pearl
	if featured or #chars == 1 then
		band("Shadow", -5, 0, day.lilac, -1.2 * h)
	else
		layer(model, frame, step, "Shadow", 0, -6.7 * h, -4, length - 2 * corner, 4.9 * h, 0, false, day.lilac)
	end
	band("Trim", -3, 0, V7.night.teal, 0)
	band("Outline", -1, h * 1.25, day.ink, 0)
	if featured then
		layer(model, frame, step, "Glint", 0, 7.56 * h, 0, length - 2.2 * corner, 0.62 * h, 0, false, day.cream)
		for _, side in { -1, 1 } do
			local moon = side * (length / 2 - 5.9 * unit)
			layer(
				model,
				frame,
				step,
				"Moon",
				moon,
				0,
				1,
				5.45 * unit,
				5.45 * unit,
				0,
				true,
				if title == day.gold then day.cream else day.gold
			)
			layer(
				model,
				frame,
				step,
				"MoonCut",
				moon - side * 1.03 * unit,
				0.88 * unit,
				2,
				4.6 * unit,
				4.6 * unit,
				0,
				true,
				day.ink
			)
		end
	end
	local cursor = -width / 2
	for i = 1, #chars do
		local ch = chars:sub(i, i)
		glyph(model, frame, step, "Glyph", ch, cursor * unit, unit, h, title)
		cursor += (widths[ch] or 8) + gap
	end
	return model
end

export type Line = {
	text: string,
	color: any,
	font: any,
	name: string?,
}

-- Studded board. SurfaceGui sits on the +Z face (players on the pond side, looking back).
function Letters.board(
	parent: Inst,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	faceColor: any,
	trimColor: any,
	lines: { Line },
	toward: number?
): Inst
	local colors = table.clone(V7.sun)
	colors.body = if faceColor == V7.day.cream then V7.day.navy else faceColor
	colors.base = if trimColor == Palette.ink then V7.night.teal else trimColor
	local model = Brick.sign(parent, Dom.cf(x, y, z), colors, Dom.v3(sx, sy, sz))
	model.Name = name
	local board = model.Board
	if toward == -1 then
		local trim = model.Trim
		trim.CFrame = Dom.cf(x, y, z + sz / 2 + trim.Size.Z / 2)
		trim.Position = trim.CFrame.Position
	end

	local live = {}
	local pitch = sy / #lines
	local face = toward or 1
	for i, line in lines do
		if
			line.name == "Rate"
			or line.name == "Rows"
			or line.name == "Count"
			or line.name == "Countdown"
			or line.text == ""
		then
			table.insert(live, line)
		else
			Letters.word(
				model,
				line.text,
				x,
				y + ((#lines + 1) / 2 - i) * pitch,
				z + face * (sz / 2 + 0.46),
				{ maxWidth = sx - 0.7, cellH = math.max(0.12, (pitch - 0.43) / 3), toward = face }
			)
		end
	end
	if #live == 0 then
		return model
	end
	local gui = roblox.Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = if toward == -1 then roblox.Enum.NormalId.Front else roblox.Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.PixelsPerStud = 36
	gui.SizingMode = roblox.Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.MaxDistance = 220
	gui.Parent = board

	local holder = roblox.Instance.new("Frame")
	holder.Name = "Lines"
	holder.BackgroundTransparency = 1
	holder.Size = roblox.UDim2.fromScale(0.94, #live / #lines)
	holder.Position = roblox.UDim2.fromScale(0.03, 1 - #live / #lines)
	holder.Parent = gui
	local layout = roblox.Instance.new("UIListLayout")
	layout.FillDirection = roblox.Enum.FillDirection.Vertical
	layout.HorizontalAlignment = roblox.Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = roblox.Enum.VerticalAlignment.Center
	layout.Parent = holder

	local count = #live
	for _, line in live do
		local label = roblox.Instance.new("TextLabel")
		label.Name = if line.name ~= nil then line.name else "Line"
		label.BackgroundTransparency = 1
		label.Size = roblox.UDim2.new(1, 0, 1 / count, 0)
		label.FontFace = line.font
		label.Text = line.text
		label.TextColor3 = V7.day.pearl
		label.TextScaled = true
		label.TextXAlignment = roblox.Enum.TextXAlignment.Center
		label.TextYAlignment = roblox.Enum.TextYAlignment.Center
		local stroke = roblox.Instance.new("UIStroke")
		stroke.Thickness = 3.5
		stroke.Color = Dom.rgb(0, 0, 0)
		stroke.Parent = label
		label.Parent = holder
	end
	return model
end

-- Ten blank rows plus the scope label is a separate part. Rows are named Row1..Row10.
function Letters.rows(board: Inst, count: number)
	local gui = board:FindFirstChild("Sign")
	if gui == nil then
		error("board has no Sign")
	end
	local holder = gui:FindFirstChild("Lines")
	if holder == nil then
		error("board has no Lines")
	end
	for _, child in holder:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for i = 1, count do
		local label = roblox.Instance.new("TextLabel")
		label.Name = "Row" .. tostring(i)
		label.BackgroundTransparency = 1
		label.Size = roblox.UDim2.new(1, 0, 1 / count, 0)
		label.FontFace = BUILDER
		label.Text = ""
		label.TextColor3 = V7.day.pearl
		label.TextScaled = true
		local stroke = roblox.Instance.new("UIStroke")
		stroke.Thickness = 3.5
		stroke.Color = Dom.rgb(0, 0, 0)
		stroke.Parent = label
		label.Parent = holder
	end
end

function Letters.line(text: string, color: any, font: any, name: string?): Line
	return { text = text, color = color, font = font, name = name }
end

return Letters
