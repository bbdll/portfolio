--!strict

-- Live Pebble Pond Clear, plus Lighting.Presets for every lake weather, Golden Tide, and Blood Moon.
-- Rain, Wind, and Sunshower are the approved deltas off that lake's Clear. Fog distances stay the Batch F pairs.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Palette = require("./palette")
local V7 = require("./v7/palette")
local Night = require("../../common/shared/Config/Night")
local PondRegions = require("../../common/shared/Config/PondRegions")

local Lighting = {}

type Inst = Dom.Inst

local function c3(r: number, g: number, b: number)
	return roblox.Color3.fromRGB(r, g, b)
end

local function fill(config: Inst, attrs: { [string]: any })
	for key, value in attrs do
		config:SetAttribute(key, value)
	end
end

local function config(parent: Inst, name: string, attrs: { [string]: any }): Inst
	local item = roblox.Instance.new("Configuration")
	item.Name = name
	item.Parent = parent
	fill(item, attrs)
	return item
end

local function pebbleClear(): { [string]: any }
	return {
		ClockTime = 14,
		Brightness = 3.1,
		Ambient = c3(79, 65, 110),
		OutdoorAmbient = c3(126, 148, 183),
		ColorShift_Top = c3(255, 239, 207),
		FogStart = 0,
		FogEnd = 100000,
		Atmosphere_Density = 0.155,
		Atmosphere_Offset = 0.2,
		Atmosphere_Haze = 0.65,
		Atmosphere_Color = c3(159, 222, 252),
		Atmosphere_Decay = c3(243, 194, 161),
		Atmosphere_Glare = 0.2,
		Bloom_Intensity = 0.42,
		Bloom_Size = 18,
		Bloom_Threshold = 1.72,
		ColorCorrection_Saturation = 0.21,
		ColorCorrection_Contrast = 0.16,
		ColorCorrection_Tint = c3(255, 249, 240),
		SunRays_Intensity = 0.05,
		Water_Color = Palette.water,
		Water_Transparency = 0.35,
		Water_Reflectance = 0.1,
		Water_WaveSize = 0.1,
		Water_WaveSpeed = 8,
		Splash_Color = Palette.splash,
		Splash_Trim = Palette.splashTrim,
	}
end

local function mistClear(): { [string]: any }
	return {
		ClockTime = 17.2,
		Brightness = 1.6,
		Ambient = c3(74, 85, 96),
		OutdoorAmbient = c3(92, 107, 120),
		ColorShift_Top = c3(255, 255, 255),
		FogStart = 0,
		FogEnd = 100000,
		Atmosphere_Density = 0.5,
		Atmosphere_Offset = 0.1,
		Atmosphere_Haze = 2.6,
		Atmosphere_Color = c3(169, 188, 196),
		Atmosphere_Decay = c3(94, 115, 128),
		Atmosphere_Glare = 0,
		Bloom_Intensity = 0.9,
		Bloom_Size = 24,
		Bloom_Threshold = 1.2,
		ColorCorrection_Saturation = 0.11,
		ColorCorrection_Contrast = 0.1,
		ColorCorrection_Tint = c3(230, 238, 240),
		SunRays_Intensity = 0,
		Water_Color = Palette.mistWater,
		Water_Transparency = 0.25,
		Water_Reflectance = 0.2,
		Water_WaveSize = 0.05,
		Water_WaveSpeed = 8,
		Splash_Color = Palette.splash,
		Splash_Trim = Palette.splashTrim,
	}
end

local function glacierClear(): { [string]: any }
	return {
		ClockTime = 20.5,
		Brightness = 1.8,
		Ambient = c3(90, 106, 133),
		OutdoorAmbient = c3(110, 130, 163),
		ColorShift_Top = c3(255, 255, 255),
		FogStart = 0,
		FogEnd = 100000,
		Atmosphere_Density = 0.32,
		Atmosphere_Offset = 0.2,
		Atmosphere_Haze = 1.4,
		Atmosphere_Color = c3(185, 204, 232),
		Atmosphere_Decay = c3(76, 94, 134),
		Atmosphere_Glare = 0,
		Bloom_Intensity = 1,
		Bloom_Size = 24,
		Bloom_Threshold = 1.1,
		ColorCorrection_Saturation = 0.14,
		ColorCorrection_Contrast = 0.12,
		ColorCorrection_Tint = c3(238, 244, 255),
		SunRays_Intensity = 0,
		Water_Color = Palette.glacierWater,
		Water_Transparency = 0.15,
		Water_Reflectance = 0.45,
		Water_WaveSize = 0.02,
		Water_WaveSpeed = 8,
		Splash_Color = Palette.splash,
		Splash_Trim = Palette.splashTrim,
	}
