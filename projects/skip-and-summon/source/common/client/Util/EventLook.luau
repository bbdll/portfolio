--!strict

-- Blood Moon and Golden Tide blends. Blood Moon owns sky and water when both run.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Events = require(ReplicatedStorage.Shared.Config.Events)

local Gore = require(ReplicatedStorage.Shared.Config.Gore)

local EventLook = {
	bloodSec = 3,
	tideInSec = 1,
	tideOutSec = 1.5,
	bloodWater = Gore.ichor.core,
	tideWater = "#E8D08C",
	bloodShift = "#794CB9",
	tideShift = "#FFE2AA",
	bloodTint = "#B08EFF",
	bloodBrightness = 1.6,
	bloodSaturation = 0.20,
	tideBloomAdd = 0.08,
	tideBloomCap = 1.05,
	glints = 4,
	glintSpeed = 0.8,
}

local function finite(n: number): number
	if n ~= n or n == math.huge or n < 0 then
		return 0
	end
	return n
end

local function bloodOpen(now: number): boolean
	local blood = Events.byId[1]
	if now ~= now or now < blood.startsAt or now == math.huge then
		return false
	end
	local elapsed = now - blood.startsAt
	return elapsed % blood.periodSec < blood.windowSec
end

-- First 20 minutes of each even UTC hour inside the Blood Moon weekend.
function EventLook.bloodPhase(now: number): boolean
	local unix = finite(now)
	if not bloodOpen(unix) then
		return false
	end
	local blood = Events.byId[1]
	if blood.phaseOnEvenUtcHour ~= true then
		return false
	end
	local hour = math.floor(unix / 3600)
	if hour % 2 ~= 0 then
		return false
	end
	return (unix % 3600) < blood.phaseSec
end

-- Smoothstep. 0 and 1 stay put.
function EventLook.smooth(alpha: number): number
	local t = alpha
	if t ~= t then
		t = 0
	end
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Move `current` toward `target`. In and out use different durations.
function EventLook.approach(current: number, target: number, dt: number, inSec: number, outSec: number): number
	local from = finite(current)
	local goal = math.clamp(finite(target), 0, 1)
	local seconds = if goal > from then inSec else outSec
	if seconds <= 0 then
		return goal
	end
	local step = math.max(dt, 0) / seconds
	if goal > from then
		return math.min(goal, from + step)
	end
	return math.max(goal, from - step)
end

-- Disc and shimmer fade in over the second half of the entry and out across the first half of the exit.
function EventLook.accent(weight: number, entering: boolean): number
	local value = math.clamp(finite(weight), 0, 1)
	if entering then
		return math.clamp((value - 0.5) / 0.5, 0, 1)
	end
	return math.clamp(value / 0.5, 0, 1)
end

-- Hold the tide visuals while Blood Moon is up. Drop the latch only after both are off.
function EventLook.tideLatch(wantTide: boolean, wantBlood: boolean, held: boolean): (boolean, number)
	local latch = held or wantTide
	if not wantBlood and not wantTide then
		latch = false
	end
	local target = if wantTide or (wantBlood and latch) then 1 else 0
	return latch, target
end

-- Blood Moon wins the sky. Tide alone uses the gold preset. Otherwise clear.
function EventLook.skyOwner(blood: number, tide: number): string
	if blood > 0 then
		return "blood"
	end
	if tide > 0 then
		return "tide"
	end
	return "clear"
end

function EventLook.glintCount(low: boolean): number
	if low then
		return 0
	end
	return EventLook.glints
end

-- Drift at most 0.8 studs/s. Frozen flashes hold the rest offset.
function EventLook.glintShift(index: number, timeSec: number, frozen: boolean): (number, number)
	if frozen then
		return 0, 0
	end
	local phase = finite(timeSec) * 2 + index
	-- 0.4·sin(2t) peaks at 0.8 studs/s. One axis keeps the vector on that cap.
	return 0.4 * math.sin(phase), 0
end

table.freeze(EventLook)
return EventLook
