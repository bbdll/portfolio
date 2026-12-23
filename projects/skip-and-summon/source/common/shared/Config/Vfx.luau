--!strict

-- Client juice numbers. Reveal beats are the D2 anchors (game-feel-approved / summon-reveal-vfx-approved).
-- Splash-out (D7) rides those same rise and card times. The live particle cap is 150.

local Gore = require(script.Parent.Gore)
local Motion = require(script.Parent.Motion)
local Pipeline = require(script.Parent.Pipeline)

export type TierName = "full" | "low"

export type Slot = {
	id: number,
	count: number,
	priority: number,
	untilMs: number,
}

export type Alloc = {
	slots: { Slot },
	granted: number,
	evicted: { number },
	live: number,
}

export type HostMark = {
	id: number,
	busy: boolean,
}

export type Burst = {
	read count: number,
	read lifeMinMs: number,
	read lifeMaxMs: number,
	read sizeMin: number,
	read sizeMax: number,
	read speedMin: number,
	read speedMax: number,
	read color: string,
	read edge: string?,
	read cap: number,
}

export type RevealRow = {
	read tier: string,
	read index: number,
	read riseMs: number,
	read cardMs: number,
	read actionsMs: number,
	read endMs: number,
	read firstEndMs: number?,
	read mist: number,
	read flecks: number,
	read columnW: number,
	read columnH: number,
	read pushStuds: number,
	read pushMs: number,
	read jingleMs: number,
	read steps: number,
	read cue: string,
	read shake: boolean,
	read shakeMs: number,
	read shakeHz: number,
	read light: boolean,
	read letterbox: boolean,
	read slowMo: boolean,
	read flash: number,
	read outline: number,
	read tint: string?,
	read tintMs: number,
	read tintOpacity: number,
	read wipeMs: number,
}

export type Cue = {
	read name: string,
	read audio: string,
	read group: string,
	read ms: number,
	read steps: number,
	read assetId: number,
}

export type Trail = {
	read color: string,
	read lifeMs: number,
	read width: number,
}

export type Beat = {
	name: string,
	atMs: number,
}

-- One hero rising out of the splash. `particles` is what the model itself adds.
export type RiseSample = {
	y: number,
	shown: boolean,
	settled: boolean,
	cleanup: boolean,
	handoff: boolean,
	hz: number,
	pivots: number,
	particles: number,
}

export type Budget = {
	particles: number,
	rings: number,
	lights: number,
	emitters: number,
}

export type RingPlan = {
	total: number,
	reserved: number,
	bounce: number,
}

local cuts = Pipeline.Skip.params.zoneCuts

local function burst(
	count: number,
	lifeMinMs: number,
	lifeMaxMs: number,
	sizeMin: number,
	sizeMax: number,
	speedMin: number,
	speedMax: number,
	color: string,
	edge: string?,
	cap: number
): Burst
	return {
		count = count,
		lifeMinMs = lifeMinMs,
		lifeMaxMs = lifeMaxMs,
		sizeMin = sizeMin,
		sizeMax = sizeMax,
		speedMin = speedMin,
		speedMax = speedMax,
		color = color,
		edge = edge,
		cap = cap,
	}
end

local bursts: { [string]: Burst } = {
	droplets = burst(4, 240, 420, 0.08, 0.18, 4, 8, "#E9F8FF", "#7FE3FF", 32),
	sparkle = burst(3, 180, 300, 0.06, 0.12, 2, 4, "#E9F8FF", nil, 12),
	shore = burst(8, 300, 420, 0.12, 0.22, 4, 7, Gore.ichor.secondary, Gore.ichor.highlight, 8),
	mist = burst(6, 380, 600, 0.18, 0.42, 2, 5, "#E9F8FF", "#7FE3FF", 36),
	flecks = burst(3, 280, 480, 0.07, 0.16, 2, 4, "#B9AFC9", nil, 24),
	addon = burst(6, 220, 450, 0.07, 0.18, 1, 4, "#F4F1EA", nil, 20),
}

local function reveal(
	tier: string,
	index: number,
	riseMs: number,
	cardMs: number,
	actionsMs: number,
	endMs: number,
	firstEndMs: number?,
	mist: number,
	flecks: number,
	columnW: number,
	columnH: number,
	pushStuds: number,
	pushMs: number,
	jingleMs: number,
	steps: number,
	cue: string,
	shake: boolean,
	shakeMs: number,
	shakeHz: number,
	light: boolean,
	letterbox: boolean,
	slowMo: boolean,
	flash: number,
	outline: number,
	tint: string?,
	tintMs: number,
	tintOpacity: number
): RevealRow
	return {
		tier = tier,
		index = index,
		riseMs = riseMs,
		cardMs = cardMs,
		actionsMs = actionsMs,
		endMs = endMs,
		firstEndMs = firstEndMs,
		mist = mist,
		flecks = flecks,
		columnW = columnW,
		columnH = columnH,
		pushStuds = pushStuds,
		pushMs = pushMs,
		jingleMs = jingleMs,
		steps = steps,
		cue = cue,
		shake = shake,
		shakeMs = shakeMs,
		shakeHz = shakeHz,
		light = light,
		letterbox = letterbox,
		slowMo = slowMo,
		flash = flash,
		outline = outline,
		tint = tint,
		tintMs = tintMs,
		tintOpacity = tintOpacity,
		wipeMs = if tier == "Secret" then 420 else 0,
	}
