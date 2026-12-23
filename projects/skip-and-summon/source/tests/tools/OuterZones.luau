--!strict

-- Check the full rotated extents, including the narrow ends of the stepped shores.
local function checkBounds(part: any, bounds: any)
	local x, y, z, xx, xy, xz, yx, yy, yz, zx, zy, zz = part.CFrame:GetComponents()
	local half = part.Size * 0.5
	local function extent(a: number, b: number, c: number): number
		return math.abs(a) * half.X + math.abs(b) * half.Y + math.abs(c) * half.Z
	end
	local dx, dy, dz = extent(xx, xy, xz), extent(yx, yy, yz), extent(zx, zy, zz)
	local name = part:GetFullName()
	assert(x - dx >= bounds.minX and x + dx <= bounds.maxX, name)
	assert(z - dz >= math.max(860, bounds.minZ) and z + dz <= bounds.maxZ, name)
	assert(z - dz > 910 or math.abs(x) - dx > 40 or y - dy > 160, name .. " overlaps Howl")
	local mx = math.max(0, math.abs(x) - dx)
	local my = math.max(0, math.abs(y - 240) - dy)
	local mz = math.max(0, math.abs(z - 1060) - dz)
	assert(mx * mx + my * my + mz * mz >= 75 * 75, name .. " overlaps moon")
end

-- Both sides of the Howl must lead onto uninterrupted water and then the abyss floor.
local function checkCoast(parts: { any }, x: number)
	local edge = 860
	for _, part in parts do
		if math.abs(part.CFrame.X - x) <= part.Size.X / 2 then
			local half = part.Size.Z / 2
			assert(part.CFrame.Z - half == edge, "gap or overlap at z " .. edge)
			edge = part.CFrame.Z + half
		end
	end
	assert(edge == 2450, "incomplete outer coast")
end

return function(t: any)
	local lakes = t.load("common/shared/Config/Lakes.luau").later
	local zones = t.outerZones
	local outer = t.worldBuild.build().workspace.Map.Outer
	t.assertEq(#zones, #lakes, "one outer zone per later lake")
	t.assertEq(#outer:GetChildren(), 3, "three outer models")
	local lastZ = 850
	local parts = 0
	local coastBounds = { minX = -640, maxX = 640, minZ = 860, maxZ = 2450 }
	local surface: { any } = {}
	for i, lake in lakes do
		local zone = zones[i]
		local key = lake.key
		t.assertEq(zone.lakeId, lake.id, key .. " id")
		t.assertEq(zone.key, key, key .. " key")
		t.assertEq(zone.locked, true, key .. " locked in config")
		local bounds = zone.rect
		local shore = -6 + lake.zoneStuds.shore
		t.assertEq(shore >= bounds.minZ and shore <= bounds.maxZ, true, key .. " shore in bounds")
		t.assertEq(bounds.minZ > lastZ, true, key .. " beyond previous zone")
		lastZ = bounds.maxZ

		local model = outer:FindFirstChild(key)
		t.assertEq(model ~= nil and model:IsA("Model"), true, key .. " model")
		t.assertEq(model:GetAttribute("LakeId"), lake.id, key .. " LakeId")
		t.assertEq(model:GetAttribute("Locked"), true, key .. " Locked")
		t.assertEq(model:GetAttribute("DisplayName"), lake.name, key .. " DisplayName")
		t.assertEq(#zone.districts >= 3, true, key .. " district count")
		for _, district in zone.districts do
			t.assertEq(model:FindFirstChild(district.id) ~= nil, true, key .. " " .. district.id)
		end
		-- The shared sea and abyss continue beyond the playable lake rectangles.
		local coast = model:FindFirstChild("Coast")
		t.assertEq(coast ~= nil, true, key .. " coast")
		local count = 0
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				assert(part.Anchored and not part.CanCollide and not part.CanQuery, part:GetFullName())
				if part:IsDescendantOf(coast) then
					checkBounds(part, coastBounds)
					if part.Name == "Water" or part.Name == "Obsidian" then
						table.insert(surface, part)
					end
				else
					checkBounds(part, bounds)
				end
				count += 1
			end
		end
		t.assertEq(count > 0, true, key .. " scenery")
		parts += count
	end
	table.sort(surface, function(a, b)
		return a.CFrame.Z < b.CFrame.Z
	end)
	checkCoast(surface, -400)
	checkCoast(surface, 400)
	t.checkTrue(parts <= 5000, "outer part budget", "<=5000", tostring(parts))
end
