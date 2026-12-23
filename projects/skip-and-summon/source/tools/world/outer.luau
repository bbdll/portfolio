--!strict

local roblox = require("@lune/roblox")
local Lakes = require("../../common/shared/Config/Lakes")
local Zones = require("../../common/shared/Config/OuterZones")
local Dom = require("./dom")
local Brick = require("./v7/brick")
local Kit = require("./v7/outer_kit")
local Palette = require("./v7/palette")
type Inst = Dom.Inst
type Zone = typeof(Zones[1])
type Districts = { [string]: Inst }
local cf, v, stud = Dom.cf, Dom.v3, Brick.stud
local turn = roblox.CFrame.Angles
local D, N = Palette.day, Palette.night
local Outer = {}

local function front(x: number, y: number, z: number, yaw: number?)
	return cf(x, y, z) * turn(0, math.rad(180 + (yaw or 0)), 0)
end

local function landmark(zone: Zone)
	local p = zone.landmark
	return front(p.x, p.y, p.z)
end

local function water(m: Inst, f: any, w: number, d: number, color: any)
	Dom.part("Part", m, "Water", v(w, 3, d), f * cf(0, -1.5, 0), {
		color = color,
		material = roblox.Enum.Material.SmoothPlastic,
		shadow = false,
		reflectance = 0.08,
	})
end

local function ripple(m: Inst, f: any, w: number, c: Palette.Swatch)
	stud(m, "Ripple", f * cf(0, 0.09, 0), v(w, 0.2, w * 0.046), c.cap)
end

local floorY = -128

-- The water and rock share a footprint down to the abyss. Only the first band splits for the Howl.
local function sea(m: Inst, left: number, right: number, south: number, north: number, tint: any)
	local f = cf((left + right) / 2, 0.5, (south + north) / 2)
	local w, d = right - left, north - south
	water(m, f, w, d, tint)
	stud(m, "Shelf", f * cf(0, -24, 0), v(w, 42, d), if north <= 1248 then Kit.basalt.cap else D.pine)
	stud(m, "Bedrock", f * cf(0, -132, 0), v(w, 174, d), N.obsidian)

	-- Break the outer silhouette with rock stacks that rise from the foot of the shelf.
	if d >= 120 then
		local c = if north <= 1248 then Kit.basalt else Palette.mint
		for _, side in { -1, 1 } do
			local edge = cf(side * (right - 8), -214, south + d * (0.5 + side * 0.14))
			Kit.cliff(m, edge * turn(0, side * 0.33, 0), 71, 224 + side * 4, c)
			Kit.cliff(m, edge * cf(side * 19, 0, -39) * turn(0, -0.19, 0), 43, 205, c)
		end
	end
end

local function skerry(m: Inst, f: any, w: number, rock: Palette.Swatch, tip: Palette.Swatch)
	Kit.cliff(m, f, w, w * 0.55, rock)
	Kit.cliff(m, f * cf(w * 0.52, 0, -w * 0.24), w * 0.64, w * 0.94, rock)
	Kit.rock(m, f * cf(-w * 0.17, w * 0.51, 0), tip, w * 0.31)
	Kit.rock(m, f * cf(-w * 0.88, -1, w * 0.32), rock, w * 0.28)
end

