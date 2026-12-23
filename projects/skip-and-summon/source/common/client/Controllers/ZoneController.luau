--!strict

-- Positional zone grade. Samples the local character about 5 Hz and writes Atmosphere,
-- Ambient, and OutdoorAmbient. Does not allocate on the frames it skips.
--
-- Lighting order (do not swap the writers):
-- 1. ZoneController — Atmosphere, Ambient, OutdoorAmbient, and ZoneLook from ZoneMap.
--    This does not set Brightness, ColorShift_Top, FogStart/FogEnd, SunRays, Bloom, or water.
-- 2. FogController — FogStart/FogEnd from the gameplay lake and weather, not from where you stand.
-- 3. EventController — Brightness, ColorShift_Top, SunRays, Bloom, water colour, and ColorCorrection
--    from the lake preset plus weather/event. It then pulls ColorCorrection toward ZoneLook by
--    ZoneLook.scenic, which is now the night blend (map v4 has no scenic banks).
-- NightController writes ZoneLook.night/nightFog; this controller lerps the zone look toward
-- Config/Night.look by that blend, so the purple night air has one writer.
-- Lake travel still changes the grade and the fog distances. Walking into a shore zone changes the air.
-- Neither path changes which lake a throw uses.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)
local ZoneMap = require(ReplicatedStorage.Shared.Util.ZoneMap)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local ZoneLook = require(script.Parent.Parent.Util.ZoneLook)

local ZoneController = {}

local STEP = 0.2

-- Zone looks come from the shared theme table (common/shared/Config/Zones.luau).
local LOOK: { [string]: Zones.Look } = {}
for _, id in ZoneMap.ids do
	LOOK[id] = Zones.get(id).look
end

local weights: ZoneMap.Weights = {
	Hub = 1,
	PebblePond = 0,
}

local function sample(): boolean
	local player = Players.LocalPlayer
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local pos = root.Position
	local zone = ZoneMap.writeAt(pos.X, pos.Z, weights)
	local density, offset, haze, glare = 0, 0, 0, 0
	local colorR, colorG, colorB = 0, 0, 0
	local decayR, decayG, decayB = 0, 0, 0
	local ambientR, ambientG, ambientB = 0, 0, 0
	local outdoorR, outdoorG, outdoorB = 0, 0, 0
	local tintR, tintG, tintB = 0, 0, 0
	local saturation = 0
	for _, id in ZoneMap.ids do
		local w = weights[id]
		local look = LOOK[id]
		density += w * look.density
		offset += w * look.offset
		haze += w * look.haze
		glare += w * look.glare
		colorR += w * look.colorR
		colorG += w * look.colorG
		colorB += w * look.colorB
		decayR += w * look.decayR
		decayG += w * look.decayG
		decayB += w * look.decayB
		ambientR += w * look.ambientR
		ambientG += w * look.ambientG
		ambientB += w * look.ambientB
		outdoorR += w * look.outdoorR
		outdoorG += w * look.outdoorG
		outdoorB += w * look.outdoorB
		tintR += w * look.tintR
		tintG += w * look.tintG
		tintB += w * look.tintB
		saturation += w * look.saturation
	end
	-- Night blend toward the purple night look.
	local n = math.clamp(ZoneLook.night, 0, 1)
	if n > 0 then
		local L = Night.look
		local k = 1 - n
		density = density * k + (L.density + ZoneLook.nightFog) * n
		offset = offset * k + L.offset * n
		haze = haze * k + L.haze * n
		glare = glare * k + L.glare * n
		colorR = colorR * k + L.colorR * n
		colorG = colorG * k + L.colorG * n
		colorB = colorB * k + L.colorB * n
		decayR = decayR * k + L.decayR * n
		decayG = decayG * k + L.decayG * n
		decayB = decayB * k + L.decayB * n
		ambientR = ambientR * k + L.ambientR * n
		ambientG = ambientG * k + L.ambientG * n
		ambientB = ambientB * k + L.ambientB * n
		outdoorR = outdoorR * k + L.outdoorR * n
		outdoorG = outdoorG * k + L.outdoorG * n
		outdoorB = outdoorB * k + L.outdoorB * n
		tintR = tintR * k + L.tintR * n
		tintG = tintG * k + L.tintG * n
		tintB = tintB * k + L.tintB * n
		saturation = saturation * k + L.saturation * n
	end
	ZoneLook.id = zone
	ZoneLook.scenic = n
	ZoneLook.density = density
	ZoneLook.offset = offset
	ZoneLook.haze = haze
	ZoneLook.glare = glare
	ZoneLook.colorR = colorR
	ZoneLook.colorG = colorG
	ZoneLook.colorB = colorB
	ZoneLook.decayR = decayR
	ZoneLook.decayG = decayG
	ZoneLook.decayB = decayB
	ZoneLook.ambientR = ambientR
	ZoneLook.ambientG = ambientG
	ZoneLook.ambientB = ambientB
	ZoneLook.outdoorR = outdoorR
	ZoneLook.outdoorG = outdoorG
	ZoneLook.outdoorB = outdoorB
	ZoneLook.tintR = tintR
	ZoneLook.tintG = tintG
	ZoneLook.tintB = tintB
	ZoneLook.saturation = saturation

	local atmosphere = Lighting:FindFirstChild("Atmosphere")
	if atmosphere ~= nil and atmosphere:IsA("Atmosphere") then
		atmosphere.Density = math.clamp(ZoneLook.density, 0, 1)
		atmosphere.Offset = ZoneLook.offset
		atmosphere.Haze = ZoneLook.haze
		atmosphere.Glare = ZoneLook.glare
		atmosphere.Color = Color3.fromRGB(ZoneLook.colorR, ZoneLook.colorG, ZoneLook.colorB)
		atmosphere.Decay = Color3.fromRGB(ZoneLook.decayR, ZoneLook.decayG, ZoneLook.decayB)
	end
	Lighting.Ambient = Color3.fromRGB(ZoneLook.ambientR, ZoneLook.ambientG, ZoneLook.ambientB)
	Lighting.OutdoorAmbient = Color3.fromRGB(ZoneLook.outdoorR, ZoneLook.outdoorG, ZoneLook.outdoorB)
	return true
end

function ZoneController.init() end

function ZoneController.start()
	sample()
end

local acc = 0
function ZoneController.step(dt: number)
	acc += dt
	if acc >= STEP then
		acc %= STEP
		sample()
	end
end

return ZoneController
