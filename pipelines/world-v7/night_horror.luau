--!strict
-- All faces look down local -Z. NightController caches these parts once at startup.
local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Brick = require("./brick")
local palette = require("./palette")
local Plots = require("../../../common/shared/Config/Plots")

type Inst = Dom.Inst
local cf, v, turn = Dom.cf, Dom.v3, roblox.CFrame.Angles
local n, bone = palette.night, palette.day.pearl
local black = Dom.rgb(7, 5, 17)
local sides = { -1, 1 }
local Horror = {}

local function roll(degrees: number)
	return turn(0, 0, math.rad(degrees))
end

local function part(m: Inst, name: string, f: any, size: any, color: any, target: number?, class: string?): Inst
	local paint = if name == "Eye" or name == "Spark" then Dom.neon(color) else Brick.paint(color)
	paint.transparency = 1
	local p = Dom.part(class or "Part", m, name, size, f, paint)
	p:SetAttribute("NightTransparency", target or 0)
	return p
end

-- Long narrow neon cuts keep the same face budget as the smallest pair.
local function stare(m: Inst, f: any, width: number, color: any)
	for _, s in sides do
		local eye = f * cf(0.76 * s * width, 0, 0) * roll(s * 19)
		part(m, "Eye", eye, v(width, math.min(width * 0.4, 3.92 / width), 0.21), color)
	end
end

-- Split the glow either side of a vertical pupil on the largest masks.
local function slit(m: Inst, f: any, width: number, color: any)
	part(m, "Iris", f, v(width, width * 0.39, 1.2), color)
	part(m, "Pupil", f * cf(0, 0, -0.8), v(width * 0.19, width * 0.54, 0.8), black)
	local length = math.min(13, width * 0.41)
	for _, s in sides do
		part(m, "Eye", f * cf(s * width * 0.29, 0, -0.78), v(length, 3.9 / length, 0.24), color)
	end
end

local function teeth(m: Inst, f: any, count: number, pitch: number, height: number, depth: number)
	for i = 1, count do
		local x = i - (count + 1) / 2
		local h = height * (if i % 2 == 0 then 0.56 else 1)
		part(
			m,
			"Tooth",
			f * cf(x * pitch, -h / 2, 0) * turn(0, if x < 0 then math.pi / 2 else -math.pi / 2, math.pi),
			v(depth, h, pitch * 0.93),
			bone,
			0,
			"WedgePart"
		)
	end
end

local function eclipse(root: Inst)
	local m = Dom.model("Eclipse", root)
	-- Leave the client's colour-changing lunar disc and its cracks in front of the corona.
	local f = cf(0, 240, 1060) * turn(math.rad(-12), 0, 0)
	for i, diameter in { 270, 250, 226 } do
		local ring = part(
			m,
			"Corona",
			f * cf(0, 0, 98 - i * 9) * turn(0, math.pi / 2, 0),
			v(8, diameter, diameter),
			({ n.grape, n.violet, black })[i],
			if i == 1 then 0.46 else 0
		)
		ring.Shape = roblox.Enum.PartType.Cylinder
	end
	for i = 0, 7 do
		local ray = f * roll(i * 45 + 12) * cf(0, 114, 64)
		part(m, "Spine", ray * roll(17), v(13, if i % 2 == 0 then 89 else 53, 9), black)
	end
	local slitFrame = f * cf(14, 0, -68) * roll(-9)
	-- Taper both ends of the pupil. Leave the sides of the moon exposed for cracks.
	part(m, "Socket", slitFrame, v(82, 80, 6), black)
	part(m, "Iris", slitFrame * cf(0, 0, -4) * roll(45), v(79, 79, 4), n.teal)
	part(m, "Pupil", slitFrame * cf(0, 0, -7), v(24, 68, 3), black)
	for _, s in sides do
		part(m, "Tip", slitFrame * cf(0, 34 * s, -7) * roll(45), v(17, 17, 3), black)
		part(m, "Lid", slitFrame * cf(0, s * 68, 0) * roll(-5), v(121, 13, 9), black)
		part(m, "Lash", slitFrame * cf(64 * s, 44, 0) * roll(-s * 34), v(12, 78, 9), black)
		for i = -2, 2 do
			part(m, "Eye", slitFrame * cf(14 * s, 13 * i, -6.4), v(0.3, 12.9, 0.25), n.teal)
		end
	end