end

-- Rare's push duration is not in the ref; 200 ms keeps it inside the rise-to-card window.
local rows: { RevealRow } = {
	reveal(
		"Common",
		1,
		400,
		620,
		820,
		1000,
		nil,
		6,
		3,
		0.6,
		3,
		0,
		0,
		220,
		0,
		"jingle",
		false,
		0,
		0,
		false,
		false,
		false,
		0,
		0.65,
		nil,
		0,
		0
	),
	reveal(
		"Uncommon",
		2,
		450,
		700,
		920,
		1200,
		2000,
		7,
		4,
		0.65,
		3.8,
		0,
		0,
		260,
		1,
		"jingle",
		false,
		0,
		0,
		false,
		false,
		false,
		0.06,
		0.61,
		nil,
		0,
		0
	),
	reveal(
		"Rare",
		3,
		600,
		960,
		1200,
		1800,
		nil,
		8,
		5,
		0.7,
		4.5,
		0.3,
		200,
		330,
		2,
		"jingle",
		false,
		0,
		0,
		false,
		false,
		false,
		0.10,
		0.57,
		nil,
		0,
		0
	),
	reveal(
		"Epic",
		4,
		750,
		1250,
		1500,
		2200,
		nil,
		9,
		6,
		0.75,
		5.3,
		0.5,
		240,
		420,
		3,
		"jingle",
		false,
		0,
		0,
		false,
		false,
		false,
		0.14,
		0.53,
		nil,
		0,
		0
	),
	reveal(
		"Legendary",
		5,
		950,
		1550,
		1790,
		3500,
		nil,
		10,
		7,
		0.8,
		6,
		0.8,
		320,
		560,
		4,
		"choir",
		false,
		0,
		0,
		true,
		true,
		true,
		0.18,
		0.48,
		nil,
		0,
		0
	),
	reveal(
		"Mythic",
		6,
		1150,
		2000,
		2250,
		4500,
		nil,
		11,
		8,
		0.9,
		7,
		1.0,
		380,
		680,
		5,
		"choir",
		true,
		180,
		8,
		true,
		true,
		true,
		0.22,
		0.44,
		nil,
		0,
		0
	),
	reveal(
		"Secret",
		7,
		1500,
		2520,
		2800,
		6000,
		nil,
		12,
		8,
		1.0,
		8,
		1.2,
		420,
		850,
		6,
		"choir",
		true,
		220,
		7,
		true,
		true,
		true,
		0.22,
		0.40,
		"#4FD1C5",
		2000,
		0.08
	),
}

local byTier: { [string]: RevealRow } = {}
for _, row in rows do
	table.freeze(row)
	byTier[row.tier] = row
end
table.freeze(rows)
table.freeze(byTier)

local function cue(name: string, audio: string, group: string, ms: number, steps: number): Cue
	return {
		name = name,
		audio = audio,
		group = group,
		ms = ms,
		steps = steps,
		assetId = 0,
	}
end

local cueList: { Cue } = {
	cue("click", "click", "UI", 75, 0),
	cue("ting", "ting", "UI", 130, 0),
	cue("tingFifth", "tingFifth", "UI", 130, 0),
	cue("whoosh", "whoosh", "SFX", 160, 0),
	cue("plip", "plip", "SFX", 90, 0),
	cue("plink", "plink", "SFX", 115, 4),
	cue("plunk", "plip", "SFX", 135, -3),
	cue("fanfare", "fanfare", "SFX", 800, 0),
	cue("bubble", "bubble", "SFX", 260, 0),
	cue("jingle", "jingle", "SFX", 220, 0),
	cue("choir", "choir", "SFX", 560, 0),
	cue("coin", "coin", "UI", 65, 0),
	cue("welcome", "coin", "UI", 240, 0),
	cue("chaching", "chaching", "UI", 220, 0),
	cue("claim", "click", "UI", 100, 0),
	cue("index", "coin", "UI", 180, 0),
	cue("unlock", "fanfare", "UI", 260, 0),
	cue("swell", "swell", "SFX", 700, 0),
	cue("horn", "horn", "UI", 440, 0),
	cue("gong", "gong", "UI", 440, 0),
	cue("buzz", "buzz", "UI", 110, 0),
	cue("drum", "drum", "SFX", 250, 0),
}

local cues: { [string]: Cue } = {}
for _, entry in cueList do
	table.freeze(entry)
	cues[entry.name] = entry
end
table.freeze(cueList)
table.freeze(cues)

local function trail(color: string, lifeMs: number, width: number): Trail
	return {
		color = color,
		lifeMs = lifeMs,
		width = width,
	}
