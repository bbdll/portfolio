--!strict

-- GDD §6.4 and §8.4. Weather is a hash of the 20-minute slot and a fixed salt, so every server matches.
-- Surging picks one non-Secret creature per lake for each 2-hour UTC slot.

export type WeatherDef = {
	id: number,
	name: string,
	weight: number,
	banner: string?,
	mutationMult: number?,
	windMult: number?,
	hugeMult: number?,
	shinyMult: number?,
}

local function weather(
	id: number,
	name: string,
	weight: number,
	banner: string?,
	mutationMult: number?,
	windMult: number?,
	hugeMult: number?,
	shinyMult: number?
): WeatherDef
	return {
		id = id,
		name = name,
		weight = weight,
		banner = banner,
		mutationMult = mutationMult,
		windMult = windMult,
		hugeMult = hugeMult,
		shinyMult = shinyMult,
	}
end

local weathers: { WeatherDef } = {
	weather(0, "Clear", 40, nil, nil, nil, nil, nil),
	weather(1, "Rain", 20, "Rain! More mutations for 20 min.", 1.25, nil, nil, nil),
	weather(2, "Wind", 20, "Tailwind! Stones fly farther.", nil, 1.10, nil, nil),
	weather(3, "Fog", 15, "Fog rolls in… Huge creatures stir.", nil, nil, 2, nil),
	weather(4, "Sunshower", 5, "Sunshower! Shinies are out.", nil, nil, nil, 2),
}

for _, def in weathers do
	table.freeze(def)
end
table.freeze(weathers)

export type FogPair = {
	start: number,
	finish: number,
}

export type LakeFog = {
	clear: FogPair,
	fog: FogPair,
}

-- Fog weather only. Clear, Rain, Wind, and Sunshower use the lake's Clear pair (docs/STUDIO_TODO.md).
-- FogStart stays past that lake's Mid stud. FogEnd stays past the Shore buoy.
local function pair(startDist: number, endDist: number): FogPair
	local row = { start = startDist, finish = endDist }
	table.freeze(row)
	return row
end

local function lakeFog(clearStart: number, clearEnd: number, fogStart: number, fogEnd: number): LakeFog
	local row = {
		clear = pair(clearStart, clearEnd),
		fog = pair(fogStart, fogEnd),
	}
	table.freeze(row)
	return row
end

local fogByLake: { [number]: LakeFog } = {
	[1] = lakeFog(0, 100000, 110, 200),
	[2] = lakeFog(0, 100000, 250, 390),
	[3] = lakeFog(0, 100000, 460, 700),
}
table.freeze(fogByLake)

local FOG_WEATHER = 3

-- Fog weather uses that lake's fog pair. Clear, Rain, Wind, and Sunshower use the clear pair.
local function fogDistances(lakeId: number, weatherId: number): (number, number)
	local row = fogByLake[lakeId]
	if row == nil then
		row = fogByLake[1]
	end
	local chosen = if weatherId == FOG_WEATHER then row.fog else row.clear
	return chosen.start, chosen.finish
end

local World = {
	weatherPeriodSec = 20 * 60,
	weatherSalt = "SkipAndSummon.Weather.v1",
	weathers = weathers,
	surgingPeriodSec = 2 * 60 * 60,
	surgingWeight = 3,
	surgingSkipsSecret = true,
	weekBoundaryWeekday = "Saturday",
	weekBoundaryHourUtc = 15,
	fogByLake = fogByLake,
	fogWeatherId = FOG_WEATHER,
	fogDistances = fogDistances,
}

table.freeze(World)
return World
