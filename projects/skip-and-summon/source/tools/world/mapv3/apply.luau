--!strict

-- Builds map v3 on top of the v2 hub: walled bases, pond-region tints, relief, stud variants.
-- Contract markers (DockSpawn, signs, tanks, gates, boards, buoys, landmark) stay in pebble/wild.
-- Kit boxes from the Astra list go through props.luau. Docks, tanks, buoys, gates, and boards
-- are skipped because the v2 placeholders already own those names.

local roblox = require("@lune/roblox")

local Dom = require("../dom")
local V7 = require("../v7/palette")
local Brick = require("../v7/brick")
local Geom = require("./geom")
local Palette = require("../palette")
local Lakes = require("../v7/lakes")
local PondRegions = require("../../../common/shared/Config/PondRegions")
local Plots = require("../../../common/shared/Config/Plots")

local Apply = {}

type Inst = Dom.Inst
type Paint = Dom.Paint
type PartSpec = Geom.PartSpec

local PLASTIC = roblox.Enum.Material.Plastic
local SMOOTH = roblox.Enum.Material.SmoothPlastic
local FLOOR_TOP = 0.24
local function texturePaint(texture: string, r: number, g: number, b: number, collide: boolean): Paint
	local ready = PondRegions.ready(texture)
	local color = if ready then Dom.rgb(255, 255, 255) else Dom.rgb(r, g, b)
	return {
		color = color,
		material = PLASTIC,
		variant = PondRegions.variant(texture),
		collide = collide,
		query = collide,
		shadow = collide,
	}
end

local function specPaint(spec: PartSpec): Paint
	local d = V7.day
	if spec.plot then
		local c = V7.plots[spec.plot]
		local colors: { [string]: any } = {
			Floor = d.cream,
			FloorBorder = c.base,
			Wall = c.body,
			Trim = c.shine,
			CornerPost = c.base,
			GatePost = d.navy,
			PostCap = d.gold,
			DockEdge = d.pine,
		}
		return Brick.paint(colors[spec.name], spec.collide and spec.name ~= "DockEdge")
	end
	if spec.z < 0 then
		local stages: { [string]: any } = { Market = V7.sun, Events = V7.rose, Ranks = V7.sky, Terrace = V7.mint }
		local c = stages[spec.name]
		local color = if spec.y < 0.6 then c.base elseif spec.y == 1.5 then c.body else c.cap
		return Brick.paint(color, spec.collide)
	end
	return texturePaint(spec.texture :: string, spec.r, spec.g, spec.b, spec.collide)
end

local function placeSpec(parent: Inst, spec: PartSpec): Inst
	local cf = Dom.cf(spec.x, spec.y, spec.z)
	if spec.rx ~= 0 or spec.ry ~= 0 or spec.rz ~= 0 then
		cf *= roblox.CFrame.Angles(math.rad(spec.rx), math.rad(spec.ry), math.rad(spec.rz))
	end
	local part = Dom.part("Part", parent, spec.name, Dom.v3(spec.sx, spec.sy, spec.sz), cf, specPaint(spec))
	if spec.shape == "Cylinder" and spec.name ~= "Terrace" then
		part.Shape = roblox.Enum.PartType.Cylinder
	elseif spec.shape == "Ball" then
		part.Shape = roblox.Enum.PartType.Ball
	end
	if spec.rise ~= nil then
		part:SetAttribute("StepRise", spec.rise)
	end
	return part
end

local function plotModel(plots: Inst, index: number): Inst
	local plot = plots:FindFirstChild("Plot" .. tostring(index))
	if plot == nil then
		error("missing Plot" .. tostring(index))
	end
	return plot
end

local function buildBases(hub: Inst, layout: any)
	local bases = layout.bases
	if bases.count ~= Plots.plots or bases.pitch ~= Plots.pitch or (bases.count + 1) / 2 ~= Plots.center then
		error("map v3 bases must match Config/Plots")
	end
	local plots = hub:FindFirstChild("Plots")
	if plots == nil then
		error("missing Hub.Plots")
	end
	local specs = Geom.bases(layout, FLOOR_TOP)
	local fences: { [number]: Inst } = {}
	for index = 1, layout.bases.count do
		local plot = plotModel(plots, index)
		local fence = plot:FindFirstChild("Fence")
		if fence == nil then
			fence = Dom.model("Fence", plot)
		end
		fence:SetAttribute("EntranceStuds", layout.bases.entranceWidth)
		fence:SetAttribute("PondOpen", true)
		fences[index] = fence
	end
	for _, spec in specs do
		local plot = plotModel(plots, spec.plot :: number)
		local parent = if spec.group == "fence" then fences[spec.plot :: number] else plot
		placeSpec(parent, spec)
	end
end

local function visualPart(
	parent: Inst,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	color: { number },
	transparency: number
): Inst
	local smooth = name == "Water"
	local paint: Paint = {
		color = Dom.rgb(color[1], color[2], color[3]),
		material = if smooth == true then SMOOTH else PLASTIC,
		variant = if smooth == true then nil else Palette.STUDS,
		transparency = transparency,
		collide = false,
		query = false,
		shadow = false,
	}
	return Dom.part("Part", parent, name, Dom.v3(sx, sy, sz), Dom.cf(x, y, z), paint)
end

