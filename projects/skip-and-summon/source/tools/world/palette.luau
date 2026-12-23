--!strict

-- RGB from docs/STUDIO_TODO.md (GDD §6.1, map-design-research §5.2). 0–255 in, Color3 out.

local roblox = require("@lune/roblox")

local Palette = {}

local function rgb(r: number, g: number, b: number)
	return roblox.Color3.fromRGB(r, g, b)
end

Palette.rgb = rgb

Palette.grass = rgb(108, 203, 74)
Palette.grassLight = rgb(127, 214, 87)
Palette.dirt = rgb(201, 160, 106)
Palette.dock = rgb(176, 122, 69)
Palette.wood = rgb(138, 90, 50)
Palette.cream = rgb(241, 227, 196)
Palette.letter = rgb(244, 237, 228)
Palette.trimCream = rgb(196, 168, 130)
Palette.roof = rgb(216, 101, 74)
Palette.glass = rgb(191, 233, 242)
Palette.fence = rgb(168, 110, 60)
Palette.water = rgb(63, 182, 217)
Palette.reed = rgb(78, 154, 58)
Palette.lily = rgb(95, 179, 74)
Palette.flower = rgb(244, 167, 200)
Palette.buoyNear = rgb(244, 244, 244)
Palette.buoyMid = rgb(62, 123, 214)
Palette.buoyFar = rgb(242, 179, 61)
Palette.stone = rgb(125, 132, 148)
-- Shelf rocks (#5C6B7A / #6F7F95), same stone pair as the landmark basin.
Palette.shelf = rgb(92, 107, 122)
Palette.shelfLite = rgb(111, 127, 149)
Palette.panel = rgb(36, 30, 51)
Palette.panelTrim = rgb(92, 78, 122)
Palette.ink = rgb(26, 20, 35)
Palette.income = rgb(110, 224, 122)
Palette.chain = rgb(70, 70, 78)
Palette.gateDim = rgb(88, 78, 70)
Palette.gateIce = rgb(140, 160, 170)
Palette.lantern = rgb(255, 196, 107)
Palette.lanternDay = rgb(255, 214, 150)

Palette.moss = rgb(63, 107, 74)
Palette.mossDeep = rgb(53, 89, 62)
Palette.path = rgb(110, 98, 88)
Palette.pine = rgb(47, 90, 69)
Palette.pineDeep = rgb(39, 76, 59)
Palette.trunk = rgb(90, 64, 48)
Palette.mistDock = rgb(107, 85, 68)
Palette.mistWater = rgb(31, 74, 85)
Palette.mist = rgb(169, 188, 196)

Palette.snow = rgb(232, 241, 248)
Palette.snowShade = rgb(201, 217, 234)
Palette.ice = rgb(159, 211, 238)
Palette.iceDeep = rgb(127, 189, 224)
Palette.iceEdge = rgb(191, 230, 245)
Palette.frostDock = rgb(140, 122, 107)
Palette.glacierWater = rgb(111, 195, 230)
Palette.auroraA = rgb(94, 242, 176)
Palette.auroraB = rgb(138, 124, 255)
Palette.auroraC = rgb(79, 209, 197)
Palette.crystal = rgb(159, 243, 255)
-- Light gold so #E9F8FF splash rings still read. The ref says "tints gold" and gives no hex.
Palette.tideWater = rgb(232, 208, 140)
Palette.tideSky = rgb(255, 226, 170)
Palette.splash = rgb(233, 248, 255)
Palette.splashTrim = rgb(127, 227, 255)

Palette.shore = {
	rgb(244, 244, 244),
	rgb(62, 123, 214),
	rgb(242, 179, 61),
	rgb(110, 224, 122),
	rgb(164, 93, 224),
	rgb(79, 209, 197),
	rgb(241, 227, 196),
	rgb(226, 59, 78),
}

Palette.UNIVERSAL = "Stud_Universal"
Palette.NO_GRID = "Stud_NoGrid"
Palette.WELD = "Stud_Weld"
Palette.STUDS = "Stud_Studs"

return Palette
