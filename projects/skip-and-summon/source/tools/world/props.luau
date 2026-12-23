--!strict

-- Map v2 prop kit. One builder per id, at most 6 parts. Layout files only pass placements.
-- Pivot is the bottom centre. An Attachment named Anchor sits on that pivot (not a part).

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Brick = require("./v7/brick")
local HubPlots = require("./v7/hub_plots")
local V7 = require("./v7/palette")
local Letters = require("./letters")
local Palette = require("./palette")

local Props = {}

type Inst = Dom.Inst
type Paint = Dom.Paint

Props.dockWidth = 16
Props.dockLength = 20
Props.dockCenterZ = -10
Props.tankFoot = 16
Props.tankWall = 14
Props.tankPeak = 20
Props.maxParts = 6

export type Placement = {
	id: string,
	zone: string,
	x: number,
	y: number,
	z: number,
	yaw: number?,
	scale: number?,
	text: string?,
}

local function put(
	model: Inst,
	scale: number,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	paint: Paint,
	className: string?
): Inst
	local s = if scale > 0 then scale else 1
	return Dom.part(
		className or "Part",
		model,
		name,
		Dom.v3(sx * s, sy * s, sz * s),
		Dom.cf(x * s, y * s, z * s),
		paint
	)
end

local function loose(color: any): Paint
	local paint = Dom.plastic(color, Palette.STUDS, false)
	paint.shadow = false
	return paint
end

local function stud(color: any, collide: boolean?): Paint
	return Dom.plastic(color, Palette.STUDS, collide == true)
end

local function universal(color: any, collide: boolean?): Paint
	return Dom.plastic(color, Palette.UNIVERSAL, collide == true)
end

local function weld(color: any, collide: boolean?): Paint
	local paint = Dom.plastic(color, Palette.WELD, collide == true)
	if collide ~= true then
		paint.shadow = false
	end
	return paint
end

local function countParts(model: Inst): number
	local count = 0
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

local function anchor(model: Inst)
	local base: Inst? = nil
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			base = child
			break
		end
	end
	local host = base
	if host == nil then
		error("prop has no part for Anchor")
	end
	local att = roblox.Instance.new("Attachment")
	att.Name = "Anchor"
	att.Position = host.CFrame:PointToObjectSpace(roblox.Vector3.zero)
	att.Parent = host
end

local function rock(model: Inst, scale: number, sx: number, sy: number, sz: number, color: any, cap: any?)
	put(model, scale, "Body", sx, sy, sz, 0, sy / 2, 0, Brick.paint(color))
	if cap ~= nil then
		put(model, scale, "Cap", sx * 0.72, sy * 0.28, sz * 0.72, 0, sy + sy * 0.1, 0, loose(cap))
	end
end

local function tree(
	model: Inst,
	scale: number,
	trunkH: number,
	canopy: number,
	canopyH: number,
	trunkColor: any,
	leafColor: any,
	capColor: any?
)
	put(model, scale, "Trunk", 2, trunkH, 2, 0, trunkH / 2, 0, Brick.paint(trunkColor))
	put(model, scale, "Canopy", canopy, canopyH, canopy, 0, trunkH + canopyH * 0.45, 0, Brick.paint(leafColor))
	if capColor ~= nil then
		put(
			model,
			scale,
			"Cap",
			canopy * 0.62,
			canopyH * 0.45,
			canopy * 0.62,
			0,
			trunkH + canopyH * 0.82,
			0,
			Brick.paint(capColor)
		)
	end
end

local function addDock(
	parent: Inst,
	cx: number,
	baseY: number,
	cz: number,
	width: number,
	length: number,
	plankColor: any,
	postColor: any
): Inst
	local plank = Brick.paint(plankColor, true)
	local post = Brick.paint(postColor)
	local dock = Dom.block(parent, "Dock", width, 1, length, cx, baseY + 0.5, cz, plank)
	local hx = width / 2 - 0.5
	local hz = length / 2 - 0.5
	Dom.block(parent, "Post", 1, 3, 1, cx - hx, baseY + 2.5, cz - hz, post)
	Dom.block(parent, "Post", 1, 3, 1, cx + hx, baseY + 2.5, cz - hz, post)
	Dom.block(parent, "Post", 1, 3, 1, cx - hx, baseY + 2.5, cz + hz, post)
	Dom.block(parent, "Post", 1, 3, 1, cx + hx, baseY + 2.5, cz + hz, post)
	Dom.block(parent, "ShoreRail", width - 2, 2, 0.4, cx, baseY + 2, cz + length / 2, post)
	return dock
