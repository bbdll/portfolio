--!strict

-- GDD §6.3. Blood Moon weekends repeat every 14 days from the first window (Fri 22 Jan 2027 18:00 UTC,
-- the weekend of the W3 Saturday). Shop prices are Moon Shards. Frostival has no fixed start in the GDD.

export type EventOffer = {
	id: number,
	name: string,
	shards: number,
}

local offers: { EventOffer } = {
	{ id = 1, name = "Ichor Trail", shards = 300 },
	{ id = 2, name = "Crimson Tank", shards = 600 },
	{ id = 3, name = "Lucky Bait", shards = 50 },
	{ id = 4, name = "Eclipse Splash", shards = 1200 },
}

local milestones = { 200, 600, 1500 }
local creatures = { 901, 902, 903 }

for _, offer in offers do
	table.freeze(offer)
end
table.freeze(offers)
table.freeze(milestones)
table.freeze(creatures)

local bloodMoon = {
	id = 1,
	name = "Blood Moon Weekend",
	mvp = true,
	startsAt = 1800640800,
	periodSec = 14 * 24 * 60 * 60,
	windowSec = (2 * 24 * 60 * 60) + (4 * 60 * 60),
	phaseSec = 20 * 60,
	phaseOnEvenUtcHour = true,
	luckMult = 1.5,
	mutationId = 8,
	mutationChance = 0.05,
	creatureWeight = 0.5,
	creatures = creatures,
	offers = offers,
	milestones = milestones,
	shardPerThrow = 1,
	bouncesPerShard = 5,
	shardPerBlood = 5,
	expireDays = 7,
	shardsPerBait = 50,
}
table.freeze(bloodMoon)

local goldenTide = {
	id = 2,
	name = "Golden Tide",
	mvp = true,
	adminTriggered = true,
	durationSec = 30 * 60,
	luckMult = 3,
	luckyBait = 3,
}
table.freeze(goldenTide)

local frostival = {
	id = 3,
	name = "Frostival",
	mvp = false,
	durationDays = 14,
	mutationId = 9,
	mutationChance = 0.05,
	mutationMult = 3,
}
table.freeze(frostival)

local leviathan = {
	id = 4,
	name = "Leviathan Rising",
	mvp = false,
	minuteUtc = 30,
	durationSec = 10 * 60,
	throwGoal = 1500,
	epicPlusGuaranteed = true,
	leviathanOneIn = 50,
}
table.freeze(leviathan)

local list = { bloodMoon, goldenTide, frostival, leviathan }
table.freeze(list)

local byId = {
	[bloodMoon.id] = bloodMoon,
	[goldenTide.id] = goldenTide,
	[frostival.id] = frostival,
	[leviathan.id] = leviathan,
}
table.freeze(byId)

local Events = {
	list = list,
	byId = byId,
	offers = offers,
}

table.freeze(Events)
return Events