end

local function copy(attrs: { [string]: any }): { [string]: any }
	return table.clone(attrs)
end

local function round3(n: number): number
	return math.round(n * 1000) / 1000
end

local function withFog(attrs: { [string]: any }, haze: number, fogStart: number, fogEnd: number): { [string]: any }
	local nextAttrs = copy(attrs)
	nextAttrs.Atmosphere_Haze = haze
	nextAttrs.FogStart = fogStart
	nextAttrs.FogEnd = fogEnd
	return nextAttrs
end

-- Brightness ×0.84, haze +0.15, saturation −0.06, sun rays off. No rain emitter.
local function rainOf(clearAttrs: { [string]: any }): { [string]: any }
	local nextAttrs = copy(clearAttrs)
	nextAttrs.Brightness = round3(clearAttrs.Brightness * 0.84)
	nextAttrs.Atmosphere_Haze = round3(clearAttrs.Atmosphere_Haze + 0.15)
	nextAttrs.ColorCorrection_Saturation = round3(clearAttrs.ColorCorrection_Saturation - 0.06)
	nextAttrs.SunRays_Intensity = 0
	return nextAttrs
end

-- Haze −0.15 (never below 0), glare 0. Foliage lean is a flag; buoys stay put.
local function windOf(clearAttrs: { [string]: any }): { [string]: any }
	local nextAttrs = copy(clearAttrs)
	nextAttrs.Atmosphere_Haze = math.max(0, round3(clearAttrs.Atmosphere_Haze - 0.15))
	nextAttrs.Atmosphere_Glare = 0
	nextAttrs.FoliageLean = true
	return nextAttrs
end

local function sunOf(clearAttrs: { [string]: any }, rays: number): { [string]: any }
	local nextAttrs = copy(clearAttrs)
	nextAttrs.Brightness = round3(clearAttrs.Brightness * 1.07)
	nextAttrs.Atmosphere_Haze = round3(clearAttrs.Atmosphere_Haze + 0.08)
	nextAttrs.ColorCorrection_Saturation = round3(clearAttrs.ColorCorrection_Saturation + 0.025)
	nextAttrs.SunRays_Intensity = rays
	return nextAttrs
end

-- Light gold water and a warm sky shift. Bloom +0.08, capped at 1.05.
local function tideOf(clearAttrs: { [string]: any }): { [string]: any }
	local nextAttrs = copy(clearAttrs)
	nextAttrs.Bloom_Intensity = math.min(1.05, round3(clearAttrs.Bloom_Intensity + 0.08))
	nextAttrs.ColorShift_Top = Palette.tideSky
	nextAttrs.Water_Color = Palette.tideWater
	nextAttrs.YieldsToBloodMoon = true
	return nextAttrs
end

local function lakeFolder(
	presets: Inst,
	name: string,
	clearAttrs: { [string]: any },
	fogAttrs: { [string]: any },
	sunRays: number
)
	local folder = Dom.folder(name, presets)
	config(folder, "Clear", copy(clearAttrs))
	config(folder, "Rain", rainOf(clearAttrs))
	config(folder, "Wind", windOf(clearAttrs))
	config(folder, "Fog", fogAttrs)
	config(folder, "Sunshower", sunOf(clearAttrs, sunRays))
	config(folder, "GoldenTide", tideOf(clearAttrs))
end

local function effects(parent: Inst)
	local atmosphere = roblox.Instance.new("Atmosphere")
	atmosphere.Name = "Atmosphere"
	atmosphere.Density = 0.28
	atmosphere.Offset = 0.2
	atmosphere.Haze = 1.2
	atmosphere.Color = c3(205, 230, 245)
	atmosphere.Decay = c3(143, 183, 214)
	atmosphere.Glare = 0.2
	atmosphere.Parent = parent

	local bloom = roblox.Instance.new("BloomEffect")
	bloom.Name = "Bloom"
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.5
	bloom.Parent = parent

	local grade = roblox.Instance.new("ColorCorrectionEffect")
	grade.Name = "ColorCorrection"
	grade.Saturation = 0.21
	grade.Contrast = 0.13
	grade.TintColor = c3(255, 255, 255)
	grade.Parent = parent

	local rays = roblox.Instance.new("SunRaysEffect")
	rays.Name = "SunRays"
	rays.Intensity = 0.05
	rays.Parent = parent
end

