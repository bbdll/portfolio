--!strict

-- Weather, Surging, and Blood Moon windows from the UTC clock (GDD §6.3, §6.4, §8.4).
-- Every server hashes the same slot, so the world matches without a DataStore read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local World = require(ReplicatedStorage.Shared.Config.World)
local Surging = require(ReplicatedStorage.Shared.Util.Surging)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)

local MOD = 2147483647

local WorldClock = {}

local function finite(now: number): number
	if now ~= now or now < 0 or now == math.huge then
		return 0
	end
	return now
end

local function hashSlot(slot: number): number
	local h = slot % MOD
	if h < 0 then
		h += MOD
	end
	local salt = World.weatherSalt
	for index = 1, #salt do
		h = (h * 33 + string.byte(salt, index)) % MOD
	end
	return h
end

-- Weighted pick. Roll is an integer in 0..99. Weights are Clear 40, Rain 20, Wind 20, Fog 15, Sunshower 5.
function WorldClock.weatherFromRoll(roll: number): number
	local acc = 0
	for _, def in World.weathers do
		acc += def.weight
		if roll < acc then
			return def.id
		end
	end
	return World.weathers[1].id
end

-- Weather wire id for this unix time. Stable for the whole 20-minute slot.
function WorldClock.weatherId(now: number): number
	local unix = finite(now)
	local slot = TimeUtil.slot(unix, World.weatherPeriodSec)
	return WorldClock.weatherFromRoll(hashSlot(slot) % 100)
end

-- Unix time when the current weather slot ends.
function WorldClock.weatherEndsAt(now: number): number
	local unix = finite(now)
	local slot = TimeUtil.slot(unix, World.weatherPeriodSec)
	return (slot + 1) * World.weatherPeriodSec
end

-- First creature of this tier in that lake's roster, or nil.
local function tierCreature(lakeId: number, tier: string): number?
	for _, def in Creatures.list do
		if def.lake == lakeId and def.tier == tier then
			return def.id
		end
	end
	return nil
end

-- Surging creature wire id for one lake, or nil when that lake has no roster.
-- A night happening with a surge tier (Ash Storm) overrides the 2-hour pick for its window,
-- so the quote, the throw, and the world wire all read the same id.
function WorldClock.surging(lakeId: number, now: number): number?
	local t = finite(now)
	local tier = NightSchedule.surgeTier(t)
	if tier ~= nil then
		local id = tierCreature(lakeId, tier)
		if id ~= nil then
			return id
		end
	end
	return Surging.creatureId(lakeId, t)
end

-- Unix time when the shown Surging pick ends. While a surge happening (Ash Storm) overrides the
-- pick, the HUD counts down to the end of that happening, not the 2-hour slot underneath it.
function WorldClock.surgingEndsAt(now: number): number
	local t = finite(now)
	local slotEnds = Surging.endsAt(t)
	local slot = NightSchedule.active(t)
	if slot ~= nil and NightSchedule.surgeTier(t) ~= nil then
		return math.min(slot.endsAt, slotEnds)
	end
	return slotEnds
end

-- Three MVP lake ids, in lake order.
function WorldClock.roster(now: number): { number }
	local t = finite(now)
	return {
		WorldClock.surging(1, t) or 0,
		WorldClock.surging(2, t) or 0,
		WorldClock.surging(3, t) or 0,
	}
end

-- Night happening luck multiplier (1 by day). Joins the boost row in BoostService.sourcesFor.
function WorldClock.nightLuck(now: number): number
	return NightSchedule.luckMult(finite(now))
end

-- Night event throw/roll multipliers and Tidebell chance (all 1 and 0 by day).
function WorldClock.nightMods(now: number): NightSchedule.Mods
	return NightSchedule.mods(finite(now))
end

-- Changes whenever the night modifiers can change. Part of the quote fingerprint.
function WorldClock.nightSignature(now: number): string
	return NightSchedule.signature(finite(now))
end

-- Blood Moon phase or a gore-surge night happening: true forms and Ripplejaw use the Blood Moon chances.
function WorldClock.goreSurge(now: number): boolean
	local t = finite(now)
	return WorldClock.bloodMoonPhase(t) or NightSchedule.goreSurge(t)
end

local function bloodMoonOpen(now: number): boolean
	local blood = Events.byId[1]
	if now ~= now or now < blood.startsAt or now == math.huge then
		return false
	end
	local elapsed = now - blood.startsAt
	return elapsed % blood.periodSec < blood.windowSec
end

-- True when the named event's UTC window contains `now`. Admin Golden Tide is not a clock window.
function WorldClock.eventActive(id: number, now: number): boolean
	if id == Events.byId[1].id then
		return bloodMoonOpen(now)
	end
	return false
end

-- Blood Moon luck phase: the first 20 minutes of each even UTC hour inside the weekend.
function WorldClock.bloodMoonPhase(now: number): boolean
	if not bloodMoonOpen(now) then
		return false
	end
	local blood = Events.byId[1]
	if blood.phaseOnEvenUtcHour ~= true then
		return false
	end
	local hour = math.floor(now / 3600)
	if hour % 2 ~= 0 then
		return false
	end
	return (now % 3600) < blood.phaseSec
end

-- Event id passed into luck. 1 only during a Blood Moon phase, otherwise 0.
function WorldClock.luckEventId(now: number): number
	if WorldClock.bloodMoonPhase(now) then
		return Events.byId[1].id
	end
	return 0
end

return WorldClock
