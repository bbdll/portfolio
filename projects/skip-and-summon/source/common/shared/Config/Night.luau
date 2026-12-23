--!strict

-- Night cycle and night happenings (Yigit 16 Dec 2026). One global UTC clock, so every server
-- shows the same night and the same happenings without a DataStore read. Schedule logic lives in
-- common/shared/Util/NightSchedule.luau; every tuned number lives here.
-- Rating: Moderate. Purple/teal goo only, no red, no realistic body parts, no lasting stains.
-- Photosensitivity: flicker <= 2 Hz on small parts only; Reduced Motion turns flicker and sway off.

export type Rgb = { number }

export type Happening = {
	read id: number,
	read key: string,
	read name: string,
	read banner: string,
	read durationSec: number,
	read weight: number,
	-- Server multipliers. luckMult joins the boost row (quote and throw read the same row).
	read luckMult: number,
	-- Tier whose creature becomes the Surging pick for every lake while this runs.
	read surgeTier: string?,
	-- True-form turns and Ripplejaw use the Blood Moon chances while this runs.
	read goreSurge: boolean,
	-- Night Events v1: throw and roll multipliers (nil = 1). They stack on the weather's own values
	-- and are clamped by Night.caps. nightMutationMult scales the Tidebell chance (Config/Mutations).
	read windMult: number?,
	read mutationMult: number?,
	read hugeMult: number?,
	read shinyMult: number?,
	read nightMutationMult: number?,
	-- Short line next to the timer once the opening banner has shown.
	read hudLine: string?,
	-- Per-player claims while this runs.
	read reward: {
		read kind: "None" | "EyeChest" | "BellBait" | "Lantern",
		read coinsPerIncomeMult: number?,
		read baitCount: number?,
		read claimsPerPlayer: number?,
	},
	-- Client look. All optional; the client blends toward them by the happening's fade.
	read effects: {
		read grade: Rgb,
		read fogDensity: number,
		read ash: boolean,
		read moonCrack: boolean,
		read lanterns: boolean,
		read eyes: boolean,
		read rift: boolean,
		read howl: boolean,
		read gooRain: boolean,
		-- Far-shore silhouettes stand darker and taller (Giants in the Mist).
		read silhouettes: boolean,
		-- Shore Watchers turn from farther away and faster (Watcher Bloom).
		read watchers: boolean,
	},
	read finale: boolean,
}

local function freezeDeep(t: any)
	for _, v in t do
		if type(v) == "table" and not table.isfrozen(v) then
			freezeDeep(v)
		end
	end
	table.freeze(t)
end

local function fx(over: { [string]: any }): any
	local base = {
		grade = { 205, 170, 255 },
		fogDensity = 0.45,
		ash = false,
		moonCrack = false,
		lanterns = false,
		eyes = false,
		rift = false,
		howl = false,
		gooRain = false,
		silhouettes = false,
		watchers = false,
	}
	for k, v in over do
		base[k] = v
	end
	return base
end

