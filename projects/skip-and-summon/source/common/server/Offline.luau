--!strict

-- Offline and online coin accrual (GDD §4.3, §14.7). PaidThrough only moves forward.
-- The logout snapshot (Rate, NightLight, DoubleOffline, CoinsPass) prices one away
-- interval. A pass bought while away is written on the next checkpoint, so it
-- prices the following interval. Both claim paths move Pending into Coins once.

local Aquarium = require(game:GetService("ReplicatedStorage").Shared.Config.Aquarium)
local Income = require(game:GetService("ReplicatedStorage").Shared.Util.Income)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

export type ClaimPath = "button" | "auto"

local Offline = {}

local function safeInt(value: unknown): boolean
	if type(value) ~= "number" then
		return false
	end
	return value == value and value ~= math.huge and value ~= -math.huge and value % 1 == 0 and value >= 0
end

local function unix(value: unknown): number?
	if not safeInt(value) then
		return nil
	end
	return value :: number
end

local function nonNegative(value: unknown): number
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return value
end

-- 3h + 45 min per Night Light level, doubled by the Double Offline Cap snapshot.
function Offline.capSec(nightLight: number, doubleOffline: boolean): number
	local level = nightLight
	if level ~= level or level < 0 or level == math.huge then
		level = 0
	end
	level = math.floor(level)
	if level > Aquarium.nightLightMax then
		level = Aquarium.nightLightMax
	end
	local seconds = Aquarium.offlineBaseSec + level * Aquarium.nightLightMinutes * 60
	if doubleOffline then
		seconds *= 2
	end
	return seconds
end

local function split(raw: number): (number, number)
	if raw ~= raw or raw <= 0 or raw == math.huge then
		return 0, 0
	end
	local whole = math.floor(raw + 1e-8)
	if whole < 0 then
		whole = 0
	end
	local rest = raw - whole
	if rest ~= rest or rest < 0 then
		rest = 0
	end
	if rest >= 1 then
		local extra = math.floor(rest)
		whole += extra
		rest -= extra
	end
	return whole, rest
end

-- Credits one away interval into Pending. A backward clock credits 0 and leaves the watermark.
function Offline.credit(data: Profile, now: number): number
	local stamp = unix(now)
	local paidThrough = unix(data.Offline.PaidThrough)
	if stamp == nil or paidThrough == nil or not safeInt(data.Offline.Pending) then
		return 0
	end
	if stamp < paidThrough then
		return 0
	end

	local away = stamp - paidThrough
	local coinsPass = data.Offline.CoinsPass == true
	local rate = nonNegative(data.Offline.Rate) * (if coinsPass then 2 else 1)
	local cap = Offline.capSec(data.Offline.NightLight, data.Offline.DoubleOffline == true)
	local earned = Income.offlineEarned(rate, away, cap)
	local maxPayout = rate * cap * Aquarium.offlineRate
	local room = maxPayout - data.Offline.Pending
	if room < 0 then
		room = 0
	end
	if earned > room + 1e-6 then
		earned = math.floor(room + 1e-6)
	end
	if earned < 0 then
		earned = 0
	end
	local updated = data.Offline.Pending + earned
	if not safeInt(updated) then
		return 0
	end
	data.Offline.Pending = updated
	data.Offline.PaidThrough = stamp
	data.Offline.BalanceAtPaidThrough = data.Coins
	return earned
end

-- Logout snapshot. Does not touch Pending or reprice a window that credit already closed.
function Offline.checkpoint(data: Profile, now: number, rate: number, doubleOffline: boolean, coinsPass: boolean)
	local stamp = unix(now)
	local paidThrough = unix(data.Offline.PaidThrough)
	if stamp == nil or paidThrough == nil then
		return
	end
	if stamp > paidThrough then
		data.Offline.PaidThrough = stamp
	end
	local stored = nonNegative(rate)
	if stored == math.huge then
		stored = 0
	end
	data.Offline.Rate = stored
	data.Offline.NightLight = Offline.capLevel(data.Aquarium.NightLight)
	data.Offline.DoubleOffline = doubleOffline == true
	data.Offline.CoinsPass = coinsPass == true
	data.Offline.BalanceAtPaidThrough = data.Coins
end

-- Night Light level stored on the snapshot, clamped to the upgrade cap.
function Offline.capLevel(level: number): number
	if level ~= level or level < 0 or level == math.huge then
		return 0
	end
	local whole = math.floor(level)
	if whole > Aquarium.nightLightMax then
		return Aquarium.nightLightMax
	end
	return whole
end

-- Online seconds. Temporary boosts stay out of `liveRate` except the 2× Coins pass, which is already inside it.
-- Does not change the logout snapshot fields other than PaidThrough and BalanceAtPaidThrough.
function Offline.accrueOnline(
	data: Profile,
	now: number,
	liveRate: number,
	seconds: number,
	remainder: number
): (boolean, number)
	local stamp = unix(now)
	local paidThrough = unix(data.Offline.PaidThrough)
	if stamp == nil or paidThrough == nil then
		return false, remainder
	end
	if seconds ~= seconds or seconds < 0 or seconds == math.huge then
		return false, remainder
	end
	if stamp < paidThrough then
		return true, remainder
	end
	local raw = nonNegative(remainder) + nonNegative(liveRate) * seconds
	local whole, rest = split(raw)
	if whole > 0 and not EconomyService.creditCoins(data, whole, "Aquarium", "tick") then
		return false, remainder
	end
	if stamp > paidThrough then
		data.Offline.PaidThrough = stamp
	end
	data.Offline.BalanceAtPaidThrough = data.Coins
	return true, rest
end

-- Claim button and the 30s auto-claim. The second call in the same state pays 0.
function Offline.claim(data: Profile, path: ClaimPath): number
	local pending = data.Offline.Pending
	if not safeInt(pending) or pending <= 0 then
		return 0
	end
	local sku = if path == "auto" then "auto" else "button"
	if not EconomyService.creditCoins(data, pending, "Offline", sku) then
		return 0
	end
	data.Offline.Pending = 0
	data.Offline.BalanceAtPaidThrough = data.Coins
	return pending
end

return Offline
