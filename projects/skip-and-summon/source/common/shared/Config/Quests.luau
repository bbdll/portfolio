--!strict

-- GDD §8.3. Daily pool is 9 quests; the server picks 3. Income rewards use Formulas.incomeMinutes, floor 100.
-- Chain targets are Pebble / Mistwood / Glacier.

export type QuestDef = {
	id: string,
	target: number,
	minutes: number?,
	luckyBait: number?,
	luckPotion: number?,
	superLuck: number?,
	trail: string?,
	chainTargets: { number }?,
}

local function quest(
	id: string,
	target: number,
	minutes: number?,
	luckyBait: number?,
	luckPotion: number?,
	superLuck: number?,
	trail: string?,
	chainTargets: { number }?
): QuestDef
	if chainTargets ~= nil then
		table.freeze(chainTargets)
	end
	return {
		id = id,
		target = target,
		minutes = minutes,
		luckyBait = luckyBait,
		luckPotion = luckPotion,
		superLuck = superLuck,
		trail = trail,
		chainTargets = chainTargets,
	}
end

local daily: { QuestDef } = {
	quest("Skip stones", 40, 10, 1, nil, nil, nil, nil),
	quest("Perfect throws", 10, 10, nil, nil, nil, nil, nil),
	quest("Reach a chain", 6, nil, 1, nil, nil, nil, { 6, 9, 12 }),
	quest("Catch Rare or better", 8, 10, nil, nil, nil, nil, nil),
	quest("Catch a mutated creature", 3, nil, 1, nil, nil, nil, nil),
	quest("Hit the Shore", 3, 15, nil, nil, nil, nil, nil),
	quest("Give Shells", 3, 5, nil, nil, nil, nil, nil),
	quest("Visit aquariums", 2, 5, nil, nil, nil, nil, nil),
	quest("Feed the Golden Tide", 20, nil, 1, nil, nil, nil, nil),
}

local weekly: { QuestDef } = {
	quest("400 throws", 400, 60, nil, nil, nil, nil, nil),
	quest("50 Perfect throws", 50, 60, nil, nil, nil, nil, nil),
	quest("catch 3 Legendary+", 3, nil, nil, nil, 1, nil, nil),
	quest("give 15 Shells", 15, 60, nil, nil, nil, nil, nil),
	quest("catch 1 Shiny or Huge", 1, nil, nil, nil, 1, nil, nil),
}

local dailyAll = quest("All 3 done", 3, nil, nil, 1, nil, nil, nil)
local weeklyAll = quest("All 5 done", 5, nil, nil, nil, 1, "Weekly Ripple", nil)

for _, def in daily do
	table.freeze(def)
end
for _, def in weekly do
	table.freeze(def)
end
table.freeze(daily)
table.freeze(weekly)
table.freeze(dailyAll)
table.freeze(weeklyAll)

local Quests = {
	dailyPick = 3,
	weeklyCount = 5,
	daily = daily,
	weekly = weekly,
	dailyAllClear = dailyAll,
	weeklyAllClear = weeklyAll,
	incomeFloor = 100,
	dailyResetHourUtc = 0,
	weeklyResetWeekday = "Saturday",
	weeklyResetHourUtc = 15,
}

table.freeze(Quests)
return Quests
