--!strict

-- Blood Moon and Golden Tide lighting. No emitters. Blood Moon keeps the sky when both run.
--
-- Lighting order (ZoneController writes first, this runs after on the same Heartbeat):
-- 1. ZoneController — Atmosphere, Ambient, OutdoorAmbient from where the player stands.
-- 2. FogController — FogStart/FogEnd from the selected lake and weather.
-- 3. This controller — Brightness, ColorShift_Top, SunRays, Bloom, water, and ColorCorrection
--    from the lake preset plus the event. ColorCorrection then leans toward ZoneLook by
--    scenic weight × 0.65 × (1 - event strength), so a full Blood Moon or Golden Tide keeps
--    its grade and the night blend (ZoneLook.scenic, map v4) only tints a clear sky.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local EventLook = require(script.Parent.Parent.Util.EventLook)
local ZoneLook = require(script.Parent.Parent.Util.ZoneLook)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local UIKit = require(script.Parent.Parent.UI.UIKit)

export type Move = {
	part: BasePart,
	cf: CFrame,
	dist: number,
}

local EventController = {}

local LAKE = {
	[1] = "PebblePond",
	[2] = "MistwoodLake",
	[3] = "GlacierMirror",
}

local MOON = "#F4C6CC"
local SHIMMER = "#FFF2C6"

local bloodW = 0
local tideW = 0
local latch = false
local snapped = false
local wantBlood = false
local wantTide = false
local disc: Part? = nil
local band: Part? = nil
local glints: { Part } = {}
local waters: { BasePart } = {}
local waterBase: { [BasePart]: Color3 } = {}
local buoy: Vector3? = nil
local buoyParts: { BasePart } = {}
local buoysCached = false
local shownLake = 0
local zoneTint: Color3? = nil
local zoneTintR = -1
local zoneTintG = -1
local zoneTintB = -1

local function lowEnd(): boolean
	local settings = UserSettings():GetService("UserGameSettings")
	return Vfx.qualityTier(settings.SavedQualityLevel.Value) == "low"
end

local function blank(name: string, size: Vector3, color: string, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = UIKit.hex(color)
	part.Size = size
	part.Transparency = transparency
	return part
end

local function preset(lakeId: number, name: string): Instance?
	local presets = Lighting:FindFirstChild("Presets")
	if presets == nil then
		return nil
	end
	if name == "BloodMoon" then
		return presets:FindFirstChild("BloodMoon")
	end
	local lake = presets:FindFirstChild(LAKE[lakeId] or "PebblePond")
	if lake == nil then
		return nil
	end
	return lake:FindFirstChild(name)
end

local function colorAttr(inst: Instance?, name: string, fallback: string): Color3
	if inst ~= nil then
		local value = inst:GetAttribute(name)
		if typeof(value) == "Color3" then
			return value
		end
	end
	return UIKit.hex(fallback)
end

local function numAttr(inst: Instance?, name: string, fallback: number): number
	if inst ~= nil then
		local value = inst:GetAttribute(name)
		if type(value) == "number" and value == value then
			return value
		end
	end
	return fallback
end

local function collect()
	table.clear(waters)
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		return
	end
	for _, child in map:GetDescendants() do
		if child:IsA("BasePart") and child.Name == "Water" and waterBase[child] == nil then
			waterBase[child] = child.Color
			table.insert(waters, child)
		elseif child:IsA("BasePart") and child.Name == "Water" then
			table.insert(waters, child)
		end
	end
	if buoysCached then
		return
	end
	for _, child in map:GetDescendants() do
		if child:IsA("BasePart") and child.Name == "Bead" and type(child:GetAttribute("LakeId")) == "number" then
			table.insert(buoyParts, child)
		end
	end
	buoysCached = #buoyParts > 0
end

-- One ring set per lake. Hidden lakes stay Transparency 1. The tide ribbon uses that lake's far buoy.
local function showBuoys(lakeId: number)
	if not buoysCached or (lakeId == shownLake and buoy ~= nil) then
		return
	end
	shownLake = lakeId
	local bestZ = -math.huge
	local found: Vector3? = nil
	for _, part in buoyParts do
		local on = part:GetAttribute("LakeId") == lakeId
		part.Transparency = if on then 0 else 1
		if on and part.Position.Z > bestZ then
			bestZ = part.Position.Z
			found = part.Position
		end
	end
	buoy = found
	local ribbon = band
	if ribbon ~= nil and found ~= nil then
		ribbon.CFrame = CFrame.new(found + Vector3.new(0, 36, 16))
	end
end

local function zoneGrade(): Color3
	local r = math.clamp(math.floor(ZoneLook.tintR + 0.5), 0, 255)
	local g = math.clamp(math.floor(ZoneLook.tintG + 0.5), 0, 255)
	local b = math.clamp(math.floor(ZoneLook.tintB + 0.5), 0, 255)
	if zoneTint == nil or r ~= zoneTintR or g ~= zoneTintG or b ~= zoneTintB then
		zoneTintR = r
		zoneTintG = g
		zoneTintB = b
		zoneTint = Color3.fromRGB(r, g, b)
	end
	return zoneTint :: Color3
end

local function moonCf(): CFrame?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, -1)
	else
		flat = flat.Unit
	end
	local right = Vector3.new(-flat.Z, 0, flat.X)
	local dir = (flat * math.cos(math.rad(18)) + Vector3.yAxis * math.sin(math.rad(18)) + right * 0.45).Unit
	local pos = camera.CFrame.Position + dir * 280
	return CFrame.lookAt(pos, camera.CFrame.Position)
