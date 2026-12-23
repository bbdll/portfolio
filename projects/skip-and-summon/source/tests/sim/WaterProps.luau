--!strict

-- Map v7.2 water surface layers, day/night emergent water props, part budget, lane clearance,
-- Moderate palette (zero red), and WaterPlan animation/Reduced Flashes tests.

local roblox = require("@lune/roblox")
local Color3 = roblox.Color3
local Vector3 = roblox.Vector3

return function(t: any)
	local WaterPlan = t.load("common/client/Util/WaterPlan.luau")
	local Night = t.load("common/shared/Config/Night.luau")

	local offset, opacity = WaterPlan.spark(0.5, 2, 0.06, true)
	t.assertEq(offset, 0, "reduced spark holds position")
	t.assertEq(opacity, 0.06, "reduced spark holds transparency")
	local drift, shimmer = WaterPlan.spark(0.5, 2, 0.06, false)
	t.assertEq(math.abs(drift) > 0 and shimmer > 0.06 and shimmer < 1, true, "spark moves and twinkles")
	local built = t.worldBuild.build()
	local map = built.workspace:FindFirstChild("Map")
	t.checkTrue(map ~= nil, "Map exists")

	-- 1. Part count budget: <= 12,000 map parts.
	local totalParts = 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			totalParts += 1
		end
	end
	t.checkTrue(totalParts <= 12000, "map parts <= 12000 (got " .. tostring(totalParts) .. ")")
	t.checkTrue(totalParts + 32 < 15000, "map + 32 runtime Fun Pack parts < 15000")

	-- Helper: Moderate content check (zero blood/gore red).
	local function isRed(c: Color3): boolean
		return c.R > 0.65 and c.G < 0.25 and c.B < 0.25
	end

	-- 2. WaterSurface layers, lake coverage, attributes, height cap, and non-collidable check.
	local surf = map:FindFirstChild("WaterSurface")
	t.checkTrue(surf ~= nil, "Map.WaterSurface exists")
	local layersSeen: { [string]: number } = {}
	local lakesSeen: { [number]: number } = {}
	local mainDayColors: { [number]: Color3 } = {}
	local surfCount = 0

	for _, d in surf:GetDescendants() do
		if d:IsA("BasePart") then
			surfCount += 1
			t.checkTrue(not d.CanCollide, "WaterSurface part non-collidable: " .. d.Name)
			t.checkTrue(d.Anchored, "WaterSurface part anchored: " .. d.Name)
			local lakeIdx = d:GetAttribute("LakeIndex")
			local layer = d:GetAttribute("Layer")
			local dayCol = d:GetAttribute("DayColor")
			local nightCol = d:GetAttribute("NightColor")
			t.checkTrue(type(lakeIdx) == "number" and lakeIdx >= 1 and lakeIdx <= 3, "WaterSurface valid LakeIndex")
			t.checkTrue(
				layer == "Under" or layer == "Main" or layer == "Sheen" or layer == "Foam",
				"WaterSurface valid Layer"
			)
			t.checkTrue(typeof(dayCol) == "Color3", "WaterSurface DayColor is Color3")
			t.checkTrue(typeof(nightCol) == "Color3", "WaterSurface NightColor is Color3")
			t.checkTrue(not isRed(dayCol), "WaterSurface DayColor not red")
			t.checkTrue(not isRed(nightCol), "WaterSurface NightColor not red")
			t.checkTrue(dayCol ~= nightCol, "WaterSurface DayColor differs from NightColor")
			layersSeen[layer] = (layersSeen[layer] or 0) + 1
			lakesSeen[lakeIdx] = (lakesSeen[lakeIdx] or 0) + 1
			if layer == "Main" then
				mainDayColors[lakeIdx] = dayCol
				t.assertEq(d.Name, "Water", "Main water sheet named Water")
			end
			local topY = d.Position.Y + d.Size.Y * 0.5
			t.checkTrue(topY <= -0.14, "WaterSurface clears the bank: " .. d.Name)
		end
	end
	t.checkTrue(surfCount >= 100, "WaterSurface has layered parts (" .. tostring(surfCount) .. ")")
	for _, layerName in { "Under", "Main", "Sheen", "Foam" } do
		t.checkTrue((layersSeen[layerName] or 0) > 0, "WaterSurface has layer " .. layerName)
	end
	for idx = 1, 3 do
		t.checkTrue((lakesSeen[idx] or 0) > 0, "WaterSurface covers lake " .. tostring(idx))
	end
	t.checkTrue(mainDayColors[1] ~= mainDayColors[2], "Lake 1 and 2 water distinct")
	t.checkTrue(mainDayColors[2] ~= mainDayColors[3], "Lake 2 and 3 water distinct")
	t.checkTrue(mainDayColors[1] ~= mainDayColors[3], "Lake 1 and 3 water distinct")

	-- 3. WaterProps.Day and WaterProps.Night: attributes, lake coverage, throw-lane clearance, zero red.
	local propsRoot = map:FindFirstChild("WaterProps")
	t.checkTrue(propsRoot ~= nil, "Map.WaterProps exists")
	local dayFolder = propsRoot:FindFirstChild("Day")
	local nightFolder = propsRoot:FindFirstChild("Night")
	t.checkTrue(dayFolder ~= nil, "Map.WaterProps.Day exists")
	t.checkTrue(nightFolder ~= nil, "Map.WaterProps.Night exists")

	local function checkPropFolder(folder: any, isNight: boolean)
		local lakes: { [number]: number } = {}
		local models = 0
		for _, m in folder:GetChildren() do
			t.checkTrue(m:IsA("Model"), "WaterProps direct child is Model: " .. m.Name)
			models += 1
			local lakeIdx = m:GetAttribute("LakeIndex")
			local sinkDepth = m:GetAttribute("SinkDepth")
			t.checkTrue(type(lakeIdx) == "number" and lakeIdx >= 1 and lakeIdx <= 3, "prop valid LakeIndex")
			t.checkTrue(type(sinkDepth) == "number" and sinkDepth > 0, "prop valid SinkDepth > 0")
			if isNight then
				t.assertEq(m:GetAttribute("NightOnly"), true, "night prop has NightOnly=true")
			else
				t.assertEq(m:GetAttribute("DayOnly"), true, "day prop has DayOnly=true")
			end
			lakes[lakeIdx] = (lakes[lakeIdx] or 0) + 1

			local partCount = 0
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					partCount += 1
					t.checkTrue(not p.CanCollide, "water prop non-collidable")
					t.checkTrue(p.Anchored, "water prop anchored")
					t.checkTrue(not isRed(p.Color), "water prop not red: " .. m.Name .. "/" .. p.Name)
					if isNight then
						t.assertNear(p.Transparency, 1, 0.001, "night prop starts hidden")
						local nt = p:GetAttribute("NightTransparency")
						t.checkTrue(
							type(nt) == "number" and nt >= 0 and nt <= 0.35,
							"night prop NightTransparency in [0, 0.35]"
						)
					else
						t.checkTrue(p.Transparency < 1, "day prop starts visible")
					end
					-- Check rotated bounding corners stay clear of throw lane |x| < 110 (unless flat ring under y 0.3 & |x| >= 100).
					local half = p.Size * 0.5
					local cf = p.CFrame
					local maxY = -math.huge
					local minAbsX = math.huge
					for _, sx in { -1, 1 } do
						for _, sy in { -1, 1 } do
							for _, sz in { -1, 1 } do
								local corner = cf * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
								if corner.Y > maxY then
									maxY = corner.Y
								end
								local ax = math.abs(corner.X)
								if ax < minAbsX then
									minAbsX = ax
								end
							end
						end
					end
					if maxY > 0.3 then
						t.checkTrue(
							minAbsX >= 110,
							"raised prop clear of throw lane |x|>=110: " .. m.Name .. " (" .. tostring(minAbsX) .. ")"
						)
					else
						t.checkTrue(
							minAbsX >= 100,
							"flat prop clear of inner lane |x|>=100: " .. m.Name .. " (" .. tostring(minAbsX) .. ")"
						)
					end
				end
			end
			t.checkTrue(partCount > 0, "prop model has parts: " .. m.Name)
		end
		t.checkTrue(models >= 6, "prop folder has models across lakes")
		for idx = 1, 3 do
			t.checkTrue((lakes[idx] or 0) > 0, "prop folder covers lake " .. tostring(idx))
		end
	end

	checkPropFolder(dayFolder, false)
	checkPropFolder(nightFolder, true)

	-- 4. WaterPlan unit tests: day/night swap, surface color lerp, and Reduced Flashes safety.
	local cDay = Color3.fromRGB(51, 224, 214)
	local cNight = Color3.fromRGB(22, 65, 76)
	local c0 = WaterPlan.surfaceColor(cDay, cNight, 0)
	local c1 = WaterPlan.surfaceColor(cDay, cNight, 1)
	local cMid = WaterPlan.surfaceColor(cDay, cNight, 0.5)
	t.assertNear(c0.R, cDay.R, 0.001, "surfaceColor at blend=0 is DayColor")
	t.assertNear(c1.R, cNight.R, 0.001, "surfaceColor at blend=1 is NightColor")
	t.assertNear(cMid.R, (cDay.R + cNight.R) * 0.5, 0.01, "surfaceColor at blend=0.5 is midpoint")

	-- Day prop: raised at blend=0, sunk at blend=1.
	local dayAtDay = WaterPlan.propState(false, 0, 10, 1.5, 0.4, false)
	local dayAtNight = WaterPlan.propState(false, 1, 10, 1.5, 0.4, false)
	t.assertNear(dayAtDay.rise, 1, 0.001, "day prop raised at day")
	t.assertNear(dayAtDay.alphaFactor, 1, 0.001, "day prop opaque at day")
	t.assertNear(dayAtNight.rise, 0, 0.001, "day prop sunk at night")
	t.assertNear(dayAtNight.yOffset, -10, 0.001, "day prop drops by SinkDepth at night")

	-- Night prop: sunk at blend=0, raised at blend=1.
	local nightAtDay = WaterPlan.propState(true, 0, 12, 2.0, 0.7, false)
	local nightAtNight = WaterPlan.propState(true, 1, 12, 2.0, 0.7, false)
	t.assertNear(nightAtDay.rise, 0, 0.001, "night prop sunk at day")
	t.assertNear(nightAtDay.yOffset, -12, 0.001, "night prop drops by SinkDepth at day")
	t.assertNear(nightAtNight.rise, 1, 0.001, "night prop raised at night")
	t.assertNear(nightAtNight.alphaFactor, 1, 0.001, "night prop visible at night")

	-- Dusk crossfade: at blend=0.5, day prop is nearly sunk and night prop is just emerging.
	local dayMid = WaterPlan.propState(false, 0.5, 10, 0, 0, true)
	local nightMid = WaterPlan.propState(true, 0.5, 10, 0, 0, true)
	t.checkTrue(dayMid.rise < 0.2, "day prop mostly sunk at dusk midpoint")
	t.checkTrue(nightMid.rise < 0.2, "night prop just emerging at dusk midpoint")

	-- Reduced Flashes / Reduced Motion: zero bob, steady sheen, steady neon transparency.
	local redA = WaterPlan.propState(true, 1, 8, 0.5, 1.1, true)
	local redB = WaterPlan.propState(true, 1, 8, 3.7, 1.1, true)
	t.assertNear(redA.yOffset, 0, 0.0001, "reduced prop has zero bob at t=0.5")
	t.assertNear(redB.yOffset, 0, 0.0001, "reduced prop has zero bob at t=3.7")

	local sheenA = WaterPlan.sheenTransparency(0.32, "Sheen", 0.5, 0.3, 2.0, true)
	local sheenB = WaterPlan.sheenTransparency(0.32, "Sheen", 0.5, 4.1, 2.0, true)
	t.assertNear(sheenA, 0.32, 0.0001, "reduced sheen stays steady A")
	t.assertNear(sheenB, 0.32, 0.0001, "reduced sheen stays steady B")

	local neonA = WaterPlan.partTransparency(0.1, 1, true, 0.2, 1.5, true)
	local neonB = WaterPlan.partTransparency(0.1, 1, true, 2.9, 1.5, true)
	t.assertNear(neonA, 0.1, 0.0001, "reduced neon stays steady A")
	t.assertNear(neonB, 0.1, 0.0001, "reduced neon stays steady B")

	-- 5. v7.3 Night.look readability bounds (moonlit spooky night, never crushed black).
	local look = Night.look
	t.checkTrue(
		look.ambientR >= 45 and look.ambientG >= 45 and look.ambientB >= 60,
		"Night.look readability ambient >= (45,45,60)"
	)
	t.checkTrue(
		look.outdoorR >= 85 and look.outdoorG >= 95 and look.outdoorB >= 120,
		"Night.look readability outdoor >= (85,95,120)"
	)
	t.checkTrue(look.gradeBrightness >= -0.07 and look.gradeBrightness <= 0, "Night.look gradeBrightness in [-0.07, 0]")
	t.checkTrue(look.gradeContrast <= 0.14, "Night.look gradeContrast <= 0.14")
	t.checkTrue(look.density <= 0.45, "Night.look fog density <= 0.45")

	-- 6. v7.3 Day sheen/foam contrast & readable NightColor luminance on Main water.
	local crispSheen = 0
	local crispFoam = 0
	for _, d in surf:GetDescendants() do
		if d:IsA("BasePart") then
			local layer = d:GetAttribute("Layer")
			if layer == "Main" then
				local nc = d:GetAttribute("NightColor")
				local lum = 0.2126 * nc.R + 0.7152 * nc.G + 0.0722 * nc.B
				t.checkTrue(lum >= 0.18, "Main water NightColor readable luminance >= 0.18")
			elseif layer == "Sheen" and d.Transparency <= 0.20 then
				crispSheen += 1
			elseif layer == "Foam" and d.Transparency <= 0.20 then
				crispFoam += 1
			end
		end
	end
	t.checkTrue(crispSheen >= 20, "Day water has crisp Sheen streaks (<= 0.20 alpha): " .. tostring(crispSheen))
	t.checkTrue(crispFoam >= 12, "Day water has crisp Foam ripples (<= 0.20 alpha): " .. tostring(crispFoam))
end
