--!strict

-- GDD §4 and §5.4. Slot and filter charges use Formulas.stepCost (half to even).
-- Night Light prices are the four charged amounts, not a formula.

local Plots = require(script.Parent.Plots)

export type DecorDef = {
	id: number,
	name: string,
	cost: number,
	style: number,
}

local function decor(id: number, name: string, cost: number, style: number): DecorDef
	return { id = id, name = name, cost = cost, style = style }
end

local decorList: { DecorDef } = {
	decor(1, "Pebble Path", 2000, 1),
	decor(2, "Reed Clump", 5000, 2),
	decor(3, "Lily Pads", 12000, 3),
	decor(4, "Bubble Stone", 40000, 4),
	decor(5, "Sunken Rowboat", 150000, 5),
	decor(6, "Mossy Arch", 600000, 6),
	decor(7, "Lantern Post", 2500000, 7),
	decor(8, "Mist Lamp", 10000000, 8),
	decor(9, "Coral Fan", 40000000, 9),
	decor(10, "Ice Pillar", 200000000, 10),
	decor(11, "Aurora Crystal", 1000000000, 11),
	decor(12, "Golden Anchor", 5000000000, 12),
}

local nightLightCosts = { 60000, 3000000, 150000000, 7500000000 }
local slot = { base = 500, growth = 2.2, first = 7 }
local filter = { base = 1000, growth = 1.75, maxLevel = 50, incomePerLevel = 0.10 }

for _, def in decorList do
	table.freeze(def)
end
table.freeze(decorList)
table.freeze(nightLightCosts)
table.freeze(slot)
table.freeze(filter)

local Aquarium = {
	startSlots = 6,
	coinSlotCap = 24,
	passSlotCap = 30,
	bucket = 50,
	bigBucket = 150,
	slot = slot,
	filter = filter,
	nightLightMinutes = 45,
	nightLightMax = 4,
	nightLightCosts = nightLightCosts,
	sellSeconds = 30,
	offlineRate = 0.30,
	offlineBaseSec = 3 * 60 * 60,
	offlineMinAwaySec = 60,
	autoClaimSec = 30,
	-- GDD §4.2. Neighbour badges resend when the resolved rate changes, at most this often.
	incomeSyncSec = 5,
	decorSpots = 6,
	decor = decorList,
	plotsPerServer = Plots.plots,
	indexBaitAt = 5,
	indexBaitCount = 3,
	indexLuckAt = 10,
	indexLuckBonus = 0.05,
	shellTrophies = { 10, 100, 1000, 10000 },
}

table.freeze(Aquarium.shellTrophies)
table.freeze(Aquarium)
return Aquarium
