--!strict

-- The largest normalized footprint bounds every authored model, regardless of yaw.
return function(t: any)
	local spacing = t.load("common/shared/Config/ModelSpacing.luau")
	local lod = t.load("common/client/Util/AquariumLod.luau")
	local aquarium = t.load("common/shared/Config/Aquarium.luau")
	local plots = t.load("common/shared/Config/Plots.luau")
	local pets = t.load("common/shared/Config/Pets.luau")
	local models = t.load("common/shared/Config/CreatureModels.luau")
	local ids: { [number]: boolean } = {}
	local count = 0
	for _, roster in { models.byId, pets.list } do
		for _, model in roster do
			local id = model.modelAssetId
			t.assertEq(id > 0 and not ids[id], true, "unique published model " .. id)
			ids[id] = true
			count += 1
		end
	end
	t.assertEq(count, 55, "all v7 models")
	for _, target in { spacing.normal, spacing.huge, spacing.pet } do
		for _, height in { 0.1, 5, 50 } do
			local scale = spacing.fit(3, height, 4, target)
			t.assertEq(
				5 * scale <= target.diameter + 1e-6 and height * scale <= target.height + 1e-6,
				true,
				"fit bounds"
			)
		end
	end

	-- A tilted bottom pivot can sweep the top outward and the bottom downward.
	local half = math.max(spacing.normal.diameter, spacing.huge.diameter) / 2
	local height = math.max(spacing.normal.height, spacing.huge.height)
	local radius = half + spacing.swim + height * math.sin(spacing.tilt)
	local edge = spacing.bob + half * math.sin(spacing.tilt)
	local margin = 0.04
	t.assertEq(plots.pitch > 2 * lod.innerLimit, true, "adjacent plots clear")
	t.assertEq(radius < lod.openingLimit(), true, "roof display clears opening")
	for i = 1, aquarium.passSlotCap do
		local x, y, z = lod.display(i)
		t.assertEq(math.max(math.abs(x), math.abs(z)) + radius + margin < lod.innerHalf, true, "glass clearance " .. i)
		t.assertEq(y > edge and y + height + edge < 14, true, "floor and roof clearance " .. i)
		t.assertEq(lod.roofY - y > height + 2 * edge + margin, true, "roof display clears " .. i)
		for j = 1, i - 1 do
			local a, b, c = lod.display(j)
			local gap = math.sqrt((x - a) ^ 2 + (z - c) ^ 2) - 2 * radius
			t.assertEq(gap > margin or math.abs(y - b) > height + 2 * edge + margin, true, "tank " .. i .. "/" .. j)
		end
	end
	local playerRadius = 2.5
	t.assertEq(spacing.angle >= math.rad(50), true, "pet angular clearance")
	for n = 1, pets.equipCap do
		for i = 1, n do
			local x, z = spacing.petOffset(i, n)
			local r = math.sqrt(x * x + z * z)
			t.assertEq(
				z >= 0 and r >= 4.5 and r > playerRadius + spacing.pet.diameter / 2 + margin,
				true,
				"pet clears player capsule"
			)
			for j = 1, i - 1 do
				local a, b = spacing.petOffset(j, n)
				t.assertEq(
					math.sqrt((x - a) ^ 2 + (z - b) ^ 2) > spacing.pet.diameter + margin,
					true,
					"pet pair " .. i .. "/" .. j
				)
			end
		end
	end
end
