--!strict

-- Distances run along world +Z. Landmark coordinates mark the base of each sculpture.
local function rect(minX: number, maxX: number, minZ: number, maxZ: number)
	return table.freeze({ minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ })
end

local function district(id: string, bounds: typeof(rect(0, 0, 0, 0)))
	return table.freeze({ id = id, rect = bounds })
end

local zones = {
	{
		lakeId = 4,
		key = "Ember",
		rect = rect(-390, 390, 880, 1230),
		baseY = 5,
		landmark = table.freeze({ x = 186, y = 32, z = 1100 }),
		districts = table.freeze({
			district("KettleForge", rect(0, 390, 880, 1230)),
			district("WaferMill", rect(-390, -132, 880, 1230)),
			district("SugarSprings", rect(-132, 0, 914, 1230)),
		}),
		locked = true,
	},
	{
		lakeId = 5,
		key = "Coral",
		rect = rect(-460, 460, 1260, 1720),
		baseY = 51,
		landmark = table.freeze({ x = -286, y = 66, z = 1520 }),
		districts = table.freeze({
			district("PearlCourt", rect(-460, -124, 1380, 1720)),
			district("FoamFalls", rect(-460, 460, 1260, 1380)),
			district("JellyGrove", rect(116, 460, 1380, 1720)),
			district("ConchCove", rect(-124, 116, 1500, 1720)),
		}),
		locked = true,
	},
	{
		lakeId = 6,
		key = "Starfall",
		rect = rect(-540, 540, 1760, 2320),
		baseY = 60,
		landmark = table.freeze({ x = 226, y = 171, z = 2132 }),
		districts = table.freeze({
			district("ImpactCradle", rect(20, 380, 1970, 2320)),
			district("PrismDrift", rect(-540, -74, 1760, 2010)),
			district("OrbitGarden", rect(210, 540, 1760, 1970)),
			district("StarWatch", rect(-540, -74, 2010, 2320)),
		}),
		locked = true,
	},
}

for _, zone in zones do
	table.freeze(zone)
end

return table.freeze(zones)
