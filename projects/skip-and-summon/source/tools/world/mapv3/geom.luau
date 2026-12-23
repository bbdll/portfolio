--!strict

-- Map v3 geometry from tools/world/mapv3/layout.json (the Astra one-shot).
-- Wall, floor, relief, and platform math follows .pondjobs/astra-map/map_gen.luau.
-- Water stays at Y = 0 (see PondRegions.waterTop). Deep ground tiles are not emitted:
-- the existing zone slabs already cover the walk, and stacking them would z-fight.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Geom = {}

export type PartSpec = {
	bucket: string,
	plot: number?,
	group: string,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	rx: number,
	ry: number,
	rz: number,
	r: number,
	g: number,
	b: number,
	shape: string,
	collide: boolean,
	transparency: number,
	texture: string?,
	rise: number?,
}

local LAYOUT_PATH = "tools/world/mapv3/layout.json"

function Geom.hex(text: string): (number, number, number)
	local n = tonumber(string.sub(text, 2), 16)
	if n == nil then
		error("bad colour " .. text)
	end
	local r = math.floor(n / 65536)
	local g = math.floor(n / 256) % 256
	local b = n % 256
	return r, g, b
end

-- any: layout.json is the designer's document; callers read known keys.
function Geom.load(): any
	return serde.decode("json", fs.readFile(LAYOUT_PATH))
end

function Geom.plotX(layout: any, index: number): number
	local bases = layout.bases
	return bases.centerX + (index - (bases.count + 1) / 2) * bases.pitch
end

local function push(list: { PartSpec }, spec: PartSpec)
	table.insert(list, spec)
end

local function block(
	list: { PartSpec },
	bucket: string,
	plot: number?,
	group: string,
	name: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	color: string,
	collide: boolean,
	texture: string?
)
	local r, g, b = Geom.hex(color)
	push(list, {
		bucket = bucket,
		plot = plot,
		group = group,
		name = name,
		sx = sx,
		sy = sy,
		sz = sz,
		x = x,
		y = y,
		z = z,
		rx = 0,
		ry = 0,
		rz = 0,
		r = r,
		g = g,
		b = b,
		shape = "Block",
		collide = collide,
		transparency = 0,
		texture = texture,
		rise = sy,
	})
end