end

local trails: { [number]: Trail } = {
	[1] = trail("#8A8175", 110, 0.28),
	[2] = trail("#5C6B73", 110, 0.32),
	[3] = trail("#3E7BD6", 120, 0.34),
	[4] = trail("#C9B7E8", 130, 0.36),
	[5] = trail("#6EE07A", 140, 0.38),
	[6] = trail("#B9D6E0", 150, 0.40),
	[7] = trail("#E9F8FF", 160, 0.44),
	[8] = trail("#4FD1C5", 170, 0.48),
	[9] = trail("#F2B33D", 180, 0.52),
}
for _, entry in trails do
	table.freeze(entry)
end
table.freeze(trails)

local mutationHex: { [number]: string } = {
	[1] = "#F4F1EA",
	[2] = "#C4A15A",
	[3] = "#E7F6FF",
	[4] = "#D5EEF8",
	[5] = "#FFFFFF",
	[6] = "#A45DE0",
	[7] = "#F4F1EA",
	[8] = Gore.ichor.core,
	[9] = "#6EE07A",
	-- Tidebell (night only): teal tide.
	[10] = "#2FD6C3",
}
table.freeze(mutationHex)

local zoneHex: { [string]: string } = {
	Near = "#F7F4EE",
	Mid = "#3E7BD6",
	Far = "#F2B33D",
	Shore = "#F4F1EA",
}
table.freeze(zoneHex)

for _, spec in bursts do
	table.freeze(spec)
end
table.freeze(bursts)

-- Spec §5. Ichor stays violet or teal. Never a red channel that dominates.
local gorePool = {
	emitter = 3,
	chunk = 12,
	stain = 8,
	light = 3,
	jaw = 1,
	form = 2,
	prey = 2,
	ring = 3,
}
table.freeze(gorePool)

local gore = {
	particleCap = 60,
	lightCap = 3,
	core = Gore.ichor.core,
	highlight = Gore.ichor.highlight,
	secondary = Gore.ichor.secondary,
	black = Gore.ichor.black,
	mild = Gore.ichor.secondary,
	jaw = Gore.ichor.black,
	tooth = "#FFFFFF",
	eye = Gore.ichor.highlight,
	ichorLowMin = 19,
	ichorLowMax = 22,
	ichorFullMin = 38,
	ichorFullMax = 44,
	ichorLifeMin = 0.6,
	ichorLifeMax = 1.2,
	shrinkStart = 0.6,
	fadeStartMin = 0.5,
	fadeStartMax = 0.7,
	secondaryMin = 6,
	secondaryMax = 8,
	secondaryLifeMin = 0.8,
	secondaryLifeMax = 1.5,
	mistMax = 8,
	mistLifeMax = 1.6,
	mistOpacity = 0.48,
	spraySize = 0.68,
	mistSize = 3.8,
	spraySpeed = 22,
	snapScale = 0.13,
	chunkLife = 0.85,
	stainDiameter = 6,
	telegraphFadeSec = 2,
	punchMin = 0.36,
	punchMax = 0.55,
	rollMax = 1.5,
	punchMsMin = 180,
	punchMsMax = 250,
	fovMax = 5,
	fovMs = 150,
	shakeHalfBelow = 50,
	squashMs = 120,
	morphMinMs = 250,
	morphMaxMs = 400,
	holdMinMs = 900,
	holdMaxMs = 1200,
	returnMinMs = 400,
	returnMaxMs = 600,
	blinkMs = 80,
	blendMinMs = 80,
	blendMaxMs = 120,
	settleMs = 1200,
	respawnMs = 1500,
	liftMs = 300,
	liftStuds = 6,
	immunitySec = 5,
	yawnOpenMs = 500,
	yawnCloseMs = 500,
	soundMsMin = 80,
	soundMsMax = 400,
	pitchMin = 0.05,
	pitchMax = 0.08,
	soundLayers = 3,
	telegraphSec = 0.8,
	fendRings = 3,
	fendWindowSec = 1.8,
	fendButtonPx = 64,
	pool = gorePool,
}
table.freeze(gore)

-- Spec §5.1. Motion and energy only; the parts stay chunky neon, not a drawn scene.
-- Low tier is about half the particles, with no beams and no trails.
local lakeColors: { [number]: string } = {
	[1] = "#6CF0C2",
	[2] = "#FFD27A",
	[3] = "#9FE8FF",
}
table.freeze(lakeColors)

local klingPool = {
	shock = 8,
	spark = 1,
	circle = 2,
	column = 3,
	eye = 2,
	disc = 1,
	sheet = 1,
	line = 12,
	goo = 6,
}
table.freeze(klingPool)

