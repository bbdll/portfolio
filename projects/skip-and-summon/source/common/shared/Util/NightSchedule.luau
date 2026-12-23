--!strict

-- Pure night schedule (Config/Night). Same inputs give the same plan on every server and client.
-- Night n runs from n * cycle + daySec to (n + 1) * cycle. Happenings are picked by a salted hash
-- of n: one or two distinct weighted picks, then the finale at the end of the night.

local Mutations = require(script.Parent.Parent.Config.Mutations)
local Night = require(script.Parent.Parent.Config.Night)

export type Slot = {
	id: number,
	announceAt: number,
	startsAt: number,
	endsAt: number,
}

export type Phase = {
	night: boolean,
	index: number,
	nightStart: number,
	nightEnd: number,
	-- 0 by day, 1 in full night, fading over duskSec at both ends.
	blend: number,
	clockTime: number,
}

local MOD = 2147483647

local NightSchedule = {}

local function finite(now: number): number
	if now ~= now or now < 0 or now == math.huge then
		return 0
	end
	return now
end

local function hash(index: number, round: number): number
	local h = (index * 7919 + round * 104729) % MOD
	if h < 0 then
		h += MOD
	end
	local salt = Night.salt
	for i = 1, #salt do
		h = (h * 33 + string.byte(salt, i)) % MOD
	end
	-- Extra avalanche so neighbouring nights differ.
	h = (h * 48271) % MOD
	return h
end

function NightSchedule.indexOf(now: number): number
	return math.floor(finite(now) / Night.cycleSec)
end

function NightSchedule.phase(now: number): Phase
	local t = finite(now)
	local index = math.floor(t / Night.cycleSec)
	local cycleStart = index * Night.cycleSec
	local nightStart = cycleStart + Night.daySec
	local nightEnd = cycleStart + Night.cycleSec
	local into = t - cycleStart
	local blend = 0
	local dusk = Night.duskSec
	if into >= Night.daySec then
		local fromDusk = into - Night.daySec
		local toDawn = Night.cycleSec - into
		blend = math.clamp(math.min(fromDusk, toDawn) / dusk, 0, 1)
	end
	-- Day clock runs 6 -> 18 across the day; night 18 -> 30 (wraps to 6) across the night.
	local clock
	if into < Night.daySec then
		clock = 6 + 12 * (into / Night.daySec)
	else
		clock = 18 + 12 * ((into - Night.daySec) / Night.nightSec)
	end
	clock = clock % 24
	return {
		night = into >= Night.daySec,
		index = index,
		nightStart = nightStart,
		nightEnd = nightEnd,
		blend = blend,
		clockTime = clock,
	}
end

local function weightedPick(roll: number, exclude: number?): number
	local total = 0
	for _, h in Night.happenings do
		if not h.finale and h.weight > 0 and h.id ~= exclude then
			total += h.weight
		end
	end
	local target = roll % total
	local acc = 0
	for _, h in Night.happenings do
		if not h.finale and h.weight > 0 and h.id ~= exclude then
			acc += h.weight
			if target < acc then
				return h.id
			end
		end
	end
	return Night.happenings[1].id
end

-- Happening ids for night n, in order, finale last.
function NightSchedule.picks(index: number): { number }
	local first = weightedPick(hash(index, 1))
	local ids = { first }
	if hash(index, 0) % Night.singleEvery ~= 0 then
		table.insert(ids, weightedPick(hash(index, 2), first))
	end
	table.insert(ids, Night.byKey[Night.finaleKey].id)
	return ids
end

-- Timed slots for night n.
function NightSchedule.plan(index: number): { Slot }
	local nightStart = index * Night.cycleSec + Night.daySec
	local nightEnd = (index + 1) * Night.cycleSec
	local slots: { Slot } = {}
	local cursor = nightStart + Night.firstOffsetSec
	for _, id in NightSchedule.picks(index) do
		local def = Night.byId[id]
		local startsAt
		if def.finale then
			startsAt = nightEnd - def.durationSec - Night.dawnPadSec
		else
			startsAt = cursor
			cursor = startsAt + def.durationSec + Night.gapSec
		end
		table.insert(slots, {
			id = id,
			announceAt = startsAt - Night.announceSec,
			startsAt = startsAt,
			endsAt = startsAt + def.durationSec,
		})
	end
	return slots
