--!strict

-- 16×16 icon rasters: padding, palette families, vivid accent cap, GDD badges only.

return function(t: any)
	local IconDraw = t.load("common/shared/Config/IconDraw.luau")
	local Icons = t.load("common/shared/Config/Icons.luau")
	local Silhouette = t.load("common/client/Util/Silhouette.luau")

	local badges = {
		badge_pebble_pond = true,
		badge_mistwood = true,
		badge_glacier = true,
	}
	local plaques = {
		plaque_bronze = true,
		plaque_silver = true,
		plaque_gold = true,
		plaque_pearl = true,
	}
	local forbidden = {
		F2B33D = true,
		E23B4E = true,
	}

	local function count(grid, palette): (number, number, number, number, string)
		local families: { [string]: boolean } = {}
		local familyCount = 0
		local opaque = 0
		local vivid = 0
		local outline = 0
		local problem = ""
		for y = 1, IconDraw.size do
			for x = 1, IconDraw.size do
				local index = grid[y][x]
				if (y == 1 or y == 16 or x == 1 or x == 16) and index ~= 0 then
					problem = "padding"
				end
				if index ~= 0 then
					opaque += 1
					local swatch = palette[index]
					if swatch == nil then
						problem = "palette"
					elseif forbidden[swatch.hex] then
						problem = swatch.hex
					else
						if swatch.family ~= "neutral" and families[swatch.family] ~= true then
							families[swatch.family] = true
							familyCount += 1
						end
						if swatch.vivid then
							vivid += 1
						end
						if swatch.hex == "1A1423" then
							outline += 1
						end
					end
				end
			end
		end
		return opaque, vivid, familyCount, outline, problem
	end

	local palette = IconDraw.palette
	local seen = 0
	for _, entry in IconDraw.entries() do
		seen += 1
		t.assertEq(Icons.id(entry.key) > 0, true, entry.key .. " upload id")
		local grid = IconDraw.grid(entry.key)
		t.assertEq(grid ~= nil, true, entry.key .. " grid")
		t.assertEq(#grid, 16, entry.key .. " height")
		t.assertEq(#grid[1], 16, entry.key .. " width")
		local opaque, vivid, families, outline, problem = count(grid, palette)
		t.assertEq(problem, "", entry.key .. " raster")
		t.checkTrue(opaque > 0, entry.key .. " pixels", ">0", tostring(opaque))
		t.checkTrue(families <= 3, entry.key .. " hue families", "<=3", tostring(families))
		t.checkTrue(vivid * 10 <= opaque, entry.key .. " vivid accent", "<=10%", `{vivid}/{opaque}`)
		t.checkTrue(outline > 0, entry.key .. " outline", ">0", tostring(outline))
		if entry.kind == "badge" then
			t.assertEq(badges[entry.key] == true, true, entry.key .. " is a lake badge")
			t.assertEq(grid[2][2], 0, entry.key .. " corner cut")
			t.assertEq(grid[2][3], 0, entry.key .. " corner cut 2")
			t.assertEq(grid[3][2], 0, entry.key .. " corner cut 3")
		end
		if string.sub(entry.key, 1, 6) == "badge_" then
			t.assertEq(entry.kind, "badge", entry.key .. " kind")
		end
		if entry.kind == "plaque" then
			t.assertEq(plaques[entry.key] == true, true, entry.key .. " is a shell plaque")
			t.assertEq(grid[2][8], 0, entry.key .. " plaque is shorter than the cell")
		end
		if entry.kind == "item" then
			t.assertEq(grid[2][2], 0, entry.key .. " item corner cut")
			t.assertEq(grid[2][4] ~= 0, true, entry.key .. " item frame")
		end
		if entry.kind == "currency" then
			t.assertEq(grid[2][2], 0, entry.key .. " currency has no frame corner")
		end
		if entry.kind == "stone" or entry.kind == "launcher" then
			t.assertEq(grid[2][2] ~= 0, true, entry.key .. " bracket")
			t.assertEq(grid[2][8], 0, entry.key .. " open edge")
		end
	end
	t.assertEq(seen >= 40, true, "icon set")

	local mask = Silhouette.mask(101)
	local filled = Silhouette.opaque(mask)
	t.assertEq(filled > 0, true, "uncaught silhouette has a body")
	t.assertEq(filled < 16 * 16, true, "silhouette is not a filled square")
	t.assertEq(mask[1][1], false, "silhouette keeps the pad")
end
