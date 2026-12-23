--!strict

-- Map v3: walled bases, pond regions, relief, and the part budgets.

local roblox = require("@lune/roblox")

local function aabb(part: any): (number, number, number, number, number, number)
	local cf = part.CFrame
	local size = part.Size
	local hx = size.X / 2
	local hy = size.Y / 2
	local hz = size.Z / 2
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, sx in { -hx, hx } do
		for _, sy in { -hy, hy } do
			for _, sz in { -hz, hz } do
				local point = cf:PointToWorldSpace(roblox.Vector3.new(sx, sy, sz))
				minX = math.min(minX, point.X)
				minY = math.min(minY, point.Y)
				minZ = math.min(minZ, point.Z)
				maxX = math.max(maxX, point.X)
				maxY = math.max(maxY, point.Y)
				maxZ = math.max(maxZ, point.Z)
			end
		end
	end
	return minX, minY, minZ, maxX, maxY, maxZ
end

local function blocked(
	root: any,
	minX: number,
	minY: number,
	minZ: number,
	maxX: number,
	maxY: number,
	maxZ: number
): string?
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") and desc.CanCollide == true then
			local ax, ay, az, bx, by, bz = aabb(desc)
			local hit = bx >= minX and ax <= maxX and by >= minY and ay <= maxY and bz >= minZ and az <= maxZ
			if hit then
				return desc.Name
			end
		end
	end
	return nil
end