end

-- Walkable hub dock. Parts stay on the plot so Dock and ShoreRail keep their contract names.
function Props.plotDock(plot: Inst, x: number, colors: V7.Swatch)
	local dock = addDock(plot, x, 0, Props.dockCenterZ, Props.dockWidth, Props.dockLength, V7.day.navy, colors.base)
	plot.ShoreRail.Transparency = 0.68
	dock:SetAttribute("PropId", "dock_large")
	dock:SetAttribute("Zone", "Hub")
	local att = roblox.Instance.new("Attachment")
	att.Name = "Anchor"
	att.Position = roblox.Vector3.new(0, -0.5, 0)
	att.Parent = dock
end

local builders: { [string]: (Inst, number, string?) -> () } = {}

builders.tank_glass_large = function(model: Inst, _scale: number, _text: string?)
	model:SetAttribute("Footprint", Props.tankFoot)
	model:SetAttribute("WallHeight", Props.tankWall)
	model:SetAttribute("RoofPeak", Props.tankPeak)
	local glass = Brick.glass(true)
	local wallY = 0.4 + Props.tankWall / 2
	local inset = Props.tankFoot / 2 - 0.2
	local span = Props.tankFoot - 0.8
	put(model, 1, "Pane", span, Props.tankWall, 0.4, 0, wallY, inset, glass)
	put(model, 1, "Pane", span, Props.tankWall, 0.4, 0, wallY, -inset, glass)
	put(model, 1, "Pane", 0.4, Props.tankWall, span, -inset, wallY, 0, glass)
	put(model, 1, "Pane", 0.4, Props.tankWall, span, inset, wallY, 0, glass)
	-- The pierced glass canopy is built once, in Polish.tank.
	model:SetAttribute("WorldModel", "tank")
end

builders.dock_large = function(model: Inst, _scale: number, _text: string?)
	addDock(model, 0, 0, 0, Props.dockWidth, Props.dockLength, V7.day.navy, V7.day.pine)
end

builders.dock_mistwood = function(model: Inst, _scale: number, _text: string?)
	addDock(model, 0, 0, 0, 14, 18, Palette.mistDock, Palette.trunk)
end

builders.dock_glacier = function(model: Inst, _scale: number, _text: string?)
	addDock(model, 0, 0, 0, 14, 18, Palette.frostDock, Palette.ice)
end

builders.rock_pebble_s = function(model: Inst, scale: number, _text: string?)
	rock(model, scale, 2, 1, 2, V7.day.plum, nil)
end

builders.rock_pebble_m = function(model: Inst, scale: number, _text: string?)
	rock(model, scale, 3, 2, 3, V7.day.pine, V7.day.ice)
end

builders.rock_pebble_l = function(model: Inst, scale: number, _text: string?)
	rock(model, scale, 5, 3, 4, V7.day.navy, V7.day.lilac)
end

builders.rock_moss = function(model: Inst, scale: number, _text: string?)
	rock(model, scale, 4, 2.5, 3, V7.day.pine, V7.day.mint)
end

builders.rock_ice = function(model: Inst, scale: number, _text: string?)
	rock(model, scale, 4, 3, 4, Palette.ice, Palette.snow)
end

builders.tree_round_m = function(model: Inst, scale: number, _text: string?)
	tree(model, scale, 8, 8, 4.2, V7.day.navy, V7.day.jade, nil)
end

builders.tree_round_l = function(model: Inst, scale: number, _text: string?)
	tree(model, scale, 10, 11, 6, V7.day.navy, V7.day.plum, V7.day.lilac)
end

builders.pine_mistwood_m = function(model: Inst, scale: number, _text: string?)
	tree(model, scale, 7, 7, 9, Palette.trunk, Palette.pine, Palette.pineDeep)
