--!strict

-- GDD §8.2. "N min of income" uses the aquarium rate with temporary boosts off, minimum 100 coins.
-- One missed day per 7-day cycle keeps the streak.

export type LoginReward = {
	day: number,
	luckyBait: number?,
	luckPotion: number?,
	superLuck: number?,
	minutes: number?,
	cosmetic: string?,
	cosmeticRepeat: string?,
}

local function day(
	index: number,
	luckyBait: number?,
	luckPotion: number?,
	superLuck: number?,
	minutes: number?,
	cosmetic: string?,
	cosmeticRepeat: string?
): LoginReward
	return {
		day = index,
		luckyBait = luckyBait,
		luckPotion = luckPotion,
		superLuck = superLuck,
		minutes = minutes,
		cosmetic = cosmetic,
		cosmeticRepeat = cosmeticRepeat,
	}
end

local days: { LoginReward } = {
	day(1, 2, nil, nil, nil, nil, nil),
	day(2, nil, nil, nil, 15, nil, nil),
	day(3, nil, 1, nil, nil, nil, nil),
	day(4, nil, nil, nil, 30, nil, nil),
	day(5, 3, nil, nil, nil, nil, nil),
	day(6, nil, nil, 1, nil, nil, nil),
	day(7, nil, nil, 1, 60, "Streak Splash", "Shell-gold trail"),
}

for _, reward in days do
	table.freeze(reward)
end
table.freeze(days)

local Login = {
	days = days,
	cycle = 7,
	graceMisses = 1,
	incomeFloor = 100,
	resetHourUtc = 0,
}

table.freeze(Login)
return Login