local kling = {
	cullStuds = 120,
	otherScale = 0.5,
	ringLifeMin = 0.35,
	ringLifeMax = 0.5,
	ringScaleStart = 1,
	ringScaleEnd = 6,
	ringThinEnd = 4.2,
	ringFadeStart = 0.5,
	ringColor = "#FFC64D",
	ringThinColor = "#FFE7A3",
	sparksFull = 8,
	sparksLow = 4,
	perfectRings = 2,
	flareSec = 0.15,
	spinDegMin = 90,
	spinDegMax = 180,
	fadeAfterRiseSec = 0.4,
	pulseAmp = 0.08,
	circlePartsFull = 2,
	circlePartsLow = 1,
	circleLights = 1,
	lakes = lakeColors,
	blood = gore.highlight,
	segmentsFull = 3,
	segmentsLow = 1,
	columnFull = 30,
	columnLow = 15,
	tiltDegMin = 6,
	tiltDegMax = 10,
	tiltSec = 0.4,
	eyeOpenSec = 0.3,
	eyeColor = gore.secondary,
	eyeParts = 2,
	discParts = 1,
	flashMinMs = 60,
	flashMaxMs = 90,
	flashColor = "#D8FFF8",
	lineMinMs = 180,
	lineMaxMs = 250,
	lineOpacity = 0.5,
	lineCount = 12,
	gooLifeMax = 1.2,
	gooFull = 24,
	gooLow = 12,
	gooGravity = -32,
	gooDropGravity = -18,
	mildGravity = 6,
	gooNeon = 0.45,
	mildNeon = 0.2,
	gooCore = gore.core,
	gooHighlight = gore.highlight,
	pool = klingPool,
}
table.freeze(kling)

local Vfx = {
	liveCap = 150,
	lowCap = 72,
	ringCap = 12,
	lowRings = 6,
	reservedRings = 2,
	emitterCap = 24,
	lightCap = 1,
	tweenCap = 8,
	lowQualityMax = 5,
	flashCap = 0.28,
	flashMs = 150,
	flashGapSec = 0.5,
	flashPulses = 1,
	hitPauseMs = 60,
	hugeFrame = 1.6,
	shinySparks = 6,
	remoteDrops = 3,
	remoteColumnW = 0.35,
	remoteColumnH = 3,
	remoteColumnMs = 500,
	remoteAmp = 0.05,
	remoteMs = 110,
	remoteHz = 8,
	lightBrightness = 0.35,
	lightRange = 6,
	lightFadeMs = 140,
	swirlMs = 380,
	riseOvershoot = 0.08,
	rippleMs = 460,
	perfectDelayMs = 35,
	perfectEndMs = 300,
	chainFrom = 5,
	chainStep = 0.10,
	chainMax = 1.6,
	slowChain = 2,
	bouncePop = 0.12,
	chainPulse = 0.08,
	popMs = 140,
	chainMs = 160,
	breakMs = 90,
	pitchCap = 24,
	plinkSteps = 4,
	priority = {
		remote = 1,
		addon = 2,
		reward = 3,
		bounce = 4,
		reveal = 5,
	},
	bursts = bursts,
	rows = rows,
	cues = cues,
	trails = trails,
	mutationHex = mutationHex,
	zoneHex = zoneHex,
	gold = "#F2B33D",
	water = "#E9F8FF",
	waterEdge = "#7FE3FF",
	white = "#FFFFFF",
	gore = gore,
	kling = kling,
}

-- SavedQualityLevel only. Automatic (0) is full. Levels 1–5 are the low tier.
function Vfx.qualityTier(qualityLevel: number): TierName
	if qualityLevel ~= qualityLevel then
		return "low"
	end
	if qualityLevel >= 1 and qualityLevel <= Vfx.lowQualityMax then
		return "low"
	end
	return "full"
end

function Vfx.budget(tier: string): Budget
	if tier == "low" then
		return {
			particles = Vfx.lowCap,
			rings = Vfx.lowRings,
			lights = 0,
			emitters = Vfx.emitterCap,
		}
	end
	return {
		particles = Vfx.liveCap,
		rings = Vfx.ringCap,
		lights = Vfx.lightCap,
		emitters = Vfx.emitterCap,
	}
end

function Vfx.ringPlan(tier: string): RingPlan
	local plan = Vfx.budget(tier)
	local reserved = math.min(Vfx.reservedRings, plan.rings)
	return {
		total = plan.rings,
		reserved = reserved,
		bounce = plan.rings - reserved,
	}
end

