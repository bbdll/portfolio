--!strict

-- Divine pet prestige look: orbit rings, starlight motes, aura, trail, pulsing light, overhead crest,
-- and the Divine hatch / collection reveal (sky pillar, shockwaves, burst, card shimmer, server banner).
-- Moderate palette only: celestial gold, starlight white, teal #2FD6C3, violet #B44CFF.

export type Ring = {
	radius: number,
	width: number,
	tilt: number,
	precess: number,
	color: string,
	orbs: number,
	orbColor: string,
	orbSize: number,
}

export type Motes = {
	count: number,
	radius: number,
	rise: number,
	speed: number,
	size: number,
	color: string,
	color2: string,
}

export type Look = {
	lift: number,
	rings: { Ring },
	motes: Motes,
	aura: { color: string, color2: string, rate: number, lifetime: number, size: number },
	trail: { color: string, color2: string, lifetime: number, width: number },
	light: { color: string, range: number, brightness: number, pulse: number },
	crest: { text: string, color: string, color2: string },
}

export type RevealPlan = {
	shockwaves: number,
	burst: number,
	flash: boolean,
	strobe: boolean,
	beamSec: number,
	cardHoldSec: number,
}

local DivineVfx = {}

DivineVfx.palette = table.freeze({
	gold = "FFD36B",
	brass = "E8B04A",
	starlight = "FFF8E1",
	teal = "2FD6C3",
	deepTeal = "138C86",
	violet = "B44CFF",
})

local P = DivineVfx.palette

-- Player attribute the server sets on a Divine hatch or collection reward. Every client draws the sky pillar.
DivineVfx.attribute = "DivineMoment"
DivineVfx.announceKind = "Divine"
DivineVfx.minTier = 7

-- Per-client caps. Pets past maxFull keep rings and crest only. Past cullStuds everything hides.
DivineVfx.maxFull = 6
DivineVfx.cullStuds = 260
DivineVfx.liteRateScale = 0.5

local looks: { [string]: Look } = {
	-- Brass astrolabe: three gimballed rings that precess against each other, planets riding the bands.
	["1701_orrery_stag"] = {
		lift = 0.4,
		rings = {
			{
				radius = 2.7,
				width = 0.16,
				tilt = 22,
				precess = 0.9,
				color = P.brass,
				orbs = 2,
				orbColor = P.gold,
				orbSize = 0.42,
			},
			{
				radius = 3.3,
				width = 0.1,
				tilt = -38,
				precess = -0.65,
				color = P.starlight,
				orbs = 1,
				orbColor = P.teal,
				orbSize = 0.34,
			},
			{
				radius = 2.1,
				width = 0.08,
				tilt = 74,
				precess = 1.5,
				color = P.teal,
				orbs = 1,
				orbColor = P.starlight,
				orbSize = 0.26,
			},
		},
		motes = { count = 6, radius = 2.2, rise = 1.4, speed = 0.8, size = 0.16, color = P.starlight, color2 = P.gold },
		aura = { color = P.gold, color2 = P.starlight, rate = 14, lifetime = 1.6, size = 0.35 },
		trail = { color = P.gold, color2 = P.teal, lifetime = 0.55, width = 1.1 },
		light = { color = P.gold, range = 12, brightness = 1.6, pulse = 0.6 },
		crest = { text = "✦ DIVINE ✦", color = P.gold, color2 = P.starlight },
	},
	-- Tide halo: two wide counter-rotating teal and gold bands, twelve constellation droplets around the back.
	["1702_atlas_whale"] = {
		lift = 0.8,
		rings = {
			{
				radius = 3.5,
				width = 0.18,
				tilt = 9,
				precess = 0.55,
				color = P.teal,
				orbs = 3,
				orbColor = P.starlight,
				orbSize = 0.36,
			},
			{
				radius = 4.1,
				width = 0.1,
				tilt = -16,
				precess = -0.42,
				color = P.gold,
				orbs = 2,
				orbColor = P.violet,
				orbSize = 0.32,
			},
		},
		motes = {
			count = 12,
			radius = 2.9,
			rise = 1.8,
			speed = 0.45,
			size = 0.18,
			color = P.teal,
			color2 = P.starlight,
		},
		aura = { color = P.teal, color2 = P.gold, rate = 16, lifetime = 1.9, size = 0.4 },
		trail = { color = P.teal, color2 = P.violet, lifetime = 0.7, width = 1.4 },
		light = { color = P.teal, range = 14, brightness = 1.5, pulse = 0.5 },
		crest = { text = "✦ DIVINE ✦", color = P.teal, color2 = P.gold },
	},
}

-- Any later Divine pet without its own entry still gets a full set.
local fallback: Look = looks["1701_orrery_stag"]

for _, look in looks do
	for _, ring in look.rings do
		table.freeze(ring)
	end
	table.freeze(look.rings)
	table.freeze(look.motes)
	table.freeze(look.aura)
	table.freeze(look.trail)
	table.freeze(look.light)
	table.freeze(look.crest)
	table.freeze(look)
