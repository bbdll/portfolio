--!strict

-- GDD §2.8. The skip is one configuration of the four-stage pipeline.

local powerZones = {
	weak = { min = 0, max = 39 },
	good = { min = 40, max = 74 },
	perfect = { min = 75, max = 94 },
	overcharge = { min = 95, max = 100 },
}
local angleZones = {
	perfect = { min = 16, max = 24 },
	good = { { min = 10, max = 15 }, { min = 25, max = 32 } },
	bad = { { min = 5, max = 9 }, { min = 33, max = 40 } },
	plunk = { { min = 0, max = 4 }, { min = 41, max = 45 } },
}
local zoneMult = { Near = 1.0, Mid = 1.5, Far = 2.5, Shore = 4.0 }
local zoneCuts = { mid = 0.40, far = 0.70, shore = 0.95 }
local angleFactor = { Perfect = 1.00, Good = 0.97, Bad = 0.90 }
local perfectChance = { base = 0.10, angle = 0.45, power = 0.25, perBounce = 0.02, min = 0.05, max = 0.95 }

table.freeze(powerZones.weak)
table.freeze(powerZones.good)
table.freeze(powerZones.perfect)
table.freeze(powerZones.overcharge)
table.freeze(powerZones)
table.freeze(angleZones.perfect)
for _, band in angleZones.good do
	table.freeze(band)
end
for _, band in angleZones.bad do
	table.freeze(band)
end
for _, band in angleZones.plunk do
	table.freeze(band)
end
table.freeze(angleZones.good)
table.freeze(angleZones.bad)
table.freeze(angleZones.plunk)
table.freeze(angleZones)
table.freeze(zoneMult)
table.freeze(zoneCuts)
table.freeze(angleFactor)
table.freeze(perfectChance)

local params = {
	meterPowerPeriod = 1.8,
	meterAnglePeriod = 1.6,
	bounceHardCap = 60,
	afkAutoLockSec = 12,
	freeSpeed = 1.5,
	freeSpeedAfterThrow = 10,
	turboSpeed = 2.5,
	onboardingWindowScale = 2,
	earlyWindowScale = 1.5,
	earlyWindowThroughThrow = 10,
	v0Studs = 10,
	powerMin = 0.6,
	powerSpan = 0.4,
	overchargeRetention = 0.85,
	stopSpeed = 2,
	shoreFrac = 0.95,
	jitter = 0.01,
	flightBaseSec = 0.6,
	flightPerBounceSec = 0.18,
	bounceLuck = 0.15,
	perfectLuck = 0.10,
	chainLuck = 1.08,
	windMult = 1.10,
	slowMoChain = 8,
	slowMoBounces = 15,
	powerZones = powerZones,
	angleZones = angleZones,
	angleRange = 45,
	zoneMult = zoneMult,
	zoneCuts = zoneCuts,
	angleFactor = angleFactor,
	perfectChance = perfectChance,
	qualityPerfect = 1,
	qualityGood = 0.5,
	qualityMiss = 0,
}
table.freeze(params)

local skip = {
	throw = "MeterThrow",
	chain = "BounceChain",
	roll = "LuckRoll",
	reward = "CatchToAquarium",
	params = params,
}
table.freeze(skip)

local Pipeline = {
	Skip = skip,
}

table.freeze(Pipeline)
return Pipeline
