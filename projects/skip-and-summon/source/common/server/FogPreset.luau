--!strict

-- Lighting fog for one lake and the current weather. Numbers live in Config/World.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)

local FogPreset = {}

-- Clear, Rain, Wind, and Sunshower share the lake's Clear pair. Fog uses the Fog pair.
function FogPreset.distances(lakeId: number, weatherId: number): (number, number)
	return World.fogDistances(lakeId, weatherId)
end

-- The viewer's lake, not the server's majority lake. `majorityLake` does not change the pair.
function FogPreset.forViewer(viewerLake: number, weatherId: number, majorityLake: number): (number, number)
	local lakeId = viewerLake
	if lakeId == majorityLake then
		lakeId = viewerLake
	end
	return FogPreset.distances(lakeId, weatherId)
end

return FogPreset