end

local function giant(root: Inst)
	local m = Dom.model("Giant", root)
	-- The off-centre hunch leaves a gap above the Howl for the eclipse.
	local f = cf(128, 0, 846)
	part(m, "Mantle", f * cf(0, 80, 0), v(112, 166, 49), black)
	part(m, "Hump", f * cf(22, 159, 0) * roll(24), v(110, 81, 47), n.obsidian)
	part(m, "Shoulders", f * cf(0, 142, -4) * roll(8), v(183, 55, 39), black)
	for _, s in sides do
		local arm = f * cf(92 * s, 98, -12) * roll(s * 17)
		part(m, "Arm", arm, v(34, 133, 38), black)
		part(m, "Edge", arm * cf(14 * s, 9, -19), v(5, 98, 2), n.grape)
		local paw = f * cf(s * 94, 48, -44)
		part(m, "Knuckle", paw, v(54, 27, 50), n.obsidian)
		for j = -1, 1 do
			part(m, "Claw", paw * cf(17 * j, -9, -26) * roll(-j * 10), v(13, if j == 0 then 53 else 41, 16), black)
			part(m, "Tip", paw * cf(17 * j, -24, -35) * roll(-j * 10), v(7, 17, 2), n.violet)
		end
		for j = 1, 2 do
			local spur = f * cf(17 + s * (48 + 15 * j), 184 - j * 10, -6) * roll(-s * (21 + j * 11))
			part(m, "Spine", spur, v(17, 94 - j * 8, 20), black)
			part(m, "Ridge", spur * cf(-6 * s, 19, -10), v(4, 33, 2), n.violet)
		end
	end
	local head = f * cf(-17, 162, -35) * roll(-9)
	part(m, "Mask", head, v(104, 78, 35), black)
	part(m, "Crown", head * cf(0, 40, 0), v(84, 15, 31), n.obsidian)
	part(m, "Chin", head * cf(0, -41, 0), v(75, 14, 29), n.obsidian)
	for _, s in sides do
		local horn = head * cf(s * 47, 39, 0) * roll(-s * 24)
		part(m, "Horn", horn, v(19, 60, 25), black)
		part(m, "Tip", horn * cf(-s * 3, 25, 0) * roll(37 * s), v(11, 26, 14), n.grape)
		local eye = head * cf(s * 25, 14, -18) * roll(19 * s)
		part(m, "Brow", eye * cf(0, 10, 0), v(47, 5, 5), n.grape)
		slit(m, eye, 37, n.teal)
		stare(m, head * cf(s * 30, 32, -18), 6, n.violet)
	end
	part(m, "Maw", head * cf(0, -18, -18), v(91, 33, 3), n.grape)
	part(m, "Throat", head * cf(0, -18, -20), v(88, 28, 2), black)
	teeth(m, head * cf(0, -4, -22), 9, 9.6, 23, 4)
	teeth(m, head * cf(0, -32, -22) * roll(180), 6, 13, 8, 4)
end

