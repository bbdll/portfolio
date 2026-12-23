--!strict

-- GDD §5.5 and §6.1. `list` is the three MVP lakes. Later lakes are not in that count.
-- Starfall Abyss costs 750Qa, which is not an exact integer above 2^53, so it keeps the GDD text.

export type ZoneStuds = {
	read mid: number,
	read far: number,
	read shore: number,
}

export type LakeDef = {
	read id: number,
	read key: string,
	read name: string,
	read length: number,
	read luckCap: number,
	read incomeMult: number,
	read unlockCost: number?,
	read unlockCostText: string?,
	read indexGate: number,
	read gateLakeId: number?,
	read zoneStuds: ZoneStuds,
}

local function lake(
	id: number,
	key: string,
	name: string,
	length: number,
	luckCap: number,
	incomeMult: number,
	unlockCost: number?,
	unlockCostText: string?,
	indexGate: number,
	gateLakeId: number?,
	mid: number,
	far: number,
	shore: number
): LakeDef
	local zoneStuds: ZoneStuds = { mid = mid, far = far, shore = shore }
	table.freeze(zoneStuds)
	return {
		id = id,
		key = key,
		name = name,
		length = length,
		luckCap = luckCap,
		incomeMult = incomeMult,
		unlockCost = unlockCost,
		unlockCostText = unlockCostText,
		indexGate = indexGate,
		gateLakeId = gateLakeId,
		zoneStuds = zoneStuds,
	}
end

local list: { LakeDef } = {
	lake(1, "Pebble", "Pebble Pond", 150, 50, 1, 0, nil, 0, nil, 60, 105, 142.5),
	lake(2, "Mistwood", "Plinkwillow Lake", 350, 500, 12, 600000, nil, 6, 1, 140, 245, 332.5),
	lake(3, "Glacier", "Blinkfrost Lake", 650, 5000, 144, 350000000, nil, 6, 2, 260, 455, 617.5),
}

local later: { LakeDef } = {
	lake(4, "Ember", "Ember Caldera", 1100, 50000, 1728, 750000000000, nil, 6, 3, 440, 770, 1045),
	lake(5, "Coral", "Coral Lagoon", 1600, 500000, 20736, 750000000000000, nil, 6, 4, 640, 1120, 1520),
	lake(6, "Starfall", "Starfall Abyss", 2200, 5000000, 248832, nil, "750Qa", 6, 5, 880, 1540, 2090),
}

local byId: { [number]: LakeDef } = {}
for _, def in list do
	table.freeze(def)
	byId[def.id] = def
end
for _, def in later do
	table.freeze(def)
	byId[def.id] = def
end
table.freeze(list)
table.freeze(later)
table.freeze(byId)

local Lakes = {
	list = list,
	later = later,
	byId = byId,
	indexPerLake = 10,
}

table.freeze(Lakes)
return Lakes
