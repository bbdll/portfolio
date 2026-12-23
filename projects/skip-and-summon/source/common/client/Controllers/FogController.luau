--!strict

-- Per-player fog. Fog weather uses that lake's fog pair. Every other weather uses the clear pair.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Trove = require(ReplicatedStorage.Packages.trove)

local FogController = {}

local trove = Trove.new()
local lakeId = 1
local weatherId = 0

local function apply()
	local startDist, endDist = World.fogDistances(lakeId, weatherId)
	Lighting.FogStart = startDist
	Lighting.FogEnd = endDist
end

function FogController.init() end

function FogController.start()
	apply()
	trove:Add(Net.Snapshot.On(function(snapshot)
		local lake = snapshot.data.lake
		if lake >= 1 and lake <= 6 then
			lakeId = lake
		end
		local weather = snapshot.world.weather
		if weather >= 0 and weather <= 4 then
			weatherId = weather
		end
		apply()
	end))
	trove:Add(Net.World.On(function(world)
		local weather = world.weather
		if weather >= 0 and weather <= 4 then
			weatherId = weather
		end
		apply()
	end))
end

return FogController
