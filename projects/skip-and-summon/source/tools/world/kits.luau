--!strict

-- Shared dock, buoy, fence, tree, and gate pieces. Positions are world studs.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Brick = require("./v7/brick")
local V7 = require("./v7/palette")
local Letters = require("./letters")
local Palette = require("./palette")
local PlotLayout = require("../../common/shared/Config/Plots")

local Kits = {}

type Inst = Dom.Inst
type Paint = Dom.Paint

local function weld(color: any, collide: boolean?): Paint
	local paint = Dom.plastic(color, Palette.WELD, collide)
	if collide ~= true then
		paint.shadow = false
	end
	return paint
end

local function noShadow(paint: Paint): Paint
	paint.shadow = false
	return paint
end

-- Side ropes and a lantern on the land end. The water edge stays the ShoreRail, not a wall.
function Kits.dockTrim(dock: Inst, x: number, postColor: any, bulbColor: any, neonBulb: boolean)
	local rope = noShadow(weld(postColor, false))
	Dom.bar(dock, "Rope", x - 4.5, 2.4, -13.5, x - 4.5, 2.4, -0.5, 0.25, rope)
	Dom.bar(dock, "Rope", x + 4.5, 2.4, -13.5, x + 4.5, 2.4, -0.5, 0.25, rope)
	local post = Dom.plastic(postColor, Palette.WELD, false)
	Dom.block(dock, "LanternPost", 1, 6, 1, x + 3.2, 4, -12, post)
	local bulb = if neonBulb then Dom.neon(bulbColor) else Dom.plastic(bulbColor, Palette.STUDS, false)
	bulb.shadow = false
	local bulbH = if neonBulb then 0.4 else 0.6
	Dom.block(dock, "Bulb", 0.6, bulbH, 0.6, x + 3.2, 7.2, -12, bulb)
end

-- One dock per plot on the hub pitch, plus the caller's world X offset.
function Kits.dockRow(
	parent: Inst,
	worldX: number,
	plankColor: any,
	plankVariant: string,
	postColor: any,
	bulbColor: any,
	neonBulb: boolean?
)
	local plank = Dom.plastic(plankColor, plankVariant, true)
	local post = Dom.plastic(postColor, Palette.WELD, true)
	for i = 1, PlotLayout.plots do
		local x = worldX + PlotLayout.dockX(i)
		local dock = Dom.model("Dock" .. tostring(i), parent)
		Dom.block(dock, "Dock", 16, 1, 20, x, 0.5, -10, plank)
		Dom.block(dock, "Post", 1, 4, 1, x - 7.5, 3, -19.5, post)
		Dom.block(dock, "Post", 1, 4, 1, x + 7.5, 3, -19.5, post)
		Dom.block(dock, "Post", 1, 4, 1, x - 7.5, 3, -0.5, post)
		Dom.block(dock, "Post", 1, 4, 1, x + 7.5, 3, -0.5, post)
		Dom.block(dock, "ShoreRail", 16, 2, 0.4, x, 2, 0, post)
		local lip = noShadow(Dom.plastic(postColor, Palette.WELD, false))
		Dom.block(dock, "Trim", 10, 0.3, 0.35, x, 1.15, -13.8, lip)
		Dom.block(dock, "Trim", 10, 0.3, 0.35, x, 1.15, -0.2, lip)
		Dom.invisible(dock, "DockSpawn", 2, 0.2, 2, Dom.look(x, 1.1, -6, x, 1.1, 2), false)
		Kits.dockTrim(dock, x, postColor, bulbColor, neonBulb == true)
	end
end

-- Invisible colliders in the dock gaps and past the end docks. Z = -1 to 1, Y = 0 to 4.
-- Gap width is the pitch minus the 16-stud dock.
function Kits.gapRails(parent: Inst, worldX: number)
	local count = PlotLayout.plots
	local gap = PlotLayout.pitch - 16
	local half = 8
	local docks = table.create(count)
	for i = 1, count do
		docks[i] = worldX + PlotLayout.dockX(i)
	end
	for i = 1, count - 1 do
		local mid = (docks[i] + docks[i + 1]) / 2
		Dom.invisible(parent, "GapRail", gap, 4, 2, Dom.cf(mid, 2, 0), true)
	end
	Dom.invisible(parent, "GapRail", gap, 4, 2, Dom.cf(docks[1] - half - gap / 2, 2, 0), true)
	Dom.invisible(parent, "GapRail", gap, 4, 2, Dom.cf(docks[count] + half + gap / 2, 2, 0), true)
