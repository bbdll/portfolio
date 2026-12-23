--!strict

local rgb = require("../dom").rgb

export type Swatch = { base: any, body: any, cap: any, shine: any, glow: any }

local day = {
	ink = rgb(20, 16, 36),
	navy = rgb(43, 38, 83),
	pine = rgb(25, 79, 101),
	jade = rgb(24, 181, 165),
	mint = rgb(106, 239, 189),
	foam = rgb(194, 255, 225),
	aqua = rgb(64, 210, 239),
	ice = rgb(165, 244, 255),
	ocean = rgb(51, 105, 184),
	plum = rgb(91, 42, 134),
	lilac = rgb(180, 76, 255),
	orchid = rgb(224, 201, 255),
	berry = rgb(171, 65, 138),
	pink = rgb(255, 128, 194),
	blush = rgb(255, 193, 224),
	peach = rgb(255, 172, 107),
	caramel = rgb(178, 99, 64),
	gold = rgb(255, 206, 69),
	lemon = rgb(255, 233, 112),
	cream = rgb(213, 246, 255),
	pearl = rgb(255, 254, 243),
}
local night = {
	obsidian = rgb(20, 16, 36),
	slate = rgb(62, 54, 100),
	amethyst = rgb(121, 94, 188),
	teal = rgb(47, 214, 195),
	violet = rgb(180, 76, 255),
	grape = rgb(91, 42, 134),
}

local function swatch(base: any, body: any, cap: any, shine: any, glow: any): Swatch
	return { base = base, body = body, cap = cap, shine = shine, glow = glow }
end

local mint = swatch(day.pine, day.jade, day.mint, day.foam, night.teal)
local rose = swatch(day.berry, day.pink, day.blush, day.cream, night.violet)
local sky = swatch(day.ocean, day.aqua, day.ice, day.pearl, night.teal)
local iris = swatch(day.plum, day.lilac, day.orchid, day.pearl, night.violet)
local sun = swatch(day.caramel, day.gold, day.lemon, day.cream, day.lemon)
local plots = { mint, sun, iris, rose, mint, sky, sun, rose }

return {
	day = day,
	night = night,
	mint = mint,
	rose = rose,
	sky = sky,
	iris = iris,
	sun = sun,
	pier = swatch(day.navy, day.plum, day.lilac, day.pearl, night.teal),
	dusk = swatch(night.obsidian, night.slate, night.amethyst, day.orchid, night.violet),
	plots = plots,
}