local happenings: { Happening } = {
	{
		id = 1,
		key = "PurpleEclipse",
		name = "Purple Eclipse",
		banner = "The moon cracks violet… rare creatures stir! x1.5 Luck",
		hudLine = "x1.5 Luck on every throw",
		durationSec = 90,
		weight = 3,
		luckMult = 1.5,
		surgeTier = nil,
		goreSurge = false,
		reward = { kind = "None" },
		effects = fx({ grade = { 196, 150, 255 }, moonCrack = true, fogDensity = 0.5 }),
		finale = false,
	},
	{
		id = 2,
		key = "AshStorm",
		name = "Ash Storm",
		banner = "Purple ash rolls in… lost Mythics surface in the fog!",
		hudLine = "Mythics Surge in every lake",
		durationSec = 90,
		weight = 3,
		luckMult = 1.25,
		surgeTier = "Mythic",
		goreSurge = true,
		reward = { kind = "None" },
		effects = fx({ grade = { 186, 160, 230 }, ash = true, fogDensity = 0.72 }),
		finale = false,
	},
	{
		id = 3,
		key = "DrownedBells",
		name = "Drowned Bells",
		banner = "Rusted lanterns wake along the shore… find the Bell for Lucky Bait!",
		hudLine = "Ring the bell · Tidebell x2",
		durationSec = 95,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		nightMutationMult = 2,
		reward = { kind = "BellBait", baitCount = 1, claimsPerPlayer = 1 },
		effects = fx({ lanterns = true }),
		finale = false,
	},
	{
		id = 4,
		key = "EyesInTheTreeline",
		name = "Eyes in the Treeline",
		banner = "Something is watching from the wall… tap the eyes for treats!",
		hudLine = "Tap the eyes on the wall",
		durationSec = 90,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		reward = { kind = "EyeChest", coinsPerIncomeMult = 150, claimsPerPlayer = 8 },
		effects = fx({ eyes = true, fogDensity = 0.55 }),
		finale = false,
	},
	{
		id = 5,
		key = "LakeRift",
		name = "Lake Rift",
		banner = "A purple rift opens mid-lake… x2 Luck and true forms everywhere!",
		hudLine = "x2 Luck · true forms rise",
		durationSec = 90,
		weight = 2,
		luckMult = 2,
		surgeTier = nil,
		goreSurge = true,
		reward = { kind = "None" },
		effects = fx({ grade = { 210, 150, 255 }, rift = true, gooRain = true }),
		finale = false,
	},
	{
		id = 6,
		key = "NightHowl",
		name = "Night Howl",
		banner = "A howl shakes the fog… dawn is coming.",
		hudLine = "Dawn is close",
		durationSec = 45,
		weight = 0,
		luckMult = 1.1,
		surgeTier = nil,
		goreSurge = true,
		reward = { kind = "None" },
		effects = fx({ howl = true, fogDensity = 0.6, gooRain = true }),
		finale = true,
	},
	{
		id = 7,
		key = "Moonwind",
		name = "Moonwind",
		banner = "A teal wind skims the lake… your stones fly x1.2 as far!",
		hudLine = "x1.2 throw distance",
		durationSec = 90,
		weight = 3,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		windMult = 1.2,
		reward = { kind = "None" },
		effects = fx({ grade = { 143, 239, 230 }, fogDensity = 0.3 }),
		finale = false,
	},
	{
		id = 8,
		key = "WatcherBloom",
		name = "Watcher Bloom",
		banner = "The shore flowers turn to watch you… x2 mutation chance!",
		hudLine = "x2 mutation chance",
		durationSec = 85,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		mutationMult = 2,
		reward = { kind = "None" },
		effects = fx({ grade = { 199, 155, 255 }, fogDensity = 0.43, watchers = true }),
		finale = false,
	},
	{
		id = 9,
		key = "GiantsInTheMist",
		name = "Giants in the Mist",
		banner = "Tall shapes stand still on the far shore… x2.5 Huge chance!",
		hudLine = "x2.5 Huge chance",
		durationSec = 85,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		hugeMult = 2.5,
		reward = { kind = "None" },
		effects = fx({ grade = { 160, 138, 218 }, fogDensity = 0.58, silhouettes = true }),
		finale = false,
	},
	{
		id = 10,
		key = "MoonMirror",
		name = "Moon Mirror",
		banner = "The lake turns to violet glass… x2.5 Shiny chance!",
		hudLine = "x2.5 Shiny chance",
		durationSec = 85,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		shinyMult = 2.5,
		reward = { kind = "None" },
		effects = fx({ grade = { 220, 188, 255 }, fogDensity = 0.31, moonCrack = false }),
		finale = false,
	},
	{
		id = 11,
		key = "LanternTrail",
		name = "Lantern Trail",
		banner = "The shore lanterns went dark… light 5 of them for coins!",
		hudLine = "Light up to 5 lanterns",
		durationSec = 90,
		weight = 2,
		luckMult = 1,
		surgeTier = nil,
		goreSurge = false,
		reward = { kind = "Lantern", coinsPerIncomeMult = 160, claimsPerPlayer = 5 },
		effects = fx({ grade = { 135, 232, 221 }, fogDensity = 0.48 }),
		finale = false,
	},
}

local byId: { [number]: Happening } = {}
local byKey: { [string]: Happening } = {}
for _, h in happenings do
	byId[h.id] = h
	byKey[h.key] = h
end

local cycleSec = 1500
local daySec = 1020

local Night = {
	-- Global cycle from the unix epoch: 25 min = 17 min day + 8 min night.
	cycleSec = cycleSec,
	daySec = daySec,
	nightSec = cycleSec - daySec,
	-- Daytime weight for night species (25% of night weight = 75% off-time cut, modeled on Fisch's 25 min cycle).
	daySpeciesWeight = 0.25,
	secretMisses = 30,
	secretWeight = 1.25,
	pityAttribute = "NightSecretPity",
	-- Lighting fades in/out over this many seconds at dusk and dawn.
	duskSec = 30,
	-- Clock hours shown on Lighting.ClockTime for mid-day and mid-night.
	dayClock = 14,
	nightClock = 0,
	-- Banner lead time before a happening starts.
	announceSec = 20,
	-- First happening starts this long after dusk; the gap between two happenings.
	firstOffsetSec = 20,
	gapSec = 20,
	-- Happenings, including the finale, end at least this long before dawn.
	dawnPadSec = 10,
	-- Every Nth night (by hash) has only one happening; the others have two.
	singleEvery = 3,
	finaleKey = "NightHowl",
	salt = "skip-and-summon-night-v1",
	happenings = happenings,
	byId = byId,
	byKey = byKey,
	-- Night base look (Zones.Look fields). The client lerps the zone look toward it at night.
	look = {
		density = 0.33,
		offset = 0.085,
		haze = 1.85,
		glare = 0,
		colorR = 86,
		colorG = 74,
		colorB = 138,
		decayR = 32,
		decayG = 66,
		decayB = 93,
		ambientR = 74,
		ambientG = 68,
		ambientB = 105,
		outdoorR = 98,
		outdoorG = 115,
		outdoorB = 176,
		tintR = 205,
		tintG = 226,
		tintB = 255,
		saturation = 0.13,
		gradeBrightness = -0.008,
		gradeSaturation = 0.035,
		gradeContrast = 0.105,
	},
	-- Client budgets per quality tier (low, mid, high).
	budget = {
		moteRate = { 1, 3, 6 },
		fireflies = { 2, 4, 6 },
		ashRate = { 4, 10, 18 },
		gooRate = { 0, 3, 6 },
		eyePairs = { 4, 8, 12 },
	},
	-- Max flicker frequency for lanterns and eyes (Hz). Photosensitivity guard.
	maxFlickerHz = 2,
	-- Night Events v1 ceilings for the throw/roll multipliers above.
	caps = {
		windMult = 1.2,
		rollMult = 3,
	},
}

freezeDeep(Night)
return Night