-- Folder whose children Rojo hoists onto the Lighting service.
function Lighting.build(): Inst
	local root = Dom.folder("LightingContent", nil)
	effects(root)
	local presets = Dom.folder("Presets", root)
	presets:SetAttribute("TransitionWeather", 2)
	presets:SetAttribute("TransitionFog", 3)
	presets:SetAttribute("TransitionGoldenTideIn", 1)
	presets:SetAttribute("TransitionGoldenTideOut", 1.5)
	presets:SetAttribute("TransitionBloodMoon", 3)
	local pebble = pebbleClear()
	lakeFolder(presets, "PebblePond", pebble, withFog(pebble, 1.6, 110, 200), 0.08)
	local mist = mistClear()
	lakeFolder(presets, "MistwoodLake", mist, withFog(mist, 3, 250, 390), 0.035)
	local glacierAttrs = glacierClear()
	lakeFolder(presets, "GlacierMirror", glacierAttrs, withFog(glacierAttrs, 1.8, 460, 700), 0.02)
	local look = Night.look
	local night = withFog(pebble, look.haze, 16, 390)
	night.Brightness = 1.55
	night.Bloom_Intensity = 0.55
	night.Ambient = c3(look.ambientR, look.ambientG, look.ambientB)
	night.OutdoorAmbient = c3(look.outdoorR, look.outdoorG, look.outdoorB)
	night.Atmosphere_Density = look.density
	night.Atmosphere_Offset = look.offset
	night.Atmosphere_Glare = look.glare
	night.Atmosphere_Color = c3(look.colorR, look.colorG, look.colorB)
	night.Atmosphere_Decay = c3(look.decayR, look.decayG, look.decayB)
	night.ColorShift_Top = c3(84, 135, 169)
	night.ColorCorrection_Tint = c3(look.tintR, look.tintG, look.tintB)
	night.ColorCorrection_Saturation = look.saturation
	night.ColorCorrection_Contrast = look.gradeContrast
	night.SunRays_Intensity = 0
	night.Water_Color = V7.night.obsidian
	config(presets, "Night", night)
	local blood = withFog(night, 3.95, 10, 295)
	blood.Brightness = 1.6
	blood.Atmosphere_Density = 0.56
	blood.Atmosphere_Color = V7.night.grape
	blood.ColorShift_Top = c3(121, 76, 185)
	blood.ColorCorrection_Tint = c3(176, 142, 255)
	blood.ColorCorrection_Saturation = 0.08
	blood.Water_Color = V7.night.grape
	blood.OwnsSkyAndWater = true
	blood.MeadowUnchanged = true
	blood.RemoteBrightnessScale = 0.85
	blood.Mistwood_Brightness = round3(mist.Brightness * 0.85)
	blood.Glacier_Brightness = round3(glacierAttrs.Brightness * 0.85)
	config(presets, "BloodMoon", blood)
	return root
end

-- art/textures/stud_albedo.png and stud_normal.png. Same tile on every stud role.
local STUD_COLOR = "rbxassetid://72288327659071"
local STUD_NORMAL = "rbxassetid://74790352212995"

-- Four Plastic stud variants. Universal, NoGrid, Weld, and Studs share one tile.
function Lighting.materials(): Inst
	local root = Dom.folder("MaterialsContent", nil)
	for _, name in { "Stud_Universal", "Stud_NoGrid", "Stud_Weld", "Stud_Studs" } do
		local variant = roblox.Instance.new("MaterialVariant")
		variant.Name = name
		variant.BaseMaterial = roblox.Enum.Material.Plastic
		variant.MaterialPattern = roblox.Enum.MaterialPattern.Regular
		variant.StudsPerTile = 1
		variant.ColorMap = STUD_COLOR
		variant.NormalMap = STUD_NORMAL
		variant.Parent = root
	end
	-- stud_v3 tiles. Empty config ids reuse the shared stud maps; the part colour supplies the tint.
	for _, name in PondRegions.textureNames do
		local tile = PondRegions.textures[name]
		local albedo = if tile ~= nil and tile.albedo ~= "" then tile.albedo else STUD_COLOR
		local normal = if tile ~= nil and tile.normal ~= "" then tile.normal else STUD_NORMAL
		local variant = roblox.Instance.new("MaterialVariant")
		variant.Name = PondRegions.variant(name)
		variant.BaseMaterial = roblox.Enum.Material.Plastic
		variant.MaterialPattern = roblox.Enum.MaterialPattern.Regular
		variant.StudsPerTile = if tile ~= nil and tile.albedo ~= "" then PondRegions.studsPerTile else 1
		variant.ColorMap = albedo
		variant.NormalMap = normal
		variant.Parent = root
	end
	return root
end

return Lighting