local function docks(root: Inst)
	local m = Dom.model("Docks", root)
	for i = 1, Plots.plots do
		local f = cf(Plots.dockX(i), 0, 0)
		part(m, "UnderDock", f * cf(0, 0.45, 0.33), v(15.8, 0.99, 0.61), black)
		for _, s in sides do
			local post = f * cf(s * 7.5, 0, -1)
			part(m, "Corruption", post * cf(0, 2.1, 0), v(1.8, 4.7, 1.8), n.grape)
			part(m, "Vein", post * cf(0, 3, -4.2), v(0.85, 0.54, 10.2), n.violet)
			part(m, "Tendril", post * cf(-s * 1.3, 4.55, 0) * roll(s * 31), v(4.4, 1.1, 1.3), black)
			stare(m, f * cf(3.6 * s, 0.50, 0.78), 1.36, if s == 1 then n.teal else n.violet)
		end
	end
	-- The five mast lanterns frame the player's view between neighbouring piers.
	for i = 0, Plots.plots do
		local f = cf(Plots.dockX(i + 1) - Plots.pitch / 2, 9.6, -4.82)
		part(m, "Mask", f, v(4.55, 3.48, 0.64), black)
		stare(m, f * cf(0, 0.68, -0.46), 1.58, if i % 2 == 0 then n.teal else n.violet)
		teeth(m, f * cf(0, -0.16, -0.48), 3, 1.32, 1.4, 0.36)
		for _, s in sides do
			part(m, "Horn", f * cf(2.28 * s, 2.3, 0.52) * roll(-s * 22), v(0.84, 3.72, 1.14), n.grape)
		end
	end
end

-- The hooked tips turn back towards the shore. Each segment starts at the last joint.
local function tendril(m: Inst, f: any, s: number, u: number)
	local joint = f
	for i, degrees in { -16, 21, 69, 127 } do
		local length = (6 - i) * u
		local width = (3.4 - i * 0.56) * u
		local stem = joint * roll(degrees * s)
		part(
			m,
			"Tendril",
			stem * cf(0, length / 2, 0),
			v(width, length + width * 0.42, width),
			if i % 2 == 0 then n.obsidian else black
		)
		if i == 2 then
			local face = stem * cf(0, 0.65 * length, -width / 2)
			part(m, "Vein", face * cf(0, -u, 0), v(0.43 * u, length, u * 0.2), n.grape)
			stare(m, face * cf(0, 0, -u * 0.14), math.min(6, u * 0.87), n.teal)
		end
		joint = stem * cf(0, length, 0) * roll(-degrees * s)
	end
	part(m, "Tooth", joint * cf(0, -u, 0) * turn(0, s * math.pi / 2, math.pi), v(u, 2.7 * u, u), bone, 0, "WedgePart")
end

local function walls(root: Inst, map: Inst)
	local m = Dom.model("Walls", root)
	local trees = Dom.model("Trees", root)
	for _, s in sides do
		-- Inward faces of the two offset canopy blocks beside the plaza.
		local canopy = if s == 1 then cf(143.64, 19.6, -106.56) else cf(-146.07, 14.31, -109.35)
		local tree = canopy * turn(0, s * math.pi / 2, 0)
		for _, k in sides do
			stare(trees, tree * cf(k * 1.89, k * 0.9, 0), 1.5, n.teal)
		end
		for i, z in { -114, 94, 325, 475, 727 } do
			local wall = cf(s * 202.7, if i % 2 == 0 then 24 else 16, z) * turn(0, s * math.pi / 2, 0)
			stare(m, wall * cf(0, 0, -1.2), if i % 3 == 0 then 6 else 4.8, if i % 2 == 0 then n.violet else n.teal)
		end
		-- Each hook rises outside the wall, then folds over the battlements.
		for i, z in { 275, 438, 599 } do
			local u = ({ 0.56, 0.78, 1 })[i]
			local joint = cf(s * 248, 0, z - 42 * s) * turn(0, 0.19 * s, 0)
			for j, angle in { -6, 19, 57, 96, 136, 171 } do
				local length = ({ 114, 77, 54, 38, 32, 41 })[j] * u
				local w = (48 - j * 6) * u
				local stem = joint * roll(angle * s)
				local mid = stem * cf(0, length / 2, 0)
				part(m, "Tendril", mid, v(w, length + w * 0.51, w), if j % 2 == 0 then n.obsidian else black)
				if j == 2 then
					part(m, "Vein", mid * cf(-s * w * 0.34, 0, -w / 2), v(0.15 * w, length, 1), n.violet)
					stare(m, mid * cf(0, 0, -w / 2 - 0.66), 6, n.teal)
				end
				joint = stem * cf(0, length, 0) * roll(-angle * s)
			end
			part(
				m,
				"Talon",
				joint * cf(0, -10 * u, 0) * turn(0, s * math.pi / 2, math.pi),
				v(9, 28, 11) * u,
				bone,
				0,
				"WedgePart"
			)
		end
	end
	for _, tree in map.Backdrop:GetChildren() do
		local cluster = tree:FindFirstChild("Cluster")
		if cluster then
			local p = cluster.Voxel.Position
			if math.abs(p.X) > 209 and p.Z > 0 and p.Y > 50 then
				local f = Dom.look(p.X, p.Y, p.Z, 0, p.Y, 0) * cf(0, 0, -11)
				stare(trees, f, 4.7, if p.X > 0 then n.teal else n.violet)
			end
		end
	end