local function emberCoast(m: Inst)
	local rock = Kit.basalt
	local gold = Dom.rgb(232, 162, 56)
	sea(m, -414, -41, 860, 911, gold)
	sea(m, 41, 414, 860, 911, gold)
	sea(m, -438, 438, 911, 978, gold)
	sea(m, -484, 484, 978, 1150, Dom.rgb(239, 178, 68))
	sea(m, -465, 465, 1150, 1206, D.gold)
	sea(m, -488, 488, 1206, 1248, Dom.rgb(255, 215, 113))

	-- Close the corners below the rectangular pool and break up the cut at the near shore.
	stud(m, "Basin", cf(0, -6, 1071), v(652, 16, 284), rock.body)
	for _, side in { -1, 1 } do
		for i, p in
			{
				{ 93, 934, 52, 13 },
				{ 145, 932, 68, 16 },
				{ 260, 932, 62, 12 },
				{ 307, 944, 75, 16 },
				{ 350, 986, 58, 23 },
				{ 356, 1037, 55, 13 },
				{ 362, 1128, 45, 18 },
				{ 332, 1183, 69, 15 },
				{ 287, 1200, 59, 16 },
				{ 236, 1210, 48, 9 },
				{ 88, 1210, 45, 11 },
			}
		do
			Kit.cliff(m, front(p[1] * side, 0, p[2] + side * 4, side * (i * 19 % 37)), p[3], p[4] + side, rock)
		end
	end
	skerry(m, front(-370, 0, 898, 19), 37, rock, Palette.sun)
	skerry(m, front(393, 0, 971, -14), 43, rock, Palette.sun)
	skerry(m, front(-429, 0, 1107, -23), 52, rock, Palette.sun)
	skerry(m, front(403, 0, 1177, 21), 32, rock, Palette.sun)

	-- Curve around the Howl, then pass between the spout and the sugar springs.
	for i, x in { 64, 64, 62, 51, 32, 13, 0, -8, -14, -15, -10, 1, 23, 39, 48, 50 } do
		local y = if i <= 5 then 29 - i * 3 else 14
		Kit.step(m, cf(x, y, 871 + (i - 1) * 23), 33, 20, y, Palette.sun, i % 4 == 1)
	end
end

local function coralCoast(m: Inst)
	sea(m, -508, 508, 1248, 1304, Dom.rgb(192, 228, 164))
	sea(m, -547, 547, 1304, 1424, Dom.rgb(103, 226, 201))
	sea(m, -567, 567, 1424, 1612, Dom.rgb(62, 202, 216))
	sea(m, -551, 551, 1612, 1690, Dom.rgb(57, 187, 222))
	sea(m, -524, 524, 1690, 1740, Dom.rgb(54, 158, 207))

	stud(m, "Basin", cf(0, 19, 1500), v(748, 58, 417), D.jade)
	Kit.plate(m, cf(0, 4, 1503), 908, 28, 438, D.pine)
	for _, side in { -1, 1 } do
		for i, p in
			{
				{ 369, 1321, 74, 43 },
				{ 415, 1374, 68, 29 },
				{ 428, 1426, 61, 34 },
				{ 441, 1451, 39, 16 },
				{ 432, 1559, 74, 27 },
				{ 419, 1616, 58, 39 },
				{ 385, 1674, 70, 32 },
				{ 332, 1704, 63, 19 },
				{ 254, 1710, 55, 25 },
				{ 204, 1701, 58, 35 },
				{ 52, 1701, 62, 27 },
			}
		do
			Kit.cliff(
				m,
				front(side * p[1], 0, p[2] + side * 5, side * (i * 31 % 52)),
				p[3],
				p[4] + side * 3,
				Palette.mint
			)
		end
	end
	for i, p in
		{
			{ -377, 40, 38 },
			{ -256, 42, 24 },
			{ -134, 34, 29 },
			{ -86, 49, 35 },
			{ 106, 56, 24 },
			{ 166, 37, 31 },
			{ 272, 57, 27 },
			{ 363, 52, 39 },
		}
	do
		Kit.cliff(m, front(p[1], 0, 1298 + 5 * math.cos(i), i * 13), p[2], p[3], Palette.mint)
	end
	skerry(m, front(-455, 0, 1263, 17), 39, Palette.mint, Palette.sky)
	skerry(m, front(469, 0, 1324, -26), 48, Palette.mint, Palette.rose)
	skerry(m, front(-503, 0, 1530, -8), 53, Palette.mint, Palette.rose)
	skerry(m, front(486, 0, 1642, 12), 44, Palette.mint, Palette.sky)

	for i = 1, 7 do
		local h = 14 + i * 6
		Kit.step(m, cf(50, h, 1222 + i * 10), 34, 9, h, Palette.sun, i == 7)
	end
	for i, x in { 41, 33, 24, 12, -4, -25, -46, -64, -79, -93, -107, -114, -119, -126, -133, -133, -128, -121 } do
		Kit.step(m, cf(x, 58, 1310 + (i - 1) * 23), 32, 19, 11, Palette.sky, i % 4 == 1)
	end
