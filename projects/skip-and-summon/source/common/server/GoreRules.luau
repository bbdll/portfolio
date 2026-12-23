--!strict

-- Pure gore decisions. No Roblox services. The server passes its clock and its RNG.

local Gore = require(game:GetService("ReplicatedStorage").Shared.Config.Gore)

export type Point = Gore.Point
export type Box = Gore.Box

export type GoreState = {
	HookSeen: boolean,
	Jawbeads: number,
	LifetimeJawbeads: number,
	JawbeadsDay: number,
	JawbeadsToday: number,
	Grabs: number,
	Fends: number,
	FendRewardsHour: number,
	FendHourStart: number,
}

export type RippleQuery = {
	causeIsSelf: boolean,
	scripted: boolean,
	enabled: boolean,
	ripplejaw: boolean,
	tokenOpen: boolean,
	now: number,
	immuneUntil: number,
	joinedAt: number,
	lastGrabAt: number,
	grabsInWindow: number,
	bloodMoon: boolean,
	autoSkip: boolean,
	onDock: boolean,
	inSafe: boolean,
	inZone: boolean,
}

-- any: Roblox Random and the Lune stand-in both expose NextNumber(min, max).
type UnitRng = any

local GoreRules = {}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- Chance for this reveal. Onboarding throws 1 and 3 and a Blood Moon phase are certain.
function GoreRules.turnChance(tier: string, bloodMoon: boolean, throwIndex: number): number
	if GoreRules.isForcedThrow(throwIndex) then
		return Gore.turn.forced
	end
	if bloodMoon then
		return Gore.turn.bloodMoon
	end
	if tier == "Common" then
		return Gore.turn.common
	end
	if tier == "Uncommon" then
		return Gore.turn.uncommon
	end
	if tier == "Rare" or tier == "Epic" or tier == "Legendary" or tier == "Mythic" or tier == "Secret" then
		return Gore.turn.rareUp
	end
	return 0
end

function GoreRules.isForcedThrow(throwIndex: number): boolean
	for _, index in Gore.turn.forcedThrows do
		if index == throwIndex then
			return true
		end
	end
	return false
end

-- Reveal turns only when the master flag and the turns flag are both on.
function GoreRules.turnsActive(enabled: boolean, turns: boolean): boolean
	return enabled and turns
end

-- Server roll. `enabled` nil reads both gore flags. A missing RNG never turns on a fractional chance.
function GoreRules.rollTurn(
	rng: UnitRng,
	tier: string,
	bloodMoon: boolean,
	throwIndex: number,
	enabled: boolean?
): boolean
	local on = if enabled == nil then GoreRules.turnsActive(Gore.flags.enabled, Gore.flags.turns) else enabled
	if not on then
		return false
	end
	local chance = GoreRules.turnChance(tier, bloodMoon, throwIndex)
	if chance <= 0 then
		return false
	end
	if chance >= 1 then
		return true
	end
	if rng == nil then
		return false
	end
	local unit = rng:NextNumber(0, 1)
	if not finite(unit) then
		return false
	end
	return unit < chance
end

-- Rare and up. The index is the rarity table order (Common = 1).
function GoreRules.canTurn(tierIndex: number): boolean
	return finite(tierIndex) and tierIndex >= Gore.turn.minTierIndex
end

function GoreRules.contains(x: number, y: number, z: number, area: Box): boolean
	return x >= area.minX and x <= area.maxX and y >= area.minY and y <= area.maxY and z >= area.minZ and z <= area.maxZ
end

function GoreRules.inMurkyFallback(point: Point): boolean
	for _, area in Gore.murkyFallback do
		if GoreRules.contains(point.x, point.y, point.z, area) then
			return true
		end
	end
	return false
end

-- True on any lake's dock pad. Radius is measured from the spawn point.
function GoreRules.onDock(point: Point): boolean
	local radius = Gore.safe.dockRadius
	local limit = radius * radius
	for _, origin in Gore.lakePivotX do
		for _, dock in Gore.docks do
			local dx = point.x - (origin + dock.x)
			local dy = point.y - dock.y
			local dz = point.z - dock.z
			if dx * dx + dy * dy + dz * dz <= limit then
				return true
			end
		end
	end
	return false
end

-- Dock pads, skip lanes (every lake), the hub meadow, and every plot yard.
function GoreRules.inSafe(point: Point): boolean
	if GoreRules.onDock(point) then
		return true
	end
	for _, origin in Gore.lakePivotX do
		local localX = point.x - origin
		for _, lane in Gore.safe.skipLanes do
			if GoreRules.contains(localX, point.y, point.z, lane) then
				return true
			end
		end
	end
	for _, area in Gore.safe.hub do
		if GoreRules.contains(point.x, point.y, point.z, area) then
			return true
		end
	end
	for _, area in Gore.safe.plots do
		if GoreRules.contains(point.x, point.y, point.z, area) then
			return true
		end
	end
	return false
