--!strict

-- Pond v3 regions inside the hub lake. Visual only: catch, roll, and throw code do not read this.
-- A darker look is a new theme table swapped onto `active` (same ids). Layout anchors stay put.
-- `at` is the mechanics hook. Gameplay may call it later; nothing in the catch pipeline does yet.
-- Texture ids stay empty until the stud_v3 tiles are uploaded. Empty means the world build tints
-- the existing stud MaterialVariants instead of a new ColorMap.

export type Rgb = { number }

export type Region = {
	id: string,
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	water: Rgb,
	transparency: number,
	bed: Rgb,
	texture: string,
	boundary: string,
	props: { string },
	-- Reserved for a future catch/roll modifier. The string is a label, not a formula.
	mechanicsHook: string,
}

export type Boundary = {
	diameter: number,
	color: Rgb,
}

export type Tile = {
	albedo: string,
	normal: string,
}

local LAKE_MAX_X = 160
local LAKE_MAX_Z = 700

local function region(
	id: string,
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	water: Rgb,
	transparency: number,
	bed: Rgb,
	texture: string,
	boundary: string,
	props: { string }
): Region
	return {
		id = id,
		name = name,
		minX = minX,
		maxX = maxX,
		minZ = minZ,
		maxZ = maxZ,
		water = water,
		transparency = transparency,
		bed = bed,
		texture = texture,
		boundary = boundary,
		props = props,
		mechanicsHook = "visual",
	}
end

local regions: { Region } = {
	region(
		"shallows",
		"Pebble Shallows",
		-160,
		160,
		0,
		140,
		{ 83, 220, 213 },
		0.32,
		{ 149, 218, 198 },
		"bed_shallows",
		"pebble line",
		{ "rock_pebble_s", "rock_pebble_m", "rock_pebble_l" }
	),
	region(
		"reeds",
		"Lily Reeds",
		-160,
		160,
		140,
		280,
		{ 36, 184, 157 },
		0.23,
		{ 70, 157, 119 },
		"bed_shallows",
		"lily line",
		{ "lily_pad", "lily_pad_cluster", "reed_cluster" }
	),
	region(
		"rapids",
		"Rocky Rapids",
		-160,
		160,
		280,
		420,
		{ 48, 159, 230 },
		0.2,
		{ 84, 143, 196 },
		"bed_shallows",
		"rock line",
		{ "rock_pebble_l", "rock_pebble_m" }
	),
	region(
		"trench",
		"Deep Trench",
		-160,
		160,
		420,
		560,
		{ 32, 83, 132 },
		0.16,
		{ 22, 53, 94 },
		"bed_deep",
		"bubble line",
		{ "rock_pebble_l" }
	),
	-- Map v4 (16 Dec 2026): the Mistwood/Glacier banks are gone; the far bands are night-themed deeps.
	region(
		"mist",
		"Fryshade",
		-160,
		0,
		560,
		700,
		{ 74, 92, 138 },
		0.25,
		{ 52, 58, 104 },
		"bed_deep",
		"reed line",
		{ "reed_cluster", "lily_pad_cluster", "rock_moss" }
	),
	region(
		"frost",
		"Wickgulp",
		0,
		160,
		560,
		700,
		{ 96, 78, 150 },
		0.25,
		{ 62, 48, 112 },
		"bed_deep",
		"bubble line",
		{ "rock_pebble_l", "rock_pebble_m" }
	),
}

local boundaries: { [string]: Boundary } = {
	["pebble line"] = { diameter = 3, color = { 245, 220, 171 } },
	["lily line"] = { diameter = 4.5, color = { 148, 214, 85 } },
	["rock line"] = { diameter = 4, color = { 102, 119, 129 } },
	["bubble line"] = { diameter = 1.6, color = { 166, 234, 247 } },
	["reed line"] = { diameter = 3.5, color = { 135, 190, 137 } },
	["ice floes"] = { diameter = 5, color = { 244, 254, 255 } },
}

-- albedo/normal are full rbxassetid strings. Empty falls back to the shared stud maps.
local textures: { [string]: Tile } = {
	grass = { albedo = "rbxassetid://85386251445109", normal = "rbxassetid://87586865716476" },
	base_floor = { albedo = "rbxassetid://74681686962803", normal = "rbxassetid://124354186268118" },
	walkway = { albedo = "rbxassetid://133006812223877", normal = "rbxassetid://137292446060997" },
	pebble_shore = { albedo = "rbxassetid://136874073140748", normal = "rbxassetid://98023418410464" },
	moss = { albedo = "rbxassetid://113061133992817", normal = "rbxassetid://81084769613194" },
	snow = { albedo = "rbxassetid://140686260644597", normal = "rbxassetid://79439649135529" },
	bed_shallows = { albedo = "rbxassetid://117295087984424", normal = "rbxassetid://116415257242414" },
	bed_deep = { albedo = "rbxassetid://81179351671742", normal = "rbxassetid://104716271790248" },
}

local textureNames = {
	"grass",
	"base_floor",
	"walkway",
	"pebble_shore",
	"moss",
	"snow",
	"bed_shallows",
	"bed_deep",
}

for _, row in regions do
	table.freeze(row.water)
	table.freeze(row.bed)
	table.freeze(row.props)
	table.freeze(row)
end
table.freeze(regions)
for _, row in boundaries do
	table.freeze(row.color)
	table.freeze(row)
end
table.freeze(boundaries)
for _, row in textures do
	table.freeze(row)
end
table.freeze(textures)
table.freeze(textureNames)

local PondRegions = {
	themeName = "bright",
	regions = regions,
	boundaries = boundaries,
	textures = textures,
	textureNames = textureNames,
	-- Built water plane. The design asked for -0.65; throws stay on the Y = 0 surface.
	waterTop = -0.88,
	designedWaterTop = -0.65,
	lakeMinX = -LAKE_MAX_X,
	lakeMaxX = LAKE_MAX_X,
	lakeMinZ = 0,
	lakeMaxZ = LAKE_MAX_Z,
	boundaryHeight = 0.15,
	-- Repeating stud_v3 tiles. Fallback studs stay at 1 stud per tile so they match Stud_Universal.
	studsPerTile = 8,
}

local function coversEdge(value: number, maxValue: number, limit: number): boolean
	if value < maxValue then
		return true
	end
	return maxValue == limit and value == limit
end

-- Region containing a point. Shared edges are half-open; the outer lake edges stay included.
-- X = 0 in the last band is Frostwater. Returns nil outside the lake.
function PondRegions.at(x: number, z: number): Region?
	if x ~= x or z ~= z then
		return nil
	end
	for _, row in regions do
		if x >= row.minX and z >= row.minZ then
			local xOk = coversEdge(x, row.maxX, LAKE_MAX_X)
			local zOk = coversEdge(z, row.maxZ, LAKE_MAX_Z)
			if xOk and zOk then
				return row
			end
		end
	end
	return nil
end

function PondRegions.variant(texture: string): string
	return "Stud_v3_" .. texture
end

-- True when both maps are set, so the part colour should stay white (no double tint).
function PondRegions.ready(texture: string): boolean
	local tile = textures[texture]
	return tile ~= nil and tile.albedo ~= "" and tile.normal ~= ""
end

table.freeze(PondRegions)
return PondRegions
