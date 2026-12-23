--!strict

-- Hub stays at or under the mobile part cap. Names and tags the client looks up stay put.

local roblox = require("@lune/roblox")

local PLASTIC = roblox.Enum.Material.Plastic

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

local function must(t: any, parent: any, name: string): any
	local inst = if parent ~= nil then parent:FindFirstChild(name) else nil
	t.checkTrue(inst ~= nil, "has " .. name, "present", "missing")
	return inst
end

-- any: runner harness from tests/run.luau.
return function(t: any)
	local PlotLayout = t.load("common/server/PlotLayout.luau")
	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	local hub = if map ~= nil then map:FindFirstChild("Hub") else nil
	local hubParts = partsOf(hub)
	-- map v2: hub cap is 1,100.
	t.checkTrue(hubParts > 0 and hubParts <= 1100, "hub parts", "1..1100", tostring(hubParts))
	t.checkTrue(hubParts == built.counts.hub, "hub count", tostring(hubParts), tostring(built.counts.hub))
	-- map v4: the scenic banks are gone; the perimeter wall and the night set have their own caps.
	t.checkTrue(
		built.counts.perimeter > 0 and built.counts.perimeter <= 1400,
		"perimeter parts",
		"1..1400",
		tostring(built.counts.perimeter)
	)
	t.checkTrue(
		built.counts.night > 0 and built.counts.night <= 500,
		"night parts",
		"1..500",
		tostring(built.counts.night)
	)
	if hub == nil or map == nil then
		return
	end

	t.checkTrue(hub:FindFirstChild("SkipDisplay") == nil, "SkipDisplay removed", "absent", "present")
	local skipBeams = 0
	for _, desc in hub:GetDescendants() do
		if desc.Name == "SkipBeam" then
			skipBeams += 1
		end
	end
	t.checkTrue(skipBeams == 0, "SkipBeam removed", "0", tostring(skipBeams))

	local bare = 0
	for _, desc in hub:GetDescendants() do
		if desc:IsA("BasePart") and desc.Material == PLASTIC then
			local variant = desc.MaterialVariant
			if type(variant) ~= "string" or string.sub(variant, 1, 5) ~= "Stud_" then
				bare += 1
			end
		end
	end
	t.checkTrue(bare == 0, "hub plastic keeps stud variants", "0", tostring(bare))

	local pond = must(t, hub, "PebblePond")
	for _, name in
		{
			"Water",
			"LakeStart_PebblePond",
			"LakeDir_PebblePond",
			"ZoneBuoy_Near",
			"ZoneBuoy_Mid",
			"ZoneBuoy_Far",
			"ZoneBuoy_Shore",
		}
	do
		must(t, pond, name)
	end
	local bird = must(t, hub, "SpotBird")
	local birdSpot = if bird ~= nil then bird:FindFirstChild("Spot") else nil
	t.checkTrue(birdSpot ~= nil and birdSpot:IsA("Attachment"), "bird Spot", "Attachment", "missing")

	local shops = must(t, hub, "Shops")
	local shopGlyphs = 0
	for _, name in { "Shop_Stones", "Shop_Launchers", "Shop_TankDecor" } do
		local stall = must(t, shops, name)
		if stall ~= nil then
			for _, desc in stall:GetDescendants() do
				if desc.Name == "Glyph" then
					shopGlyphs += 1
				end
			end
		end
	end
	t.checkTrue(shopGlyphs >= 19, "shop 3D letters", ">=19", tostring(shopGlyphs))

	local boards = must(t, hub, "Boards")
	must(t, boards, "EventBoard")
	for _, name in { "Board_LongestChain", "Board_AquariumValue", "Board_RarestCatch", "Board_TopAquariums" } do
		local board = must(t, boards, name)
		local sign = if board ~= nil then board:FindFirstChild("Sign", true) else nil
		local lines = if sign ~= nil then sign:FindFirstChild("Lines") else nil
		t.checkTrue(lines ~= nil and lines:FindFirstChild("Row1") ~= nil, name .. " rows", "Row1", "missing")
	end
	local gates = must(t, hub, "Gates")
	for _, name in { "Travel_PebblePond", "Travel_MistwoodLake", "Travel_GlacierMirror" } do
		must(t, gates, name)
	end

	local plots = must(t, hub, "Plots")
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
		local plot = must(t, plots, "Plot" .. tostring(index))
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
					"PlotSign" .. tostring(index),
					"IncomeBadge" .. tostring(index),
					"UpgradeSign" .. tostring(index),
				}
			do
				must(t, plot, name)
			end
			for spot = 1, 6 do
				must(t, plot, "DecorSpot" .. tostring(spot))
			end
			local sign = plot:FindFirstChild("PlotSign" .. tostring(index))
			local title = if sign ~= nil then sign:FindFirstChild("Title", true) else nil
			t.checkTrue(title ~= nil, "PlotSign title " .. tostring(index), "Title", "missing")
			local badge = plot:FindFirstChild("IncomeBadge" .. tostring(index))
			local rate = if badge ~= nil then badge:FindFirstChild("Rate", true) else nil
			t.checkTrue(rate ~= nil, "income Rate " .. tostring(index), "Rate", "missing")
		end
	end

	local lookup = must(t, built.workspace, "Plots")
	t.checkTrue(
		lookup == nil or lookup:FindFirstChild("Plot5") == nil,
		"lookup Plot5 does not exist",
		"absent",
		"present"
	)
	for index = 1, PlotLayout.plots do
		local proxy = if lookup ~= nil then lookup:FindFirstChild("Plot" .. tostring(index)) else nil
		local spawn = if proxy ~= nil then proxy:FindFirstChild("DockSpawn") else nil
		t.checkTrue(
			spawn ~= nil and spawn:IsA("BasePart"),
			"lookup DockSpawn " .. tostring(index),
			"BasePart",
			"missing"
		)
	end

	-- map v4: no Mistwood or Glacier bank models; the owl spot lives in the backdrop.
	t.checkTrue(map:FindFirstChild("MistwoodLake") == nil, "Mistwood bank removed", "absent", "present")
	t.checkTrue(map:FindFirstChild("GlacierMirror") == nil, "Glacier bank removed", "absent", "present")
	local owl = map:FindFirstChild("SpotOwl", true)
	local owlSpot = if owl ~= nil then owl:FindFirstChild("Spot") else nil
	t.checkTrue(owlSpot ~= nil and owlSpot:IsA("Attachment"), "owl Spot", "Attachment", "missing")

	local found: { [string]: boolean } = {}
	local assets = t.load("common/shared/Config/WorldModels.luau")
	local placed: { [string]: boolean } = {}
	t.worldBuild.verifyClearance(map)
	local panes = 0
	for _, desc in map:GetDescendants() do
		local inscription = desc:GetAttribute("Inscription")
		if inscription then
			found[inscription] = true
		end
		local key = desc:GetAttribute("WorldModel")
		if key then
			t.checkTrue(assets[key] and desc:HasTag("WorldModel"), "wired fallback " .. key)
			placed[key] = true
		end
		if desc.Name == "Pane" then
			if desc:IsDescendantOf(hub) then
				panes += 1
			end
			t.checkTrue(
				desc.Material == roblox.Enum.Material.Glass and desc.Transparency >= 0.55 and desc.Transparency <= 0.65,
				"ice glass in " .. desc.Parent.Name
			)
		end
	end
	t.assertEq(panes, 27, "16 tank panes, 8 wing windows and 3 shop windows")
	for key, asset in assets do
		t.checkTrue(placed[key] and asset.file == key .. ".fbx", "map uses " .. asset.file)
	end
	for _, phrase in
		{
			"Longest Chain",
			"Aquarium Value",
			"Rarest Catch",
			"Top Aquariums",
			"Plinkwillow Lake",
			"Blinkfrost Lake",
			"Pebble Pond",
			"Golden Tide",
		}
	do
		t.checkTrue(found[phrase] == true, "label " .. phrase, "present", "missing")
	end

	local lily = false
	local reed = false
	for _, inst in map:GetDescendants() do
		if inst:HasTag("SwayLily") then
			lily = true
		end
		if inst:HasTag("SwayReed") then
			reed = true
		end
	end
	t.checkTrue(lily, "SwayLily", "tagged", "missing")
	t.checkTrue(reed, "SwayReed", "tagged", "missing")

	local landmark = must(t, hub, "HubLandmark")
	local anchor = if landmark ~= nil then landmark.PrimaryPart else nil
	if anchor ~= nil then
		local pos = anchor.Position
		t.checkTrue(
			math.abs(pos.X) < 0.02 and math.abs(pos.Y) < 0.02 and math.abs(pos.Z - 740) < 0.02,
			"landmark at far shore",
			"0,0,740",
			string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
		)
		t.checkTrue(
			anchor.CFrame.LookVector.Z < -0.9,
			"landmark faces docks",
			"<-0.9",
			tostring(anchor.CFrame.LookVector.Z)
		)
	end
end