end
DivineVfx.looks = table.freeze(looks)

DivineVfx.reveal = table.freeze({
	beamHeight = 140,
	beamRadius = 3.2,
	coreRadius = 1.1,
	beamSec = 3.4,
	shockwaves = 3,
	shockGap = 0.3,
	shockRadius = 30,
	shockSec = 1.2,
	burst = 70,
	burstLow = 26,
	cardWidth = 460,
	cardHeight = 230,
	cardHoldSec = 6,
	shimmerSec = 1.3,
	unlockDelaySec = 2.5,
	hatchTitle = "✦ DIVINE HATCH ✦",
	unlockTitle = "✦ DIVINE COLLECTION REWARD ✦",
	bannerHatch = "✦ %s hatched a DIVINE %s! ✦",
	bannerUnlock = "✦ %s finished the collection: DIVINE %s! ✦",
})

function DivineVfx.isDivine(tierIndex: number): boolean
	return tierIndex == tierIndex and tierIndex >= DivineVfx.minTier
end

function DivineVfx.look(key: string): Look
	return looks[key] or fallback
end

-- "full" for the first maxFull Divine followers this client draws, "lite" after that, "off" when far away.
function DivineVfx.budget(index: number, distance: number): string
	if distance ~= distance or distance > DivineVfx.cullStuds then
		return "off"
	end
	if index <= DivineVfx.maxFull then
		return "full"
	end
	return "lite"
end

-- Reduced flashes (setting or OS reduced motion) keeps the pillar and one soft ring, drops the flash and strobe.
function DivineVfx.revealPlan(reduced: boolean, low: boolean): RevealPlan
	local r = DivineVfx.reveal
	return {
		shockwaves = if reduced then 1 else r.shockwaves,
		burst = if low or reduced then r.burstLow else r.burst,
		flash = not reduced,
		strobe = not reduced,
		beamSec = r.beamSec,
		cardHoldSec = r.cardHoldSec,
	}
end

-- Light pulse amount. Reduced flashes holds the light steady.
function DivineVfx.lightPulse(look: Look, t: number, reduced: boolean): number
	if reduced then
		return look.light.brightness
	end
	return look.light.brightness * (1 + look.light.pulse * math.sin(t * 2.4))
end

-- Ring orientation relative to the pet root: tilted band that precesses about the vertical axis.
function DivineVfx.ringFrame(ring: Ring, lift: number, t: number): CFrame
	return CFrame.new(0, lift, 0)
		* CFrame.Angles(0, t * ring.precess, 0)
		* CFrame.Angles(math.rad(ring.tilt), 0, 0)
		* CFrame.Angles(math.rad(90), 0, 0)
end

-- Orb k of n riding a ring; orbs travel twice as fast as the ring precesses.
function DivineVfx.orbAngle(ring: Ring, t: number, k: number): number
	return t * ring.precess * 2 + (k - 1) * (2 * math.pi / math.max(ring.orbs, 1))
end

function DivineVfx.orbFrame(ring: Ring, lift: number, t: number, k: number): CFrame
	local a = DivineVfx.orbAngle(ring, t, k)
	return DivineVfx.ringFrame(ring, lift, t) * CFrame.new(ring.radius * math.cos(a), ring.radius * math.sin(a), 0)
end

-- Mote k of n: slow spiral that rises and falls around the pet.
function DivineVfx.moteXYZ(motes: Motes, t: number, k: number): (number, number, number)
	local a = t * motes.speed + (k - 1) * (2 * math.pi / math.max(motes.count, 1))
	local y = motes.rise * math.sin(t * 0.9 + k * 1.7)
	return motes.radius * math.cos(a), y, motes.radius * math.sin(a)
end

function DivineVfx.moteOffset(motes: Motes, t: number, k: number): Vector3
	local x, y, z = DivineVfx.moteXYZ(motes, t, k)
	return Vector3.new(x, y, z)
end

-- Attribute payload "petId:seq:unlock". seq makes repeat hatches of the same pet fire again.
function DivineVfx.moment(petId: number, seq: number, unlock: boolean): string
	return string.format("%d:%d:%d", petId, seq, if unlock then 1 else 0)
end

function DivineVfx.parseMoment(raw: any): (number?, number?, boolean)
	if type(raw) ~= "string" then
		return nil, nil, false
	end
	local a, b, c = string.match(raw, "^(%d+):(%d+):([01])$")
	if a == nil then
		return nil, nil, false
	end
	return tonumber(a), tonumber(b), c == "1"
end

function DivineVfx.bannerText(playerName: string, petName: string, unlock: boolean): string
	local r = DivineVfx.reveal
	return string.format(if unlock then r.bannerUnlock else r.bannerHatch, playerName, petName)
end

return table.freeze(DivineVfx)