end

-- Writes the final splash into `out`. The stone travels +Z from the dock's water edge.
function GoreRules.placeSplash(out: Point, dockX: number, landingStuds: number, pivotX: number)
	out.x = pivotX + dockX
	out.y = 0
	out.z = landingStuds
end

function GoreRules.zoneChance(dt: number, bloodMoon: boolean): number
	if not finite(dt) or dt <= 0 then
		return 0
	end
	local perSec = if bloodMoon then Gore.ripplejaw.zoneChanceBlood else Gore.ripplejaw.zoneChancePerSec
	local chance = perSec * dt
	if chance < 0 then
		return 0
	end
	if chance > 1 then
		return 1
	end
	return chance
end

function GoreRules.splashChance(bloodMoon: boolean): number
	if bloodMoon then
		return Gore.ripplejaw.splashChanceBlood
	end
	return Gore.ripplejaw.splashChance
end

function GoreRules.grabCooldown(bloodMoon: boolean): number
	if bloodMoon then
		return Gore.ripplejaw.cooldownBloodSec
	end
	return Gore.ripplejaw.cooldownSec
end

-- Grabs whose timestamps are still inside the 10 minute window.
function GoreRules.countRecent(times: { number }, now: number, windowSec: number): number
	if not finite(now) or not finite(windowSec) or windowSec <= 0 then
		return 0
	end
	local count = 0
	for _, at in times do
		if finite(at) and now - at < windowSec and now - at >= 0 then
			count += 1
		end
	end
	return count
end

-- Keeps recent stamps and appends `now`. No extra table.
function GoreRules.noteGrab(times: { number }, now: number, windowSec: number)
	local write = 1
	for index = 1, #times do
		local at = times[index]
		if finite(at) and now - at < windowSec and now - at >= 0 then
			times[write] = at
			write += 1
		end
	end
	for index = write, #times do
		times[index] = nil
	end
	times[write] = now
end

-- Nil means a Ripplejaw may start. A cause that is not this player is refused.
function GoreRules.rippleBlock(query: RippleQuery): string?
	if not query.causeIsSelf then
		return "pvp"
	end
	if not query.enabled or not query.ripplejaw then
		return "flag"
	end
	if query.tokenOpen then
		return "token"
	end
	if finite(query.immuneUntil) and query.now < query.immuneUntil then
		return "immune"
	end
	if not query.scripted and query.now < query.joinedAt + Gore.ripplejaw.joinGraceSec then
		return "grace"
	end
	local cooldown = GoreRules.grabCooldown(query.bloodMoon)
	if not query.scripted and query.now < query.lastGrabAt + cooldown then
		return "cooldown"
	end
	if not query.scripted and query.grabsInWindow >= Gore.ripplejaw.grabCap then
		return "cap"
	end
	if query.autoSkip and query.onDock then
		return "autoskip"
	end
	if not query.scripted and query.inSafe then
		return "safe"
	end
	if not query.inZone then
		return "zone"
	end
	return nil
end

-- The scripted dock beat ignores safe ground, grace, and cooldowns. An open throw token still blocks it.
-- A false hook flag refuses the once-per-account dock grab.
function GoreRules.scriptedBlock(enabled: boolean, hook: boolean, tokenOpen: boolean): string?
	if not enabled or not hook then
		return "flag"
	end
	if tokenOpen then
		return "token"
	end
	return nil
end

-- Only the actor's own feet or splash can select a target, and the target is that actor.
-- Safe ground is the thrower's feet. The splash is only the zone test.
function GoreRules.hazardUser(
	actorUserId: number,
	actorPoint: Point,
	_otherUserId: number,
	_otherPoint: Point,
	splash: Point?
): number?
	if GoreRules.inSafe(actorPoint) then
		return nil
	end
	local actorHazard = GoreRules.inMurkyFallback(actorPoint)
	local splashHazard = splash ~= nil and GoreRules.inMurkyFallback(splash)
	if not actorHazard and not splashHazard then
		return nil
	end
	return actorUserId
end

-- Issued token during an open window: abort a normal one, hold a scripted one.
function GoreRules.tokenWindow(phase: string, scripted: boolean): string
	if phase ~= "window" then
		return "none"
	end
	if scripted then
		return "hold"
	end
	return "abort"
end

-- Grab, pay, abort, or hold. A token mid-window never grabs or pays a normal fend.
function GoreRules.windowAction(scripted: boolean, tokenOpen: boolean, hits: number): string
	if tokenOpen then
		return GoreRules.tokenWindow("window", scripted)
	end
	if scripted or hits < Gore.fend.hitsNeeded then
		return "grab"
	end
	return "pay"