end

-- Eight beads on a radius-8 ring. Shore uses each shore color once. Neon edge is 0.3 thick.
-- `hull` is a darker rim on light water, or a lighter rim on Mistwood's dark water.
function Kits.buoy(parent: Inst, name: string, worldX: number, z: number, color: any, shore: boolean, hull: any?)
	local model = Dom.model(name, parent)
	local y = 0.85
	for i = 0, 7 do
		local ang = i / 8 * math.pi * 2
		local px = worldX + math.cos(ang) * 8
		local pz = z + math.sin(ang) * 8
		local bead = color
		if shore then
			bead = Palette.shore[(i % #Palette.shore) + 1]
		end
		local body = Dom.plastic(bead, Palette.STUDS, false)
		body.shadow = false
		Dom.block(model, "Bead", 2, 1.6, 2, px, y, pz, body)
		if hull ~= nil then
			local plate = Dom.plastic(hull, Palette.STUDS, false)
			plate.shadow = false
			Dom.block(model, "Hull", 2.3, 0.35, 2.3, px, y - 0.7, pz, plate)
		end
		local tx = -math.sin(ang)
		local tz = math.cos(ang)
		local edgeCf = roblox.CFrame.lookAt(Dom.v3(px, y + 0.7, pz), Dom.v3(px + tx, y + 0.7, pz + tz))
		Dom.part("Part", model, "Edge", Dom.v3(0.3, 0.3, 2.2), edgeCf, Dom.neon(bead))
	end
	return model
end

function Kits.markers(parent: Inst, worldX: number, suffix: string, width: number)
	Dom.invisible(parent, "LakeStart_" .. suffix, width, 0.2, 0.4, Dom.look(worldX, 1, 0, worldX, 1, 8), false)
	Dom.invisible(parent, "LakeDir_" .. suffix, 1, 1, 1, Dom.cf(worldX, 1, 8), false)
end

function Kits.tree(
	parent: Inst,
	x: number,
	z: number,
	trunkH: number,
	canopy: number,
	trunkColor: any,
	leafColor: any,
	canopyH: number?,
	yaw: number?,
	band: boolean?
)
	local height = if canopyH ~= nil then canopyH else canopy * 0.65
	local trunk = Dom.plastic(trunkColor, Palette.WELD, false)
	local leaf = Dom.plastic(leafColor, Palette.UNIVERSAL, false)
	Dom.block(parent, "Trunk", 2, trunkH, 2, x, trunkH / 2, z, trunk, yaw)
	if band ~= false then
		local wrap = noShadow(weld(trunkColor, false))
		Dom.block(parent, "Trim", 2.3, 0.3, 2.3, x, trunkH * 0.62, z, wrap, yaw)
	end
	Dom.block(parent, "Canopy", canopy, height, canopy, x, trunkH + height * 0.5, z, leaf, yaw)
end

local function postAt(parent: Inst, seen: { [string]: boolean }, x: number, z: number, color: any)
	local key = string.format("%.2f,%.2f", x, z)
	if seen[key] then
		return
	end
	seen[key] = true
	Dom.block(parent, "Post", 1, 4, 1, x, 2, z, Dom.plastic(color, Palette.WELD, true))
end

-- Two rails spanning the whole edge. Colinear bays are not separate parts.
local function runRails(parent: Inst, x1: number, z1: number, x2: number, z2: number, color: any)
	local spanX = math.abs(x2 - x1)
	local spanZ = math.abs(z2 - z1)
	local rail = noShadow(weld(color, true))
	local mx = (x1 + x2) / 2
	local mz = (z1 + z2) / 2
	if spanX >= spanZ then
		local length = math.max(spanX, 0.4)
		Dom.block(parent, "Rail", length, 0.4, 0.4, mx, 2, mz, rail)
		Dom.block(parent, "Rail", length, 0.4, 0.4, mx, 3.4, mz, rail)
	else
		local length = math.max(spanZ, 0.4)
		Dom.block(parent, "Rail", 0.4, 0.4, length, mx, 2, mz, rail)
		Dom.block(parent, "Rail", 0.4, 0.4, length, mx, 3.4, mz, rail)
	end
end

-- Posts about every `step`. A remainder under 2 studs joins the last bay instead of a doubled corner.
local function walk(a: number, b: number, step: number): { number }
	local pts = { a }
	local dir = if b >= a then 1 else -1
	local cursor = a
	while true do
		local remain = math.abs(b - cursor)
		if remain <= 0.2 then
			break
		end
		if remain <= step + 2 then
			table.insert(pts, b)
			break
		end
		cursor += dir * step
		table.insert(pts, cursor)
	end
	return pts
end

-- Yard fence. Rails are one pair per straight run. Posts at the ends, the gate, and the middle of a long run.
-- `includeLeft` false skips the left side so neighbouring yards do not stack two fences one stud apart.
function Kits.fence(parent: Inst, dockX: number, backZ: number, color: any, includeLeft: boolean?): Inst
	local model = Dom.model("Fence", parent)
	local x0 = dockX - 13
	local x1 = dockX + 13
	local z0 = -21
	local seen: { [string]: boolean } = {}
	local gateL = dockX - 2
	local gateR = dockX + 2
	local leftOn = if includeLeft == nil then true else includeLeft

	local function supports(alongX: boolean, fixed: number, from: number, to: number)
		local pts = { from, to }
		if math.abs(to - from) > 8 then
			table.insert(pts, 2, (from + to) / 2)
		end
		for _, value in pts do
			if alongX then
				postAt(model, seen, value, fixed, color)
			else
				postAt(model, seen, fixed, value, color)
			end
		end
	end

	supports(true, z0, x0, gateL)
	supports(true, z0, gateR, x1)
	runRails(model, x0, z0, gateL, z0, color)
	runRails(model, gateR, z0, x1, z0, color)
	-- One diagonal on each dock-facing wing. The long sides stay a single rail run.
	local brace = noShadow(weld(color, false))
	Dom.bar(model, "Brace", x0, 1.2, z0, gateL, 3.6, z0, 0.3, brace)
	Dom.bar(model, "Brace", gateR, 1.2, z0, x1, 3.6, z0, 0.3, brace)
	if leftOn then
		supports(false, x0, z0, backZ)
		runRails(model, x0, z0, x0, backZ, color)
	else
		postAt(model, seen, x0, backZ, color)
	end
	supports(false, x1, z0, backZ)
	runRails(model, x1, z0, x1, backZ, color)
	supports(true, backZ, x0, x1)
	runRails(model, x0, backZ, x1, backZ, color)
	return model
end

-- One straight run. Posts at the ends and once in the middle when the span is long. Two rails, no per-bay crosses.
function Kits.spanFence(parent: Inst, x1: number, z1: number, x2: number, z2: number, color: any): Inst
	local model = Dom.model("ShoreFence", parent)
	local seen: { [string]: boolean } = {}
	local alongX = math.abs(x2 - x1) >= math.abs(z2 - z1)
	local pts = if alongX then walk(x1, x2, 10) else walk(z1, z2, 10)
	for _, value in pts do
		if alongX then
			postAt(model, seen, value, z1, color)
		else
			postAt(model, seen, x1, value, color)
		end
	end
	runRails(model, x1, z1, x2, z2, color)
	return model
end

-- Chunky stud crate. Decor only, so it does not become a step.
function Kits.crate(parent: Inst, x: number, y: number, z: number, color: any, plain: boolean?): Inst
	local model = Dom.model("Crate", parent)
	Dom.block(model, "Box", 2.2, 2.2, 2.2, x, y, z, Dom.plastic(color, Palette.STUDS, false))
	if plain == true then
		return model
	end
	local trim = noShadow(weld(Palette.wood, false))
	Dom.block(model, "Trim", 2.4, 0.3, 0.3, x, y + 0.95, z + 1.1, trim)
	Dom.block(model, "Trim", 2.4, 0.3, 0.3, x, y - 0.95, z + 1.1, trim)
	Dom.block(model, "Trim", 0.3, 2.4, 0.3, x - 1.05, y, z + 1.1, trim)
	Dom.block(model, "Trim", 0.3, 2.4, 0.3, x + 1.05, y, z + 1.1, trim)
	local brace = noShadow(weld(Palette.wood, false))
	Dom.bar(model, "Brace", x - 0.8, y - 0.8, z + 1.15, x + 0.8, y + 0.8, z + 1.15, 0.25, brace)
	Dom.bar(model, "Brace", x - 0.8, y + 0.8, z + 1.15, x + 0.8, y - 0.8, z + 1.15, 0.25, brace)
	return model
end

-- Low soil and three oversized blooms. Sits on grass; the path underneath still walks.
function Kits.flowerBed(parent: Inst, x: number, z: number, colors: V7.Swatch?): Inst
	local model = Dom.model("FlowerBed", parent)
	local c = colors or V7.rose
	local f = Dom.cf(x, 0.24, z)
	local v, cf = Dom.v3, Dom.cf
	Brick.stud(model, "Soil", f * cf(0, 0.85, 0), v(6.8, 1.7, 3.6), c.base)
	Brick.stud(model, "Lip", f * cf(0, 1.74, 0), v(7.4, 0.56, 4.2), c.cap)
	for _, side in { -1, 1 } do
		local blade = Brick.stud(model, "Grass", f * cf(2.7 * side, 3.36, 1.15), v(0.54, 1.8, 0.48), V7.day.mint)
		Dom.tag(blade, "SwayReed")
	end
	Brick.glow(model, f * cf(0, 4.65, 0), v(0.9, 0.38, 0.9), V7.night.teal, "Pollen")
	Brick.stud(model, "Foliage", f * cf(0, 2.4, 0), v(6.5, 1.1, 3.4), V7.day.jade)
	for _, side in { -1, 1 } do
		local tilt = roblox.CFrame.Angles(0, 0, -side * math.rad(27))
		Brick.stud(model, "Leaf", f * cf(side * 2.45, 3.05, 0.4) * tilt, v(1.45, 2.6, 1.8), V7.day.mint)
		Brick.stud(model, "Bloom", f * cf(side * 1.72, 3.21, -0.65) * tilt, v(1.5, 1.6, 1.6), c.shine)
	end
	Brick.stud(model, "Bloom", f * cf(0, 3.55, 0) * roblox.CFrame.Angles(0, math.pi / 4, 0), v(2.1, 2.1, 2.1), c.body)
	return model
end

-- Seat 4×1.5×0.4. Collides so a player can sit; the thin legs do not cast.
function Kits.bench(parent: Inst, x: number, z: number, color: any)
	local seat = noShadow(Dom.plastic(color, Palette.WELD, true))
	Dom.block(parent, "Bench", 4, 0.4, 1.5, x, 1, z, seat)
	local leg = noShadow(Dom.plastic(color, Palette.WELD, true))
	Dom.block(parent, "Leg", 0.4, 0.8, 0.4, x - 1.6, 0.4, z, leg)
	Dom.block(parent, "Leg", 0.4, 0.8, 0.4, x + 1.6, 0.4, z, leg)
end

-- Three thicker reeds covering the same clump. `z` should stay off the docks and off the zone lines.
function Kits.reeds(parent: Inst, x: number, z: number, color: any, yaw: number?)
	local reed = Dom.plastic(color, Palette.STUDS, false)
	reed.shadow = false
	local rad = math.rad(yaw or 0)
	for n = 0, 2 do
		local ox = (n - 1) * 0.7
		local oz = (n % 2) * 0.45
		local rx = ox * math.cos(rad) - oz * math.sin(rad)
		local rz = ox * math.sin(rad) + oz * math.cos(rad)
		Dom.tag(Dom.block(parent, "Reed", 0.65, 3, 0.65, x + rx, 1.5, z + rz, reed, yaw), "SwayReed")
	end
end

-- Catch under the smooth water. The surface stays open; dock rails are unchanged.
function Kits.waterBed(parent: Inst, worldX: number, width: number, length: number, zCenter: number)
	Dom.safety(parent, "WaterBed", width, 0.4, length, Dom.cf(worldX, -3.8, zCenter))
end

export type GateOpts = {
	cx: number,
	cy: number,
	cz: number,
	openX: number,
	openY: number,
	depth: number,
	colors: V7.Swatch,
	title: string?,
	titleWidth: number?,
	gui: string?,
	barrier: boolean?,
	chains: boolean?,
	yaw: number?,
}

-- Portal frame. Barrier and chains are optional (hub return arch is open).
function Kits.gate(parent: Inst, name: string, opts: GateOpts): Inst
	local y0 = opts.cy - opts.openY / 2
	local headerY = y0 + opts.openY + 0.7
	local model =
		Brick.arch(parent, Dom.cf(opts.cx, y0, opts.cz), opts.colors, Dom.v3(opts.openX, opts.openY, opts.depth))
	model.Name = name
	model:SetAttribute("WorldModel", "pier_gate")
	if opts.barrier == true then
		local bar = Brick.paint(opts.colors.base)
		bar.transparency = 0.55
		Dom.block(model, "Barrier", opts.openX, opts.openY, 0.4, opts.cx, opts.cy, opts.cz, bar)
	end
	if opts.chains == true then
		local link = Brick.paint(V7.day.gold)
		Dom.block(model, "Chain", opts.openX * 0.72, 0.4, 0.4, opts.cx, y0 + opts.openY - 1.2, opts.cz, link)
	end
	if opts.title ~= nil then
		local boardW = opts.titleWidth or 22
		local boardY = headerY + 2.6
		Letters.board(
			model,
			"Header",
			boardW,
			4.4,
			0.6,
			opts.cx,
			boardY,
			opts.cz + 1.63,
			V7.day.navy,
			opts.colors.cap,
			{
				Letters.line(opts.title, Palette.letter, Letters.builder, "Title"),
				Letters.line(opts.gui or "", Palette.letter, Letters.builder, "Unlock"),
			}
		)
	end
	if opts.yaw ~= nil and opts.yaw ~= 0 then
		local pivot = Dom.cf(opts.cx, opts.cy, opts.cz)
		model.WorldPivot = pivot
		Dom.pivotTo(model, pivot * roblox.CFrame.Angles(0, math.rad(opts.yaw), 0))
	end
	return model
end

-- Leaderboard frame. The title sits on the studded board. Ten empty rows. ScopeToggle sits on the lower frame.
function Kits.leaderboard(parent: Inst, name: string, x: number, y: number, z: number, title: string)
	local model = Letters.board(
		parent,
		name,
		14,
		8,
		1,
		x,
		y,
		z,
		V7.day.navy,
		V7.day.gold,
		{ Letters.line("", Palette.letter, Letters.builder, "Rows") }
	)
	local board = model:FindFirstChild("Board")
	Letters.rows(board, 10)
	local sign = if board ~= nil then board:FindFirstChild("Sign") else nil
	local lines = if sign ~= nil then sign:FindFirstChild("Lines") else nil
	if lines ~= nil then
		-- Leave the bottom quarter for ScopeToggle.
		lines.Size = roblox.UDim2.new(1, 0, 0.54, 0)
		lines.Position = roblox.UDim2.new(0, 0, 0.22, 0)
	end
	Letters.word(model, title, x, y + 3.08, z + 0.96, { maxWidth = 13.1, cellH = 0.42 })
	local scope = Dom.model("ScopeToggle", model)
	Letters.word(
		scope,
		if name == "Board_TopAquariums" then "Weekly" else "Global",
		x - 3.63,
		y - 3,
		z + 0.96,
		{ maxWidth = 5.32, cellH = 0.39 }
	)
	Letters.word(scope, "This Server", x + 3.1, y - 3, z + 0.96, { maxWidth = 6.93, cellH = 0.39 })
	return model
end

return Kits
