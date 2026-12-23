--!strict

-- GDD §2.9 and §5.8. Throws 1 and 3 are forced catches and set ob = true.

export type AssistThrow = {
	index: number,
	minBounces: number,
	tier: string?,
	creatureId: number?,
	slowMo: boolean?,
}

local throws: { AssistThrow } = {
	{ index = 1, minBounces = 6, tier = "Uncommon", creatureId = 103, slowMo = false },
	{ index = 2, minBounces = 6, tier = nil, creatureId = nil, slowMo = false },
	{ index = 3, minBounces = 9, tier = "Rare", creatureId = 105, slowMo = true },
}

for _, row in throws do
	table.freeze(row)
end
table.freeze(throws)

local hints = {
	power = "Tap when the bar is in the green!",
	angle = "Tap again to throw!",
}
table.freeze(hints)

local Onboarding = {
	throws = throws,
	windowScaleThrows1To3 = 2,
	windowScaleThrows4To10 = 1.5,
	autoPlaceAfterThrow = 20,
	welcomeSplash = 150,
	hints = hints,
	leaderboardExcludeThroughThrow = 3,
}

table.freeze(Onboarding)
return Onboarding