end

local function ember(m: Inst, d: Districts, zone: Zone)
	local y = zone.baseY
	local rock, gold = Kit.basalt, Kit.honey
	emberCoast(Dom.model("Coast", m))
	water(m, cf(0, y, 1071), 640, 270, gold.body)
	for _, s in { -1, 1 } do
		-- Split the near rim around the Howl.
		Kit.plate(m, cf(s * 189, 3, 947), 276, 15, 61, rock.body)
		Kit.plate(m, cf(s * 315, 6, 1059), 98, 26, 283, rock.body)
		Kit.plate(m, cf(s * 189, 4, 1196), 290, 14, 58, rock.body)
		for i, p in
			{
				{ 319, 950, 44 },
				{ 348, 1017, 33 },
				{ 335, 1144, 41 },
				{ 253, 1187, 21 },
				{ 117, 1202, 16 },
				{ 133, 956, 19 },
				{ 276, 941, 25 },
			}
		do
			local a = front(p[1] * s, 1, p[2] + s * 5, i * 17)
			local h = p[3] + s * 4
			Kit.rock(m, a, rock, h)
			Kit.rock(m, a * cf(h * 0.32, 0, h * 0.7), gold, h * 0.41)
			Kit.shard(m, a * cf(-h * 0.5, 1, h * 0.41), Palette.sun, h * 0.88)
		end
	end

	for i, p in { { -322, 1090, 55 }, { -297, 1153, 27 }, { -164, 1199, 22 }, { 195, 1198, 18 }, { 307, 1082, 42 } } do
		local a = front(p[1], 2, p[2], i * 23)
		local w = p[3]
		stud(m, "Rock", a * cf(0, w * 0.27, 0), v(w * 1.3, w * 0.84, w), rock.body)
		Kit.rock(m, a * cf(0, w * 0.67, 0), rock, w * 0.51)
		Kit.lantern(m, a * cf(w * 0.37, w * 0.69, w * 0.26), gold, w * 0.18)
	end

	local forge = d.KettleForge
	local kettle = landmark(zone)
	Kit.plate(forge, kettle * cf(0, -19, 0), 211, 26, 196, rock.body)
	Kit.plate(forge, kettle * cf(0, -8, 0), 192, 9, 175, rock.cap)
	Kit.plate(forge, kettle * cf(0, -2, 0), 174, 4, 151, rock.body)
	Kit.kettle(forge, kettle)
	for i, p in { { 36, 1100, 46 }, { 124, 994, 29 }, { 251, 1004, 24 }, { 298, 1165, 26 } } do
		local a = front(p[1], y, p[2], i * 11)
		Kit.plate(forge, a * cf(0, 0.3, 0), p[3] * 1.6, 1, p[3] * 1.3, D.gold)
		stud(forge, "Glaze", a * cf(0, 1, 0), v(p[3], 1, p[3] * 0.8), D.lemon)
		for j = 1, 2 do
			Kit.rock(forge, a * turn(0, j * 2.3, 0) * cf(0, 1, p[3] * 0.37), gold, p[3] * 0.17)
		end
	end

	local mill = d.WaferMill
	local millBase = front(-197, 24, 1093, -12)
	Kit.plate(mill, millBase * cf(0, -14, 0), 184, 22, 158, rock.body)
	Kit.plate(mill, millBase * cf(0, -3, 0), 166, 6, 139, rock.cap)
	Kit.waferMill(mill, millBase)
	for i, p in { { 57, 14, 4 }, { 38, 48, 2 }, { -61, -13, 3 }, { -48, 24, 2 } } do
		local a = millBase * cf(p[1], 0, p[2])
		for j = 1, p[3] do
			local b = a * turn(0, j * 0.13 + i, 0) * cf(0, j * 8 - 4, 0)
			stud(mill, "Wafer", b, v(29, 8, 24), Palette.sun.body)
			stud(mill, "Filling", b, v(29.4, 2, 24.4), rock.body)
		end
	end

	Kit.pipe(mill, front(-250, y, 1041, -14), 64)
	Kit.pipe(mill, front(-219, y, 1033, -5), 43)
	Kit.pipe(mill, front(-148, y, 1173, -74), 56)

	local springs = d.SugarSprings
	for i, p in { { -56, 1160, 56 }, { -99, 1057, 32 }, { -17, 1181, 25 }, { -83, 992, 22 } } do
		local a = front(p[1], y, p[2], i * 14)
		Kit.plate(springs, a, p[3] * 1.65, 9, p[3] * 1.54, rock.body)
		Kit.spring(springs, a * cf(0, 4, 0), p[3])
		Kit.rock(springs, a * cf(0, 1, p[3] * 0.61), rock, p[3] * 0.34)
	end
	for i, p in
		{
			{ -151, 1024 },
			{ -99, 1067 },
			{ -34, 1024 },
			{ 9, 1081 },
			{ 42, 972 },
			{ 68, 1016 },
			{ 47, 1157 },
			{ 179, 986 },
			{ -188, 1009 },
		}
	do
		ripple(m, front(p[1], y, p[2], i * 7), 22 + 9 * math.sin(i), gold)
	end
