--!strict

-- Lake unlock and travel (GDD §5.5, §8.4, §14.2).
-- WorldService owns the Surging and Blood Moon hook that SkipService reads on each throw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local Surging = require(ReplicatedStorage.Shared.Util.Surging)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)
local LakeRules = require(script.Parent.Parent.LakeRules)

local LakeService = {}

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

-- Next lake only, after the index gate and the Config price.
function LakeService.unlock(player: Player, lakeId: number): boolean
	local ok = PlayerSync.tracked(player, "Lake", tostring(lakeId), function()
		local opened = DataService.mutate(player, function(data)
			local success = LakeRules.unlock(data, lakeId)
			return success
		end)
		return opened == true
	end)
	if not ok then
		reject(player)
		return false
	end
	SkipService.noteLake(player)
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "LakeUnlock", 3, true)
	if lakeId == 2 then
		local OnboardingService = require(script.Parent.OnboardingService)
		OnboardingService.step(player, 13)
	end
	return ok
end

-- An unlocked lake, and not while a throw is in the air.
function LakeService.travel(player: Player, lakeId: number): boolean
	local ok = PlayerSync.tracked(player, "Travel", tostring(lakeId), function()
		local moved = DataService.mutate(player, function(data)
			return LakeRules.travel(data, lakeId, SkipService.isFlying(player))
		end)
		return moved == true
	end)
	if not ok then
		reject(player)
		return false
	end
	SkipService.noteLake(player)
	return ok
end

-- The lake the next throw uses. Nil until the profile is ready.
function LakeService.current(player: Player): number?
	local data = DataService.view(player)
	if data == nil then
		return nil
	end
	return data.Lakes.Current
end

-- Creature ids for the three MVP lakes at `now`. WorldService owns the World remote.
function LakeService.surging(now: number): { number }
	return Surging.roster(now)
end

function LakeService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("UnlockLake", function(player: Player, value: any)
		LakeService.unlock(player, value.lakeId)
	end)
	RemoteIngress.bind("TravelLake", function(player: Player, value: any)
		LakeService.travel(player, value.lakeId)
	end)
end

function LakeService.start()
	-- WorldService installs the lake hook. Starting this service must not replace it.
end

return LakeService