local function finite(n: number, fallback: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function liveCount(slots: { Slot }): number
	local total = 0
	for _, slot in slots do
		total += slot.count
	end
	return total
end

-- Room left in the world cap after gore bursts and summon water are counted.
function Vfx.sharedCap(cap: number, goreAlive: number, waterAlive: number): number
	local limit = math.floor(finite(cap, 0))
	if limit < 0 then
		limit = 0
	end
	local goreCount = math.floor(finite(goreAlive, 0))
	local water = math.floor(finite(waterAlive, 0))
	if goreCount < 0 then
		goreCount = 0
	end
	if water < 0 then
		water = 0
	end
	local room = limit - goreCount - water
	if room < 0 then
		return 0
	end
	return room
end

-- Copies live slots, evicts strictly lower priority, then grants what fits.
function Vfx.allocate(
	slots: { Slot },
	nowMs: number,
	want: number,
	priority: number,
	cap: number,
	id: number,
	untilMs: number
): Alloc
	local now = finite(nowMs, 0)
	local request = math.floor(finite(want, 0))
	if request < 0 then
		request = 0
	end
	local limit = math.floor(finite(cap, 0))
	if limit < 0 then
		limit = 0
	end
	local rank = finite(priority, 0)
	local kept: { Slot } = {}
	for _, slot in slots do
		local count = finite(slot.count, 0)
		local untilAt = finite(slot.untilMs, 0)
		if count > 0 and untilAt > now then
			table.insert(kept, {
				id = slot.id,
				count = count,
				priority = finite(slot.priority, 0),
				untilMs = untilAt,
			})
		end
	end
	local evicted: { number } = {}
	while liveCount(kept) + request > limit do
		local victimIndex: number? = nil
		local victimPriority = math.huge
		local victimId = math.huge
		for index, slot in kept do
			local worse = slot.priority < victimPriority
			local tie = slot.priority == victimPriority and slot.id < victimId
			if slot.priority < rank and (worse or tie) then
				victimIndex = index
				victimPriority = slot.priority
				victimId = slot.id
			end
		end
		if victimIndex == nil then
			break
		end
		local overflow = liveCount(kept) + request - limit
		local victim = kept[victimIndex]
		table.insert(evicted, victim.id)
		if victim.count <= overflow then
			table.remove(kept, victimIndex)
		else
			victim.count -= overflow
			break
		end
	end
	local room = limit - liveCount(kept)
	if room < 0 then
		room = 0
	end
	local granted = math.min(request, room)
	if granted > 0 then
		table.insert(kept, {
			id = id,
			count = granted,
			priority = rank,
			untilMs = finite(untilMs, now),
		})
	end
	return {
		slots = kept,
		granted = granted,
		evicted = evicted,
		live = liveCount(kept),
	}
end

function Vfx.reveal(tier: string): RevealRow?
	return byTier[tier]
end

function Vfx.addonMs(tier: string): number
	local row = byTier[tier]
	if row == nil then
		return 0
	end
	local span = row.cardMs - row.riseMs
	if span <= 0 then
		return row.riseMs
	end
	return row.riseMs + math.floor((2 / 3) * span + 0.5)
end

function Vfx.endMs(tier: string, firstCatch: boolean): number
	local row = byTier[tier]
	if row == nil then
		return 0
	end
	if firstCatch and row.firstEndMs ~= nil then
		return row.firstEndMs
	end
	return row.endMs
end

function Vfx.beats(tier: string, firstCatch: boolean): { Beat }
	local row = byTier[tier]
	if row == nil then
		return {}
	end
	return {
		{ name = "splash", atMs = 0 },
		{ name = "swirl", atMs = Vfx.swirlMs },
		{ name = "rise", atMs = row.riseMs },
		{ name = "addon", atMs = Vfx.addonMs(tier) },
		{ name = "card", atMs = row.cardMs },
		{ name = "actions", atMs = row.actionsMs },
		{ name = "end", atMs = Vfx.endMs(tier, firstCatch) },
	}
end

function Vfx.scaledCount(count: number, low: boolean): number
	local n = math.floor(finite(count, 0))
	if n <= 0 then
		return 0
	end
	if not low then
		return n
	end
	return math.max(1, math.floor(n / 2))
end

function Vfx.revealCounts(tier: string, shiny: boolean, low: boolean): (number, number, number)
	local row = byTier[tier]
	if row == nil then
		return 0, 0, 0
	end
	local mist = math.min(Vfx.scaledCount(row.mist, low), bursts.mist.cap)
	local flecks = math.min(Vfx.scaledCount(row.flecks, low), bursts.flecks.cap)
	local sparks = 0
	if shiny then
		sparks = math.min(Vfx.scaledCount(Vfx.shinySparks, low), Vfx.shinySparks)
	end
	return mist, flecks, sparks
end

function Vfx.spec(name: string): Burst?
	return bursts[name]
end

function Vfx.cue(name: string): Cue?
	return cues[name]
end

-- 0–1 easing used by the splash, chain, and push curves.
function Vfx.ease(name: string, u: number): number
	local t = math.clamp(finite(u, 0), 0, 1)
	if name == "quadOut" then
		return 1 - (1 - t) * (1 - t)
	end
	if name == "cubicOut" then
		local inv = 1 - t
		return 1 - inv * inv * inv
	end
	if name == "sineOut" then
		return math.sin(t * math.pi / 2)
	end
	if name == "sineInOut" then
		return -(math.cos(math.pi * t) - 1) / 2
	end
	return t
end

function Vfx.bounceMul(index: number): number
	local n = finite(index, 1)
	if n < 1 then
		n = 1
	end
	local steps = math.min(math.floor(n) - 1, Vfx.pitchCap)
	if steps < 0 then
		steps = 0
	end
	return 1 + 0.02 * steps
end

-- Contact ring diameters in studs, then life in ms. Perfect uses the wider ring.
function Vfx.splashSpan(index: number, perfect: boolean): (number, number, number)
	local mul = Vfx.bounceMul(index)
	if perfect then
		return 0.9 * mul, 5 * mul, 330
	end
	return 0.7 * mul, 4 * mul, 260
end

function Vfx.diameter(startD: number, endD: number, ageMs: number, lifeMs: number, easeName: string): number
	if lifeMs <= 0 then
		return endD
	end
	local u = math.clamp(finite(ageMs, 0) / lifeMs, 0, 1)
	return startD + (endD - startD) * Vfx.ease(easeName, u)
end

function Vfx.rippleDiameter(ageMs: number): number
	return Vfx.diameter(2, 7, ageMs, Vfx.rippleMs, "sineOut")
end

function Vfx.swirlDiameter(ageMs: number): number
	return Vfx.diameter(2, 6, ageMs, Vfx.swirlMs, "quadOut")
end

-- Delay, life, start, end. Life is 0 when Reduced Flashes suppresses the white ring.
function Vfx.perfectRing(reducedFlashes: boolean): (number, number, number, number)
	if reducedFlashes then
		return 0, 0, 0, 0
	end
	local life = Vfx.perfectEndMs - Vfx.perfectDelayMs
	return Vfx.perfectDelayMs, life, 0.6, 6
end

function Vfx.droplets(index: number, low: boolean): number
	local raw = math.floor(bursts.droplets.count * Vfx.bounceMul(index) + 0.5)
	if raw < bursts.droplets.count then
		raw = bursts.droplets.count
	end
	if raw > 8 then
		raw = 8
	end
	return math.min(Vfx.scaledCount(raw, low), bursts.droplets.cap)
end

function Vfx.sparkles(perfect: boolean, reducedFlashes: boolean, low: boolean): number
	if not perfect or reducedFlashes then
		return 0
	end
	return math.min(Vfx.scaledCount(bursts.sparkle.count, low), bursts.sparkle.cap)
end

function Vfx.shoreCount(low: boolean): number
	return math.min(Vfx.scaledCount(bursts.shore.count, low), bursts.shore.cap)
end

function Vfx.zone(frac: number): string
	local value = finite(frac, 0)
	if value >= cuts.shore then
		return "Shore"
	end
	if value >= cuts.far then
		return "Far"
	end
	if value >= cuts.mid then
		return "Mid"
	end
	return "Near"
end

function Vfx.zoneColor(zone: string): string
	local hex = zoneHex[zone]
	if hex == nil then
		return zoneHex.Near
	end
	return hex
end

function Vfx.trail(stoneId: number): Trail
	local entry = trails[stoneId]
	if entry == nil then
		return trails[1]
	end
	return entry
end

function Vfx.mutationColor(mutationId: number): string?
	return mutationHex[mutationId]
end

function Vfx.semitoneRate(steps: number): number
	local n = finite(steps, 0)
	return 2 ^ (n / 12)
end

function Vfx.bounceSteps(index: number): number
	local n = finite(index, 1)
	if n < 1 then
		n = 1
	end
	local steps = math.floor(n) - 1
	if steps < 0 then
		steps = 0
	end
	return math.min(steps, Vfx.pitchCap)
end

function Vfx.bounceRate(index: number): number
	return Vfx.semitoneRate(Vfx.bounceSteps(index))
end

function Vfx.plinkRate(index: number): number
	return Vfx.semitoneRate(Vfx.bounceSteps(index) + Vfx.plinkSteps)
end

function Vfx.duckGain(): number
	return 10 ^ (-3 / 20)
end

local function pulse(ageMs: number, durationMs: number): number
	if durationMs <= 0 then
		return 0
	end
	local age = finite(ageMs, 0)
	if age <= 0 or age >= durationMs then
		return 0
	end
	local u = age / durationMs
	if u < 0.5 then
		return u / 0.5
	end
	return (1 - u) / 0.5
end

function Vfx.chainScale(chain: number, slow: boolean): number
	local n = math.floor(finite(chain, 0))
	if slow and n > 0 then
		return Vfx.slowChain
	end
	if n < Vfx.chainFrom then
		return 1
	end
	local scale = 1 + Vfx.chainStep * (n - (Vfx.chainFrom - 1))
	if scale > Vfx.chainMax then
		return Vfx.chainMax
	end
	return scale
end

-- Resting chain scale, the per-bounce 1.12 pop, and the chain ≥ 5 pulse.
function Vfx.chainShown(chain: number, ageMs: number, slow: boolean): number
	local n = math.floor(finite(chain, 0))
	if n <= 0 then
		return 1
	end
	if slow then
		return Vfx.slowChain
	end
	local age = finite(ageMs, 0)
	if age < 0 then
		age = 0
	end
	if n >= Vfx.chainFrom then
		local rest = Vfx.chainScale(n, false)
		local grown = 1 + (rest - 1) * Vfx.ease("quadOut", math.clamp(age / Vfx.chainMs, 0, 1))
		return grown * (1 + Vfx.chainPulse * pulse(age, Vfx.chainMs))
	end
	return 1 + Vfx.bouncePop * pulse(age, Vfx.popMs)
end

function Vfx.breakScale(fromScale: number, ageMs: number): number
	local from = finite(fromScale, 1)
	local u = math.clamp(finite(ageMs, 0) / Vfx.breakMs, 0, 1)
	return from + (1 - from) * Vfx.ease("quadOut", u)
end

-- XZ scale, then Y. Peaks at 45 ms and is back to 1 at 95 ms.
function Vfx.bounceSquash(ageMs: number): (number, number)
	local age = finite(ageMs, 0)
	if age <= 0 or age >= 95 then
		return 1, 1
	end
	if age < 45 then
		local u = Vfx.ease("quadOut", age / 45)
		return 1 + 0.08 * u, 1 - 0.16 * u
	end
	local u = Vfx.ease("quadOut", (age - 45) / 50)
	return 1.08 + (1 - 1.08) * u, 0.84 + (1 - 0.84) * u
end

function Vfx.plunkSquash(ageMs: number): number
	local age = finite(ageMs, 0)
	if age <= 0 then
		return 0.72
	end
	if age >= 120 then
		return 1
	end
	return 0.72 + 0.28 * Vfx.ease("quadOut", age / 120)
end

function Vfx.pushDistance(studs: number, ageMs: number, durationMs: number): number
	local distance = finite(studs, 0)
	local duration = finite(durationMs, 0)
	if distance <= 0 or duration <= 0 then
		return 0
	end
	local u = math.clamp(finite(ageMs, 0) / duration, 0, 1)
	return distance * Vfx.ease("sineInOut", u)
end

-- Dolly from the rise, Sine InOut across pushMs, back to 0 at actionsMs. Reduced motion stays put.
function Vfx.cameraPush(
	studs: number,
	ageMs: number,
	riseMs: number,
	pushMs: number,
	actionsMs: number,
	reduced: boolean
): number
	if reduced then
		return 0
	end
	local distance = finite(studs, 0)
	local rise = finite(riseMs, 0)
	local push = finite(pushMs, 0)
	local actions = finite(actionsMs, 0)
	local age = finite(ageMs, 0)
	if distance <= 0 or push <= 0 or age <= rise or age >= actions then
		return 0
	end
	local peakAt = rise + push
	if peakAt > actions then
		peakAt = actions
	end
	if age <= peakAt then
		local span = peakAt - rise
		if span <= 0 then
			return distance
		end
		return distance * Vfx.ease("sineInOut", (age - rise) / span)
	end
	local span = actions - peakAt
	if span <= 0 then
		return 0
	end
	return distance * (1 - Vfx.ease("sineInOut", (age - peakAt) / span))
end

-- True only when power locked before any completed throw. A later delta of 1 is not the first catch.
function Vfx.isFirstCatch(throwsAtLock: number): boolean
	return throwsAtLock == 0
end

-- Delayed emitter release no-ops once SkipIntro bumps the token.
function Vfx.sameToken(current: number, seen: number): boolean
	return current == seen
end

-- Hosts whose slot was evicted are idle. The caller clears the emitter before the new burst.
function Vfx.evictHosts(hosts: { HostMark }, evicted: { number }): { HostMark }
	local drop: { [number]: boolean } = {}
	for _, id in evicted do
		drop[id] = true
	end
	local out: { HostMark } = {}
	for _, host in hosts do
		if drop[host.id] == true then
			table.insert(out, { id = host.id, busy = false })
		else
			table.insert(out, { id = host.id, busy = host.busy })
		end
	end
	return out
end

-- Swirl yaw, at most a quarter turn, Quad Out across swirlMs.
function Vfx.swirlYaw(ageMs: number): number
	local life = Vfx.swirlMs
	if life <= 0 then
		return 0
	end
	local u = math.clamp(finite(ageMs, 0) / life, 0, 1)
	return (math.pi / 2) * Vfx.ease("quadOut", u)
end

local function riseIdle(y: number, settled: boolean): RiseSample
	return {
		y = y,
		shown = false,
		settled = settled,
		cleanup = settled,
		handoff = settled,
		hz = 0,
		pivots = 0,
		particles = 0,
	}
end

-- 80% Quad Out to the peak, then 20% Sine InOut back to `height`. Overshoot stays ≤ 0.08 studs.
local function riseOffset(height: number, extra: number, u: number): number
	local t = math.clamp(finite(u, 0), 0, 1)
	local peak = height + extra
	if t <= 0.8 then
		return peak * Vfx.ease("quadOut", t / 0.8)
	end
	local settle = Vfx.ease("sineInOut", (t - 0.8) / 0.2)
	return peak + (height - peak) * settle
end

-- Hidden until riseMs, settled by cardMs, then the card takes the creature. Skip snaps to the settled height and clears it.
-- Reduced Flashes halves the travel and the overshoot. The hero clock is 60 Hz and still counts against the pivot cap.
function Vfx.riseSample(
	tier: string,
	ageMs: number,
	huge: boolean,
	reduced: boolean,
	skip: boolean,
	distance: number?,
	low: boolean?
): RiseSample
	local row = byTier[tier]
	if row == nil then
		return riseIdle(0, skip)
	end
	local full = Motion.riseFraction(tier, false) * Motion.length(tier, huge)
	local height = finite(full, 0)
	if height < 0 then
		height = 0
	end
	if reduced then
		height *= 0.5
	end
	local extra = if reduced then Vfx.riseOvershoot * 0.5 else Vfx.riseOvershoot
	if height <= 0 or extra < 0 then
		extra = 0
	elseif extra > Vfx.riseOvershoot then
		extra = Vfx.riseOvershoot
	end
	if skip then
		return riseIdle(height, true)
	end
	local age = finite(ageMs, 0)
	local span = row.cardMs - row.riseMs
	if age >= row.cardMs or (span <= 0 and age >= row.riseMs) then
		return riseIdle(height, true)
	end
	if age < row.riseMs then
		return riseIdle(0, false)
	end
	local dist = distance
	if dist == nil then
		dist = 0
	end
	local y = riseOffset(height, extra, (age - row.riseMs) / span)
	local hz = Motion.hz(dist, low == true, true)
	local pivots = if hz > 0 then 1 else 0
	if pivots > Motion.pivotCap then
		pivots = Motion.pivotCap
	end
	local shown = pivots > 0
	if not shown then
		hz = 0
	end
	return {
		y = y,
		shown = shown,
		settled = false,
		cleanup = false,
		handoff = false,
		hz = hz,
		pivots = pivots,
		particles = 0,
	}
end

function Vfx.columnHeight(tier: string, ageFromRiseMs: number): number
	local row = byTier[tier]
	if row == nil then
		return 0
	end
	local span = row.cardMs - row.riseMs
	if span <= 0 then
		return row.columnH
	end
	local u = math.clamp(finite(ageFromRiseMs, 0) / span, 0, 1)
	return row.columnH * Vfx.ease("cubicOut", u)
end

-- Side-only offset in studs. Decay is (1 − t)². Amplitude is CameraPlan.shakeStuds.
function Vfx.shakeOffset(amp: number, elapsedSec: number, durationSec: number, hz: number): number
	local amplitude = finite(amp, 0)
	local duration = finite(durationSec, 0)
	local elapsed = finite(elapsedSec, -1)
	if amplitude <= 0 or duration <= 0 or elapsed < 0 or elapsed >= duration then
		return 0
	end
	local t = elapsed / duration
	local decay = (1 - t) * (1 - t)
	local frequency = finite(hz, 8)
	if frequency <= 0 then
		frequency = 8
	end
	return math.sin(elapsed * frequency * math.pi * 2) * amplitude * decay
end

function Vfx.remoteStuds(slider: number): number
	local value = finite(slider, 0)
	if value <= 0 then
		return 0
	end
	return Vfx.remoteAmp * (math.clamp(value, 0, 100) / 100)
end

function Vfx.flashOpacity(tier: string, reducedFlashes: boolean, reducedMotion: boolean): number
	if reducedFlashes or reducedMotion then
		return 0
	end
	local row = byTier[tier]
	if row == nil then
		return 0
	end
	return math.clamp(row.flash, 0.055, math.min(Vfx.flashCap, 0.16))
end

function Vfx.allowShake(slider: number, reducedMotion: boolean): boolean
	return finite(slider, 0) > 0 and not reducedMotion
end

function Vfx.hsvHex(h: number, s: number, v: number): string
	local hue = finite(h, 0) % 1
	if hue < 0 then
		hue += 1
	end
	local sat = math.clamp(finite(s, 0), 0, 1)
	local val = math.clamp(finite(v, 0), 0, 1)
	local sector = math.floor(hue * 6) % 6
	local frac = hue * 6 - math.floor(hue * 6)
	local p = val * (1 - sat)
	local q = val * (1 - frac * sat)
	local t = val * (1 - (1 - frac) * sat)
	local r, g, b = val, t, p
	if sector == 1 then
		r, g, b = q, val, p
	elseif sector == 2 then
		r, g, b = p, val, t
	elseif sector == 3 then
		r, g, b = p, q, val
	elseif sector == 4 then
		r, g, b = t, p, val
	elseif sector == 5 then
		r, g, b = val, p, q
	end
	local function byte(channel: number): string
		local n = math.clamp(math.floor(channel * 255 + 0.5), 0, 255)
		return string.format("%02X", n)
	end
	return `#{byte(r)}{byte(g)}{byte(b)}`
end

-- Four-second hue loop on one band. Callers hold a static colour when flashes are reduced.
function Vfx.rainbowHex(seconds: number): string
	return Vfx.hsvHex(finite(seconds, 0) / 4, 0.85, 1)
end

table.freeze(Vfx.priority)
table.freeze(Vfx)
return Vfx
