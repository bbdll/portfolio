--!strict

-- Latest map-zone sample. ZoneController writes this about 5 Hz.
-- EventController and SoundController read it. No sound ids and no Lighting writes.

local ZoneLook = {
	id = "Hub",
	scenic = 0,
	density = 0.28,
	offset = 0.2,
	haze = 1.2,
	glare = 0.2,
	colorR = 205,
	colorG = 230,
	colorB = 245,
	decayR = 143,
	decayG = 183,
	decayB = 214,
	ambientR = 112,
	ambientG = 112,
	ambientB = 112,
	outdoorR = 143,
	outdoorG = 163,
	outdoorB = 184,
	tintR = 255,
	tintG = 255,
	tintB = 255,
	saturation = 0.15,
	-- NightController writes these: 0..1 night blend and extra fog for the running happening.
	night = 0,
	nightFog = 0,
}

-- Zone id for a later ambient bed. Hub or PebblePond (map v4).
function ZoneLook.current(): string
	return ZoneLook.id
end

return ZoneLook