end

local function coral(m: Inst, d: Districts, zone: Zone)
	local y = zone.baseY
	coralCoast(Dom.model("Coast", m))
	Kit.plate(m, cf(0, 15, 1503), 876, 54, 422, D.pine)
	Kit.plate(m, cf(0, 39, 1503), 845, 17, 416, D.jade)
	water(m, cf(0, y, 1500), 740, 412, D.aqua)
	for _, s in { -1, 1 } do
		local ledge = front(s * 309, 46, 1679)
		stud(m, "Ledge", ledge, v(158, 28, 73), Palette.mint.body)
		Kit.shard(m, ledge * cf(s * 76, 13, 9), Palette.iris, 36)
	end
	local falls = d.FoamFalls
	for i, p in { { -302, 154 }, { -108, 97 }, { 103, 172 }, { 318, 143 } } do
		local x, w = p[1], p[2]
		stud(falls, "Cliff", front(x, 21, 1331), v(w, 60, 80), Palette.mint.body)
		stud(falls, "Lip", front(x, 51, 1330), v(w + 6, 9, 82), D.ice)
		Kit.rock(falls, front(x - 24, 53, 1330), Palette.mint, 28)
		Kit.coral(falls, front(x + 18, 53, 1323, 21 * i), 41 + i * 4, if i % 2 == 0 then Palette.rose else Palette.iris)
	end
	for _, p in { { -190, 76 }, { -20, 76 }, { 217, 62 } } do
		Kit.falls(falls, front(p[1], y, 1294), p[2], y - 1)
	end

	for _, p in { { -238, 28 }, { -140, 18 }, { -52, 14 }, { 25, 22 }, { 181, 26 }, { 261, 21 } } do
		local shelf = front(p[1], 2, 1287)
		Kit.rock(falls, shelf, Palette.mint, p[2])
		Kit.rock(falls, shelf * cf(6, 0, 12), Palette.sky, p[2] * 0.47)
	end

	local court = d.PearlCourt
	local clam = landmark(zone)
	Kit.plate(court, clam * cf(0, -15, 0), 279, 23, 254, D.mint)
	Kit.plate(court, clam * cf(0, -3, 0), 261, 6, 222, D.cream)
	Kit.clam(court, clam)
	for _, s in { -1, 1 } do
		Kit.coral(court, clam * cf(s * 94, 0, 44), 53 + s * 12, Palette.rose)
		Kit.shard(court, clam * cf(s * 60, 0, 91), Palette.sky, 33)
		for i = 1, 4 do
			local w = 8 + i * 2
			stud(
				court,
				"Bubble",
				clam * cf(s * (120 + math.sin(i) * 25), i * 29 + 32 + s * 18, 25 + i * 9) * turn(i, 0.31, 0),
				v(w, w, w),
				D.aqua
			)
		end
	end

	local grove = d.JellyGrove
	for i, p in { { 297, 1537, 123 }, { 192, 1480, 72 }, { 344, 1438, 58 }, { 221, 1628, 55 } } do
		local a = front(p[1], y, p[2], i * 14)
		local h = p[3]
		Kit.plate(grove, a, h * 1.32, 18, h * 1.12, D.mint)
		Kit.plate(grove, a * cf(0, 10, 0), h * 1.21, 4, h, D.foam)
		Kit.coral(grove, a * cf(0, 11, 0), h, if i % 2 == 0 then Palette.iris else Palette.rose)
		Kit.coral(grove, a * cf(h * 0.31, 11, h * 0.2) * turn(0, 1, 0), h * 0.51, Palette.sun)
		Kit.shard(grove, a * cf(-h * 0.34, 11, h * 0.19), Palette.sky, h * 0.37)
	end
	Kit.jelly(grove, front(214, 172, 1511, -14), 74, Palette.rose)
	Kit.jelly(grove, front(131, 122, 1467, 19), 41, Palette.iris)
	Kit.jelly(grove, front(339, 133, 1419, 13), 46, Palette.sky)

	local cove = d.ConchCove
	for i, p in { { -42, 1621, 73 }, { 58, 1582, 45 }, { 52, 1661, 33 } } do
		local a = front(p[1], y, p[2], -20 + i * 13)
		Kit.plate(cove, a, p[3] * 1.86, 13, p[3] * 1.47, D.cream)
		Kit.conch(cove, a * cf(0, 6, 0), p[3], if i == 1 then Palette.iris else Palette.rose)
		Kit.rock(cove, a * cf(p[3] * 0.51, 4, p[3] * 0.25), Palette.mint, p[3] * 0.31)
	end
	for _, s in { -1, 1 } do
		for i, p in
			{
				{ 390, 1369, 42 },
				{ 404, 1482, 37 },
				{ 385, 1592, 46 },
				{ 319, 1664, 33 },
				{ 190, 1677, 28 },
				{ 72, 1692, 19 },
			}
		do
			local a = front(s * p[1], 13, p[2], i * 7)
			local w = p[3]
			stud(m, "Reef", a, v(w * 1.84, 84, w * 1.98), Palette.mint.body)
			Kit.rock(m, a * cf(0, 41, 0), Palette.sky, w)
			Kit.rock(m, a * cf(-w * 0.63, 37, w * 0.43), Palette.rose, w * 0.5)
		end
	end
	for i, p in
		{
			{ -187, 1370 },
			{ -105, 1401 },
			{ -129, 1547 },
			{ -102, 1578 },
			{ -32, 1367 },
			{ 13, 1430 },
			{ 23, 1507 },
			{ 83, 1541 },
			{ 203, 1392 },
			{ 290, 1461 },
		}
	do
		ripple(m, front(p[1], y, p[2], math.sin(i) * 18), 29 + 12 * math.cos(i), Palette.sky)
	end
