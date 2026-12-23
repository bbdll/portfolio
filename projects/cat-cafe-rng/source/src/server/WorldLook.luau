--!strict
-- Işık ve atmosfer: sıcak öğleden sonra, pastel pus. Sunucu açılışta uygular (Lighting çoğaltılır).
local Lighting = game:GetService("Lighting")

local WorldLook = {}

local function ensure(className: string, name: string): Instance
	local found = Lighting:FindFirstChild(name)
	if found and found.ClassName == className then
		return found
	end
	if found then
		found:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

function WorldLook.apply()
	Lighting.ClockTime = 15.3
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(196, 184, 196)
	Lighting.OutdoorAmbient = Color3.fromRGB(214, 200, 212)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 206)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.ShadowSoftness = 1
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.1

	local atm = ensure("Atmosphere", "Atmosphere") :: Atmosphere
	atm.Density = 0.22
	atm.Offset = 0.05
	atm.Color = Color3.fromRGB(255, 214, 232)
	atm.Decay = Color3.fromRGB(206, 186, 244)
	atm.Glare = 0.15
	atm.Haze = 0.9

	local cc = ensure("ColorCorrectionEffect", "Renk") :: ColorCorrectionEffect
	cc.Saturation = 0.2
	cc.Contrast = 0.05
	cc.Brightness = 0.04
	cc.TintColor = Color3.fromRGB(255, 249, 242)

	local bloom = ensure("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 0.45
	bloom.Size = 26
	bloom.Threshold = 1.25

	local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.03
	rays.Spread = 0.6

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = false -- mobilde pahalı; uzak kafeler net görünsün
	end
end

return WorldLook
