--!strict

-- Gore spec v1 (docs/design/gore-v1.md). Every tuned number for the server lives here.
-- Dock pads match PlotLayout.spawn. Lake pivots match the world build.

export type Point = {
	x: number,
	y: number,
	z: number,
}

export type Box = {
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number,
}

local function point(x: number, y: number, z: number): Point
	local value = { x = x, y = y, z = z }
	table.freeze(value)
	return value
end

local function box(minX: number, minY: number, minZ: number, maxX: number, maxY: number, maxZ: number): Box
	local value = {
		minX = minX,
		minY = minY,
		minZ = minZ,
		maxX = maxX,
		maxY = maxY,
		maxZ = maxZ,
	}
	table.freeze(value)
	return value
end

local Plots = require(script.Parent.Plots)

local docks: { Point } = {}
local skipLanes: { Box } = {}
local plots: { Box } = {}
for index = 1, Plots.plots do
	local x, y, z = Plots.spawn(index)
	table.insert(docks, point(x, y, z))
	-- Dock deck is 16 wide, Z -20..0. Water past z = 2 is not the lane.
	table.insert(skipLanes, box(x - 8, -4, -20, x + 8, 12, 2))
	-- Yard and tank. The pad at z = -6 stays outside this box.
	table.insert(plots, box(x - 13, -4, -62, x + 13, 24, -10))
end
table.freeze(docks)
table.freeze(skipLanes)
table.freeze(plots)

-- Plaza, promenade, and the shore lip. Water past z = 10 is not the hub.
local hub = { box(-160, -8, -170, 160, 40, 10) }
table.freeze(hub)

-- Map v3 pond (PondRegions / layout.json): X -160..160, Z 0..700, water at Y = 0.
-- z = 11 is past the hub lip (z = 10), the walled bases (z -64..-20), the dock decks
-- (z -20..0), the skip lanes (z <= 2), and the 14-stud pad around the spawn at z = -6.
-- The near box is open shallows just outside the starting dock.
local murkyFallback = {
	box(-160, -8, 11, 160, 8, 90),
	box(-160, -8, 90, 160, 8, 700),
}
table.freeze(murkyFallback)

-- Every throw starts at the hub dock and flies +Z. Lake id still indexes this list.
local lakePivotX = { 0, 0, 0 }
table.freeze(lakePivotX)

local forcedThrows = { 1, 3 }
table.freeze(forcedThrows)

local turn = {
	common = 0,
	uncommon = 0.25,
	rareUp = 0.6,
	bloodMoon = 1,
	forced = 1,
	forcedThrows = forcedThrows,
	-- Rare is rarity index 3. Common and Uncommon do not turn in the tank.
	minTierIndex = 3,
}
table.freeze(turn)

local ripplejaw = {
	zoneChancePerSec = 0.12,
	zoneChanceBlood = 0.2,
	splashChance = 0.35,
	splashChanceBlood = 0.6,
	cooldownSec = 40,
	cooldownBloodSec = 25,
	grabWindowSec = 10 * 60,
	grabCap = 6,
	immunitySec = 5,
	joinGraceSec = 20,
	telegraphSec = 0.8,
}
table.freeze(ripplejaw)

local fend = {
	windowSec = 1.8,
	rings = 3,
	hitsNeeded = 2,
	rewardSec = 30,
	minCoins = 25,
	maxCoins = 5000,
	perHour = 6,
	hourSec = 60 * 60,
}
table.freeze(fend)

local predation = {
	everySec = 60,
	jitterSec = 15,
}
table.freeze(predation)

local jawbeads = {
	perPredation = 1,
	perFend = 3,
	dailyCap = 120,
}
table.freeze(jawbeads)

local timeline = {
	hitPauseMs = 95,
	slowSec = 0.55,
	slowScale = 0.38,
	stainHoldSec = 4.5,
	stainFadeSec = 1,
	snapMs = 65,
	tossSpeed = 48,
	tossLift = 16,
	liftMs = 300,
	liftStuds = 6,
	tossMs = 300,
	settleMs = 1200,
	respawnMs = 1500,
	ragdollBlendMinMs = 80,
	ragdollBlendMaxMs = 120,
}
table.freeze(timeline)

local hook = {
	afterDismissSec = 2,
	idleSec = 6,
	veteranThrows = 3,
	funnelDoneStep = 13,
}
table.freeze(hook)

local flags = {
	enabled = true,
	-- §4.1: the once-per-account dock grab stays off. Throws 1 and 3 still turn.
	hook = false,
	turns = true,
	ripplejaw = true,
	predationAmbient = true,
	jawbeads = false,
}
table.freeze(flags)

local ichor = {
	core = "#5B2A86",
	highlight = "#B44CFF",
	secondary = "#2FD6C3",
	black = "#000000",
}
table.freeze(ichor)

local safe = {
	dockRadius = 14,
	skipLanes = skipLanes,
	hub = hub,
	plots = plots,
}
table.freeze(safe)

local Gore = {
	pollHz = 4,
	pollSec = 0.25,
	docks = docks,
	lakePivotX = lakePivotX,
	murkyFallback = murkyFallback,
	turn = turn,
	ripplejaw = ripplejaw,
	fend = fend,
	predation = predation,
	jawbeads = jawbeads,
	timeline = timeline,
	hook = hook,
	flags = flags,
	ichor = ichor,
	safe = safe,
}

table.freeze(Gore)
return Gore
