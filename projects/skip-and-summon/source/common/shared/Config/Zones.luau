--!strict

-- Map zone themes (v4: Hub and PebblePond; the night look is Config/Night.look). One row per zone: palette, lighting look, ambient cue and prop ids.
-- Layout code (tools/world) and the client zone blend (ZoneController) read this table, so a
-- different look (for example a darker variant) is a new theme table swapped in here, with no
-- layout change. Colours are { r, g, b } 0-255 so the Lune world build and Roblox share it.
-- Zone rectangles live in common/shared/Util/ZoneMap.luau.

export type Rgb = { number }

export type Look = {
	density: number,
	offset: number,
	haze: number,
	glare: number,
	colorR: number,
	colorG: number,
	colorB: number,
	decayR: number,
	decayG: number,
	decayB: number,
	ambientR: number,
	ambientG: number,
	ambientB: number,
	outdoorR: number,
	outdoorG: number,
	outdoorB: number,
	tintR: number,
	tintG: number,
	tintB: number,
	saturation: number,
}

export type Theme = {
	ground: Rgb,
	groundAlt: Rgb,
	path: Rgb,
	water: Rgb,
	ambientCue: string,
	look: Look,
	props: { string },
}

local function look(
	density: number,
	offset: number,
	haze: number,
	glare: number,
	color: Rgb,
	decay: Rgb,
	ambient: Rgb,
	outdoor: Rgb,
	tint: Rgb,
	saturation: number
): Look
	return {
		density = density,
		offset = offset,
		haze = haze,
		glare = glare,
		colorR = color[1],
		colorG = color[2],
		colorB = color[3],
		decayR = decay[1],
		decayG = decay[2],
		decayB = decay[3],
		ambientR = ambient[1],
		ambientG = ambient[2],
		ambientB = ambient[3],
		outdoorR = outdoor[1],
		outdoorG = outdoor[2],
		outdoorB = outdoor[3],
		tintR = tint[1],
		tintG = tint[2],
		tintB = tint[3],
		saturation = saturation,
	}
end

local bright: { [string]: Theme } = {
	Hub = {
		ground = { 108, 203, 74 },
		groundAlt = { 127, 214, 87 },
		path = { 201, 160, 106 },
		water = { 63, 182, 217 },
		ambientCue = "Hub",
		look = look(
			0.235,
			0.2,
			0.96,
			0.2,
			{ 205, 230, 245 },
			{ 143, 183, 214 },
			{ 112, 112, 112 },
			{ 143, 163, 184 },
			{ 255, 255, 255 },
			0.2
		),
		props = { "tank_glass_large", "dock_large", "lantern_post_hub", "bench", "flower_bed", "fence_segment_14" },
	},
	PebblePond = {
		ground = { 108, 203, 74 },
		groundAlt = { 127, 214, 87 },
		path = { 201, 160, 106 },
		water = { 63, 182, 217 },
		ambientCue = "PebblePond",
		look = look(
			0.215,
			0.22,
			0.85,
			0.24,
			{ 198, 230, 242 },
			{ 130, 190, 214 },
			{ 118, 124, 120 },
			{ 150, 176, 188 },
			{ 255, 252, 244 },
			0.21
		),
		props = {
			"rock_pebble_s",
			"rock_pebble_m",
			"rock_pebble_l",
			"reed_cluster",
			"lily_pad",
			"tree_round_m",
			"tree_round_l",
			"buoy_ring",
		},
	},
}

-- Active theme set. Swap this table (same keys) to layer another look.
local active: { [string]: Theme } = bright

for _, theme in active do
	table.freeze(theme.look)
	table.freeze(theme.props)
	table.freeze(theme)
end
table.freeze(active)

local Zones = {
	themeName = "bright",
	themes = active,
}

function Zones.get(id: string): Theme
	local theme = active[id]
	if theme == nil then
		return active.Hub
	end
	return theme
end

table.freeze(Zones)
return Zones