end

local function abyss(m: Inst)
	local south = 1740
	for _, band in { { 524, 1804 }, { 590, 1880 }, { 636, 2190 }, { 595, 2320 }, { 514, 2402 }, { 425, 2450 } } do
		local north = band[2]
		stud(m, "Obsidian", cf(0, floorY - 46, (south + north) / 2), v(band[1] * 2, 92, north - south), N.obsidian)
		south = north
	end
	Kit.plate(m, cf(-32, floorY - 3, 2082) * turn(0, -0.09, 0), 1004, 8, 489, Dom.rgb(47, 33, 83))
	Kit.plate(m, cf(16, floorY - 1, 2071) * turn(0, -0.15, 0), 806, 7, 338, Dom.rgb(64, 37, 104))

	-- Broken curtains turn from ocean blue to indigo as they fall below the shelf.
	for i, p in { { -457, 102 }, { -306, 51 }, { -65, 133 }, { 152, 64 }, { 349, 93 }, { 453, 39 } } do
		local x, w = p[1], p[2]
		for j = -1, 1, 2 do
			local d = 12 + 4 * math.sin(i + j * 3)
			local f = cf(x + j * w / 4, 0, 1739 + d / 2)
			local h = 54 + 23 * math.cos(i * 2 + j)
			stud(m, "Spill", f * cf(0, 1 - h / 2, 0), v(w / 2, h, d), if j < 0 then D.aqua else D.ocean)
			stud(m, "Veil", f * cf(0, (floorY - h) / 2, 0), v(w / 2, 2 - floorY - h, d + 1), D.plum)
			stud(m, "Foam", f * cf(0, 1.3, 0), v(w / 2 - 2, 1, d * 0.68), if j < 0 then D.ice else D.aqua)
		end
	end
	for i, p in
		{
			{ -490, 1955, 147, 81 },
			{ -432, 1991, 89, 55 },
			{ -353, 2289, 181, 79 },
			{ -31, 2303, 135, 73 },
			{ 46, 2328, 84, 53 },
			{ 437, 2225, 202, 94 },
			{ 506, 2167, 125, 61 },
			{ 157, 1871, 101, 67 },
			{ -219, 2020, 112, 58 },
		}
	do
		local f = front(p[1], floorY, p[2], 13 * i)
		local h, w = p[3], p[4]
		Kit.cliff(m, f, w, h, Palette.dusk)
		Kit.cliff(m, f * cf(w * 0.41, 0, w * 0.3), w * 0.67, h * 0.68, Palette.dusk)
		if i % 3 == 0 then
			Kit.shard(m, f * cf(0, h, 0), if i == 6 then Palette.mint else Palette.iris, w * 0.51)
		end
	end

	-- Offset small constellations between the rock shadows.
	for i = 1, 20, 4 do
		local a = front(math.sin(i * 4.2) * 454, floorY + 5, 2081 + math.cos(i * 1.71) * 236, i * 47)
		local c = if i % 3 == 0 then Palette.mint else Palette.iris
		Kit.spark(m, a * turn(-math.pi / 2, 0, 0), 10 + i % 6 * 3, c)
		for j = 1, 2 do
			local b = a * cf(17 * j, j * 0.4, math.sin(i + j) * 27) * turn(-math.pi / 2, 0, math.pi / 4)
			stud(m, "Stardust", b, v(4, 4, 1), c.glow)
			Kit.glow(m, b * cf(0, 0, 0.6), c.glow)
		end
	end

	for i, x in { -124, -135, -151, -168 } do
		Kit.step(m, cf(x, 58 + i, 1701 + i * 24), 32, 18, 9, Palette.iris, true)
	end