end

builders.pine_mistwood_l = function(model: Inst, scale: number, _text: string?)
	tree(model, scale, 8, 9, 14, Palette.trunk, Palette.pineDeep, Palette.pine)
end

builders.tree_snow_pine = function(model: Inst, scale: number, _text: string?)
	tree(model, scale, 8, 8, 10, Palette.trunk, Palette.snowShade, Palette.snow)
end

builders.reed_cluster = function(model: Inst, scale: number, _text: string?)
	for n = 0, 2 do
		local paint = Brick.paint(({ V7.day.jade, V7.day.mint, V7.day.pine })[n + 1])
		local stalk = put(model, scale, "Reed", 0.7, 4, 0.7, (n - 1) * 0.8, 2, (n % 2) * 0.45, paint)
		Dom.tag(stalk, "SwayReed")
	end
end

builders.lily_pad = function(model: Inst, scale: number, _text: string?)
	local pad = put(model, scale, "Pad", 3, 0.2, 3, 0, 0.1, 0, Brick.paint(V7.day.jade))
	Dom.tag(pad, "SwayLily")
	put(model, scale, "Flower", 0.8, 0.45, 0.8, 0.35, 0.4, 0.25, Brick.paint(V7.day.blush))
end

builders.lantern_post_hub = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Post", 1, 7, 1, 0, 3.5, 0, loose(V7.day.navy))
	Brick.lantern(model, Dom.cf(0, 7 * scale, 0), V7.sun, scale * 1.6)
end

builders.lantern_mistwood = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Post", 1.2, 8, 1.2, 0, 4, 0, weld(Palette.trunk, false))
	put(model, scale, "Bulb", 0.4, 0.4, 0.4, 0, 8.2, 0, Dom.neon(Palette.lantern))
end

builders.crystal_small = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Body", 1.5, 3.2, 1.5, 0, 1.6, 0, universal(Palette.ice, false))
	put(model, scale, "Tip", 0.35, 0.8, 0.35, 0, 3.6, 0, Dom.neon(Palette.crystal))
end

builders.crystal_large = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Body", 4, 8, 4, 0, 4, 0, universal(Palette.ice, false))
	put(model, scale, "Shard", 2.2, 3, 2.2, 0, 9.2, 0, universal(Palette.iceDeep, false))
	put(model, scale, "Tip", 0.4, 0.9, 0.4, 0, 11.35, 0, Dom.neon(Palette.crystal))
end

builders.lily_pad_cluster = function(model: Inst, scale: number, _text: string?)
	local pad = put(model, scale, "Pad", 3, 0.2, 3, 0, 0.1, 0, Brick.paint(V7.day.jade))
	Dom.tag(pad, "SwayLily")
	put(model, scale, "Pad", 2.4, 0.2, 2.4, 1.6, 0.12, 1.1, Brick.paint(V7.day.jade))
	put(model, scale, "Flower", 0.8, 0.45, 0.8, -0.4, 0.4, -0.3, Brick.paint(V7.day.blush))
end

builders.ice_cliff_segment = function(model: Inst, scale: number, _text: string?)
	-- Decorative. Mesh top is 8.4 so a placement raised by 1 stud still finishes under 10.
	put(model, scale, "Cliff", 12, 7.4, 24, 0, 3.7, 0, universal(Palette.ice, true))
	put(model, scale, "Cap", 11, 1, 22, 0, 7.9, 0, universal(Palette.snow, false))
end

builders.snow_drift = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Drift", 12, 2, 8, 0, 1, 0, universal(Palette.snow, false))
end

builders.log_mossy = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Log", 2, 1.5, 8, 0, 0.75, 0, weld(Palette.trunk, false))
	put(model, scale, "Moss", 1.6, 0.35, 6.4, 0, 1.55, 0, loose(Palette.moss))
end

builders.stump = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Stump", 2, 1.2, 2, 0, 0.6, 0, stud(Palette.trunk, false))
	put(model, scale, "Cap", 1.7, 0.3, 1.7, 0, 1.35, 0, loose(Palette.moss))
end

