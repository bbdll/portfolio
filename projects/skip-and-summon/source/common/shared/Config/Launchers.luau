--!strict

-- GDD §5.3. Steadiness multiplies the meter period (slower is easier). Star Trebuchet is post-MVP.

export type LauncherDef = {
	read id: number,
	read name: string,
	read cost: number,
	read gateLakeId: number?,
	read power: number,
	read luck: number,
	read steadiness: number,
}

local function launcher(
	id: number,
	name: string,
	cost: number,
	gateLakeId: number?,
	power: number,
	luck: number,
	steadiness: number
): LauncherDef
	return {
		id = id,
		name = name,
		cost = cost,
		gateLakeId = gateLakeId,
		power = power,
		luck = luck,
		steadiness = steadiness,
	}
end

local list: { LauncherDef } = {
	launcher(1, "Hand", 0, nil, 1.0, 1.00, 1.00),
	launcher(2, "Willow Sling", 1500, 1, 1.3, 1.10, 1.10),
	launcher(3, "Reed Rod", 2500000, 2, 1.7, 1.25, 1.20),
	launcher(4, "Copper Catapult", 30000000, 2, 2.2, 1.50, 1.30),
	launcher(5, "Tide Cannon", 8000000000, 3, 2.8, 1.80, 1.45),
}

local later: { LauncherDef } = {
	launcher(6, "Star Trebuchet", 5000000000000, 4, 3.6, 2.20, 1.60),
}

local byId: { [number]: LauncherDef } = {}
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

local Launchers = {
	list = list,
	later = later,
	byId = byId,
}

table.freeze(Launchers)
return Launchers
