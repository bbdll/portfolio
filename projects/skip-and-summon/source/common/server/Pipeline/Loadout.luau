--!strict

-- Equip and lake travel. Both refuse while a throw is still in the air (GDD §14.3).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local TokenRules = require(script.Parent.TokenRules)

type Profile = ProfileSchema.ProfileData

local Loadout = {}

-- True from the commit until nextRewardAt, and while a token is still live.
function Loadout.midFlight(clock: TokenRules.Clock, now: number): boolean
	if now < clock.nextRewardAt then
		return true
	end
	return TokenRules.hasLive(clock, now)
end

-- Owned gear only. `kind` is the wire enum Stone or Launcher.
function Loadout.equip(data: Profile, kind: string, id: number, flying: boolean): boolean
	if flying then
		return false
	end
	if kind == "Stone" then
		local def = Stones.byId[id]
		if def == nil or data.Gear.Stones[def.name] ~= true then
			return false
		end
		data.Gear.Stone = id
		return true
	end
	if kind == "Launcher" then
		local def = Launchers.byId[id]
		if def == nil or data.Gear.Launchers[def.name] ~= true then
			return false
		end
		data.Gear.Launcher = id
		return true
	end
	return false
end

-- Unlocked lakes only. The current lake changes when the player is not in flight.
function Loadout.travel(data: Profile, lakeId: number, flying: boolean): boolean
	if flying then
		return false
	end
	local def = Lakes.byId[lakeId]
	if def == nil or data.Lakes.Unlocked[tostring(lakeId)] ~= true then
		return false
	end
	data.Lakes.Current = lakeId
	return true
end

return Loadout