builders.shrine_mistwood = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Pad", 16, 2, 16, 0, 1, 0, universal(Palette.moss, true))
	put(model, scale, "Wall", 12, 10, 1.2, 0, 7, 6, universal(Palette.stone, true))
	put(model, scale, "Lintel", 14, 2, 10, 0, 13, 2, universal(Palette.stone, true))
	put(model, scale, "Post", 1.6, 14, 1.6, -5.5, 7, 4, weld(Palette.trunk, true))
	put(model, scale, "Post", 1.6, 14, 1.6, 5.5, 7, 4, weld(Palette.trunk, true))
	put(model, scale, "Bulb", 0.4, 0.4, 0.4, 0, 12.2, 4, Dom.neon(Palette.lantern))
end

local function bridge(model: Inst, scale: number, deckColor: any, railColor: any)
	put(model, scale, "Deck", 10, 0.6, 24, 0, 0.3, 0, Dom.plastic(deckColor, Palette.NO_GRID, true))
	local rail = weld(railColor, true)
	put(model, scale, "Rail", 0.4, 1.4, 24, -4.7, 1.3, 0, rail)
	put(model, scale, "Rail", 0.4, 1.4, 24, 4.7, 1.3, 0, rail)
end

builders.bridge_boardwalk = function(model: Inst, scale: number, _text: string?)
	bridge(model, scale, Palette.mistDock, Palette.trunk)
end

builders.bridge_ice = function(model: Inst, scale: number, _text: string?)
	bridge(model, scale, Palette.ice, Palette.frostDock)
end

builders.sign_zone = function(model: Inst, scale: number, text: string?)
	put(model, scale, "Post", 1, 9, 1, -4.6, 4.5, 0, weld(Palette.wood, true))
	put(model, scale, "Post", 1, 9, 1, 4.6, 4.5, 0, weld(Palette.wood, true))
	if text and text ~= "" then
		Letters.word(model, text, 0, 6.6 * scale, 0.7 * scale, { maxWidth = 10 * scale })
	end
end

builders.gate_travel = function(model: Inst, scale: number, _text: string?)
	local frame = universal(Palette.cream, true)
	put(model, scale, "Post", 1.4, 14, 2, -6.4, 7, 0, frame)
	put(model, scale, "Post", 1.4, 14, 2, 6.4, 7, 0, frame)
	put(model, scale, "Header", 14.2, 1.4, 2, 0, 14.7, 0, universal(Palette.roof, true))
end

builders.bench = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Back", 4.8, 1.35, 0.45, 0, 1.98, -0.95, loose(V7.day.jade))
	put(model, scale, "Trim", 5, 0.27, 0.63, 0, 2.77, -0.95, loose(V7.day.foam))
	put(model, scale, "Seat", 5, 0.55, 2, 0, 1.15, 0, loose(V7.day.peach))
	for _, side in { -1, 1 } do
		put(model, scale, "Leg", 0.7, 0.95, 1.7, side * 1.8, 0.48, 0, loose(V7.day.navy))
	end
end

builders.fence_segment_14 = function(model: Inst, scale: number, _text: string?)
	for _, side in { -1, 1 } do
		put(model, scale, "Post", 1, 3.5, 1, side * 6.7, 1.75, 0, loose(V7.day.pine))
	end
	put(model, scale, "Rail", 14, 0.5, 0.5, 0, 2.8, 0, loose(V7.day.cream))
	put(model, scale, "Rail", 14, 0.6, 0.5, 0, 1.15, 0, loose(V7.day.mint))
end

builders.flower_bed = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Lip", 6.42, 0.36, 3.43, 0, 0.84, 0, loose(V7.day.mint))
	put(model, scale, "Petal", 1.55, 0.4, 1.56, -1.2, 2.51, 0, loose(V7.day.blush))
	put(model, scale, "Petal", 1.71, 0.4, 1.73, 1.2, 3.34, 0.15, loose(V7.day.cream))
	put(model, scale, "Soil", 6, 0.9, 3, 0, 0.45, 0, loose(V7.day.pine))
	put(model, scale, "Bloom", 2.1, 1.5, 2.1, -1.2, 1.6, 0, loose(V7.day.pink))
	put(model, scale, "Bloom", 2.2, 2.4, 2.2, 1.2, 2, 0.15, loose(V7.day.lemon))