end

-- The slot running at now, or nil.
function NightSchedule.active(now: number): Slot?
	local t = finite(now)
	local phase = NightSchedule.phase(t)
	if not phase.night then
		return nil
	end
	for _, slot in NightSchedule.plan(phase.index) do
		if t >= slot.startsAt and t < slot.endsAt then
			return slot
		end
	end
	return nil
end

-- The next slot whose announce window contains now (announced, not started), or nil.
function NightSchedule.announcing(now: number): Slot?
	local t = finite(now)
	local index = NightSchedule.indexOf(t)
	for _, slot in NightSchedule.plan(index) do
		if t >= slot.announceAt and t < slot.startsAt then
			return slot
		end
	end
	return nil
end

-- Next slot that has not started yet (this night or the next), for HUD timers.
function NightSchedule.nextSlot(now: number): Slot
	local t = finite(now)
	local index = NightSchedule.indexOf(t)
	for offset = 0, 1 do
		for _, slot in NightSchedule.plan(index + offset) do
			if slot.startsAt > t then
				return slot
			end
		end
	end
	return NightSchedule.plan(index + 2)[1]
end

-- Luck multiplier from the running happening. 1 by day.
function NightSchedule.luckMult(now: number): number
	local slot = NightSchedule.active(now)
	if slot == nil then
		return 1
	end
	return Night.byId[slot.id].luckMult
end

-- Tier that surges in every lake while a happening runs, or nil.
function NightSchedule.surgeTier(now: number): string?
	local slot = NightSchedule.active(now)
	if slot == nil then
		return nil
	end
	return Night.byId[slot.id].surgeTier
end

-- True while a happening that juices true forms and Ripplejaw runs.
function NightSchedule.goreSurge(now: number): boolean
	local slot = NightSchedule.active(now)
	if slot == nil then
		return false
	end
	return Night.byId[slot.id].goreSurge
end

export type Mods = {
	windMult: number,
	mutationMult: number,
	hugeMult: number,
	shinyMult: number,
	-- Tidebell occupancy per catch (Config/Mutations). 0 by day.
	nightMutationChance: number,
	-- True for the whole night: night-only species join the lake pools.
	night: boolean,
}

local function clampMult(value: number?, hi: number): number
	if type(value) ~= "number" or value ~= value or value < 1 then
		return 1
	end
	return math.min(value, hi)
end

-- Throw and roll multipliers from the running happening (Night Events v1). All 1 by day and between
-- happenings. Tidebell rolls the whole night and the running happening may scale it.
function NightSchedule.mods(now: number): Mods
	local t = finite(now)
	local mods: Mods = {
		windMult = 1,
		mutationMult = 1,
		hugeMult = 1,
		shinyMult = 1,
		nightMutationChance = 0,
		night = false,
	}
	if not NightSchedule.phase(t).night then
		return mods
	end
	mods.night = true
	local slot = NightSchedule.active(t)
	local def = if slot ~= nil then Night.byId[slot.id] else nil
	local tide = 1
	if def ~= nil then
		mods.windMult = clampMult(def.windMult, Night.caps.windMult)
		mods.mutationMult = clampMult(def.mutationMult, Night.caps.rollMult)
		mods.hugeMult = clampMult(def.hugeMult, Night.caps.rollMult)
		mods.shinyMult = clampMult(def.shinyMult, Night.caps.rollMult)
		tide = clampMult(def.nightMutationMult, Night.caps.rollMult)
	end
	mods.nightMutationChance = math.min(Mutations.nightChance * tide, Mutations.nightChanceCap)
	return mods
end

-- "d:0" by day, "n:<happening id>" at night (0 between happenings). Changes whenever mods can change.
function NightSchedule.signature(now: number): string
	local t = finite(now)
	if not NightSchedule.phase(t).night then
		return "d:0"
	end
	local slot = NightSchedule.active(t)
	return "n:" .. tostring(if slot ~= nil then slot.id else 0)
end

return NightSchedule