end

local function apply(lakeId: number, low: boolean)
	local clear = preset(lakeId, "Clear")
	local bloodCfg = preset(lakeId, "BloodMoon")
	local tideCfg = preset(lakeId, "GoldenTide")
	local owner = EventLook.skyOwner(bloodW, tideW)
	local clearShift = colorAttr(clear, "ColorShift_Top", "#FFF4DC")
	local clearTint = colorAttr(clear, "ColorCorrection_Tint", "#FFFFFF")
	local clearBright = numAttr(clear, "Brightness", 2.5)
	local clearSat = numAttr(clear, "ColorCorrection_Saturation", 0.15)
	local clearRays = numAttr(clear, "SunRays_Intensity", 0.05)
	local clearBloom = numAttr(clear, "Bloom_Intensity", 0.6)
	local goalShift = clearShift
	local goalTint = clearTint
	local goalBright = clearBright
	local goalSat = clearSat
	local goalRays = clearRays
	local goalWater = colorAttr(clear, "Water_Color", "#3FB6D9")
	if owner == "blood" then
		goalShift = colorAttr(bloodCfg, "ColorShift_Top", EventLook.bloodShift)
		goalTint = colorAttr(bloodCfg, "ColorCorrection_Tint", EventLook.bloodTint)
		goalBright = numAttr(bloodCfg, "Brightness", EventLook.bloodBrightness)
		goalSat = numAttr(bloodCfg, "ColorCorrection_Saturation", EventLook.bloodSaturation)
		goalRays = 0
		goalWater = colorAttr(bloodCfg, "Water_Color", EventLook.bloodWater)
	elseif owner == "tide" then
		goalShift = colorAttr(tideCfg, "ColorShift_Top", EventLook.tideShift)
		goalWater = colorAttr(tideCfg, "Water_Color", EventLook.tideWater)
	end
	local tint = EventLook.smooth(if owner == "clear" then 0 else math.max(bloodW, tideW))
	Lighting.Brightness = clearBright + (goalBright - clearBright) * tint
	local moonWeight = ZoneLook.night * (1 - tint)
	Lighting.ColorShift_Top = clearShift:Lerp(goalShift, tint):Lerp(Color3.fromRGB(134, 181, 255), moonWeight)
	Lighting.ColorShift_Bottom = Color3.fromRGB(11, 6, 18):Lerp(Color3.fromRGB(14, 38, 46), moonWeight)
	local grade = Lighting:FindFirstChild("ColorCorrection")
	if grade ~= nil and grade:IsA("ColorCorrectionEffect") then
		grade.Saturation = clearSat + (goalSat - clearSat) * tint
		grade.TintColor = clearTint:Lerp(goalTint, tint)
		local eventW = if owner == "clear" then 0 else math.max(bloodW, tideW)
		local pull = ZoneLook.scenic * 0.65 * (1 - eventW)
		if pull > 0 then
			grade.TintColor = grade.TintColor:Lerp(zoneGrade(), pull)
			grade.Saturation = grade.Saturation + (ZoneLook.saturation - grade.Saturation) * pull
		end
	end
	local rays = Lighting:FindFirstChild("SunRays")
	if rays ~= nil and rays:IsA("SunRaysEffect") then
		local calm = low or GuiService.ReducedMotionEnabled or ClientStore.get().flashes == 1
		local drift = if calm then 0 else math.sin(os.clock() * 0.42)
		rays.Spread = 0.72 + 0.12 * drift
		rays.Intensity = (clearRays + (goalRays - clearRays) * tint) * (1 + 0.2 * drift)
	end
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom ~= nil and bloom:IsA("BloomEffect") then
		local extra = if low then 0 else EventLook.tideBloomAdd * tideW
		bloom.Intensity = math.min(EventLook.tideBloomCap, clearBloom + extra + moonWeight * 0.13)
	end
	for _, part in waters do
		local base = waterBase[part]
		if base ~= nil then
			part.Color = if owner == "clear" then base else base:Lerp(goalWater, tint)
		end
	end
	local moon = EventLook.accent(bloodW, wantBlood)
	local body = disc
	if body ~= nil then
		body.Transparency = 1 - moon
	end
	local shimmer = EventLook.accent(tideW, wantTide or latch)
	local ribbon = band
	if ribbon ~= nil then
		ribbon.Transparency = 1 - 0.18 * shimmer
	end
	local showGlints = not low and shimmer > 0
	for _, glint in glints do
		glint.Transparency = if showGlints then 1 - 0.20 * shimmer else 1
	end