end

local function starfall(m: Inst, d: Districts, zone: Zone)
	abyss(Dom.model("Coast", m))

	for i, p in { { -375, 234, 1830 }, { -153, 182, 1980 }, { 23, 234, 2192 }, { 443, 249, 2113 }, { -83, 267, 2220 } } do
		local a = front(p[1], p[2], p[3], i * 7)
		Kit.spark(m, a, 21, Palette.mint)
		Kit.spark(m, a * cf(-16, 18, 7), 10, Palette.iris)
		Kit.spark(m, a * cf(31, -12, -9), 7, Palette.sky)
	end

	local cradle = d.ImpactCradle
	local star = landmark(zone)
	Kit.island(cradle, star, 283, Palette.dusk)
	Kit.star(cradle, star)
	local drift = d.PrismDrift
	for i, p in { { -321, 115, 1907, 211, 162 }, { -165, zone.baseY, 1842, 129, 68 }, { -444, 84, 1812, 87, 43 } } do
		local a = front(p[1], p[2], p[3], i * 9)
		local c = if i == 1 then Palette.sky else Palette.iris
		Kit.island(drift, a, p[4], Palette.dusk)
		Kit.prism(drift, a, p[5], c)
		Kit.shard(drift, a * cf(p[4] * 0.29, 0, p[4] * 0.18), Palette.iris, p[5] * 0.45)
		Kit.rock(drift, a * cf(-p[4] * 0.32, 0, p[4] * 0.14), Palette.mint, p[4] * 0.12)
	end

	local orbit = d.OrbitGarden
	for i, p in { { 381, 114, 1874, 163, 96 }, { 268, 73, 1828, 91, 41 }, { 464, 83, 1934, 79, 33 } } do
		local a = front(p[1], p[2], p[3], i * 7)
		Kit.island(orbit, a, p[4], Palette.dusk)
		Kit.shard(orbit, a, Palette.mint, p[5] * 0.46)
		Kit.planet(orbit, a * cf(0, p[5] * 1.23, 0), p[5], if i == 1 then Palette.iris else Palette.sky)
	end
	local watch = d.StarWatch
	local peak = front(-222, 209, 2192, -8)
	Kit.island(watch, peak, 213, Palette.dusk)
	Kit.scope(watch, peak)
	for _, s in { -1, 1 } do
		Kit.shard(watch, peak * cf(s * 68, 0, 19), Palette.sky, 46 + s * 12)
		Kit.rock(watch, peak * cf(s * 56, 0, 47), Palette.iris, 18)
	end
	Kit.island(watch, front(-400, 144, 2130), 121, Palette.dusk)
	Kit.prism(watch, front(-400, 144, 2130), 105, Palette.iris)

	for i, p in
		{
			{ -49, 93, 1841 },
			{ 34, 127, 1920 },
			{ -57, 155, 2046 },
			{ -107, 174, 2149 },
			{ 378, 157, 2028 },
			{ 446, 187, 2168 },
			{ -346, 177, 2248 },
		}
	do
		local a = front(p[1], p[2], p[3], i * 25)
		local w = 31 + 12 * math.cos(i)
		stud(m, "Islet", a, v(w, w * 0.45, w * 0.82), Palette.dusk.body)
		Kit.shard(m, a * cf(0, w * 0.22, 0), if i % 2 == 0 then Palette.mint else Palette.iris, w * 0.81)
		Kit.spark(m, a * cf(0, -w * 0.67, 0), w * 0.35, Palette.sky)
	end
end

local Letters = require("./letters")
local builders: { [string]: (Inst, Districts, Zone) -> () } = { Ember = ember, Coral = coral, Starfall = starfall }

function Outer.build(map: Inst)
	local outer = Dom.folder("Outer", map)
	for _, zone in Zones do
		local model = Dom.model(zone.key, outer)
		model.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Atomic
		model:SetAttribute("LakeId", zone.lakeId)
		model:SetAttribute("Locked", zone.locked)
		model:SetAttribute("DisplayName", Lakes.byId[zone.lakeId].name)
		local districts: Districts = {}
		for _, district in zone.districts do
			districts[district.id] = Dom.model(district.id, model)
		end
		builders[zone.key](model, districts, zone)
		Letters.word(
			model,
			Lakes.byId[zone.lakeId].name,
			0,
			zone.baseY + 47,
			zone.rect.minZ + 38,
			{ maxWidth = 145, cellW = 3.8, cellH = 6, toward = -1 }
		)
	end
end

return Outer
