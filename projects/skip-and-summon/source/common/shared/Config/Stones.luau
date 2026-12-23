--!strict

-- GDD §5.2. Wire ids are the tier order. Comet Core is post-MVP.

export type StoneDef = {
	read id: number,
	read name: string,
	read cost: number,
	read gateLakeId: number?,
	read retention: number,
	read luck: number,
	read grip: number,
}

local function stone(
	id: number,
	name: string,
	cost: number,
	gateLakeId: number?,
	retention: number,
	luck: number,
	grip: number
): StoneDef
	return {
		id = id,
		name = name,
		cost = cost,
		gateLakeId = gateLakeId,
		retention = retention,
		luck = luck,
		grip = grip,
	}
end

local list: { StoneDef } = {
	stone(1, "Pebble", 0, nil, 0.800, 1.0, 0.00),
	stone(2, "Flat Slate", 200, 1, 0.820, 1.2, 0.02),
	stone(3, "River Disc", 3000, 1, 0.840, 1.5, 0.04),
	stone(4, "Moonskipper", 40000, 1, 0.855, 1.8, 0.05),
	stone(5, "Mist Agate", 1500000, 2, 0.870, 2.2, 0.06),
	stone(6, "Fogglass", 15000000, 2, 0.880, 2.6, 0.08),
	stone(7, "Frost Prism", 2000000000, 3, 0.895, 3.2, 0.10),
	stone(8, "Aurora Shard", 20000000000, 3, 0.905, 4.0, 0.12),
}

local later: { StoneDef } = {
	stone(9, "Comet Core", 2000000000000, 4, 0.915, 5.0, 0.14),
}

local byId: { [number]: StoneDef } = {}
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

local Stones = {
	list = list,
	later = later,
	byId = byId,
}

table.freeze(Stones)
return Stones
