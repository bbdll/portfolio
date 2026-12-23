--!strict

-- Creature motion families (creature-motion-approved). One sample drives every PivotTo.

export type FamilyName =
	"fish"
	| "amphibian"
	| "turtle"
	| "eel"
	| "ray"
	| "whale"
	| "crab"
	| "jelly"
	| "squid"
	| "seal"
	| "puffer"
	| "narwhal"

local LENGTH: { [string]: number } = {
	Common = 3,
	Uncommon = 3.75,
	Rare = 4.5,
	Epic = 5.75,
	Legendary = 7,
	Mythic = 9,
	Secret = 12,
}

local AMP: { [string]: number } = {
	Common = 1,
	Uncommon = 0.95,
	Rare = 0.90,
	Epic = 0.85,
	Legendary = 0.80,
	Mythic = 0.75,
	Secret = 0.70,
}

local PERIOD: { [string]: number } = {
	Common = 1,
	Uncommon = 1.05,
	Rare = 1.10,
	Epic = 1.15,
	Legendary = 1.20,
	Mythic = 1.25,
	Secret = 1.30,
}

local RISE: { [string]: number } = {
	Common = 0.26,
	Uncommon = 0.24,
	Rare = 0.21,
	Epic = 0.18,
	Legendary = 0.16,
	Mythic = 0.14,
	Secret = 0.12,
}

local FLOURISH_MS: { [string]: number } = {
	Common = 180,
	Uncommon = 200,
	Rare = 240,
	Epic = 280,
	Legendary = 330,
	Mythic = 380,
	Secret = 420,
}

-- bob fraction of L, angle degrees, swim radii, period seconds, yaw cap, flourish degrees, dip fraction.
local FAMILIES: { [string]: { number } } = {
	fish = { 0.03, 7, 0.42, 0.18, 3.4, 14, 9, 0 },
	amphibian = { 0.03, 6, 0.28, 0.16, 4.2, 10, 6, 0 },
	turtle = { 0.02, 4, 0.24, 0.12, 5, 8, 5, 0 },
	eel = { 0.02, 8, 0.40, 0.20, 4.6, 12, 8, 0 },
	ray = { 0.03, 8, 0.40, 0.22, 4.8, 12, 7, 0 },
	whale = { 0.03, 5, 0.26, 0.14, 6, 7, 5, 0 },
	crab = { 0.01, 4, 0.28, 0, 4, 4, 5, 0 },
	jelly = { 0.04, 3, 0.18, 0.12, 4.8, 6, 0, 0.03 },
	squid = { 0.03, 5, 0.25, 0.16, 4.2, 9, 6, 0 },
	seal = { 0.02, 5, 0.30, 0.15, 4, 10, 5, 0 },
	puffer = { 0.03, 4, 0.20, 0.13, 4.5, 7, 0, 0.02 },
	narwhal = { 0.02, 6, 0.32, 0.15, 5, 9, 6, 0 },
}

-- yaw, pitch, or roll for the idle angle.
local AXIS: { [string]: string } = {
	fish = "yaw",
	amphibian = "roll",
	turtle = "roll",
	eel = "yaw",
	ray = "roll",
	whale = "pitch",
	crab = "yaw",
	jelly = "pitch",
	squid = "roll",
	seal = "roll",
	puffer = "pitch",
	narwhal = "pitch",
}

local FAMILY_OF: { [number]: string } = {
	[101] = "fish",
	[104] = "fish",
	[107] = "fish",
	[110] = "fish",
	[201] = "fish",
	[206] = "fish",
	[208] = "fish",
	[301] = "fish",
	[304] = "fish",
	[901] = "fish",
	[902] = "fish",
	[102] = "amphibian",
	[103] = "amphibian",
	[105] = "amphibian",
	[108] = "amphibian",
	[202] = "amphibian",
	[106] = "turtle",
	[306] = "turtle",
	[109] = "eel",
	[204] = "eel",
	[309] = "eel",
	[903] = "eel",
	[203] = "ray",
	[209] = "ray",
	[210] = "whale",
	[308] = "whale",
	[310] = "whale",
	[205] = "crab",
	[207] = "jelly",
	[305] = "squid",
	[303] = "seal",
	[302] = "puffer",
	[307] = "narwhal",
}

