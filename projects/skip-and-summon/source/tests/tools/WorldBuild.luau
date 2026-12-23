--!strict

-- Generator contract: names from docs/STUDIO_TODO.md, dock poses from PlotLayout, no forbidden materials.

local roblox = require("@lune/roblox")

-- any: runner harness from tests/run.luau.
return function(t: any)
	local PlotLayout = t.load("common/server/PlotLayout.luau")
	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	t.checkTrue(map ~= nil, "Map folder", "present", "missing")
	if map == nil then
		return
	end

	for _, zone in t.outerZones do
		local model = map.Outer:FindFirstChild(zone.key)
		t.assertEq(model.ModelStreamingMode, roblox.Enum.ModelStreamingMode.Atomic, zone.key .. " streams together")
	end

	local function must(parent: any, name: string): any
		local inst = if parent ~= nil then parent:FindFirstChild(name) else nil
		t.checkTrue(inst ~= nil, "has " .. name, "present", "missing")
		return inst
	end

	local hub = must(map, "Hub")
	local pond = must(hub, "PebblePond")
	local plots = must(hub, "Plots")
	for _, name in
		{
			"Water",
			"LakeStart_PebblePond",
			"LakeDir_PebblePond",
			"ZoneBuoy_Near",
			"ZoneBuoy_Mid",
			"ZoneBuoy_Far",
			"ZoneBuoy_Shore",
			"Props",
		}
	do
		must(pond, name)
	end
	must(hub, "Walkway")
	must(hub, "TideGauge")
	must(hub, "ThumbnailCamera")
	t.checkTrue(hub:FindFirstChild("SkipDisplay") == nil, "SkipDisplay removed", "absent", "present")
	local shops = must(hub, "Shops")
	for _, name in { "Shop_Stones", "Shop_Launchers", "Shop_TankDecor" } do
		must(shops, name)
	end
	local bird = hub:FindFirstChild("SpotBird")
	local birdSpot = if bird ~= nil then bird:FindFirstChild("Spot") else nil
	t.checkTrue(birdSpot ~= nil, "bird ambient attachment", "Spot", "missing")
	local boards = must(hub, "Boards")
	for _, name in
		{ "Board_LongestChain", "Board_AquariumValue", "Board_RarestCatch", "Board_TopAquariums", "EventBoard" }
	do
		must(boards, name)
	end
	local gates = must(hub, "Gates")
	for _, name in { "Travel_PebblePond", "Travel_MistwoodLake", "Travel_GlacierMirror" } do
		must(gates, name)
	end

	local plotModels = 0
	if plots ~= nil then
		for _, child in plots:GetChildren() do
			if string.sub(child.Name, 1, 4) == "Plot" then
				plotModels += 1
			end
		end
	end
	t.assertEq(plotModels, 4, "exactly 4 plots exist")
	t.checkTrue(plots == nil or plots:FindFirstChild("Plot5") == nil, "Plot5 does not exist", "absent", "present")
	for index = 1, PlotLayout.plots do
		local plot = must(plots, "Plot" .. tostring(index))
		if plot ~= nil then
			for _, name in
				{
					"Dock",
					"DockSpawn",
					"ShoreRail",
					"AquariumHouse",
					"TankOrigin",
					"HugeClearance",
					"VisitPoint",
					"Fence",
				}
			do
				must(plot, name)
			end
			must(plot, "PlotSign" .. tostring(index))
			must(plot, "IncomeBadge" .. tostring(index))
			must(plot, "UpgradeSign" .. tostring(index))
			if index == 1 then
				local house = plot:FindFirstChild("AquariumHouse")
				local parts = 0
				if house ~= nil then
					for _, desc in house:GetDescendants() do
						if desc:IsA("BasePart") then
							parts += 1
						end
					end
				end
				t.checkTrue(parts > 0 and parts <= 32, "house part budget", "1..32", tostring(parts))
			end
			for spot = 1, 6 do
				must(plot, "DecorSpot" .. tostring(spot))
			end
			local spawn = plot:FindFirstChild("DockSpawn")
			if spawn ~= nil then
				local x = PlotLayout.dockX(index)
				local pos = spawn.Position
				t.checkTrue(
					math.abs(pos.X - x) < 0.02 and math.abs(pos.Y - 1.1) < 0.02 and math.abs(pos.Z + 6) < 0.02,
					"DockSpawn " .. tostring(index),
					string.format("%.1f,1.1,-6", x),
					string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
				)
				t.checkTrue(
					spawn.CFrame.LookVector.Z > 0.9,
					"DockSpawn faces +Z",
					">0.9",
					tostring(spawn.CFrame.LookVector.Z)
				)
			end
		end
	end

	local lookup = must(built.workspace, "Plots")
	local proxy = if lookup ~= nil then lookup:FindFirstChild("Plot1") else nil
	local proxySpawn = if proxy ~= nil then proxy:FindFirstChild("DockSpawn") else nil
	t.checkTrue(proxySpawn ~= nil, "Workspace.Plots lookup for StoneRenderer", "DockSpawn", "missing")

	-- map v4: the Mistwood/Glacier banks are gone. The walled perimeter and the night set replace them.
	t.checkTrue(map:FindFirstChild("MistwoodLake") == nil, "no Mistwood bank", "absent", "present")
	t.checkTrue(map:FindFirstChild("GlacierMirror") == nil, "no Glacier bank", "absent", "present")
	local owl = map:FindFirstChild("SpotOwl", true)
	local owlSpot = if owl ~= nil then owl:FindFirstChild("Spot") else nil
	t.checkTrue(owlSpot ~= nil, "owl ambient attachment", "Spot", "missing")
	local perimeter = must(map, "Perimeter")
	for _, name in { "WallSouth", "WallNorth", "WallWest", "WallEast", "Tower1", "Tower2", "Tower3", "Tower4" } do
		must(perimeter, name)
	end
	local night = must(map, "Night")
	for _, name in { "Moon", "Eyes", "Lanterns", "Bells", "Rift", "Howl", "Silhouettes" } do
		must(night, name)
	end
	must(map, "Backdrop")
	must(map, "Dressing")
	if hub ~= nil then
		t.checkTrue(
			hub.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Persistent,
			"Hub persistent",
			"Persistent",
			tostring(hub.ModelStreamingMode)
		)
	end

	local function partsOf(root: any): number
		if root == nil then
			return 0
		end
		local count = if root:IsA("BasePart") then 1 else 0
		for _, desc in root:GetDescendants() do
			if desc:IsA("BasePart") then
				count += 1
			end
		end
		return count
	end

	local counts = built.counts
	local pebbleParts = partsOf(pond)
	-- map v2: hub cap is 1,100 (docs/design/map-v2.md).
	t.checkTrue(counts.hub > 0 and counts.hub <= 1100, "hub part budget", "<=1100", tostring(counts.hub))
	t.checkTrue(pebbleParts > 0 and pebbleParts <= 350, "pebble water budget", "<=350", tostring(pebbleParts))
	t.checkTrue(
		counts.perimeter > 0 and counts.perimeter <= 1400,
		"perimeter part budget",
		"<=1400",
		tostring(counts.perimeter)
	)
	t.checkTrue(counts.night > 0 and counts.night <= 500, "night part budget", "<=500", tostring(counts.night))
	t.checkTrue(counts.total < 15000, "map part budget", "<15000", tostring(counts.total))

	local landmark = must(hub, "HubLandmark")
	if landmark ~= nil then
		local anchor = landmark.PrimaryPart
		t.checkTrue(anchor ~= nil, "HubLandmark PrimaryPart", "set", "missing")
		if anchor ~= nil then
			local pos = anchor.Position
			t.checkTrue(
				math.abs(pos.X) < 0.02 and math.abs(pos.Y) < 0.02 and math.abs(pos.Z - 740) < 0.02,
				"HubLandmark anchor",
				"0,0,740",
				string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
			)
			t.checkTrue(
				anchor.CFrame.LookVector.Z < -0.9,
				"HubLandmark faces the docks",
				"<-0.9",
				tostring(anchor.CFrame.LookVector.Z)
			)
		end
		local bounds = landmark:FindFirstChild("Bounds")
		t.checkTrue(bounds ~= nil, "HubLandmark bounds", "present", "missing")
		if bounds ~= nil then
			local size = bounds.Size
			t.checkTrue(
				math.abs(size.X - 39.6) < 0.05 and math.abs(size.Y - 50.55) < 0.05 and math.abs(size.Z - 27.96) < 0.05,
				"landmark size",
				"39.6 x 50.55 x 27.96",
				string.format("%.2f x %.2f x %.2f", size.X, size.Y, size.Z)
			)
			local pos = bounds.Position
			local x0 = pos.X - size.X / 2
			local x1 = pos.X + size.X / 2
			local z0 = pos.Z - size.Z / 2
			local z1 = pos.Z + size.Z / 2
			t.checkTrue(
				z0 >= 700 and z1 <= 780,
				"landmark on the far shore",
				"Z 700-780",
				string.format("%.1f-%.1f", z0, z1)
			)
			for index = 1, PlotLayout.plots do
				local dockX = PlotLayout.dockX(index)
				local overlapX = x1 > dockX - 8 and x0 < dockX + 8
				local overlapLane = z1 > 0 and z0 < 700
				t.checkTrue(
					not (overlapX and overlapLane),
					"landmark misses throw " .. tostring(index),
					"clear",
					string.format("X %.1f-%.1f Z %.1f-%.1f", x0, x1, z0, z1)
				)
			end
			local function halfExtent(part: any, axis: string): number
				local cf = part.CFrame
				local sz = part.Size
				local right = cf.RightVector
				local up = cf.UpVector
				local look = cf.LookVector
				local rx = if axis == "X" then right.X else right.Z
				local ux = if axis == "X" then up.X else up.Z
				local lx = if axis == "X" then look.X else look.Z
				return math.abs(rx) * sz.X / 2 + math.abs(ux) * sz.Y / 2 + math.abs(lx) * sz.Z / 2
			end
			for _, desc in hub:GetDescendants() do
				if
					desc:IsA("BasePart")
					and (desc.Name == "Trunk" or desc.Name == "Canopy")
					and desc.Position.Z > 140
				then
					local px = desc.Position
					local hx = halfExtent(desc, "X")
					local hz = halfExtent(desc, "Z")
					local hit = px.X + hx > x0 and px.X - hx < x1 and px.Z + hz > z0 and px.Z - hz < z1
					t.checkTrue(not hit, "tree clear of landmark", desc.Name, string.format("%.1f,%.1f", px.X, px.Z))
				end
			end
		end
		t.checkTrue(
			landmark:GetAttribute("CollisionFidelity") == "Box",
			"HubLandmark collision",
			"Box",
			tostring(landmark:GetAttribute("CollisionFidelity"))
		)
	end
	local waterBed = if pond ~= nil then pond:FindFirstChild("WaterBed") else nil
	t.checkTrue(
		waterBed ~= nil and waterBed.CanCollide == true and waterBed.CanQuery == false,
		"water bed catches falls",
		"collide, no query",
		if waterBed == nil
			then "missing"
			else string.format("%s/%s", tostring(waterBed.CanCollide), tostring(waterBed.CanQuery))
	)

	local neonBad = 0
	local scripts = 0
	local badMat = 0
	local loose = 0
	local pointLights = 0
	local emitters = 0
	local beams = 0
	local smoothNotWater = 0
	local glassNotPane = 0
	local unions = 0
	for _, desc in map:GetDescendants() do
		if desc:IsA("LuaSourceContainer") then
			scripts += 1
		elseif desc:IsA("UnionOperation") or desc.ClassName == "NegateOperation" then
			unions += 1
		elseif desc:IsA("BasePart") then
			if desc.Anchored ~= true then
				loose += 1
			end
			local material = desc.Material
			local plastic = material == roblox.Enum.Material.Plastic
			local smooth = material == roblox.Enum.Material.SmoothPlastic
			local glass = material == roblox.Enum.Material.Glass
			local neon = material == roblox.Enum.Material.Neon
			if not plastic and not smooth and not glass and not neon then
				badMat += 1
			end
			if smooth and desc.Name ~= "Water" then
				smoothNotWater += 1
			end
			if glass and desc.Name ~= "Pane" then
				glassNotPane += 1
			end
			if neon then
				local size = desc.Size
				local area = math.max(size.X * size.Y, size.X * size.Z, size.Y * size.Z)
				local thin = math.min(size.X, size.Y, size.Z)
				if area > 4 or thin > 0.401 then
					neonBad += 1
				end
			end
		elseif desc:IsA("ParticleEmitter") then
			emitters += 1
			t.checkTrue(desc.Rate == 4, "mist rate", "4", tostring(desc.Rate))
			local host = desc.Parent
			t.checkTrue(
				host ~= nil and host.Position.Z < 80,
				"mist stays near shore",
				"Z<80",
				tostring(if host ~= nil then host.Position.Z else "nil")
			)
		elseif desc:IsA("Beam") then
			beams += 1
		elseif desc:IsA("PointLight") or desc:IsA("SpotLight") or desc:IsA("SurfaceLight") then
			pointLights += 1
		end
	end
	t.checkTrue(scripts == 0, "no scripts in the map", "0", tostring(scripts))
	t.checkTrue(unions == 0, "no unions", "0", tostring(unions))
	t.checkTrue(badMat == 0, "no forbidden materials", "0", tostring(badMat))
	t.checkTrue(loose == 0, "every part anchored", "0", tostring(loose))
	t.checkTrue(neonBad == 0, "neon face area", "0 over 4", tostring(neonBad))
	t.checkTrue(smoothNotWater == 0, "SmoothPlastic only on water", "0", tostring(smoothNotWater))
	t.checkTrue(glassNotPane == 0, "Glass only on framed panes", "0", tostring(glassNotPane))
	-- map v4: the Mistwood mist and Glacier aurora went with the banks; night particles are client-side.
	t.checkTrue(emitters == 0, "no build emitters", "0", tostring(emitters))
	t.checkTrue(beams == 0, "no build beams", "0", tostring(beams))
	t.checkTrue(pointLights == 0, "no point lights", "0", tostring(pointLights))

	local found: { [string]: boolean } = {}
	for _, desc in map:GetDescendants() do
		local inscription = desc:GetAttribute("Inscription")
		if inscription then
			t.checkTrue(
				desc:FindFirstChild("Glyph") ~= nil and desc:FindFirstChild("Outline") ~= nil,
				"raised lettering " .. inscription
			)
			local trim = desc:FindFirstChild("Trim")
			local shadow = desc:FindFirstChild("Shadow")
			t.checkTrue(
				trim ~= nil and shadow ~= nil and desc.Outline.Color == roblox.Color3.fromRGB(20, 16, 36),
				"layered ink field " .. inscription,
				"trim, shadow and ink",
				"missing layer"
			)
			found[inscription] = true
		elseif desc:IsA("TextLabel") then
			t.checkTrue(
				desc.Text == "" or desc.Name == "Rate" or desc.Name == "Count" or desc.Name == "Countdown",
				"live fields only " .. desc.Name
			)
			local stroke = desc:FindFirstChildOfClass("UIStroke")
			t.checkTrue(
				stroke and stroke.Thickness >= 3 and stroke.Color == roblox.Color3.new(0, 0, 0),
				"outlined readout",
				"thick black stroke",
				"missing or thin"
			)
			found[desc.Text] = true
			if desc.Name == "Countdown" then
				t.checkTrue(desc.Text == "—", "countdown glyph", "—", desc.Text)
			end
		end
	end
	for _, phrase in
		{
			"Aquarium",
			"+0/s",
			"Add Slot 500",
			"Filter 1,000",
			"600K + 6/10 Pebble",
			"350M + 6/10 Plinkwillow",
			"You are here",
			"0/300",
			"Saturday 15:00 UTC",
			"Blood Moon Weekend",
			"Golden Tide",
			"Global",
			"This Server",
			"Weekly",
			"Ember Caldera",
			"Coral Lagoon",
			"Starfall Abyss",
			"Hub",
		}
	do
		t.checkTrue(found[phrase] == true, "sign " .. phrase, "present", "missing")
	end

	-- map v2: the old dress-count names moved onto the prop layer. MapV2 checks anchors.
	local skipBeams = 0
	if hub ~= nil then
		for _, desc in hub:GetDescendants() do
			if desc.Name == "SkipBeam" then
				skipBeams += 1
			end
		end
	end
	t.checkTrue(skipBeams == 0, "SkipBeam removed", "0", tostring(skipBeams))

	local water = if pond ~= nil then pond:FindFirstChild("Water") else nil
	if water ~= nil then
		t.checkTrue(
			water.Material == roblox.Enum.Material.SmoothPlastic,
			"water smooth",
			"SmoothPlastic",
			tostring(water.Material)
		)
		t.checkTrue(
			math.abs(water.Transparency - 0.35) < 0.01,
			"water transparency",
			"0.35",
			tostring(water.Transparency)
		)
		t.checkTrue(water.CanCollide == false, "water does not collide", "false", tostring(water.CanCollide))
	end

	local presets = must(built.lighting, "Presets")
	local pebble = must(presets, "PebblePond")
	for _, name in { "Clear", "Rain", "Wind", "Fog", "Sunshower" } do
		must(pebble, name)
	end
	must(presets, "MistwoodLake")
	must(presets, "GlacierMirror")
	local blood = must(presets, "BloodMoon")
	local clear = if pebble ~= nil then pebble:FindFirstChild("Clear") else nil
	local fog = if pebble ~= nil then pebble:FindFirstChild("Fog") else nil
	if clear ~= nil then
		t.checkTrue(
			clear:GetAttribute("ClockTime") == 14,
			"Pebble Clear clock",
			"14",
			tostring(clear:GetAttribute("ClockTime"))
		)
		t.checkTrue(
			clear:GetAttribute("FogEnd") == 100000,
			"Clear fog end",
			"100000",
			tostring(clear:GetAttribute("FogEnd"))
		)
	end
	if fog ~= nil then
		t.checkTrue(
			fog:GetAttribute("FogStart") == 110,
			"Pebble fog start",
			"110",
			tostring(fog:GetAttribute("FogStart"))
		)
		t.checkTrue(fog:GetAttribute("FogEnd") == 200, "Pebble fog end", "200", tostring(fog:GetAttribute("FogEnd")))
	end
	if blood ~= nil then
		t.checkTrue(
			blood:GetAttribute("Brightness") == 1.6,
			"Blood Moon stored, not live",
			"1.6",
			tostring(blood:GetAttribute("Brightness"))
		)
		t.checkTrue(
			blood:GetAttribute("RemoteBrightnessScale") == 0.85,
			"Blood Moon remote scale",
			"0.85",
			tostring(blood:GetAttribute("RemoteBrightnessScale"))
		)
	end
	local function nearNum(inst: any, key: string, expected: number, label: string)
		if inst == nil then
			return
		end
		local actual = inst:GetAttribute(key)
		t.checkTrue(
			type(actual) == "number" and math.abs(actual - expected) < 0.001,
			label,
			tostring(expected),
			tostring(actual)
		)
	end
	local rain = if pebble ~= nil then pebble:FindFirstChild("Rain") else nil
	local wind = if pebble ~= nil then pebble:FindFirstChild("Wind") else nil
	local sun = if pebble ~= nil then pebble:FindFirstChild("Sunshower") else nil
	local tide = if pebble ~= nil then pebble:FindFirstChild("GoldenTide") else nil
	nearNum(rain, "Brightness", 2.604, "Pebble rain brightness")
	nearNum(rain, "SunRays_Intensity", 0, "Pebble rain sunrays")
	nearNum(rain, "Atmosphere_Haze", 0.8, "Pebble rain haze")
	nearNum(wind, "Atmosphere_Haze", 0.5, "Pebble wind haze")
	nearNum(wind, "Atmosphere_Glare", 0, "Pebble wind glare")
	nearNum(sun, "SunRays_Intensity", 0.08, "Pebble sunshower rays")
	nearNum(sun, "Brightness", 3.317, "Pebble sunshower brightness")
	nearNum(tide, "Bloom_Intensity", 0.5, "Pebble golden tide bloom")
	local mistFolder = if presets ~= nil then presets:FindFirstChild("MistwoodLake") else nil
	local glacierFolder = if presets ~= nil then presets:FindFirstChild("GlacierMirror") else nil
	nearNum(
		if mistFolder ~= nil then mistFolder:FindFirstChild("Sunshower") else nil,
		"SunRays_Intensity",
		0.035,
		"Mistwood sunshower rays"
	)
	nearNum(
		if glacierFolder ~= nil then glacierFolder:FindFirstChild("Sunshower") else nil,
		"SunRays_Intensity",
		0.02,
		"Glacier sunshower rays"
	)
	nearNum(
		if glacierFolder ~= nil then glacierFolder:FindFirstChild("GoldenTide") else nil,
		"Bloom_Intensity",
		1.05,
		"Glacier golden tide bloom cap"
	)
	if presets ~= nil then
		t.checkTrue(
			presets:GetAttribute("TransitionWeather") == 2,
			"weather transition",
			"2",
			tostring(presets:GetAttribute("TransitionWeather"))
		)
		t.checkTrue(
			presets:GetAttribute("TransitionFog") == 3,
			"fog transition",
			"3",
			tostring(presets:GetAttribute("TransitionFog"))
		)
		t.checkTrue(
			presets:GetAttribute("TransitionBloodMoon") == 3,
			"blood moon transition",
			"3",
			tostring(presets:GetAttribute("TransitionBloodMoon"))
		)
	end
	local atmo = must(built.lighting, "Atmosphere")
	if atmo ~= nil then
		t.checkTrue(
			math.abs(atmo.Density - 0.28) < 0.001,
			"live atmosphere is Pebble Clear",
			"0.28",
			tostring(atmo.Density)
		)
	end
	must(built.lighting, "Bloom")
	must(built.lighting, "ColorCorrection")
	must(built.lighting, "SunRays")

	local names = { "Stud_Universal", "Stud_NoGrid", "Stud_Weld", "Stud_Studs" }
	for _, name in names do
		local variant = built.materials:FindFirstChild(name)
		t.checkTrue(variant ~= nil, "variant " .. name, "present", "missing")
		if variant ~= nil then
			t.checkTrue(
				variant.BaseMaterial == roblox.Enum.Material.Plastic,
				name .. " base",
				"Plastic",
				tostring(variant.BaseMaterial)
			)
			t.checkTrue(
				variant.ColorMap == "rbxassetid://72288327659071",
				name .. " colormap",
				"rbxassetid://72288327659071",
				tostring(variant.ColorMap)
			)
			t.checkTrue(
				variant.NormalMap == "rbxassetid://74790352212995",
				name .. " normalmap",
				"rbxassetid://74790352212995",
				tostring(variant.NormalMap)
			)
			t.checkTrue(
				variant:GetAttribute("TODO") == nil,
				name .. " TODO",
				"cleared",
				tostring(variant:GetAttribute("TODO"))
			)
		end
	end

	local lily = false
	local reed = false
	local grass, pollen, lantern = 0, 0, 0
	for _, inst in map:GetDescendants() do
		if inst:HasTag("SwayLily") then
			lily = true
		end
		if inst:HasTag("SwayReed") then
			reed = true
			if inst.Name == "Grass" then
				grass += 1
			end
		end
		if inst.Name == "Pollen" and inst:HasTag("NightGlow") then
			pollen += 1
		end
		if inst:IsA("Model") and inst:HasTag("SwayLantern") then
			lantern += 1
		end
	end
	t.checkTrue(grass > 0, "swaying grass", "> 0", tostring(grass))
	t.checkTrue(pollen > 0, "night flower accents", "> 0", tostring(pollen))
	t.checkTrue(lantern > 0, "swaying lanterns", "> 0", tostring(lantern))
	t.checkTrue(lily, "lily pads are tagged", "SwayLily", "missing")
	t.checkTrue(reed, "reeds are tagged", "SwayReed", "missing")
end
