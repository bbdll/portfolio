--!strict

-- GDD §7.4 and §14.8. Weekly stores append the week id. Pages are 10 rows, refreshed every 120 s.

export type BoardDef = {
	id: number,
	name: string,
	store: string?,
	weeklyStore: string?,
	scope: string,
	value: string,
}

local function board(
	id: number,
	name: string,
	store: string?,
	weeklyStore: string?,
	scope: string,
	value: string
): BoardDef
	return {
		id = id,
		name = name,
		store = store,
		weeklyStore = weeklyStore,
		scope = scope,
		value = value,
	}
end

local list: { BoardDef } = {
	board(1, "Longest Chain", "LB_Chain", "LB_Chain_W", "allTimeAndWeekly", "BestChain"),
	board(2, "Aquarium Value", "LB_Value", nil, "allTime", "AquariumValue"),
	board(3, "Rarest Catch", "LB_Rarest", "LB_Rarest_W", "allTimeAndWeekly", "RarestLog"),
	board(4, "Top Aquariums", nil, "LB_Shells_W", "weekly", "ShellsWeek"),
}

for _, def in list do
	table.freeze(def)
end
table.freeze(list)

local Leaderboards = {
	list = list,
	pageSize = 10,
	maxPage = 9,
	refreshSec = 120,
	flushSec = 5 * 60,
	valueChangeFrac = 0.01,
	sortedPage = 100,
	weekBoundaryWeekday = "Saturday",
	weekBoundaryHourUtc = 15,
}

-- Exact integers below 2^53. The wire value is f64 so scores above 2^32 still round-trip (GDD §14.8).
local MAX_EXACT = 9007199254740992

function Leaderboards.exactValue(value: unknown): number?
	if type(value) ~= "number" then
		return nil
	end
	if value ~= value or value == math.huge or value < 0 or value % 1 ~= 0 or value >= MAX_EXACT then
		return nil
	end
	return value
end

table.freeze(Leaderboards)
return Leaderboards