-- any: runner harness from tests/run.luau.
return function(t: any)
	local PondRegions = t.load("common/shared/Config/PondRegions.luau")
	local PlotLayout = t.load("common/server/PlotLayout.luau")

	local function covered(z: number): boolean
		return PondRegions.at(-80, z) ~= nil and PondRegions.at(80, z) ~= nil
	end
	for z = 0, 700, 10 do
		t.checkTrue(covered(z), "regions cover z " .. tostring(z), "both sides", "gap")
	end
	t.checkTrue(covered(700), "regions include the far edge", "covered", "gap")
	local frost = PondRegions.at(0, 600)
	local mist = PondRegions.at(-1, 600)
	t.assertEq(if frost ~= nil then frost.id else "", "frost", "x = 0 in the last band is Wickgulp (frost id)")
	t.assertEq(if mist ~= nil then mist.id else "", "mist", "west of 0 in the last band is Fryshade (mist id)")
	local reeds = PondRegions.at(0, 140)
	local shallows = PondRegions.at(0, 139)
	t.assertEq(if reeds ~= nil then reeds.id else "", "reeds", "z = 140 starts Lily Reeds")
	t.assertEq(if shallows ~= nil then shallows.id else "", "shallows", "z = 139 stays Pebble Shallows")
	t.assertEq(PondRegions.at(0, 701), nil, "past the lake is not a region")
	for _, row in PondRegions.regions do
		t.assertEq(row.mechanicsHook, "visual", row.id .. " hook is visual only")
	end

	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	local hub = if map ~= nil then map:FindFirstChild("Hub") else nil
	local plots = if hub ~= nil then hub:FindFirstChild("Plots") else nil
	local pond = if hub ~= nil then hub:FindFirstChild("PebblePond") else nil
	local water = if pond ~= nil then pond:FindFirstChild("Water") else nil
	if water ~= nil then
		local surface = water.Position.Y + water.Size.Y / 2
		t.checkTrue(math.abs(surface + 0.88) < 0.01, "water below bank", "-0.88", tostring(surface))
	end

	local names = {
		"Dock",
		"DockSpawn",
		"ShoreRail",
		"AquariumHouse",
		"TankOrigin",
		"VisitPoint",
		"Fence",
	}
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
		local plot = if plots ~= nil then plots:FindFirstChild("Plot" .. tostring(index)) else nil
		t.checkTrue(plot ~= nil, "Plot" .. tostring(index), "present", "missing")
		if plot ~= nil then
			for _, name in names do
				t.checkTrue(
					plot:FindFirstChild(name) ~= nil,
					"Plot" .. tostring(index) .. " " .. name,
					"present",
					"missing"
				)
			end
			for spot = 1, 6 do
				t.checkTrue(
					plot:FindFirstChild("DecorSpot" .. tostring(spot)) ~= nil,
					"DecorSpot" .. tostring(spot),
					"present",
					"missing"
				)
			end
			t.checkTrue(plot:FindFirstChild("PlotSign" .. tostring(index)) ~= nil, "PlotSign", "present", "missing")
			t.checkTrue(
				plot:FindFirstChild("IncomeBadge" .. tostring(index)) ~= nil,
				"IncomeBadge",
				"present",
				"missing"
			)
			t.checkTrue(
				plot:FindFirstChild("UpgradeSign" .. tostring(index)) ~= nil,
				"UpgradeSign",
				"present",
				"missing"
			)
			local x, y, z = PlotLayout.spawn(index)
			local spawn = plot:FindFirstChild("DockSpawn")
			if spawn ~= nil then
				local pos = spawn.Position
				t.checkTrue(
					math.abs(pos.X - x) < 0.02 and math.abs(pos.Y - y) < 0.02 and math.abs(pos.Z - z) < 0.02,
					"DockSpawn " .. tostring(index),
					string.format("%.1f,%.1f,%.1f", x, y, z),
					string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
				)
				t.checkTrue(
					spawn.CFrame.LookVector.Z > 0.9,
					"DockSpawn faces +Z",
					">0.9",
					tostring(spawn.CFrame.LookVector.Z)
				)
			end
			local vx, vy, vz, ox, oy, oz = PlotLayout.tank(index)
			local visit = plot:FindFirstChild("VisitPoint")
			local origin = plot:FindFirstChild("TankOrigin")
			if visit ~= nil then
				local pos = visit.Position
				t.checkTrue(
					math.abs(pos.X - vx) < 0.02 and math.abs(pos.Y - vy) < 0.02 and math.abs(pos.Z - vz) < 0.02,
					"VisitPoint " .. tostring(index),
					string.format("%.1f,%.1f,%.1f", vx, vy, vz),
					string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
				)
			end
			if origin ~= nil then
				local pos = origin.Position
				t.checkTrue(
					math.abs(pos.X - ox) < 0.02 and math.abs(pos.Y - oy) < 0.02 and math.abs(pos.Z - oz) < 0.02,
					"TankOrigin " .. tostring(index),
					string.format("%.1f,%.1f,%.1f", ox, oy, oz),
					string.format("%.2f,%.2f,%.2f", pos.X, pos.Y, pos.Z)
				)
			end
			local fence = plot:FindFirstChild("Fence")
			local walls = 0
			local entrance = if fence ~= nil then fence:GetAttribute("EntranceStuds") else nil
			if fence ~= nil then
				for _, desc in fence:GetDescendants() do
					if desc.Name == "Wall" and desc:IsA("BasePart") and desc.CanCollide == true then
						walls += 1
					end
				end
			end
			t.checkTrue(walls >= 4, "plot " .. tostring(index) .. " walls", ">=4", tostring(walls))
			t.checkTrue(type(entrance) == "number" and entrance >= 6, "entrance gap", ">=6", tostring(entrance))
			local door = blocked(plot, x - 3, 0.45, -64.4, x + 3, 4, -62.4)
			t.checkTrue(door == nil, "entrance walkable " .. tostring(index), "clear", tostring(door))
			-- Above the dock deck. The plank itself is the walkway, so the check starts over it.
			local mouth = blocked(plot, x - 6, 1.2, -18, x + 6, 3, -2)
			t.checkTrue(mouth == nil, "dock opening " .. tostring(index), "clear", tostring(mouth))
		end
	end

	local regions = if pond ~= nil then pond:FindFirstChild("Regions") else nil
	t.checkTrue(regions ~= nil, "pond regions folder", "present", "missing")
	if regions ~= nil then
		for _, row in PondRegions.regions do
			local model = regions:FindFirstChild(row.id)
			t.checkTrue(model ~= nil, "region " .. row.id, "present", "missing")
			local boundaries = 0
			if model ~= nil then
				local minZ = model:GetAttribute("MinZ")
				local maxZ = model:GetAttribute("MaxZ")
				t.assertEq(minZ, row.minZ, row.id .. " min Z")
				t.assertEq(maxZ, row.maxZ, row.id .. " max Z")
				for _, desc in model:GetDescendants() do
					if desc.Name == "Boundary" and desc:IsA("BasePart") then
						boundaries += 1
						t.checkTrue(
							desc.CanCollide == false and desc.CanQuery == false,
							"boundary passive",
							"no collide",
							desc.Name
						)
					end
				end
			end
			t.checkTrue(boundaries > 0, row.id .. " boundaries", ">0", tostring(boundaries))
		end
	end

	local lane = if map ~= nil then blocked(map, -110, 0.05, 2, 110, 30, 698) else "missing map"
	t.checkTrue(lane == nil, "throw lane clear above the water", "clear", tostring(lane))

	local function scanTops(root: any, limit: number, label: string)
		if root == nil then
			t.checkTrue(false, label, "present", "missing")
			return
		end
		local highest = 0
		for _, desc in root:GetDescendants() do
			if desc:IsA("BasePart") then
				local _, _, _, _, maxY = aabb(desc)
				highest = math.max(highest, maxY)
				local rise = desc:GetAttribute("StepRise")
				if type(rise) == "number" then
					t.checkTrue(rise <= 1, label .. " step", "<=1", tostring(rise))
				end
			end
		end
		t.checkTrue(highest <= limit, label .. " height", "<=" .. tostring(limit), tostring(highest))
	end
	scanTops(if hub ~= nil then hub:FindFirstChild("Relief") else nil, 6.05, "plaza relief")
	scanTops(if hub ~= nil then hub:FindFirstChild("Platforms") else nil, 2.05, "platforms")
	-- map v4: no Glacier/Mistwood banks; their relief and ice cliffs are gone with them.
	t.checkTrue(map ~= nil and map:FindFirstChild("GlacierMirror") == nil, "no Glacier bank", "absent", "present")
	t.checkTrue(map ~= nil and map:FindFirstChild("MistwoodLake") == nil, "no Mistwood bank", "absent", "present")

	local gates = if hub ~= nil then hub:FindFirstChild("Gates") else nil
	for _, name in { "Travel_PebblePond", "Travel_MistwoodLake", "Travel_GlacierMirror" } do
		t.checkTrue(gates ~= nil and gates:FindFirstChild(name) ~= nil, name, "present", "missing")
	end
	local boards = if hub ~= nil then hub:FindFirstChild("Boards") else nil
	for _, name in
		{ "Board_LongestChain", "Board_AquariumValue", "Board_RarestCatch", "Board_TopAquariums", "EventBoard" }
	do
		t.checkTrue(boards ~= nil and boards:FindFirstChild(name) ~= nil, name, "present", "missing")
	end
	t.checkTrue(hub ~= nil and hub:FindFirstChild("HubLandmark") ~= nil, "HubLandmark", "present", "missing")
	local shops = if hub ~= nil then hub:FindFirstChild("Shops") else nil
	t.checkTrue(shops ~= nil and shops:FindFirstChild("Shop_Stones") ~= nil, "Shop_Stones", "present", "missing")
	local zones = if map ~= nil then map:FindFirstChild("Zones") else nil
	for _, id in { "Hub", "PebblePond" } do
		t.checkTrue(zones ~= nil and zones:FindFirstChild(id) ~= nil, "zone " .. id, "present", "missing")
	end
	local buoys = 0
	if pond ~= nil then
		for _, desc in pond:GetDescendants() do
			if desc:IsA("Model") and string.sub(desc.Name, 1, 9) == "ZoneBuoy_" then
				buoys += 1
			end
		end
	end
	t.checkTrue(buoys == 12, "zone buoy rings", "12", tostring(buoys))

	t.checkTrue(built.counts.hub > 0 and built.counts.hub <= 1100, "hub budget", "<=1100", tostring(built.counts.hub))
	t.checkTrue(built.counts.total < 15000, "map budget", "<15000", tostring(built.counts.total))
	for _, name in PondRegions.textureNames do
		t.checkTrue(PondRegions.ready(name), "stud tile wired: " .. name, "asset ids set", "missing")
	end
end
