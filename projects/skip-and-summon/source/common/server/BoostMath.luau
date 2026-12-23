--!strict

-- Earned and paid timers, Golden Tide points, and Server Luck activation (GDD §5.6, §7.6).
-- Paid timers run only while that player may receive paid luck. Golden Tide still applies when they may not.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

export type Tide = {
	points: number,
	endsAt: number,
}

local BoostMath = {}

local function poolOf(data: Profile, pool: string): { [string]: number }?
	if pool == "Earned" then
		return data.Boosts.Earned
	end
	if pool == "Paid" then
		return data.Boosts.Paid
	end
	return nil
end

local function countField(pool: string, itemId: string): string?
	if itemId == "LuckyBait" then
		if pool ~= "Earned" then
			return nil
		end
		return "LuckyBait"
	end
	if itemId == "LuckPotion" then
		return if pool == "Paid" then "LuckPotionPaid" else "LuckPotionEarned"
	end
	if itemId == "SuperLuck" then
		return if pool == "Paid" then "SuperLuckPaid" else "SuperLuckEarned"
	end
	return nil
end

local function duration(itemId: string): number?
	if itemId == "LuckyBait" then
		return Boosts.luckyBait.durationSec
	end
	if itemId == "LuckPotion" then
		return Boosts.luckPotion.durationSec
	end
	if itemId == "SuperLuck" then
		return Boosts.superLuck.durationSec
	end
	return nil
end

-- Spends one item and refreshes that timer. Paid pool is refused when `canPaid` is not true.
function BoostMath.use(data: Profile, itemId: string, pool: string, canPaid: boolean): boolean
	if pool == "Paid" and canPaid ~= true then
		return false
	end
	local field = countField(pool, itemId)
	local seconds = duration(itemId)
	local timers = poolOf(data, pool)
	if field == nil or seconds == nil or timers == nil then
		return false
	end
	local have = if field == "LuckyBait"
		then data.Items.LuckyBait
		elseif field == "LuckPotionEarned" then data.Items.LuckPotionEarned
		elseif field == "LuckPotionPaid" then data.Items.LuckPotionPaid
		elseif field == "SuperLuckEarned" then data.Items.SuperLuckEarned
		else data.Items.SuperLuckPaid
	if have < 1 then
		return false
	end
	local left = have - 1
	if field == "LuckyBait" then
		data.Items.LuckyBait = left
	elseif field == "LuckPotionEarned" then
		data.Items.LuckPotionEarned = left
	elseif field == "LuckPotionPaid" then
		data.Items.LuckPotionPaid = left
	elseif field == "SuperLuckEarned" then
		data.Items.SuperLuckEarned = left
	else
		data.Items.SuperLuckPaid = left
	end
	local timerKey = if itemId == "LuckyBait"
		then "LuckyBait"
		elseif itemId == "LuckPotion" then "LuckPotion"
		else "SuperLuck"
	timers[timerKey] = seconds
	EconomyService.record("spend", field, 1, left, "Use", "Use")
	return true
end

local function tickOne(pool: { [string]: number }, elapsed: number)
	local super = pool.SuperLuck or 0
	local potion = pool.LuckPotion or 0
	local bait = pool.LuckyBait or 0
	if super > 0 then
		local left = super - elapsed
		pool.SuperLuck = if left > 0 then left else 0
	elseif potion > 0 then
		local left = potion - elapsed
		pool.LuckPotion = if left > 0 then left else 0
	end
	if bait > 0 then
		local left = bait - elapsed
		pool.LuckyBait = if left > 0 then left else 0
	end
end

-- Online tick. The lower potion in a pool pauses. The whole paid pool pauses while the player is ineligible.
function BoostMath.tick(data: Profile, elapsed: number, canPaid: boolean)
	if elapsed ~= elapsed or elapsed <= 0 or elapsed == math.huge then
		return
	end
	tickOne(data.Boosts.Earned, elapsed)
	if canPaid == true then
		tickOne(data.Boosts.Paid, elapsed)
	end
end

-- Adds one throw, or two when a friend is in the server. Hitting 300 starts ×2 and clears the meter.
function BoostMath.addPoint(tide: Tide, now: number, friendHere: boolean): Tide
	local add = if friendHere then Boosts.goldenTide.friendPoints else 1
	local points = tide.points + add
	if points >= Boosts.goldenTide.points then
		return {
			points = 0,
			endsAt = now + Boosts.goldenTide.durationSec,
		}
	end
	local endsAt = if tide.endsAt > now then tide.endsAt else 0
	return {
		points = points,
		endsAt = endsAt,
	}
end

function BoostMath.tideActive(tide: Tide, now: number): boolean
	return tide.endsAt > now
end

-- World payload end time. Nil when `tideActive` is false, so both compare the same `endsAt`.
function BoostMath.tideWire(tide: Tide, now: number): (number, number?)
	local ends = if BoostMath.tideActive(tide, now) then tide.endsAt else nil
	return tide.points, ends
end

-- Seconds since the last boost tick. Nil skips the mutate (first sample or a 0 s gap).
function BoostMath.tickDelta(previous: number?, now: number): number?
	if previous == nil or now ~= now or previous ~= previous then
		return nil
	end
	local delta = now - previous
	if delta ~= delta or delta <= 0 or delta == math.huge then
		return nil
	end
	return delta
