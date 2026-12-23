--!strict

-- The edge HUD uses studded tiles. Menu panels keep their existing tokens.

local Presentation = require(script.Parent.Parent.Util.Presentation)

-- Top shine, face, lower edge and button lip.
local hud = {
	ink = "#141024",
	white = "#FFFFFF",
	gold = "#FFCE45",
	mint = "#93FFF1",
	stroke = 3,
	radius = 3,
	ice = "#D5F6FF",
	dusk = { "#7965AA", "#42346B", "#2C214C", "#211935" },
	steel = { "#ADAABD", "#827F97", "#575569", "#37334A" },
	violet = { "#F0AEFF", "#B44CFF", "#8134DF", "#5B2A86" },
	lagoon = { "#A9FFF1", "#2FD6C3", "#08A9BC", "#166795" },
	honey = { "#FFF9AC", "#FFCE45", "#FF8821", "#AB430D" },
	berry = { "#FFCEE9", "#FF75C0", "#D845AB", "#8F348D" },
	sky = { "#ACEEFF", "#52BFFF", "#3162E9", "#163AAD" },
	coral = { "#FFB2C8", "#FF6489", "#E5285A", "#9A163F" },
	prism = { "#FF7F9B", "#FFCE45", "#2FD6C3", "#5B2A86", "#559AFF", "#B44CFF" },
	moon = { "#BBA0FF", "#8954E6", "#5B2A86", "#512288" },
}

local rail: { [string]: { string } } = {
	Aquarium = hud.lagoon,
	Shop = hud.honey,
	Lakes = hud.sky,
	Quests = hud.coral,
	Pets = hud.berry,
	Jobs = hud.prism,
	Index = hud.violet,
	Visit = hud.lagoon,
	Invite = hud.honey,
}
hud.rail = rail

local Theme = {
	hud = hud,
	panel = Presentation.panel,
	textStroke = "#000000",
	strokeTransparency = 0.12,
	border = Presentation.border,
	ink = Presentation.ink,
	paper = Presentation.paper,
	muted = "#C9A06A",
	primary = "#B07A45",
	primaryEdge = "#8A5A32",
	danger = "#E23B4E",
	good = Presentation.perfect,
	corner = 4,
	pad = 12,
}

table.freeze(Theme)
return Theme