end

local function lake(root: Inst)
	local m = Dom.model("Lake", root)
	-- Eyes break the surface in staggered shoals between the four throw lanes.
	for i, spot in
		{
			{ -5, 39 },
			{ 55, 62 },
			{ -56, 78 },
			{ 7, 94 },
			{ 70, 127 },
			{ -10, 165 },
			{ -60, 198 },
			{ 54, 207 },
			{ -122, 252 },
			{ 6, 278 },
			{ 76, 299 },
			{ -121, 356 },
			{ 119, 390 },
			{ -66, 439 },
			{ 66, 485 },
			{ -12, 508 },
			{ -118, 558 },
			{ 4, 653 },
		}
	do
		local x, z = spot[1], spot[2]
		local width = ({ 4.5, 5.8, 3.3, 6 })[i % 4 + 1]
		local f = Dom.look(x, 0.69, z, 0, 0.69, 0) * turn(0.32, 0, 0)
		part(m, "Rift", f, v(3 * width, 2.5, 3), black)
		stare(m, f * cf(0, 0.36, -1.67), width, if i % 3 == 0 then n.violet else n.teal)
	end
	for _, s in sides do
		tendril(m, cf(138 * s, 0, 197 + 28 * s), s, 4.8)
		tendril(m, cf(146 * s, 0, 488 - 63 * s), s, 7.4)
		tendril(m, cf(69 * s, 0, 294 + 67 * s), s, 4.1)
		for i, z in { 109 + 23 * s, 344 - 21 * s, 578 + 28 * s } do
			local x = if i == 2 then 64 * s else 132 * s
			local f = cf(x, 0, z) * turn(0, s * 0.43, 0) * roll(s * 7)
			local h = 5 + i * 4
			part(m, "Jaw", f, v(33, h, 9), n.grape)
			part(m, "Maw", f * cf(0, 0, -4), v(31, h - 1, 3), black)
			teeth(m, f * cf(0, h * 0.44, -6) * roll(180), 5, 6, h, 4)
			stare(m, f * cf(0, h * 0.29, -5.8), 5.9, n.teal)
		end
	end
	tendril(m, cf(-7, 0, 186), -1, 3.5)
	for i, spot in { { -64, 512 }, { 64, 580 }, { 0, 681 } } do
		local f = cf(spot[1], 0, spot[2]) * turn(0, 0.2 * (-1) ^ i, 0)
		part(m, "Back", f, v(22, 13, 65), black)
		for j = -1, 1 do
			local h = if j == 0 then 38 else 19
			local fin = f * cf(0, h / 2 + 5, j * 19) * roll(9 * j)
			part(m, "Fin", fin, v(9, h, 20), n.obsidian, 0, "WedgePart")
			if j == 0 then
				part(
					m,
					"Ridge",
					fin * cf(0, 0, -0.3) * turn(math.atan(20 / h), 0, 0),
					v(9.5, math.sqrt(h * h + 400), 2),
					n.violet
				)
			end
		end
	end
end

