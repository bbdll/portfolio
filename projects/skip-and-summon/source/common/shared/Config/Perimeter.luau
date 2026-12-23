--!strict

-- Map v4 perimeter (Yigit 16 Dec 2026): the lake + hub are fully walled in. The world build
-- (tools/world/eerie.luau), the placement tests, and ZoneMap read these numbers.
-- Wall centre lines form a closed rectangle; walls overlap at the corners by one thickness.

local Perimeter = {
	-- Wall centre lines.
	minX = -206,
	maxX = 206,
	minZ = -182,
	maxZ = 804,
	thickness = 6,
	height = 34,
	-- Invisible collision cap above every wall, so nobody climbs, jumps, or glides out.
	capTop = 260,
	-- Corner towers (square footprint) and wall bays between pillars.
	towerSize = 18,
	towerHeight = 54,
	bay = 42,
	-- Ground apron outside the wall, for the backdrop.
	apron = 150,
}

-- Inner faces (the playable rectangle).
function Perimeter.inner(): (number, number, number, number)
	local half = Perimeter.thickness / 2
	return Perimeter.minX + half, Perimeter.maxX - half, Perimeter.minZ + half, Perimeter.maxZ - half
end

-- True when (x, z) is strictly inside the inner faces with a margin.
function Perimeter.inside(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local x0, x1, z0, z1 = Perimeter.inner()
	return x > x0 + m and x < x1 - m and z > z0 + m and z < z1 - m
end

table.freeze(Perimeter)
return Perimeter