end

-- HookSeen is written only after the dock window has actually opened.
function GoreRules.saveHookSeen(windowOpened: boolean): boolean
	return windowOpened
end

-- Idle after a saved fend. A failed mutate keeps the window so the reward can retry.
function GoreRules.phaseAfterFend(saved: boolean): string
	if saved then
		return "idle"
	end
	return "window"
end

-- Ring 1..3, or nil when the tap is outside the window. Each ring owns an equal slice.
function GoreRules.ringAt(windowStart: number, tapAt: number): number?
	if not finite(windowStart) or not finite(tapAt) then
		return nil
	end
	local dt = tapAt - windowStart
	local window = Gore.fend.windowSec
	local rings = Gore.fend.rings
	if dt < 0 or dt >= window or rings < 1 then
		return nil
	end
	local index = math.floor(dt / (window / rings)) + 1
	if index < 1 or index > rings then
		return nil
	end
	return index
end

-- Hits, success (2 distinct rings), and whether the window has closed.
function GoreRules.fendScore(windowStart: number, taps: { number }, now: number): (number, boolean, boolean)
	local seen: { [number]: boolean } = {}
	local hits = 0
	for _, tapAt in taps do
		local ring = GoreRules.ringAt(windowStart, tapAt)
		if ring ~= nil and seen[ring] ~= true then
			seen[ring] = true
			hits += 1
		end
	end
	local closed = finite(now) and finite(windowStart) and now >= windowStart + Gore.fend.windowSec
	return hits, hits >= Gore.fend.hitsNeeded, closed
end

-- Coins for one fend, the hour-window start, and the rewarded count after this fend.
-- A full hour pays 0 and does not increment the count.
function GoreRules.fendCoins(
	incomePerSec: number,
	rewarded: number,
	hourStart: number,
	now: number
): (number, number, number)
	local startAt = hourStart
	local count = rewarded
	if not finite(now) then
		now = 0
	end
	if not finite(startAt) or startAt <= 0 or now - startAt >= Gore.fend.hourSec then
		startAt = now
		count = 0
	end
	if not finite(count) or count < 0 then
		count = 0
	end
	if count >= Gore.fend.perHour then
		return 0, startAt, count
	end
	local raw = incomePerSec * Gore.fend.rewardSec
	if not finite(raw) or raw < 0 then
		raw = 0
	elseif raw > Gore.fend.maxCoins then
		raw = Gore.fend.maxCoins
	end
	local coins = math.floor(raw + 0.5)
	if coins < Gore.fend.minCoins then
		coins = Gore.fend.minCoins
	end
	if coins > Gore.fend.maxCoins then
		coins = Gore.fend.maxCoins
	end
	return coins, startAt, count + 1
end

-- Seconds until the next predation tick. Uniform between everySec ± jitterSec.
function GoreRules.predationDelay(rng: UnitRng): number
	local unit = rng:NextNumber(0, 1)
	if not finite(unit) then
		unit = 0
	end
	local span = Gore.predation.jitterSec * 2
	return Gore.predation.everySec - Gore.predation.jitterSec + unit * span
end

function GoreRules.pickCreature(ids: { number }, rng: UnitRng): number?
	local count = #ids
	if count < 1 then
		return nil
	end
	local unit = rng:NextNumber(0, 1)
	if not finite(unit) then
		unit = 0
	end
	local index = math.floor(unit * count) + 1
	if index > count then
		index = count
	end
	if index < 1 then
		index = 1
	end
	return ids[index]
end

-- Adds Jawbeads when `enabled` is true. Returns the amount actually stored (0 at the daily cap).
function GoreRules.takeJawbeads(gore: GoreState, amount: number, dayId: number, enabled: boolean): number
	if not enabled or not finite(amount) or amount <= 0 or amount % 1 ~= 0 then
		return 0
	end
	if not finite(dayId) or dayId % 1 ~= 0 or dayId < 0 then
		return 0
	end
	if gore.JawbeadsDay ~= dayId then
		gore.JawbeadsDay = dayId
		gore.JawbeadsToday = 0
	end
	local room = Gore.jawbeads.dailyCap - gore.JawbeadsToday
	if room <= 0 then
		return 0
	end
	local grant = amount
	if grant > room then
		grant = room
	end
	gore.Jawbeads += grant
	gore.LifetimeJawbeads += grant
	gore.JawbeadsToday += grant
	return grant
end

-- Veterans who already finished the assisted throws, or the whole funnel, do not replay the dock beat.
function GoreRules.legacyHookSeen(throwsDone: number, step: number): boolean
	if finite(throwsDone) and throwsDone >= Gore.hook.veteranThrows then
		return true
	end
	if finite(step) and step >= Gore.hook.funnelDoneStep then
		return true
	end
	return false
end

return GoreRules
