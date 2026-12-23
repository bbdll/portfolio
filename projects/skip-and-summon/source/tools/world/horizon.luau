--!strict
-- Horizon sea under the whole map so the edges meet open water instead of sky.
-- A few flat 2048-stud tiles at y -6 (top face). Starfall's void stays open: the tiles skip its rect plus a margin,
-- and an obsidian floor sits 220 studs down inside that hole.
-- Plastic, not SmoothPlastic (tests reserve SmoothPlastic for parts named Water). Anchored, no collision, no queries.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local OuterZones = require("../../common/shared/Config/OuterZones")

local Horizon = {}

local EXTENT = 4096
local TILE = 2048
local TOP = -6
local THICK = 2
local MARGIN = 40
local ABYSS = -220

local function tiles(parent: Dom.Inst, x0: number, x1: number, z0: number, z1: number, paint: Dom.Paint)
	if x1 - x0 <= 0 or z1 - z0 <= 0 then
		return
	end
	local x = x0
	while x < x1 do
		local w = math.min(TILE, x1 - x)
		local z = z0
		while z < z1 do
			local d = math.min(TILE, z1 - z)
			Dom.part(
				"Part",
				parent,
				"HorizonSea",
				Dom.v3(w, THICK, d),
				Dom.cf(x + w / 2, TOP - THICK / 2, z + d / 2),
				paint
			)
			z += d
		end
		x += w
	end
end

function Horizon.build(map: Dom.Inst)
	local root = Dom.folder("Horizon", map)
	local paint: Dom.Paint = {
		color = Dom.rgb(46, 122, 168),
		material = roblox.Enum.Material.Plastic,
		collide = false,
		query = false,
		shadow = false,
	}
	local hole = nil
	for _, zone in OuterZones do
		if zone.key == "Starfall" then
			hole = zone.rect
		end
	end
	if hole == nil then
		tiles(root, -EXTENT, EXTENT, -EXTENT, EXTENT, paint)
		return
	end
	local hx0, hx1 = hole.minX - MARGIN, hole.maxX + MARGIN
	local hz0, hz1 = hole.minZ - MARGIN, hole.maxZ + MARGIN
	tiles(root, -EXTENT, EXTENT, -EXTENT, hz0, paint)
	tiles(root, -EXTENT, EXTENT, hz1, EXTENT, paint)
	tiles(root, -EXTENT, hx0, hz0, hz1, paint)
	tiles(root, hx1, EXTENT, hz0, hz1, paint)
	-- The abyss under Starfall: one obsidian floor far below, so the hole reads as depth, not sky.
	local abyss: Dom.Paint = {
		color = Dom.rgb(18, 14, 30),
		material = roblox.Enum.Material.Plastic,
		collide = false,
		query = false,
		shadow = false,
	}
	Dom.part(
		"Part",
		root,
		"AbyssFloor",
		Dom.v3(hx1 - hx0, THICK, hz1 - hz0),
		Dom.cf((hx0 + hx1) / 2, ABYSS - THICK / 2, (hz0 + hz1) / 2),
		abyss
	)
end

return Horizon
