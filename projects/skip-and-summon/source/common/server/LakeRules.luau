--!strict

-- Lake unlock and travel (GDD §5.5, §6.1). The next lake only, after its index
-- gate and coin price. An unlocked lake stays unlocked.

local Creatures = require(game:GetService("ReplicatedStorage").Shared.Config.Creatures)
local Lakes = require(game:GetService("ReplicatedStorage").Shared.Config.Lakes)
local EconomyService = require(script.Parent.Services.EconomyService)
local Loadout = require(script.Parent.Pipeline.Loadout)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

local LakeRules = {}

-- Distinct index entries for one lake. Duplicates of the same creature do not count twice.
function LakeRules.caught(data: Profile, lakeId: number): number
	local count = 0
	for _, def in Creatures.list do
		if def.lake == lakeId then
			local times = data.Index[tostring(def.id)]
			if type(times) == "number" and times > 0 then
				count += 1
			end
		end
	end
	return count
end

-- Lowest MVP lake that is still locked. Later lakes are not in this list.
function LakeRules.nextLocked(data: Profile): number?
	for _, def in Lakes.list do
		if data.Lakes.Unlocked[tostring(def.id)] ~= true then
			return def.id
		end
	end
	return nil
end

-- Unlocks `lakeId` when it is the next lake, the index gate is met, and the coins are there.
function LakeRules.unlock(data: Profile, lakeId: number): (boolean, number)
	if LakeRules.nextLocked(data) ~= lakeId then
		return false, 0
	end
	local def = Lakes.byId[lakeId]
	if def == nil or def.unlockCost == nil then
		return false, 0
	end
	if def.gateLakeId ~= nil and LakeRules.caught(data, def.gateLakeId) < def.indexGate then
		return false, 0
	end
	if not EconomyService.debitCoins(data, def.unlockCost, "Lake", def.name) then
		return false, 0
	end
	data.Lakes.Unlocked[tostring(lakeId)] = true
	return true, def.unlockCost
end

-- Switches the current lake. Refuses a locked lake and a throw that is still in the air.
function LakeRules.travel(data: Profile, lakeId: number, flying: boolean): boolean
	return Loadout.travel(data, lakeId, flying)
end

return LakeRules
