--!strict

-- Map v2 layout: pond, pitch, tanks, zones, buoys, props, and part budgets.

local fs = require("@lune/fs")

local function weightSum(weights: any): number
	return weights.Hub + weights.PebblePond
end

-- any: runner harness from tests/run.luau.
return function(t: any)
	local ZoneMap = t.load("common/shared/Util/ZoneMap.luau")
	local PlotLayout = t.load("common/server/PlotLayout.luau")

	local hub = ZoneMap.zoneAt(0, -90)
	t.assertEq(hub.zone, "Hub", "plaza centre is the hub")
	local pond = ZoneMap.zoneAt(0, 350)
	t.assertEq(pond.zone, "PebblePond", "pond centre is Pebble Pond")
	local shore = ZoneMap.zoneAt(0, 740)
	t.assertEq(shore.zone, "PebblePond", "far shore stays Pebble Pond")
	-- map v4: the side banks are inside the wall and belong to the pond.
	local mist = ZoneMap.zoneAt(-190, 300)
	t.assertEq(mist.zone, "PebblePond", "west bank is Pebble Pond")
	local ice = ZoneMap.zoneAt(190, 300)
	t.assertEq(ice.zone, "PebblePond", "east bank is Pebble Pond")
	t.assertEq(#ZoneMap.ids, 2, "two zones: Hub and PebblePond")
	t.assertEq(ZoneMap.zoneAt(0 / 0, 0).zone, "Hub", "NaN falls back to the hub")

	local gap = ZoneMap.zoneAt(0, -10)
	t.checkTrue(gap.weights.Hub > 0.2, "dock gap keeps the hub", ">0.2", tostring(gap.weights.Hub))
	t.checkTrue(gap.weights.PebblePond > 0.2, "dock gap keeps the pond", ">0.2", tostring(gap.weights.PebblePond))
	t.assertNear(weightSum(gap.weights), 1, 1e-6, "dock gap weights sum to 1")
	t.assertNear(weightSum(hub.weights), 1, 1e-6, "hub weights sum to 1")
	t.assertNear(weightSum(mist.weights), 1, 1e-6, "bank weights sum to 1")

	local prev = ZoneMap.zoneAt(0, -80)
	for z = -78, 40, 2 do
		local sample = ZoneMap.zoneAt(0, z)
		t.assertNear(weightSum(sample.weights), 1, 1e-6, "weights stay normalised")
		for _, id in ZoneMap.ids do
			local delta = math.abs(sample.weights[id] - prev.weights[id])
			t.checkTrue(delta < 0.2, "zone blend stays continuous", "<0.2", string.format("%s %.3f", id, delta))
		end
		prev = sample
	end

	t.assertEq(PlotLayout.plots, 4, "four plots")
	t.assertEq(PlotLayout.pitch, 64, "plot pitch is 64")
	t.assertEq(PlotLayout.dockX(1), -96, "plot 1 X")
	t.assertEq(PlotLayout.dockX(4), 96, "plot 4 X")

	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	local hubModel = if map ~= nil then map:FindFirstChild("Hub") else nil
	local pondModel = if hubModel ~= nil then hubModel:FindFirstChild("PebblePond") else nil
	local water = if pondModel ~= nil then pondModel:FindFirstChild("Water") else nil
	t.checkTrue(water ~= nil, "pond water", "present", "missing")
	if water ~= nil then
		local size = water.Size
		local area = size.X * size.Z
		t.checkTrue(
			math.abs(size.X - 320) < 0.05 and math.abs(size.Z - 700) < 0.05,
			"pond is 320 x 700",
			"320 x 700",
			string.format("%.1f x %.1f", size.X, size.Z)
		)
		-- Old pond was 140 x 150 = 21,000. Map v2 is at least 8x that.
		t.checkTrue(area >= 8 * 21000, "pond area grew", ">=168000", tostring(area))
	end

	local plots = if hubModel ~= nil then hubModel:FindFirstChild("Plots") else nil
	local plot = if plots ~= nil then plots:FindFirstChild("Plot1") else nil
	local dock = if plot ~= nil then plot:FindFirstChild("Dock") else nil
	if dock ~= nil then
		t.checkTrue(
			math.abs(dock.Size.X - 16) < 0.05 and math.abs(dock.Size.Z - 20) < 0.05,
			"dock is 16 x 20",
			"16 x 20",
			string.format("%.1f x %.1f", dock.Size.X, dock.Size.Z)
		)
		t.checkTrue(
			dock:GetAttribute("PropId") == "dock_large",
			"dock prop id",
			"dock_large",
			tostring(dock:GetAttribute("PropId"))
		)
	end
	local house = if plot ~= nil then plot:FindFirstChild("AquariumHouse") else nil
	t.checkTrue(
		house ~= nil and house:GetAttribute("PropId") == "tank_glass_large",
		"tank prop id",
		"tank_glass_large",
		tostring(if house ~= nil then house:GetAttribute("PropId") else "missing")
	)
	local panes = 0
	local span = 0
	if house ~= nil then
		for _, desc in house:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name == "Pane" then
				panes += 1
				t.checkTrue(math.abs(desc.Size.Y - 14) < 0.05, "tank wall height", "14", tostring(desc.Size.Y))
				span = math.max(span, desc.Size.X, desc.Size.Z)
			end
		end
	end
	t.checkTrue(panes == 4, "four tank panes", "4", tostring(panes))
	t.checkTrue(span > 15 and span <= 16, "tank footprint span", "16", tostring(span))
	local visit = if plot ~= nil then plot:FindFirstChild("VisitPoint") else nil
	local origin = if plot ~= nil then plot:FindFirstChild("TankOrigin") else nil
	if visit ~= nil and origin ~= nil then
		local delta = visit.Position - origin.Position
		local dist = math.sqrt(delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z)
		t.checkTrue(dist <= 30, "visit stays inside the shell", "<=30", tostring(dist))
	end

	local zones = if map ~= nil then map:FindFirstChild("Zones") else nil
	for _, id in { "Hub", "PebblePond" } do
		local volume = if zones ~= nil then zones:FindFirstChild(id) else nil
		t.checkTrue(volume ~= nil, "zone volume " .. id, "present", "missing")
		if volume ~= nil then
			t.checkTrue(
				volume:GetAttribute("AmbientCue") == id,
				"ambient cue " .. id,
				id,
				tostring(volume:GetAttribute("AmbientCue"))
			)
			t.checkTrue(
				volume.CanCollide == false and volume.CanQuery == false,
				"zone volume is passive",
				"no collide, no query",
				string.format("%s/%s", tostring(volume.CanCollide), tostring(volume.CanQuery))
			)
		end
	end

	local expectedZ = {
		[1] = { 60, 105, 142.5, 148 },
		[2] = { 140, 245, 332.5, 340 },
		[3] = { 260, 455, 617.5, 630 },
	}
	local seen = { {}, {}, {} }
	if pondModel ~= nil then
		for _, desc in pondModel:GetDescendants() do
			if desc:IsA("Model") and string.sub(desc.Name, 1, 9) == "ZoneBuoy_" then
				local lakeId = desc:GetAttribute("LakeId")
				local sumZ = 0
				local beads = 0
				local hidden = true
				local shown = true
				for _, part in desc:GetDescendants() do
					if part:IsA("BasePart") then
						sumZ += part.Position.Z
						beads += 1
						if part.Transparency < 0.99 then
							hidden = false
						end
						if part.Transparency > 0.01 then
							shown = false
						end
					end
				end
				t.checkTrue(beads == 6, "buoy beads", "6", tostring(beads))
				t.checkTrue(type(lakeId) == "number", "buoy lake", "1..3", tostring(lakeId))
				if type(lakeId) == "number" and beads > 0 then
					local z = sumZ / beads
					local bucket = seen[lakeId]
					if bucket ~= nil then
						table.insert(bucket, z)
					end
					if lakeId == 1 then
						t.checkTrue(shown, "lake 1 buoys are visible", "opaque", "hidden")
					else
						t.checkTrue(hidden, "other lake buoys start hidden", "transparent", tostring(lakeId))
					end
				end
			end
		end
	end
	for lakeId, want in expectedZ do
		local got = seen[lakeId]
		t.checkTrue(
			got ~= nil and #got == 4,
			"buoy set " .. tostring(lakeId),
			"4",
			tostring(if got ~= nil then #got else 0)
		)
		if got ~= nil then
			table.sort(got)
			local sorted = table.clone(want)
			table.sort(sorted)
			for index, z in sorted do
				local actual = got[index]
				t.checkTrue(
					actual ~= nil and math.abs(actual - z) < 0.2,
					"buoy Z lake " .. tostring(lakeId),
					tostring(z),
					tostring(actual)
				)
			end
		end
	end

	local props = 0
	if map ~= nil then
		for _, desc in map:GetDescendants() do
			local tagged = desc:GetAttribute("PropId") ~= nil and (desc:IsA("Model") or desc.Name == "Dock")
			local placed = desc:IsA("Model") and string.sub(desc.Name, 1, 5) == "Prop_"
			if tagged or placed then
				props += 1
				t.checkTrue(type(desc:GetAttribute("PropId")) == "string", "prop id", "string", desc.Name)
				t.checkTrue(type(desc:GetAttribute("Zone")) == "string", "prop zone", "string", desc.Name)
				local anchor = false
				for _, child in desc:GetDescendants() do
					if child.Name == "Anchor" and child:IsA("Attachment") then
						anchor = true
						break
					end
				end
				t.checkTrue(anchor, "prop anchor", "Attachment", desc.Name)
				if placed then
					local parts = 0
					for _, child in desc:GetDescendants() do
						if child:IsA("BasePart") then
							parts += 1
						end
					end
					t.checkTrue(parts <= 6, "prop part cap", "<=6", string.format("%s %d", desc.Name, parts))
				end
			end
		end
	end
	t.checkTrue(props > 0, "props were placed", ">0", tostring(props))

	-- map v4: the invisible EdgeWalls are replaced by the perimeter wall (tests/tools/Perimeter.luau).
	local edged = false
	if hubModel ~= nil then
		for _, desc in hubModel:GetDescendants() do
			if desc.Name == "EdgeWall" then
				edged = true
			end
		end
	end
	t.checkTrue(not edged, "old edge walls removed", "absent", "present")

	-- map v2 part budgets.
	t.checkTrue(built.counts.hub > 0 and built.counts.hub <= 1100, "hub budget", "<=1100", tostring(built.counts.hub))
	t.checkTrue(
		built.counts.pebble > 0 and built.counts.pebble <= 350,
		"pebble budget",
		"<=350",
		tostring(built.counts.pebble)
	)
	t.checkTrue(
		built.counts.perimeter > 0 and built.counts.perimeter <= 1400,
		"perimeter budget",
		"<=1400",
		tostring(built.counts.perimeter)
	)
	t.checkTrue(built.counts.total < 15000, "map budget", "<15000", tostring(built.counts.total))
	-- Zone themes are data: every zone has a theme row, and placed prop ids exist in art/models/env.
	local Zones = t.load("common/shared/Config/Zones.luau")
	for _, id in ZoneMap.ids do
		local theme = Zones.themes[id]
		t.checkTrue(theme ~= nil, "theme " .. id, "present", "missing")
		if theme ~= nil then
			t.checkTrue(#theme.ground == 3 and #theme.water == 3, "theme colours " .. id, "rgb", "bad")
			t.checkTrue(
				type(theme.ambientCue) == "string" and theme.ambientCue ~= "",
				"ambient cue " .. id,
				"set",
				"missing"
			)
			t.checkTrue(type(theme.look.density) == "number", "theme look " .. id, "number", "missing")
		end
	end
	local seenProps: { [string]: boolean } = {}
	local missing = ""
	local built2 = t.worldBuild.build()
	for _, d in built2.workspace:GetDescendants() do
		local pid = d:GetAttribute("PropId")
		if type(pid) == "string" and not seenProps[pid] then
			seenProps[pid] = true
			if pid ~= "hub_landmark" and not fs.isFile("art/models/env/" .. pid .. ".fbx") then
				missing ..= pid .. " "
			end
		end
	end
	local any = next(seenProps) ~= nil
	t.checkTrue(any, "placed props carry PropId", "some", "none")
	if fs.isDir("art/models/env") then
		t.checkTrue(missing == "", "prop ids match env kit", "", missing)
	end
end