local function hub(root: Inst, map: Inst)
	local m = Dom.model("Hub", root)
	for _, s in sides do
		tendril(m, cf(63 * s, 0, -96) * turn(0, math.pi, 0), s, 2.6)
		-- Forks point into the path, with a thin neon seam along each split.
		local function point(j: number)
			return v(36 * j - 144, 0.56, -76 + s * (11 + (-1) ^ j * (2 + 2 * math.sin(j * 2.1 + s))))
		end
		for i = 0, 7 do
			local a, b = point(i), point(i + 1)
			local edge = roblox.CFrame.lookAt((a + b) / 2, b) * turn(0, math.pi / 2, 0)
			part(m, "Fracture", edge, v(38, 0.32, 3.9), black)
			part(m, "Vein", edge * cf(0, 0.23, 0), v(37, 0.17, 1.68), n.violet)
			local fork = edge * cf(8 * (-1) ^ i, 0.36, -3.1 * s) * turn(0, -s * 0.72, 0)
			part(m, "Spark", fork, v(10, 0.17, 0.39), n.violet)
		end
	end
	for _, lamp in map.Hub.PlazaProps:GetChildren() do
		if lamp:GetAttribute("PropId") == "lantern_post_hub" then
			local p = lamp.Post.Position
			for j = 1, 4 do
				local f = cf(p.X, 1.04 + j * 1.52, p.Z) * turn(0, j * math.pi / 2, 0) * cf(0, 0, -1.1) * roll(-34)
				part(m, "Coil", f, v(3.34, 1.19, 1.15), if j % 2 == 0 then black else n.grape)
				if j == 4 then
					stare(m, f * cf(0, 0, -0.69), 1.19, n.teal)
				end
			end
		end
	end
	for i = 1, Plots.plots do
		local x, _, _, _, _, z = Plots.tank(i)
		local rear = cf(x, 17.69, z - 10.96)
		part(m, "Mask", rear, v(14.7, 5.85, 0.84), black)
		stare(m, rear * cf(0, 0.34, -0.56), 5.4, if i % 2 == 0 then n.teal else n.violet)
	end
	local shop = map.Hub.Shops.Floor.CFrame * cf(0, -0.2, 0)
	for i = -1, 1 do
		local bay = shop * cf(7 * i, 4.97, 4.6) * turn(0, math.pi, 0)
		part(m, "Window", bay, v(6.33, 3.16, 0.65), black)
		stare(m, bay * cf(0, 0, -0.49), 2.31, if i == 0 then n.violet else n.teal)
	end
	-- The crowned shop mascot looks both ways, toward the plaza and the rear steps.
	for _, s in sides do
		local mask = shop * cf(0, 19.1, (if s == 1 then 7.72 else 6.1) * s) * turn(0, if s == 1 then math.pi else 0, 0)
		part(m, "Mask", mask, v(19, 10.7, 1.52), black)
		stare(m, mask * cf(0, 2.69, -0.92), 6, n.teal)
		part(m, "Maw", mask * cf(0, -2.56, -0.86), v(17, 5, 0.45), n.grape)
		teeth(m, mask * cf(0, -0.13, -1.23), 7, 2.31, 4.71, 0.84)
	end
end

local function carousel(root: Inst)
	local m = Dom.model("Carousel", root)
	-- Match the drum and rabbit in polish.luau. The hanging teeth sit outside the fish poles.
	local base = cf(-82, 0, 757) * turn(0, math.rad(-7), 0)
	for i = -4, 4 do
		local rim = base * turn(0, i * math.pi / 12, 0) * cf(0, 58, -55.35)
		local h = if i % 2 == 0 then 16 else 10
		part(m, "Corruption", rim, v(14.8, 14, 1.8), if i % 2 == 0 then black else n.grape)
		part(
			m,
			"Tooth",
			rim * cf(0, -6 - h / 2, 0) * turn(0, math.pi / 2, math.pi),
			v(1.7, h, 8),
			palette.day.orchid,
			0,
			"WedgePart"
		)
		if i % 3 == 0 then
			stare(m, rim * cf(0, 0, -1.1), 4.8, n.teal)
		end
	end
	local head = base * cf(0, 141, 0)
	for _, s in sides do
		local eye = head * cf(21 * s, 5, -44)
		part(m, "Socket", eye, v(27, 28, 3), black)
		part(m, "Iris", eye * cf(0, 0, -2) * roll(45), v(14, 14, 2), n.violet)
		part(m, "Pupil", eye * cf(0, 0, -3), v(7, 18, 2), black)
		part(m, "Eye", eye * cf(0, 0, -4.1), v(0.46, 8, 0.25), n.teal)
		part(m, "Drip", eye * cf(6 * s, -19, 0), v(3, 17, 2), n.grape)
	end
	local jaw = head * cf(0, -15, -45)
	part(m, "Maw", jaw, v(51, 19, 4), black)
	teeth(m, jaw * cf(0, 9, -2.3), 9, 5.5, 14, 2)
