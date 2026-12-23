--!strict

-- Pure night reward rules (Config/Night). NightService owns the instances and the data writes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Night = require(ReplicatedStorage.Shared.Config.Night)

export type Claims = { [string]: { [string]: boolean } }

local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)
local NightRewards = {}

local BAIT_CAP = 999

-- Highest unlocked MVP lake id from a Lakes.Unlocked map, at least 1.
function NightRewards.topLake(unlocked: { [string]: boolean }?): number
	local best = 1
	if unlocked == nil then
		return best
	end
	for key, on in unlocked do
		local id = tonumber(key)
		if on == true and id ~= nil and Lakes.byId[id] ~= nil and id > best and id <= #Lakes.list then
			best = id
		end
	end
	return best
end

-- Coins for one eye chest: the happening's coinsPerIncomeMult times that lake's income multiplier.
function NightRewards.eyeCoins(happeningId: number, lakeId: number): number
	local def = Night.byId[happeningId]
	local lake = Lakes.byId[lakeId]
	if def == nil or lake == nil or def.reward.kind ~= "EyeChest" then
		return 0
	end
	return math.floor((def.reward.coinsPerIncomeMult or 0) * lake.incomeMult)
end

-- Coins for one lit lantern (Lantern Trail): coinsPerIncomeMult times that lake's income multiplier.
function NightRewards.lanternCoins(happeningId: number, lakeId: number): number
	local def = Night.byId[happeningId]
	local lake = Lakes.byId[lakeId]
	if def == nil or lake == nil or def.reward.kind ~= "Lantern" then
		return 0
	end
	return math.floor((def.reward.coinsPerIncomeMult or 0) * lake.incomeMult)
end

-- Records a claim of target in the slot. False when the slot is not running this reward kind,
-- the target was already claimed, or the per-player cap is reached.
function NightRewards.claim(claims: Claims, slotKey: string, happeningId: number, kind: string, target: string): boolean
	local def = Night.byId[happeningId]
	if def == nil or def.reward.kind ~= kind then
		return false
	end
	local row = claims[slotKey]
	if row == nil then
		-- Only one slot is kept per player.
		table.clear(claims)
		row = {}
		claims[slotKey] = row
	end
	if row[target] == true then
		return false
	end
	local count = 0
	for _ in row do
		count += 1
	end
	if count >= (def.reward.claimsPerPlayer or 0) then
		return false
	end
	row[target] = true
	return true
end

-- New Lucky Bait count after a Bell claim.
function NightRewards.addBait(have: number?, happeningId: number): number
	local def = Night.byId[happeningId]
	local base = if type(have) == "number" and have == have and have >= 0 then math.floor(have) else 0
	if def == nil or def.reward.kind ~= "BellBait" then
		return base
	end
	return math.min(BAIT_CAP, base + (def.reward.baitCount or 0))
end

-- Stage claims so a failed grant leaves the target available.
function NightRewards.award(
	data: ProfileSchema.ProfileData,
	slot: string,
	id: number,
	kind: string,
	target: string
): boolean
	local claims: Claims = {}
	if data.NightClaims[slot] then
		claims[slot] = table.clone(data.NightClaims[slot])
	end
	if not NightRewards.claim(claims, slot, id, kind, target) then
		return false
	end
	if kind == "BellBait" then
		local bait = NightRewards.addBait(data.Items.LuckyBait, id)
		if bait <= data.Items.LuckyBait then
			return false
		end
		data.Items.LuckyBait = bait
	else
		local lake = NightRewards.topLake(data.Lakes.Unlocked)
		local coins = if kind == "EyeChest"
			then NightRewards.eyeCoins(id, lake)
			else NightRewards.lanternCoins(id, lake)
		if coins <= 0 or not EconomyService.creditCoins(data, coins, "Night", kind) then
			return false
		end
	end
	data.NightClaims = claims
	return true
end

-- Bell spot index (1..count) for a night. Same on every server.
function NightRewards.bellSpot(nightIndex: number, count: number): number
	if count <= 0 then
		return 0
	end
	return (math.floor(nightIndex) * 7 + 3) % count + 1
end

return NightRewards
