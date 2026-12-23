--!strict

-- Map v4 perimeter: the wall is closed, capped, and everything playable sits inside it.

local roblox = require("@lune/roblox")

-- any: runner harness
return function(t: any)
	local P = t.load("common/shared/Config/Perimeter.luau")
	local PlotLayout = t.load("common/server/PlotLayout.luau")
	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	local perimeter = if map ~= nil then map:FindFirstChild("Perimeter") else nil
	t.checkTrue(perimeter ~= nil, "perimeter model", "present", "missing")
	if map == nil or perimeter == nil then
		return
	end
	t.checkTrue(
		perimeter.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Persistent,
		"perimeter streams persistent",
		"Persistent",
		tostring(perimeter.ModelStreamingMode)
	)

	-- Coverage along each side: merged intervals of colliding Wall parts (and caps) must span it.
	local function coverage(side: any, partName: string, minTop: number): (boolean, string)
		local spans = {}
		for _, desc in side:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name == partName and desc.CanCollide then
				local pos, size = desc.Position, desc.Size
				local top = pos.Y + size.Y / 2
				if top >= minTop then
					if size.X >= size.Z then
						table.insert(spans, { pos.X - size.X / 2, pos.X + size.X / 2 })
					else
						table.insert(spans, { pos.Z - size.Z / 2, pos.Z + size.Z / 2 })
					end
				end
			end
		end
		table.sort(spans, function(a, b)
			return a[1] < b[1]
		end)
		if #spans == 0 then
			return false, "none"
		end
		local reach = spans[1][2]
		local start = spans[1][1]
		for i = 2, #spans do
			if spans[i][1] > reach + 0.01 then
				return false, string.format("gap at %.2f", reach)
			end
			reach = math.max(reach, spans[i][2])
		end
		return true, string.format("%.1f..%.1f", start, reach)
	end

	local half = P.thickness / 2
	local need = {
		WallSouth = { P.minX - half, P.maxX + half },
		WallNorth = { P.minX - half, P.maxX + half },
		WallWest = { P.minZ - half, P.maxZ + half },
		WallEast = { P.minZ - half, P.maxZ + half },
	}
	for name, range in need do
		local side = perimeter:FindFirstChild(name)
		t.checkTrue(side ~= nil, name, "present", "missing")
		if side ~= nil then
			local ok, info = coverage(side, "Wall", P.height)
			t.checkTrue(ok, name .. " has no gaps", "closed", info)
			local lo, hi = string.match(info, "^(%-?[%d%.]+)%.%.(%-?[%d%.]+)$")
			t.checkTrue(
				lo ~= nil and tonumber(lo) :: number <= range[1] + 0.01 and tonumber(hi) :: number >= range[2] - 0.01,
				name .. " spans corner to corner",
				string.format("%.1f..%.1f", range[1], range[2]),
				info
			)
			local capOk, capInfo = coverage(side, "Cap", P.capTop)
			t.checkTrue(capOk, name .. " cap covers the side", "closed", capInfo)
			local cap = side:FindFirstChild("Cap")
			t.checkTrue(
				cap ~= nil and cap.Transparency >= 0.99 and cap.CanCollide and not cap.CanQuery,
				name .. " cap is invisible, collides, and ignores throws",
				"ok",
				"bad"
			)
			if cap ~= nil then
				local bottom = cap.Position.Y - cap.Size.Y / 2
				t.checkTrue(bottom <= P.height + 0.01, name .. " cap sits on the wall", "<=height", tostring(bottom))
			end
		end
	end
	for i = 1, 4 do
		local tower = perimeter:FindFirstChild("Tower" .. tostring(i))
		local cap = if tower ~= nil then tower:FindFirstChild("Cap") else nil
		t.checkTrue(cap ~= nil and cap.CanCollide, "tower " .. tostring(i) .. " capped", "cap", "missing")
	end

	-- Everything playable is inside the inner faces.
	local function insideBox(part: any, margin: number): boolean
		local pos, size = part.Position, part.Size
		local r = math.max(size.X, size.Z) / 2
		return P.inside(pos.X - r, pos.Z, margin)
			and P.inside(pos.X + r, pos.Z, margin)
			and P.inside(pos.X, pos.Z - r, margin)
			and P.inside(pos.X, pos.Z + r, margin)
	end
	local plots = built.workspace:FindFirstChild("Plots")
	local spawns = 0
	if plots ~= nil then
		for _, desc in plots:GetDescendants() do
			if desc.Name == "DockSpawn" then
				spawns += 1
				t.checkTrue(
					P.inside(desc.Position.X, desc.Position.Z, 20),
					"DockSpawn inside the wall",
					"inside",
					"outside"
				)
			end
		end
	end
	t.assertEq(spawns, PlotLayout.plots, "one DockSpawn per plot")
	t.checkTrue(plots == nil or plots:FindFirstChild("Plot5") == nil, "Plot5 does not exist", "absent", "present")
	local hub = map:FindFirstChild("Hub")
	local outside = 0
	local firstOut = ""
	if hub ~= nil then
		for _, desc in hub:GetDescendants() do
			-- Ground slabs may tuck under the wall; anything taller than a slab must be inside.
			if desc:IsA("BasePart") and desc.CanCollide and desc.Size.Y > 2.5 and not insideBox(desc, 0) then
				outside += 1
				if firstOut == "" then
					firstOut = desc:GetFullName()
				end
			end
		end
	end
	t.checkTrue(outside == 0, "hub colliders inside the wall", "0", tostring(outside) .. " " .. firstOut)
	local landmark = if hub ~= nil then hub:FindFirstChild("HubLandmark") else nil
	local bounds = if landmark ~= nil then landmark:FindFirstChild("Bounds") else nil
	t.checkTrue(bounds ~= nil and insideBox(bounds, 5), "landmark inside the wall", "inside", "outside")

	local night = map:FindFirstChild("Night")
	local bells = if night ~= nil then night:FindFirstChild("Bells") else nil
	local bellCount = 0
	if bells ~= nil then
		for _, b in bells:GetChildren() do
			bellCount += 1
			t.checkTrue(P.inside(b.Position.X, b.Position.Z, 4), b.Name .. " reachable inside", "inside", "outside")
		end
	end
	t.checkTrue(bellCount >= 3, "bell spots", ">=3", tostring(bellCount))
	local dressing = map:FindFirstChild("Dressing")
	if dressing ~= nil then
		for _, desc in dressing:GetDescendants() do
			if desc:IsA("BasePart") then
				t.checkTrue(
					P.inside(desc.Position.X, desc.Position.Z, 0),
					"dressing inside: " .. desc.Name,
					"inside",
					"outside"
				)
				-- Paths clear: no colliding dressing in a throw lane or the centre sight line.
				local inLane = math.abs(desc.Position.X) < 110 and desc.Position.Z > -20 and desc.Position.Z < 700
				t.checkTrue(
					not (inLane and desc.CanCollide),
					"dressing clear of lanes: " .. desc.Name,
					"clear",
					"blocking"
				)
			end
		end
	end

	-- Backdrop outside the wall, grounded (not floating, not buried).
	local back = map:FindFirstChild("Backdrop")
	local trees = 0
	if back ~= nil then
		for _, model in back:GetChildren() do
			if model.Name == "DeadTree" then
				trees += 1
				local root = model:FindFirstChild("Root")
				local trunk = model:FindFirstChild("Trunk")
				t.checkTrue(
					root ~= nil and not P.inside(root.Position.X, root.Position.Z, -P.thickness),
					"tree outside the wall",
					"outside",
					"inside"
				)
				if trunk ~= nil then
					local bottom = trunk.Position.Y - trunk.Size.Y / 2
					t.checkTrue(bottom > -2 and bottom < 1, "tree grounded", "-2..1", tostring(bottom))
					local top = trunk.Position.Y + trunk.Size.Y / 2
					t.checkTrue(top > P.height, "tree peeks over the wall", ">" .. tostring(P.height), tostring(top))
				end
			end
		end
	end
	t.checkTrue(trees >= 30, "dead treeline around the wall", ">=30", tostring(trees))

	-- Eyes sit on the wall crown facing in, so Eyes in the Treeline works with the wall.
	local eyes = if night ~= nil then night:FindFirstChild("Eyes") else nil
	local eyeCount = 0
	if eyes ~= nil then
		for _, pair in eyes:GetChildren() do
			local hit = pair:FindFirstChild("Hit")
			if hit ~= nil then
				eyeCount += 1
				t.checkTrue(hit.Position.Y > P.height, "eye above the wall top", ">height", tostring(hit.Position.Y))
				t.checkTrue(hit.CanQuery and not hit.CanCollide, "eye clickable, not solid", "query", "bad")
			end
		end
	end
	t.checkTrue(eyeCount >= 8, "eye pairs", ">=8", tostring(eyeCount))
end