end

local function sentries(root: Inst)
	local m = Dom.model("Sentries", root)
	for i, spot in { { -467, 1088, 238 }, { 548, 1535, 238 } } do
		local x, z, h = spot[1], spot[2], spot[3]
		local f = Dom.look(x, -6, z, 0, -6, z - 220)
		part(m, "Shroud", f * cf(0, h * 0.4, 0), v(0.2, 0.83, 0.19) * h, black)
		part(m, "Mantle", f * cf(0, h * 0.65, 0), v(0.46, 0.15, 0.21) * h, n.obsidian)
		local mask = f * cf(0, h * 0.81, 0) * roll(if i == 1 then 14 else -18)
		part(m, "Mask", mask, v(0.31, 0.26, 0.2) * h, n.obsidian)
		for _, s in sides do
			part(m, "Horn", mask * cf(s * 32, 27, 0) * roll(-s * 24), v(12, 50, 18), black)
			slit(m, mask * cf(18 * s, 4, -0.1 * h - 1) * roll(s * 16), 29, if i == 1 then n.violet else n.teal)
		end
	end
end

local function starfall(root: Inst)
	local m = Dom.model("Starfall", root)
	local abyss = cf(0, -85, 2070)
	for i, diameter in { 612, 584, 558 } do
		local disc = part(
			m,
			"Void",
			abyss * cf(0, 4 * i, 0) * turn(0, 0, math.pi / 2),
			v(9, diameter, diameter),
			({ n.grape, n.violet, black })[i]
		)
		disc.Shape = roblox.Enum.PartType.Cylinder
	end
	for i = 0, 25 do
		local rim = abyss * turn(0, i * math.pi / 13, 0) * cf(0, 8, 282)
		local h = if i % 2 == 0 then 124 else 83
		local fang = rim * turn(-0.68, 0, 0)
		part(
			m,
			"Tooth",
			fang * cf(0, h / 2, 0) * turn(0, if i % 2 == 0 then math.pi / 2 else -math.pi / 2, 0),
			v(35, h, 58),
			if i % 2 == 0 then bone else palette.day.orchid,
			0,
			"WedgePart"
		)
	end
	local face = abyss * cf(0, 17.2, 0) * turn(math.pi / 2, 0, 0)
	for _, s in sides do
		local eye = face * cf(89 * s, 0, 0) * roll(s * 21)
		slit(m, eye, 137, n.teal)
		for j = -1, 1 do
			part(m, "Eye", eye * cf(0, 13 * j, -1.36), v(0.3, 12.9, 0.25), n.violet)
		end
		for _, k in sides do
			slit(m, face * cf(53 * s, 101 * k, 0) * roll(s * 19), 64, n.violet)
		end
	end
end

function Horror.build(map: Inst)
	local root = Dom.folder("NightHorror", map)
	eclipse(root)
	giant(root)
	docks(root)
	walls(root, map)
	lake(root)
	hub(root, map)
	carousel(root)
	sentries(root)
	starfall(root)
	assert(Dom.countParts(root) <= 750, "NightHorror exceeds its part budget")
	for _, m in root:GetChildren() do
		m.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
	end
end

return Horror