local function buildRegions(pond: Inst)
	local folder = Dom.model("Regions", pond)
	folder:SetAttribute("Theme", PondRegions.themeName)
	local waterTop = PondRegions.waterTop
	for _, row in PondRegions.regions do
		local model = Dom.model(row.id, folder)
		model:SetAttribute("RegionId", row.id)
		model:SetAttribute("DisplayName", row.name)
		model:SetAttribute("MechanicsHook", row.mechanicsHook)
		model:SetAttribute("MinX", row.minX)
		model:SetAttribute("MaxX", row.maxX)
		model:SetAttribute("MinZ", row.minZ)
		model:SetAttribute("MaxZ", row.maxZ)
		local sx = row.maxX - row.minX
		local sz = row.maxZ - row.minZ
		local cx = (row.minX + row.maxX) / 2
		local cz = (row.minZ + row.maxZ) / 2
		-- Named Water so the smooth-plastic rule keeps treating the sheet as water.
		local band = Lakes.band(row.minZ)
		-- Keep the six region sheets and their anchors. Two straddle a throw threshold.
		local split = row.maxZ > band.finish
		local tint =
			visualPart(model, "Water", sx, 0.08, sz, cx, waterTop - 0.19, cz, band.water, if split then 1 else 0.18)
		if split then
			local cutZ = band.finish
			for _, span in { { row.minZ, cutZ }, { cutZ, row.maxZ } } do
				local color = Lakes.band(span[1]).water
				local sheet = visualPart(
					model,
					"Water",
					sx,
					0.08,
					span[2] - span[1],
					cx,
					waterTop - 0.19,
					(span[1] + span[2]) / 2,
					color,
					0.18
				)
				sheet:SetAttribute("RegionId", row.id)
			end
		end
		tint:SetAttribute("RegionId", row.id)
		local bed = visualPart(model, "Bed", sx, 0.2, sz, cx, -3.7, cz, row.bed, 0)
		bed.Material = PLASTIC
		bed.MaterialVariant = PondRegions.variant(row.texture)
		if PondRegions.ready(row.texture) then
			bed.Color = Dom.rgb(255, 255, 255)
		end
		bed:SetAttribute("RegionId", row.id)
		local marker = PondRegions.boundaries[row.boundary]
		if marker == nil then
			error("missing boundary " .. row.boundary)
		end
		local height = PondRegions.boundaryHeight
		for _, side in { -1, 1 } do
			local edge = side * PondRegions.lakeMaxX
			if edge >= row.minX and edge <= row.maxX then
				for j = 1, 6 do
					local diameter = marker.diameter * (if j % 2 == 0 then 0.72 else 1)
					local c = band.trim
					local frame = Dom.cf(edge - side * j * 6, waterTop + 0.67 + height / 2, row.minZ + 3 + j % 2)
						* roblox.CFrame.Angles(0, math.pi / 4, math.pi / 2)
					local tile = Brick.stud(
						model,
						"Boundary",
						frame,
						Dom.v3(height, diameter, diameter),
						if j % 2 == 0 then c.cap else c.body
					)
					tile:SetAttribute("RegionId", row.id)
				end
			end
		end
	end
end

local function buildRelief(hub: Inst, layout: any)
	local reliefHost: { [string]: Inst } = {}
	local function reliefOf(bucket: string): Inst
		local found = reliefHost[bucket]
		if found ~= nil then
			return found
		end
		local model = Dom.model("Relief", hub)
		reliefHost[bucket] = model
		return model
	end
	local platforms = Dom.model("Platforms", hub)
	for _, spec in Geom.relief(layout) do
		local parent = if spec.group == "Platforms" then platforms else reliefOf(spec.bucket)
		if parent == platforms and spec.name == "Market" then
			spec.sz -= 8
			spec.z -= 4
		end
		if parent == platforms and spec.y - spec.sy / 2 < 0.01 then
			spec.y += 0.08
			spec.sy -= 0.16
		end
		placeSpec(parent, spec)
	end
end

local function tintPart(part: Inst, texture: string, r: number, g: number, b: number)
	part.Material = PLASTIC
	part.MaterialVariant = PondRegions.variant(texture)
	if PondRegions.ready(texture) then
		part.Color = Dom.rgb(255, 255, 255)
	else
		part.Color = Dom.rgb(r, g, b)
	end
end

local function tintNamed(root: Inst, name: string, texture: string, r: number, g: number, b: number)
	for _, child in root:GetChildren() do
		if child.Name == name and child:IsA("BasePart") then
			tintPart(child, texture, r, g, b)
		end
	end
end

-- Existing slabs keep their footprints. Colours and stud variants follow the v3 tiles.
local function tintGround(hub: Inst)
	local pond = hub:FindFirstChild("PebblePond")
	if pond ~= nil then
		pond.Meadow.MaterialVariant = Palette.STUDS
		pond.Meadow.Color = V7.day.jade
		tintNamed(pond, "FarShore", "grass", 127, 214, 87)
		tintNamed(pond, "Bank", "grass", 108, 203, 74)
	end
	local court = Brick.paint(V7.day.lilac, true)
	Dom.block(hub, "Court", 240, 0.16, 56, 0, 0.08, -122, court)
end

-- Adds v3 geometry under Map. Call after pebble so contract models already exist.
function Apply.apply(map: Inst)
	local hub = map:FindFirstChild("Hub")
	if hub == nil then
		error("missing Hub")
	end
	local layout = Geom.load()
	buildBases(hub, layout)
	local pond = hub:FindFirstChild("PebblePond")
	if pond == nil then
		error("missing PebblePond")
	end
	pond.Water.Color = Dom.rgb(23, 126, 157)
	buildRegions(pond)
	buildRelief(hub, layout)
	tintGround(hub)
end

return Apply