-- Four walled bases. Entrance is the promenade side. The pond side stays open to the dock.
function Geom.bases(layout: any, floorTop: number): { PartSpec }
	local list: { PartSpec } = {}
	local bases = layout.bases
	local footprint = bases.footprint
	local half = footprint.width / 2
	local z0 = footprint.z[1]
	local z1 = footprint.z[2]
	local spanZ = z1 - z0
	local midZ = (z0 + z1) / 2
	local thick = bases.wallThickness
	local wallH = bases.wallHeight
	local cap = bases.trim
	local post = bases.postWidth
	local gap = bases.entranceWidth / 2
	local edge = post + bases.border
	local colors = bases.colours
	local bodyH = wallH - cap
	local postBody = bases.postHeight - cap
	local floorH = floorTop
	local floorY = floorTop / 2
	if half * 2 > bases.pitch or gap + 2 * post >= half or z0 < layout.walkway.z[2] then
		error("base footprint does not fit the pitch or the promenade")
	end

	local function wall(plot: number, px: number, pz: number, w: number, d: number)
		block(list, "plot", plot, "fence", "Wall", w, bodyH, d, px, bodyH / 2, pz, colors.wall, true, nil)
		block(list, "plot", plot, "fence", "Trim", w, cap, d, px, wallH - cap / 2, pz, colors.trim, true, nil)
	end

	local function postAt(plot: number, px: number, pz: number, gate: boolean)
		local name = if gate then "GatePost" else "CornerPost"
		block(list, "plot", plot, "fence", name, post, postBody, post, px, postBody / 2, pz, colors.trim, true, nil)
		block(
			list,
			"plot",
			plot,
			"fence",
			"PostCap",
			post,
			cap,
			post,
			px,
			bases.postHeight - cap / 2,
			pz,
			colors.accent,
			true,
			nil
		)
	end

	for index = 1, bases.count do
		local x = Geom.plotX(layout, index)
		local floorW = half * 2 - edge * 2
		local floorD = spanZ - edge * 2
		block(
			list,
			"plot",
			index,
			"plot",
			"Floor",
			floorW,
			floorH,
			floorD,
			x,
			floorY,
			midZ,
			colors.floor,
			true,
			"base_floor"
		)
		block(
			list,
			"plot",
			index,
			"plot",
			"FloorBorder",
			half * 2,
			floorH,
			edge,
			x,
			floorY,
			z0 + edge / 2,
			colors.accent,
			true,
			nil
		)
		block(
			list,
			"plot",
			index,
			"plot",
			"FloorBorder",
			half * 2,
			floorH,
			edge,
			x,
			floorY,
			z1 - edge / 2,
			colors.accent,
			true,
			nil
		)
		block(
			list,
			"plot",
			index,
			"plot",
			"FloorBorder",
			edge,
			floorH,
			spanZ - edge * 2,
			x - half + edge / 2,
			floorY,
			midZ,
			colors.accent,
			true,
			nil
		)
		block(
			list,
			"plot",
			index,
			"plot",
			"FloorBorder",
			edge,
			floorH,
			spanZ - edge * 2,
			x + half - edge / 2,
			floorY,
			midZ,
			colors.accent,
			true,
			nil
		)
		local dock = bases.dock
		local dockSpan = dock.z[2] - dock.z[1]
		local dockMid = (dock.z[1] + dock.z[2]) / 2
		for _, side in { -1, 1 } do
			local sx = x + side * (half - post / 2)
			postAt(index, sx, z0 + post / 2, false)
			postAt(index, sx, z1 - post / 2, false)
			postAt(index, x + side * (gap + post / 2), z0 + post / 2, true)
			wall(index, x + side * (half - thick / 2), midZ, thick, spanZ - 2 * post)
			wall(index, x + side * (gap + half) / 2, z0 + thick / 2 + 0.25, half - gap - 2 * post, thick)
			block(
				list,
				"plot",
				index,
				"fence",
				"DockEdge",
				0.5,
				dock.railHeight,
				dockSpan,
				x + side * (dock.width / 2 - 0.25),
				dock.railHeight / 2,
				dockMid,
				colors.trim,
				true,
				nil
			)
		end
	end
	return list
end

-- Stepped hills and plaza platforms. Each rise is height/steps and stays at or under 1 stud.
function Geom.relief(layout: any): { PartSpec }
	local list: { PartSpec } = {}
	local inset = layout.relief.inset
	for hillIndex, hill in layout.relief.hills do
		local steps = math.ceil(hill.height)
		local rise = hill.height / steps
		if rise > 1 then
			error("hill rise over 1")
		end
		local bucket = "hub"
		local r, g, b = Geom.hex(hill.colour)
		for step = 1, steps do
			local diameter = hill.diameter * (1 - inset * (step - 1))
			push(list, {
				bucket = bucket,
				plot = nil,
				group = "Hill" .. tostring(hillIndex),
				name = "Terrace",
				sx = rise,
				sy = diameter,
				sz = diameter,
				x = hill.x,
				y = rise * (step - 0.5),
				z = hill.z,
				rx = 0,
				ry = 0,
				rz = 90,
				r = r,
				g = g,
				b = b,
				shape = "Cylinder",
				collide = true,
				transparency = 0,
				texture = hill.texture,
				rise = rise,
			})
		end
	end
	for _, platform in layout.relief.platforms do
		local stepRise = platform.height / platform.steps
		if stepRise > 1 then
			error("platform step over 1")
		end
		for step = 1, platform.steps do
			local shrink = 2 * (step - 1)
			local color = if step == platform.steps then platform.colour else platform.edgeColour
			local r, g, b = Geom.hex(color)
			push(list, {
				bucket = "hub",
				plot = nil,
				group = "Platforms",
				name = platform.name,
				sx = platform.width - shrink,
				sy = stepRise,
				sz = platform.depth - shrink,
				x = platform.x,
				y = stepRise * (step - 0.5),
				z = platform.z,
				rx = 0,
				ry = 0,
				rz = 0,
				r = r,
				g = g,
				b = b,
				shape = "Block",
				collide = true,
				transparency = 0,
				texture = "base_floor",
				rise = stepRise,
			})
		end
	end
	return list
end

return Geom