end

builders.buoy_ring = function(model: Inst, scale: number, kind: string?)
	local color = Palette.buoyNear
	if kind == "Mid" then
		color = Palette.buoyMid
	elseif kind == "Far" then
		color = Palette.buoyFar
	end
	for i = 0, 5 do
		local ang = i / 6 * math.pi * 2
		local bead = color
		if kind == "Shore" then
			bead = Palette.shore[(i % #Palette.shore) + 1]
		end
		put(model, scale, "Bead", 2, 2, 2, math.cos(ang) * 8, 1, math.sin(ang) * 8, loose(bead))
	end
end

-- Imported FBX stays on HubLandmark. This builder is the kit id only; the map does not place it.
builders.hub_landmark = function(model: Inst, scale: number, _text: string?)
	put(model, scale, "Stand", 8, 12, 6, 0, 6, 0, universal(Palette.stone, false))
end

-- Builds `id` into a new model and moves its pivot to the placement.
function Props.spawn(
	parent: Inst,
	name: string,
	id: string,
	zone: string,
	x: number,
	y: number,
	z: number,
	yaw: number?,
	scale: number?,
	text: string?
): Inst
	local build = builders[id]
	if build == nil then
		error("unknown prop " .. id)
	end
	local model = Dom.model(name, parent)
	local s = if scale ~= nil and scale > 0 then scale else 1
	if zone == "Hub" and (id == "tree_round_m" or id == "tree_round_l") then
		local large = id == "tree_round_l"
		local h = if large then 13 else 9
		put(model, s, "Trunk", 3, h, 3, 0, h / 2, 0, loose(V7.day.navy))
		Brick.cluster(model, Dom.cf(0, h * s, 0), if large then V7.mint else V7.rose, s * (if large then 12 else 9))
	elseif zone == "Hub" and (id == "rock_pebble_m" or id == "rock_pebble_l") then
		Brick.cluster(model, Dom.cf(0, 0, 0), V7.dusk, s * (if id == "rock_pebble_m" then 3 else 4))
	else
		build(model, s, text)
	end
	local parts = countParts(model)
	if parts > Props.maxParts and id ~= "sign_zone" then
		error(string.format("%s uses %d parts (max %d)", id, parts, Props.maxParts))
	end
	model:SetAttribute("PropId", id)
	model:SetAttribute("Zone", zone)
	anchor(model)
	model.WorldPivot = roblox.CFrame.new(0, 0, 0)
	local cf = roblox.CFrame.new(x, y, z) * roblox.CFrame.Angles(0, math.rad(yaw or 0), 0)
	Dom.pivotTo(model, cf)
	return model
end

local serial: { [string]: number } = {}

-- Places every row as Prop_<id>_<n> under `parent`.
function Props.place(parent: Inst, rows: { Placement })
	-- The plaza pass runs after mapv3 has installed the plot floors and walls.
	if parent.Name == "Plaza" and parent.Parent.Name == "Dressing" then
		HubPlots.openDecks(parent.Parent.Parent.Hub.Plots)
	end
	table.clear(serial)
	for _, row in rows do
		local n = (serial[row.id] or 0) + 1
		serial[row.id] = n
		Props.spawn(
			parent,
			"Prop_" .. row.id .. "_" .. tostring(n),
			row.id,
			row.zone,
			row.x,
			row.y,
			row.z,
			row.yaw,
			row.scale,
			row.text
		)
	end
end

-- Zone buoy. Lake 1 stays visible; other lakes start hidden so the pond shows one set.
function Props.buoy(parent: Inst, lakeId: number, kind: string, x: number, z: number): Inst
	local model = Props.spawn(parent, "ZoneBuoy_" .. kind, "buoy_ring", "PebblePond", x, 0, z, 0, 1, kind)
	model:SetAttribute("LakeId", lakeId)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc:SetAttribute("LakeId", lakeId)
			if lakeId ~= 1 then
				desc.Transparency = 1
			end
		end
	end
	return model
end

return Props