-- Signature cycle from D5, milliseconds. Idle bob uses this, scaled by the rarity period.
local CYCLE_MS: { [number]: number } = {
	[101] = 1150,
	[102] = 1500,
	[103] = 1800,
	[104] = 1300,
	[105] = 1650,
	[106] = 2100,
	[107] = 1950,
	[108] = 2300,
	[109] = 2650,
	[110] = 2950,
	[201] = 1350,
	[202] = 1600,
	[203] = 1850,
	[204] = 2000,
	[205] = 1700,
	[206] = 1550,
	[207] = 2200,
	[208] = 2400,
	[209] = 2700,
	[210] = 3200,
	[301] = 1200,
	[302] = 1750,
	[303] = 1800,
	[304] = 1450,
	[305] = 1950,
	[306] = 2150,
	[307] = 2350,
	[308] = 2550,
	[309] = 2750,
	[310] = 3400,
	[901] = 1900,
	[902] = 2100,
	[903] = 2800,
}

local Motion = {
	fullStuds = 80,
	slowStuds = 200,
	nearHz = 30,
	lowHz = 15,
	slowHz = 4,
	pivotCap = 120,
	bobCap = 0.05,
	rollCap = 8,
	speedCap = 0.8,
}

local function finite(n: number, fallback: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function familyRow(id: number): { number }
	local name = FAMILY_OF[id] or "fish"
	return FAMILIES[name] or FAMILIES.fish
end

-- Family name for a roster id. Unknown ids idle as fish.
function Motion.family(id: number): string
	return FAMILY_OF[id] or "fish"
end

-- Torso length in studs. Huge is ×2 and does not change the angle caps.
function Motion.length(tier: string, huge: boolean): number
	local base = LENGTH[tier] or LENGTH.Common
	if huge then
		return base * 2
	end
	return base
end

function Motion.riseFraction(tier: string, reduced: boolean): number
	local value = RISE[tier] or 0
	if reduced then
		return value * 0.5
	end
	return value
end

function Motion.flourishMs(tier: string): number
	return FLOURISH_MS[tier] or FLOURISH_MS.Common
end

-- Mean speed on the swim ellipse. Used to keep the family under the cap.
function Motion.swimSpeed(radiusX: number, radiusZ: number, period: number): number
	local periodSec = finite(period, 0)
	if periodSec <= 0 then
		return 0
	end
	local rx = finite(radiusX, 0)
	local rz = finite(radiusZ, 0)
	local span = 2 * math.pi * math.sqrt((rx * rx + rz * rz) / 2)
	return span / periodSec
end

-- 0 hides the pose. Reveal heroes step every frame. Far tanks are 4 Hz. Low-end nearby is 15 Hz.
function Motion.hz(distance: number, low: boolean, hero: boolean): number
	local dist = finite(distance, Motion.slowStuds)
	if dist >= Motion.slowStuds then
		return 0
	end
	if hero then
		return 60
	end
	if dist >= Motion.fullStuds then
		return Motion.slowHz
	end
	if low then
		return Motion.lowHz
	end
	return Motion.nearHz
end

function Motion.due(last: number, now: number, hz: number): boolean
	if hz <= 0 then
		return false
	end
	if hz >= 59 then
		return true
	end
	if last <= 0 then
		return true
	end
	return now - last >= (1 / hz) - 1e-4
end

-- Round-robin. At most `cap` due indices, continuing next frame at the returned cursor.
function Motion.pick(due: { boolean }, cursor: number, cap: number): ({ number }, number)
	local count = #due
	local chosen: { number } = {}
	if count == 0 or cap <= 0 then
		return chosen, 1
	end
	local index = math.floor(cursor)
	if index < 1 or index > count then
		index = 1
	end
	local start = index
	local scanned = 0
	while scanned < count and #chosen < cap do
		if due[index] == true then
			table.insert(chosen, index)
		end
		index += 1
		scanned += 1
		if index > count then
			index = 1
		end
		if index == start then
			break
		end
	end
	return chosen, index
end

-- Local pose: x, y, z studs and yaw, pitch, roll radians, then scale. `placedAge` < 0 skips the flourish.
function Motion.pose(
	id: number,
	slot: number,
	timeSec: number,
	tier: string,
	huge: boolean,
	reduced: boolean,
	placedAge: number
): (number, number, number, number, number, number, number)
	local row = familyRow(id)
	local name = Motion.family(id)
	local axis = AXIS[name] or "yaw"
	local amp = AMP[tier] or 1
	local periodMul = PERIOD[tier] or 1
	local half = if reduced then 0.5 else 1
	local length = Motion.length(tier, huge)
	local phase = math.max(slot, 1) * 0.73
	local time = finite(timeSec, 0) + phase
	local cycle = (CYCLE_MS[id] or 2000) / 1000 * periodMul
	if cycle <= 0 then
		cycle = 2
	end
	local idle = math.sin(time * math.pi * 2 / cycle)
	local bob = row[1] * length * amp * half * idle
	local bobLimit = Motion.bobCap * length
	bob = math.clamp(bob, -bobLimit, bobLimit)
	local swimPeriod = row[5] * periodMul
	if swimPeriod <= 0 then
		swimPeriod = 1
	end
	local swim = time / swimPeriod * math.pi * 2
	local swimAmp = amp * half
	local x = row[3] * swimAmp * math.cos(swim)
	local z = row[4] * swimAmp * math.sin(swim)
	local bank = math.rad(row[2] * amp * half) * idle
	local yaw = math.rad(row[6] * half) * math.sin(swim)
	-- A short glance breaks up the regular swim cycle without leaving the slot.
	if not reduced then
		local glance = math.max(0, math.sin(time * 0.85 + id)) ^ 8
		yaw += math.rad(14) * glance * math.sin(time * 0.43)
	end
	local pitch = 0
	local roll = 0
	if axis == "yaw" then
		yaw += bank
	elseif axis == "pitch" then
		pitch = bank
	else
		roll = bank
	end
	local rollLimit = math.rad(Motion.rollCap)
	roll = math.clamp(roll, -rollLimit, rollLimit)
	local scale = 1
	local flourishSec = Motion.flourishMs(tier) / 1000
	local age = finite(placedAge, -1)
	if not reduced and age >= 0 and age < flourishSec and flourishSec > 0 then
		local wave = math.sin(math.pi * age / flourishSec)
		local dip = row[8]
		if dip > 0 then
			bob -= dip * length * wave
			bob = math.clamp(bob, -bobLimit, bobLimit)
		else
			local extra = math.rad(row[7]) * wave
			if axis == "pitch" then
				pitch += extra
			elseif axis == "roll" then
				roll = math.clamp(roll + extra, -rollLimit, rollLimit)
			else
				yaw += extra
			end
		end
	end
	if not reduced and (id == 103 or id == 207 or id == 302) then
		local squash = if id == 302 then 0.03 else 0.04
		scale = math.clamp(1 - squash * math.max(idle, 0), 0.94, 1.06)
	end
	return x, bob, z, yaw, pitch, roll, scale
end

-- Lily and reed sway. Radians and a small lift. Reduced motion holds the rest pose.
function Motion.sway(kind: string, index: number, timeSec: number, reduced: boolean): (number, number)
	if reduced then
		return 0, 0
	end
	local wave = math.sin(finite(timeSec, 0) * 1.3 + index)
	if kind == "reed" then
		return math.rad(3) * wave, 0.02 * wave
	end
	return math.rad(2) * wave, 0.03 * wave
end

for _, row in FAMILIES do
	table.freeze(row)
end
table.freeze(FAMILIES)
table.freeze(FAMILY_OF)
table.freeze(CYCLE_MS)
table.freeze(Motion)
return Motion