end

-- Pending records do not apply. A restricted thrower, or a failed lookup, drops Server Luck.
function BoostMath.serverActive(data: Profile, now: number, canPaid: boolean): boolean
	if canPaid ~= true then
		return false
	end
	for _, row in data.ServerLuck do
		if row.state == "Active" and row.endsAt > now then
			return true
		end
	end
	return false
end

-- Latest Active Server Luck end. 0 when paid luck is paused or nothing is running.
function BoostMath.serverEndsAt(data: Profile, now: number, canPaid: boolean): number
	if canPaid ~= true or now ~= now or now < 0 or now == math.huge then
		return 0
	end
	local best = 0
	for _, row in data.ServerLuck do
		local ends = row.endsAt
		if row.state == "Active" and ends == ends and ends > now and ends > best and ends < math.huge then
			best = ends
		end
	end
	return best
end

-- Turns one Pending entitlement into an Active timer when no other row is still inside `endsAt`.
-- A second call does not move `endsAt`. Another Pending purchase stays queued.
function BoostMath.activate(data: Profile, purchaseId: string, now: number): boolean
	if purchaseId == "" or now ~= now or now < 0 or now == math.huge then
		return false
	end
	local row = data.ServerLuck[purchaseId]
	if row == nil then
		return false
	end
	if row.state == "Active" and row.endsAt > now then
		return true
	end
	if row.state ~= "Pending" then
		return false
	end
	for id, other in data.ServerLuck do
		if id ~= purchaseId and other.state == "Active" and other.endsAt > now then
			return false
		end
	end
	row.state = "Active"
	row.activatedAt = now
	row.endsAt = now + Boosts.serverLuck.durationSec
	return true
end

export type LuckStep = {
	consumed: { string },
	started: string?,
}

-- Active rows whose `endsAt` is no longer inside the window, oldest id first.
function BoostMath.expiredIds(data: Profile, now: number): { string }
	local ids: { string } = {}
	if now ~= now or now < 0 or now == math.huge then
		return ids
	end
	for id, row in data.ServerLuck do
		local ends = row.endsAt
		local running = ends == ends and ends ~= math.huge and ends > now
		if row.state == "Active" and not running then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- True when a tick should drop an expired row or start a queued Pending one.
function BoostMath.needsLuck(data: Profile, now: number): boolean
	if #BoostMath.expiredIds(data, now) > 0 then
		return true
	end
	if BoostMath.serverActive(data, now, true) then
		return false
	end
	for _, row in data.ServerLuck do
		if row.state == "Pending" then
			return true
		end
	end
	return false
end

local function oldestPending(data: Profile, oldestFirst: { string }): string?
	local listed: { [string]: boolean } = {}
	for _, id in oldestFirst do
		listed[id] = true
	end
	local older: { string } = {}
	for id, row in data.ServerLuck do
		if listed[id] ~= true and row.state == "Pending" then
			table.insert(older, id)
		end
	end
	table.sort(older)
	if older[1] ~= nil then
		return older[1]
	end
	for _, id in oldestFirst do
		local row = data.ServerLuck[id]
		if row ~= nil and row.state == "Pending" then
			return id
		end
	end
	return nil
end

-- Drops expired Active rows and starts the oldest Pending id when nothing is still running.
-- `oldestFirst` is grant order (the purchase ring). Ids missing from it are older.
function BoostMath.reconcile(data: Profile, now: number, oldestFirst: { string }?): LuckStep
	if now ~= now or now < 0 or now == math.huge then
		return { consumed = {}, started = nil }
	end
	local order = if oldestFirst ~= nil then oldestFirst else {}
	local consumed: { string } = {}
	for _, id in BoostMath.expiredIds(data, now) do
		data.ServerLuck[id] = nil
		table.insert(consumed, id)
	end
	if BoostMath.serverActive(data, now, true) then
		return { consumed = consumed, started = nil }
	end
	local id = oldestPending(data, order)
	if id == nil or not BoostMath.activate(data, id, now) then
		return { consumed = consumed, started = nil }
	end
	local row = data.ServerLuck[id]
	if row ~= nil and row.state == "Active" and row.activatedAt == now then
		return { consumed = consumed, started = id }
	end
	return { consumed = consumed, started = nil }
end

-- +10% per friend in the server, capped at +30%.
function BoostMath.friendMult(friendCount: number): number
	if friendCount ~= friendCount or friendCount <= 0 or friendCount == math.huge then
		return 1
	end
	local count = math.floor(friendCount)
	local bonus = math.min(Boosts.friend.maxBonus, Boosts.friend.perFriend * count)
	return 1 + bonus
end

-- Group perk from GDD §7.8. Callers pass true only after a real IsInGroup check.
function BoostMath.groupMult(inGroup: boolean): number
	if inGroup then
		return 1 + Boosts.group.bonus
	end
	return 1
end

-- A group id of 0 leaves the perk off. Likes and favorites are not an input.
function BoostMath.groupPerk(groupId: number, inGroup: boolean): number
	if groupId ~= groupId or groupId <= 0 or groupId == math.huge then
		return 1
	end
	return BoostMath.groupMult(inGroup)
end

return BoostMath