end

-- Glints and the moon disc. The motion clock is the only PivotTo caller.
function EventController.moves(now: number, frozen: boolean, low: boolean): { Move }
	local list: { Move } = {}
	local body = disc
	if body ~= nil and body.Transparency < 0.999 then
		local cf = moonCf()
		if cf ~= nil then
			table.insert(list, { part = body, cf = cf, dist = 1 })
		end
	end
	if low or buoy == nil or tideW <= 0 then
		return list
	end
	local anchor = buoy
	for index, glint in glints do
		if glint.Transparency < 0.999 and anchor ~= nil then
			local ox, oz = EventLook.glintShift(index, now, frozen)
			local pos = anchor + Vector3.new((index - 2.5) * 3 + ox, 2, 8 + oz)
			table.insert(list, { part = glint, cf = CFrame.new(pos), dist = 1 })
		end
	end
	return list
end

function EventController.init()
	local root = Instance.new("Folder")
	root.Name = "ClientEvents"
	root.Parent = Workspace
	local moon = blank("BloodMoon", Vector3.new(24, 24, 1.2), MOON, 1)
	moon.Parent = root
	disc = moon
	local ribbon = blank("GoldenBand", Vector3.new(36, 1.2, 8), SHIMMER, 1)
	ribbon.Parent = root
	band = ribbon
	for index = 1, EventLook.glints do
		local glint = blank(`Glint{index}`, Vector3.new(0.8, 0.12, 0.12), SHIMMER, 1)
		glint.Parent = root
		glints[index] = glint
	end
end

function EventController.start()
	collect()
end

function EventController.step(dt: number)
	local state = ClientStore.get()
	local now = Workspace:GetServerTimeNow()
	wantBlood = EventLook.bloodPhase(now) or state.event == 1
	wantTide = state.tideEndsAt > now or (state.event == 2 and state.eventEndsAt > now)
	local tideGoal: number
	latch, tideGoal = EventLook.tideLatch(wantTide, wantBlood, latch)
	local bloodGoal = if wantBlood then 1 else 0
	if not snapped then
		bloodW = bloodGoal
		tideW = tideGoal
		snapped = true
	else
		bloodW = EventLook.approach(bloodW, bloodGoal, dt, EventLook.bloodSec, EventLook.bloodSec)
		tideW = EventLook.approach(tideW, tideGoal, dt, EventLook.tideInSec, EventLook.tideOutSec)
	end
	if #waters == 0 or not buoysCached then
		collect()
	end
	local lake = state.lake
	if lake < 1 or lake > 3 then
		lake = 1
	end
	showBuoys(lake)
	apply(lake, lowEnd())
end

return EventController
