--!strict

-- SoundService group names and Roblox-licensed asset ids (GDD §12).
-- 0 stays silent. `hints` is the search line for a later licensed upload. No third-party audio.

export type CueName =
	"click"
	| "ting"
	| "tingFifth"
	| "whoosh"
	| "plip"
	| "plink"
	| "fanfare"
	| "bubble"
	| "jingle"
	| "choir"
	| "coin"
	| "chaching"
	| "swell"
	| "horn"
	| "gong"
	| "buzz"
	| "drum"
	| "musicPebble"
	| "musicMistwood"
	| "musicGlacier"
	| "musicBlood"
	| "bedPebble"
	| "bedMistwood"
	| "bedGlacier"
	| "spotBird"
	| "spotOwl"
	| "spotCliff"
	| "stemDrum"
	| "stemOffbeat"
	| "harmonyTide"
	| "washRain"
	| "washWind"
	| "GoreChomp"
	| "GoreSquelch"
	| "GoreBubbles"
	| "RippleTelegraph"
	| "RippleSplash"
	| "TurnSting"

local ids: { [string]: number } = {
	click = 9120507364,
	ting = 0,
	tingFifth = 0,
	whoosh = 0,
	plip = 9120507364,
	plink = 9120516133,
	fanfare = 9120749869,
	bubble = 9112872058,
	jingle = 9120516133,
	choir = 9120749869,
	coin = 9113728625,
	chaching = 9113728625,
	swell = 1846553763,
	horn = 0,
	gong = 0,
	buzz = 0,
	drum = 0,
	musicPebble = 1847672718,
	musicMistwood = 1847004066,
	musicGlacier = 1838887362,
	musicBlood = 1845194881,
	bedPebble = 9113665498,
	bedMistwood = 0,
	bedGlacier = 0,
	spotBird = 0,
	spotOwl = 0,
	spotCliff = 0,
	stemDrum = 0,
	stemOffbeat = 0,
	harmonyTide = 0,
	washRain = 9112852668,
	washWind = 0,
	GoreChomp = 0,
	GoreSquelch = 0,
	GoreBubbles = 0,
	RippleTelegraph = 0,
	RippleSplash = 0,
	TurnSting = 0,
}

local hints: { [string]: string } = {
	click = "soft ui click",
	ting = "small lock ting",
	tingFifth = "lock ting a fifth up",
	whoosh = "soft stone whoosh",
	plip = "quiet water plip",
	plink = "bright water plink",
	fanfare = "soft shore chime",
	bubble = "small bubble pop",
	jingle = "soft reveal jingle",
	choir = "quiet choir pad",
	coin = "single coin tick",
	chaching = "small coin chime",
	swell = "soft swell and bells",
	horn = "distant soft horn",
	gong = "low soft gong",
	buzz = "quiet ui buzz",
	drum = "soft muted drum hit",
	musicPebble = "fingerpicked acoustic soft loop",
	musicMistwood = "warm synth pad seamless",
	musicGlacier = "soft celesta slow",
	musicBlood = "dark low motif seamless loop",
	bedPebble = "shore lap quiet water",
	bedMistwood = "dark water air bed",
	bedGlacier = "quiet cliff wind",
	spotBird = "meadow bird single distant",
	spotOwl = "distant owl single",
	spotCliff = "quiet cliff wind",
	stemDrum = "soft drum stem muted",
	stemOffbeat = "muted offbeat stem",
	harmonyTide = "high harmony bells swell",
	washRain = "mild rain wash",
	washWind = "soft wind air",
	GoreChomp = "cartoon chomp transient",
	GoreSquelch = "stylized soft squelch",
	GoreBubbles = "bubble sparkle tail",
	RippleTelegraph = "rising bubble cue",
	RippleSplash = "soft water splash",
	TurnSting = "short spooky sting",
}

local MUSIC = "Music"
local SFX = "SFX"
local UI = "UI"

local bus: { [string]: string } = {}
for cue in ids do
	bus[cue] = SFX
end
for _, cue in { "click", "ting", "tingFifth", "chaching", "buzz", "horn", "gong", "coin", "claim", "index", "unlock" } do
	bus[cue] = UI
end
for _, cue in
	{
		"musicPebble",
		"musicMistwood",
		"musicGlacier",
		"musicBlood",
		"bedPebble",
		"bedMistwood",
		"bedGlacier",
		"spotBird",
		"spotOwl",
		"spotCliff",
		"stemDrum",
		"stemOffbeat",
		"harmonyTide",
		"washRain",
		"washWind",
	}
do
	bus[cue] = MUSIC
end

table.freeze(ids)
table.freeze(hints)
table.freeze(bus)

local Audio = {
	groups = {
		music = MUSIC,
		sfx = SFX,
		ui = UI,
	},
	-- Default group gains at Music 60 / SFX 80 / UI 70.
	mix = {
		music = 0.60,
		sfx = 0.80,
		ui = 0.70,
	},
	ids = ids,
	hints = hints,
	bus = bus,
	bounceCapSemitone = 24,
	coinTicksPerSec = 4,
	chainAt = 5,
	chainStemAt = 10,
	slots = 2,
	-- Higher stays when the steady cap is full. Base, then stems, then bed, then spot / harmony / wash.
	priority = {
		music = 70,
		musicPebble = 70,
		musicMistwood = 70,
		musicGlacier = 70,
		musicBlood = 70,
		stemDrum = 60,
		stemOffbeat = 50,
		bedPebble = 40,
		bedMistwood = 40,
		bedGlacier = 40,
		harmonyTide = 30,
		washRain = 20,
		washWind = 20,
		spotBird = 10,
		spotOwl = 10,
		spotCliff = 10,
	},
}

table.freeze(Audio.groups)
table.freeze(Audio.mix)
table.freeze(Audio.priority)
table.freeze(Audio)
return Audio
