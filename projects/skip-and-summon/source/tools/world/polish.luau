--!strict

local roblox = require("@lune/roblox")
local Dom = require("./dom")
local Brick = require("./v7/brick")
local V7 = require("./v7/palette")
local Letters = require("./letters")
local Lakes = require("./v7/lakes")
local Props = require("./props")
local PlotLayout = require("../../common/shared/Config/Plots")
local Polish = {}

type Inst = Dom.Inst
local cf, v = Dom.cf, Dom.v3
local angle = roblox.CFrame.Angles
local rad = math.rad
local sides = { -1, 1 }

local d, n = V7.day, V7.night
local stud, glow = Brick.stud, Brick.glow

local function recolor(map: Inst)
	Dom.tag(map.Hub.TideGauge.Glow, "NightGlow")
	local hub: { [string]: any } =
		{ Meadow = d.jade, Bank = d.jade, FarShore = d.ocean, Beacon = d.lilac, Bed = d.pine }
	for _, part in map.Hub:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and hub[part.Name] then
			part.Color = hub[part.Name]
			part.CastShadow = false
		end
	end
end

local function roll(deg: number)
	return angle(0, 0, rad(deg))
end

-- The same bright square reflection reads on the mast heads and the market roof.
local function face(m: Inst, f: any, u: number, light: any)
	local function tile(name: string, x: number, y: number, z: number, w: number, h: number, t: number, color: any)
		stud(m, name, f * cf(x * u, y * u, z * u), v(w, h, t) * u, color)
	end
	for _, s in sides do
		local x = s * 0.235
		tile("Socket", x, 0, 0.02, 0.23, 0.29, 0.08, d.navy)
		tile("Button", x, 0, 0.063, 0.20, 0.245, 0.04, d.ink)
		tile("Iris", x, -0.084, 0.106, 0.13, 0.036, 0.024, d.aqua)
		local a = math.min(1.75, 0.078 * u)
		glow(m, f * cf((x + 0.034) * u, 0.05 * u, 0.095 * u), v(a, a, 0.14), light)
		tile("Spark", x - 0.046, 0, 0.091, 0.034, 0.034, 0.026, d.pearl)
		tile("Cheek", s * 0.329, -0.165, 0.023, 0.152, 0.066, 0.048, d.pink)
	end
	tile("Smile", 0, -0.106, 0.027, 0.142, 0.056, 0.065, d.ink)
	tile("Tooth", 0.033, -0.107, 0.065, 0.035, 0.055, 0.023, d.pearl)
end

local function rabbit(m: Inst, head: any)
	-- The head looks down local -Z. Its stepped silhouette continues around the cheeks and chin.
	Brick.cushion(m, head, v(99, 75, 54), d.peach)
	Brick.cushion(m, head * cf(0, 1, -3), v(93, 79, 60), d.gold)
	Brick.cushion(m, head * cf(0, 1, -6), v(83, 72, 62), d.lemon)
	Brick.cushion(m, head * cf(0, -13, -36), v(51, 26, 9), d.cream)
	stud(m, "Crown", head * cf(0, 41, 0), v(54, 2, 43), d.cream)
	for _, s in sides do
		local ear = head * cf(27 * s, 49, 4) * roll(if s < 0 then 27 else -12)
		Brick.cushion(m, ear, v(28, 74, 23), d.gold)
		Brick.cushion(m, ear * cf(0, 3, -3), v(24, 69, 22), d.lemon)
		Brick.cushion(m, ear * cf(0, 5, -14), v(16, 51, 3), d.berry)
		Brick.cushion(m, ear * cf(0, 6, -15.6), v(12, 46, 2), d.pink)
		stud(m, "Tip", ear * cf(0, 32, -14), v(13, 4, 2), d.cream)
		for j = 0, 4 do
			local seam = ear * cf(0, 1 + 5.2 * j, -16.7) * roll(-s * 17)
			stud(m, "Seam", seam, v(5.2, 1.7, 0.6), d.blush)
			glow(m, seam * cf(0, 0, -0.4), v(4.2, 0.92, 0.3), n.violet)
		end
		local eye = head * cf(21 * s, 5, -37)
		Brick.cushion(m, eye, v(27, 28, 4), d.caramel)
		Brick.cushion(m, eye * cf(0, 0.6, -1.6), v(25, 26, 4), d.navy)
		Brick.cushion(m, eye * cf(0, 0.6, -3.7), v(21, 22, 1.4), d.ink)
		local thread = if s < 0 then d.pink else d.mint
		for _, k in sides do
			stud(m, "CrossStitch", eye * cf(0, 0, -4.8 + k * 0.06) * roll(45 * k), v(2.6, 15, 1.3), thread)
			for _, j in sides do
				-- The four teal holes sit above the thread ends so they remain visible after dusk.
				local hole = eye * cf(k * 5, j * 5, -5.57)
				stud(m, "ButtonHole", hole, v(3.9, 3.9, 0.88), d.pine)
				glow(m, hole * cf(0, 0, -0.54), v(1.98, 1.98, 0.3), n.teal)
			end
		end
		stud(m, "Glint", eye * cf(6.9, 7.5, -5.1), v(3.6, 3.5, 1.1), d.pearl)
		stud(m, "Reflection", eye * cf(0, -8.5, -4.43), v(9, 1.36, 0.61), thread)
		local cheek = head * cf(32 * s, -11, -37.6)
		Brick.cushion(m, cheek, v(14, 7, 3), d.pink)
		for k = -1, 1 do
			stud(m, "Freckle", cheek * cf(k * 3, 0, -1.64) * roll(-20), v(1.35, 3, 0.56), d.blush)
		end
		local paw = head * cf(33 * s, -35, -15)
		Brick.cushion(m, paw, v(25, 23, 33), d.gold)
		Brick.cushion(m, paw * cf(0, 1, -4), v(23, 20, 30), d.lemon)
		for j = -1, 1 do
			Brick.cushion(m, paw * cf(6.5 * j, -3 + math.abs(j), -17), v(6, 10, 8), d.cream)
		end
		for j = -2, 2 do
			stud(m, "Seam", head * cf(49.6 * s, 7 * j, 0) * angle(rad(22), 0, 0), v(1, 2, 8), d.caramel)
		end
	end
	Brick.cushion(m, head * cf(0, -13, -41), v(35, 15, 3), d.navy)
	for j = -3, 3 do
		local y = -11 + 0.32 * j * j
		stud(m, "Tooth", head * cf(j * 4.45, y, -43) * roll(j * 6), v(3.92, if j % 2 == 0 then 7 else 4, 2), d.pearl)
	end
	Brick.cushion(m, head * cf(0, -3, -42), v(10, 7, 6), d.plum)
	stud(m, "Glint", head * cf(2, -1.8, -45), v(3, 1.2, 1), d.orchid)
	local patch = head * cf(-9, 27, -37.5) * roll(13)
	stud(m, "Patch", patch, v(19, 11, 2), d.plum)
	stud(m, "Patch", patch * cf(0, 0, -1), v(16.8, 9, 0.64), d.lilac)
	for j = -2, 2 do
		for _, k in sides do
			stud(m, "Seam", patch * cf(j * 3.6, k * 5, -1.4) * roll(12), v(1.28, 3.5, 1), d.cream)
		end
	end
	local bow = head * cf(0, -38, -31)
	for _, s in sides do
		Brick.cushion(m, bow * cf(s * 11, 0, 0) * roll(s * 12), v(18, 14, 10), d.berry)
		stud(m, "Fold", bow * cf(s * 11, 1, -5) * roll(s * 12), v(13, 7, 1.2), d.pink)
	end
	Brick.block(m, bow, V7.rose, v(10, 11, 13))
end

local function carousel(root: Inst)
	local m = Dom.model("Carousel", root)
	m.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
	-- Leave the centre of the north wall open for the Howl and the cracked moon.
	local base = cf(-82, 0, 757) * angle(0, rad(-7), 0)
	local function course(y: number, r: number, h: number, color: any)
		local part = stud(m, "Drum", base * cf(0, y, 0) * roll(90), v(h, 2 * r, 2 * r), color)
		part.Shape = roblox.Enum.PartType.Cylinder
	end
	course(20, 42, 5, d.plum)
	course(23.5, 43, 2, d.gold)
	course(25, 42, 1, d.cream)
	course(40, 18, 29, d.pine)
	course(41, 19, 18, d.jade)
	course(56, 46, 4, d.navy)
	course(60, 50, 4, d.berry)
	course(65, 49, 6, d.pink)
	course(71, 40, 6, d.blush)
	course(77, 30, 6, d.cream)
	course(83, 25, 6, d.gold)
	course(90, 22, 8, d.plum)
	course(100, 21, 12, d.navy)
	course(106, 28, 4, d.gold)
	local function post(f: any, c: V7.Swatch, w: number, h: number)
		stud(m, "Plinth", f * cf(0, w * 0.55, 0), v(w * 1.48, w * 1.1, w * 1.48), c.base)
		stud(m, "Shaft", f * cf(0, (h + w * 0.1) / 2, 0), v(w, h - w * 2.1, w), c.body)
		stud(m, "Lip", f * cf(0, h - w / 2, 0), v(w * 1.5, w, w * 1.5), c.cap)
	end
	for i = 0, 15 do
		local spoke = base * angle(0, math.pi * i / 8, 0)
		local cloth = if i % 2 == 0 then d.pink else d.cream
		local edge = spoke * cf(0, 59, -52)
		stud(m, "Valance", edge, v(19.6, 10, 5), cloth)
		stud(m, "Scallop", edge * cf(0, -6.4, 0), v(10, 3, 4.5), cloth)
		stud(m, "Hem", edge * cf(0, -8, 0), v(7, 1.5, 4.8), d.gold)
		stud(m, "Medal", edge * cf(0, -1, -2.6) * roll(45), v(5, 5, 1), d.caramel)
		glow(m, edge * cf(0, -1, -3.19) * roll(45), v(1.98, 1.98, 0.35), d.lemon)
		stud(m, "Braid", edge * cf(0, 5, 0), v(19, 3.4, 6.1), d.gold)
		glow(m, edge * cf(0, 5, -3.12), v(7.6, 0.5, 0.32), d.lemon)
		for j = 0, 3 do
			local r = 50 - 8 * j
			local panel = spoke * cf(0, 68 + j * 4 + (i % 2) * 0.15, -r)
			stud(m, "Canopy", panel, v(r * 0.393, 5, 8.05), cloth)
			if j == 3 then
				stud(m, "Piping", panel * cf(0, 2.35, -3.5), v(r * 0.25, 0.5, 1.25), d.gold)
			end
		end
		if i % 2 == 1 then
			continue
		end
		local c = ({ V7.sky, V7.rose, V7.mint, V7.sun })[i / 2 % 4 + 1]
		local stage = spoke * cf(0, 0, -38)
		-- Open bays below the floor keep Bell5 accessible from the east.
		post(stage * cf(10, 0, 0), V7.iris, 4.3, 17.5)
		stud(m, "Skirt", stage * cf(0, 16, -1), v(30, 4, 6), d.berry)
		stud(m, "Gilt", stage * cf(0, 18.6, -2), v(31, 1.7, 7), d.gold)
		stud(m, "Fascia", stage * cf(0, 21, -4.8), v(32, 3.6, 3.2), c.body)
		glow(m, stage * cf(0, 21, -6.53), v(7, 0.55, 0.32), n.teal)
		post(stage * cf(0, 25.5, 0), V7.sun, 3.2, 29)
		local fish = stage * cf(0, 38 + 3 * math.cos(i), 0) * roll(8)
		stud(m, "Body", fish * cf(0, -0.75, 0), v(13, 7.5, 8), c.body)
		stud(m, "Back", fish * cf(0, 3.75, 0), v(11.8, 1.5, 6.8), c.cap)
		for _, s in sides do
			stud(m, "Tail", fish * cf(-7, s * 2.2, 0) * roll(36 * s), v(4, 6, 3), c.cap)
			stud(m, "Fin", fish * cf(0, 0, s * 4) * roll(-27), v(4.5, 2.6, 1.4), c.base)
		end
		stud(m, "Button", fish * cf(3.7, 0.6, -4), v(3.2, 3.2, 1), d.ink)
		glow(m, fish * cf(4.1, 1, -4.6), v(1.2, 1.2, 0.28), c.glow)
		stud(m, "Belly", fish * cf(1, -2.4, -4), v(9, 1.55, 0.7), d.cream)
		stud(m, "Mullion", spoke * cf(0, 100, -21), v(4, 12, 4), d.gold)
		glow(m, spoke * cf(0, 100, -23.08), v(0.48, 8, 0.31), n.teal)
	end
	rabbit(m, base * cf(0, 141, 0))
end

-- Pinwheels flank the carousel on the north bank.
local function pinwheel(m: Inst, f: any, h: number, c: V7.Swatch)
	Brick.pillar(m, f, V7.pier, h * 0.085, h * 0.76)
	local hub = f * cf(0, h * 0.73, h * 0.06) * roll(h * 3)
	for j = 0, 3 do
		local blade = hub * roll(90 * j)
		local w = h * 0.145
		local tone = if j % 2 == 0 then c else V7.iris
		stud(m, "Petal", blade * cf(w * 0.38, w * 1.21, 0), v(w * 1.34, w * 1.73, w * 0.46), tone.body)
		stud(m, "Fold", blade * cf(0, w * 1.02, w * 0.2) * roll(24), v(w * 0.62, w * 1.46, w * 0.22), tone.base)
		stud(m, "Tip", blade * cf(w * 0.54, w * 2.14, 0), v(w, w * 0.27, w * 0.42), tone.cap)
		stud(m, "Stitch", blade * cf(w * 0.77, w * 1.55, w * 0.24) * roll(45), v(w * 0.28, w * 0.28, 0.6), d.pearl)
	end
	Brick.cushion(m, hub * cf(0, 0, h * 0.047), v(0.25, 0.25, 0.11) * h, d.gold)
	Brick.cushion(m, hub * cf(0, 0, h * 0.1), v(0.2, 0.2, 0.04) * h, d.navy)
	for _, s in sides do
		local thread = hub * cf(0, 0, h * 0.12 + 0.19 + s * 0.04) * roll(45 * s)
		stud(m, "CrossStitch", thread, v(h * 0.027, h * 0.17, 0.75), d.blush)
		glow(m, thread * cf(0, 0, 0.46), v(0.48, math.min(h * 0.14, 8), 0.23), n.violet)
	end
end

local function mushroom(m: Inst, f: any, h: number, c: V7.Swatch)
	m = Dom.model("Mushrooms", m)
	m:SetAttribute("WorldModel", "mushrooms")
	Dom.tag(m, "SwayFlora")
	Brick.block(m, f * cf(0, h * 0.31, 0), V7.pier, v(0.29, 0.64, 0.27) * h)
	Brick.trim(m, f * cf(0, h * 0.58, 0), c, v(0.60, 0.11, 0.59) * h)
	local cap = f * cf(0, h * 0.62, 0)
	for i, color in { c.base, c.body, c.cap } do
		local w = 0.73 - (i - 1) * 0.14
		stud(m, "Cap", cap * cf(0, h * (0.08 + (i - 1) * 0.116), 0), v(w, 0.125, w * 0.88) * h, color)
	end
	stud(m, "Crown", cap * cf(0, h * 0.387, 0), v(0.33, 0.04, 0.29) * h, c.shine)
	for i = 0, 3 do
		local rim = cap * angle(0, i * math.pi / 2, 0)
		local r = if i % 2 == 0 then 0.26 else 0.295
		for _, k in sides do
			stud(m, "Spot", rim * cf(k * h * 0.155, h * 0.194, r * h) * roll(45), v(0.078, 0.078, 0.025) * h, d.cream)
		end
	end
end

local function lotus(m: Inst, f: any, c: V7.Swatch)
	Brick.block(m, f * cf(0, 0.32, 0), V7.mint, v(11, 0.65, 9))
	for k = 0, 3 do
		local petal = f * angle(0, k * math.pi / 2, 0) * cf(2.2, 1.63, 0) * roll(31)
		stud(m, "Lotus", petal, v(4, 1.95, 3.2), if k % 2 == 0 then c.body else c.cap)
		stud(m, "PetalTip", petal * cf(1.8, 0.16, 0), v(1.1, 1.6, 2.7), c.shine)
	end
	stud(m, "Pollen", f * cf(0, 2.14, 0), v(2.85, 2.96, 2.85), d.gold)
	glow(m, f * cf(0, 3.7, 0), v(1.95, 0.32, 1.95), c.glow)
end

local function northBank(root: Inst)
	local m = Dom.model("NorthBank", root)
	for _, row in { { -174, 740, 48 }, { 55, 751, 36 }, { 143, 726, 58 }, { 179, 746, 28 } } do
		local x, z, h = row[1], row[2], row[3]
		local f = cf(x, 0, z) * angle(0, rad(180 + x / 8), 0)
		Brick.block(m, f * cf(0, 2, 0), V7.iris, v(32, 5, 29))
		pinwheel(m, f * cf(0, 4.5, 0), h, if x < 0 then V7.sun else V7.rose)
		Brick.cluster(m, f * cf(-9, 3, 8), V7.mint, 12)
		Brick.cluster(m, f * cf(11, 3, 10), V7.iris, 7)
		lotus(m, cf(x * 0.78, 0, 694), V7.rose)
	end
end

local function boardwalk(root: Inst)
	local m = Dom.model("Promenade", root)
	for i = 0, PlotLayout.plots do
		local x = PlotLayout.dockX(i + 1) - PlotLayout.pitch / 2
		local f = cf(x, 0, -2)
		local c = if i % 2 == 0 then V7.mint else V7.rose
		Brick.pillar(m, f, c, 1.85, 7.65)
		stud(m, "Mast", f * cf(0, 17.5, 0), v(1.05, 13.8, 1.05), d.navy)
		Brick.lantern(m, f * cf(0, 7.65, 0), V7.sun, 2.66)
		face(m, f * cf(0, 9.98, -1.89) * angle(0, math.pi, 0), 3.78, c.glow)
		stud(m, "Visor", f * cf(0, 11.52, 0), v(5.06, 0.32, 5.06), c.base)
		stud(m, "Hat", f * cf(0, 11.98, 0), v(4.54, 0.68, 4.54), c.body)
		stud(m, "Hatband", f * cf(0, 12.54, 0), v(3.64, 0.51, 3.64), c.cap)
		for _, s in sides do
			local wing = f * cf(s * 2.3, 10.04, 0) * roll(32 * s)
			stud(m, "Fin", wing, v(1.38, 1.66, 1.3), c.body)
			stud(m, "Tip", wing * cf(s * 0.45, 0.81, 0), v(0.64, 0.42, 1.34), c.cap)
			glow(m, wing * cf(0, 0, -0.7), v(0.38, 1.23, 0.18), c.glow)
			stud(m, "Cuff", f * cf(0, 16.64 + s * 3.4, 0), v(1.44, 0.38, 1.44), d.gold)
		end
		stud(m, "Crossbar", f * cf(0, 23, 0), v(12.6, 0.49, 0.68), c.base)
		stud(m, "Gilt", f * cf(0, 23.32, 0), v(12.2, 0.19, 0.6), d.gold)
		stud(m, "Gem", f * cf(0, 24.25, 0) * roll(45), v(1.85, 1.85, 1.3), d.gold)
		glow(m, f * cf(0, 24.25, -0.7) * roll(45), v(1.05, 1.05, 0.2), c.glow)
		for _, s in sides do
			local index = if s > 0 then i + 1 else i
			local fabric = V7.plots[index] or V7.iris
			Brick.pennant(m, f * cf(3.02 * s, 22.91, 0), fabric, 3.25, 4.69)
			stud(m, "Clasp", f * cf(s * 5.96, 22.75, 0), v(0.92, 1.06, 1), d.gold)
			glow(m, f * cf(s * 5.96, 21.97, 0) * roll(45), v(0.85, 0.85, 0.36), d.lemon)
		end
	end
end

local function plazaProps(m: Inst)
	Props.place(m, {
		{ id = "bench", zone = "Hub", x = -50, y = 0, z = -112 },
		{ id = "bench", zone = "Hub", x = 50, y = 0, z = -112 },
		{ id = "bench", zone = "Hub", x = -150, y = 3, z = -140, yaw = 90 },
		{ id = "bench", zone = "Hub", x = 150, y = 3, z = -140, yaw = -90 },
		{ id = "bench", zone = "Hub", x = -20, y = 0, z = -150 },
		{ id = "bench", zone = "Hub", x = 20, y = 0, z = -150 },
		{ id = "flower_bed", zone = "Hub", x = -36, y = 1.2, z = -128 },
		{ id = "flower_bed", zone = "Hub", x = 36, y = 1.2, z = -128 },
		{ id = "flower_bed", zone = "Hub", x = -120, y = 0, z = -150 },
		{ id = "flower_bed", zone = "Hub", x = 120, y = 0, z = -150 },
		{ id = "rock_pebble_m", zone = "Hub", x = -165, y = 0, z = -130 },
		{ id = "rock_pebble_l", zone = "Hub", x = 168, y = 0, z = -145 },
		{ id = "fence_segment_14", zone = "Hub", x = -90, y = 0, z = -162 },
		{ id = "fence_segment_14", zone = "Hub", x = -30, y = 0, z = -162 },
		{ id = "fence_segment_14", zone = "Hub", x = 30, y = 0, z = -162 },
		{ id = "fence_segment_14", zone = "Hub", x = 90, y = 0, z = -162 },
	})
end

local function tank(m: Inst, f: any, c: V7.Swatch, index: number)
	Brick.trim(m, f * cf(0, 0.53, 0), c, v(17.7, 0.58, 17.7))
	local rear = f * cf(0, 0, -8.48) * angle(0, math.pi, 0)
	-- Leave the middle eight studs open above the glass for Huge creatures and the dock camera.
	for _, s in sides do
		stud(m, "Rim", f * cf(0, 14.1, s * 8), v(17.65, 0.82, 1.24), c.base)
		stud(m, "Piping", f * cf(0, 14.54, s * 8), v(18, 0.22, 1.46), d.gold)
		stud(m, "Rim", f * cf(8 * s, 14.1, 0), v(1.2, 0.83, 14.76), c.base)
		local roof = f * cf(s * 6, 17.27, 0) * roll(s * 54.46)
		Dom.part("Part", m, "Pane", v(7.25, 0.43, 16.7), roof, Brick.glass())
		for _, z in { -7, 0, 7 } do
			stud(m, "Rib", roof * cf(0, 0.21, z), v(7.42, 0.26, 0.64), c.shine)
		end
		stud(m, "Gable", f * cf(s * 8, 19.93, 0), v(1.37, 0.68, 17.1), c.base)
		stud(m, "Gilt", f * cf(s * 8, 20.39, 0), v(1.1, 0.27, 16.76), d.gold)
		local ear = rear * cf(s * 6.5, 20.9, -0.17) * roll(-s * 23)
		stud(m, "Fin", ear, v(2.4, 4.6, 1.9), c.body)
		stud(m, "Stripe", ear * cf(0, 0.46, 1.04), v(1.19, 2.85, 0.18), c.shine)
		stud(m, "Lobe", ear * cf(s * 1.4, -0.65, 0), v(1.04, 2.8, 1.67), c.cap)
		stud(m, "Foot", f * cf(7.99 * s, 1.4, 7.99), v(1.24, 1.6, 1.24), c.body)
		stud(m, "Foot", f * cf(7.99 * s, 1.4, -7.99), v(1.24, 1.6, 1.24), c.body)
	end
	Brick.block(m, rear * cf(0, 17.58, 0), c, v(14.6, 6, 2.32))
	face(m, rear * cf(0, 17.93, 1.16), 10.22, c.glow)
	local comb = rear * cf(0, 20.54, 0)
	if index % 3 == 1 then
		Brick.crystal(m, comb, V7.sky, 4.5)
	elseif index % 3 == 2 then
		for j = -1, 1 do
			stud(m, "Crown", comb * cf(j * 1.62, 0.4, 0) * roll(45), v(2.25, 2.25, 1.45), d.gold)
		end
	else
		Brick.cluster(m, comb, V7.rose, 2.53)
	end
	stud(m, "Hanger", f * cf(0, 13.27, 8.44), v(6.6, 0.92, 0.34), d.gold)
	stud(m, "BadgeMount", f * cf(0, 12, -8.25), v(8.93, 3.6, 0.39), c.base)
	stud(m, "Stake", f * cf(6.5, 0.96, 9.72), v(0.8, 1.56, 0.8), c.base)
	stud(m, "LabelCap", f * cf(6.5, 5.14, 10), v(7, 0.36, 0.94), d.gold)
end

local function piers(root: Inst)
	for i = 1, PlotLayout.plots do
		local x, _, _, _, _, z = PlotLayout.tank(i)
		local c = V7.plots[i]
		local m = Dom.model("Pier" .. tostring(i), root)
		tank(m, cf(x, 0, z), c, i)
		Brick.dock(m, cf(x, 1, Props.dockCenterZ), V7.pier, Props.dockWidth, Props.dockLength)
		for _, s in sides do
			for _, endZ in { -19.5, -0.5 } do
				local p = cf(x + 7.5 * s, 0, endZ)
				local cap = Dom.model("PierPost", m)
				cap:SetAttribute("WorldModel", "pier_post")
				stud(cap, "Cuff", p * cf(0, 1.6, 0), v(1.34, 0.94, 1.34), c.body)
				stud(cap, "Cap", p * cf(0, 4, 0), v(1.61, 0.54, 1.61), d.gold)
				stud(cap, "Latch", p * cf(0, 4.39, 0), v(1.25, 0.28, 1.25), d.cream)
			end
			stud(m, "Rail", cf(x + 7.56 * s, 2.65, -10), v(0.44, 0.61, 17.8), c.base)
			stud(m, "RailCap", cf(x + 7.56 * s, 3.02, -10), v(0.55, 0.16, 17.8), c.cap)
			local side = x + 12.5 * s
			stud(m, "Skirt", cf(side, 0.92, -42), v(1.6, 1.54, 40.92), c.base)
			stud(m, "Coping", cf(side, 7.58, -42), v(1.55, 0.25, 41), c.cap)
			for _, at in { -36, -48 } do
				stud(m, "Buttress", cf(side, 4, at), v(1.45, 7.7, 1.5), c.base)
				stud(m, "Bolt", cf(side, 8, at), v(1.72, 0.64, 1.78), d.gold)
			end
			stud(m, "Skirt", cf(x + 8.5 * s, 0.83, -63.25), v(6.2, 1.4, 1.48), c.base)
			Brick.lantern(m, cf(x + 4.8 * s, 8, -63.2) * angle(0, math.pi, 0), V7.sun, 1.14)
			local pathX = x + 4.72 * s
			stud(m, "Inlay", cf(pathX, 0.36, -76), v(0.44, 0.13, 23.6), c.base)
			for j = 1, 3, 2 do
				stud(m, "Stitch", cf(pathX, 0.49, -64 - j * 6), v(1.44, 0.12, 0.46), d.gold)
			end
		end
		stud(m, "RailCap", cf(x, 3.17, 0), v(14, 0.21, 0.73), c.cap)
		stud(m, "Runner", cf(x, 0.36, -76), v(9, 0.085, 23.5), c.cap)
		stud(m, "Mat", cf(x, 0.30, -55.5), v(7.9, 0.12, 15.6), c.cap)
		for _, y in { 0, 1 } do
			stud(
				m,
				"Lozenge",
				cf(x, 0.46 + y * 0.10, -76) * angle(0, math.pi / 4, 0),
				v(4.9 - 1.38 * y, 0.085, 4.9 - 1.38 * y),
				if y == 0 then c.base else d.cream
			)
		end
	end
end

local function market(root: Inst, shops: Inst)
	local m = Dom.model("Market", root)
	local f = shops.Floor.CFrame * cf(0, -0.28, 0)
	local labels = { "Stones", "Launchers", "Tank" }
	for i, c in { V7.rose, V7.sky, V7.sun } do
		local bay = f * cf((i - 2) * 7, 0, 0)
		Brick.block(m, bay * cf(0, 2.14, 2.27), c, v(6.55, 2.44, 2.47))
		local label = labels[i]
		local at = (bay * cf(0, 2.08, 3.65)).Position
		Letters.board(
			m,
			label,
			5.67,
			1.2,
			0.21,
			at.X,
			at.Y,
			at.Z,
			d.navy,
			d.gold,
			{ Letters.line(label, d.cream, Letters.builder, "Title") }
		)
		stud(m, "Fascia", bay * cf(0, 9.22, 6), v(6.98, 2.77, 2.06), c.base)
		stud(m, "Eave", bay * cf(0, 10.73, 6), v(6.95, 0.36, 2.14), c.cap)
		for j = -1, 1 do
			local tone = if j == 0 then d.cream else c.body
			local edge = bay * cf(j * 2, 6.91, 7.84)
			stud(m, "Valance", edge, v(1.98, 0.89, 0.55), tone)
			stud(m, "Tab", edge * cf(0, -0.56, 0), v(1.45, 0.33, 0.47), tone)
			stud(m, "Stripe", bay * cf(j * 2, 7.98, 5.95), v(1.98, 0.39, 3.8), tone)
		end
		if i == 1 then
			Brick.cluster(m, bay * cf(0, 3.35, 2.2), V7.iris, 1.44)
		elseif i == 2 then
			for _, s in sides do
				stud(m, "Prong", bay * cf(s * 0.66, 4.4, 2.2) * roll(-s * 28), v(0.57, 2.1, 0.66), d.gold)
			end
			stud(m, "Elastic", bay * cf(0, 5.07, 2.1), v(2.55, 0.32, 0.38), d.navy)
		else
			Brick.crystal(m, bay * cf(0, 3.3, 2.2), V7.mint, 2.83)
		end
	end
	for _, s in sides do
		Brick.pillar(m, f * cf(s * 11, 0, 4.4), V7.rose, 1.65, 10.8)
		Brick.lantern(m, f * cf(s * 11, 10.8, 4.4), V7.sun, 1.52)
	end
	-- A crowned pond creature peers over the stall. Its toes catch the front lip.
	Brick.block(m, f * cf(0, 13.42, 0), V7.rose, v(14, 1.32, 8.3))
	Brick.block(m, f * cf(0, 19.19, 0), V7.mint, v(18.6, 11.36, 11.2))
	face(m, f * cf(0, 19.76, 5.59), 17.2, V7.night.teal)
	stud(m, "Chin", f * cf(0, 15.59, 5.65), v(12.4, 1.44, 0.72), d.cream)
	for _, s in sides do
		for j = 0, 2 do
			local gill = f * cf(s * 8, 17 + j * 1.99, 1) * roll(s * (j * 28 - 18))
			local w = 7 - j * 0.68
			stud(m, "Gills", gill * cf(s * w / 2, 0, 0), v(w, 2.3, 2.5), d.berry)
			stud(m, "Lining", gill * cf(s * w / 2, 0.27, 0.28), v(w + 0.35, 1.89, 2.67), d.pink)
			stud(m, "Tip", gill * cf(s * w, 0.35, 0.29), v(1.11, 1.73, 2.32), d.blush)
			stud(m, "Flute", gill * cf(s * (w - 2), 0.36, 1.67), v(2.7, 0.36, 0.25), d.cream)
		end
		local paw = f * cf(7.26 * s, 13.55, 5.9)
		Brick.block(m, paw, V7.mint, v(4.66, 3.4, 4.2))
		for toe = -1, 1 do
			stud(m, "Toe", paw * cf(toe * 1.31, -0.48, 2.1), v(1.08, 1.14, 0.96), d.foam)
		end
		for j = 1, 3 do
			local mark = f * cf(s * (3.08 + j * 1.38), 18.66, -5.64) * roll(45)
			stud(m, "Scale", mark, v(1.21, 1.21, 0.4), if j == 2 then d.cream else d.mint)
		end
	end
	local crown = f * cf(0, 25.1, 0)
	Brick.trim(m, crown, V7.sun, v(9, 1.77, 5.8))
	for j = -1, 1 do
		local k = if j == 0 then 4.7 else 3.22
		local prong = crown * cf(j * 2.8, 0, 0) * roll(-j * 18)
		stud(m, "Gold", prong * cf(0, k / 2, 0), v(2.2, k, 3), d.gold)
		stud(m, "Point", prong * cf(0, k, 0) * roll(45), v(1.64, 1.64, 3.1), d.lemon)
		glow(m, prong * cf(0, k, 1.6) * roll(45), v(1.07, 1.07, 0.22), V7.night.teal)
	end
end

local function portal(root: Inst, gate: Inst, c: V7.Swatch, side: number)
	local m = Dom.model(gate.Name .. "Trim", root)
	local header = gate:FindFirstChild("Header")
	local h = header.Position.Y - 0.7
	local x = header.Size.X / 2
	local f = cf(header.Position.X, 0, header.Position.Z)
	for _, s in sides do
		local pillar = f * cf(s * (x + 1.56), 0, 0)
		Brick.pillar(m, pillar, c, 2.91, h + 1.4)
		Brick.trim(m, f * cf((x + 4.2) * s, h + 1.1, -1.8), c, v(7.8, 1.4, 4.2))
		stud(m, "Veneer", pillar * cf(0, h / 2, 0), v(1.34, h * 0.61, 3.16), c.cap)
		for j = -1, 1 do
			local gem = pillar * cf(0, h / 2 + j * 2.26, 0) * roll(45)
			stud(m, "Inset", gem, v(1.28, 1.28, 3.42), c.base)
			glow(m, gem * cf(0, 0, 1.8), v(0.82, 0.82, 0.22), c.glow)
		end
		local fin = f * cf((x + 6.2) * s, h + 1.8, -2.93) * roll(-s * 18)
		if side > 0 then
			Brick.crystal(m, fin, c, if s > 0 then 13 else 10)
		elseif side < 0 then
			Brick.cluster(m, fin, c, 5.8)
			Brick.pennant(m, fin * cf(1.65 * s, 1.6, 3.25), V7.rose, 3.8, 6.8)
		else
			Brick.lantern(m, fin, V7.sun, 2.02)
		end
	end
	Brick.trim(m, f * cf(0, h + 6.72, 0), c, v(2 * x + 9, 1.78, 4.84))
	local crest = f * cf(0, h + 9.7, 0)
	local body = if side == 0 then V7.sun else c
	Brick.block(m, crest, body, v(10.6, 5.54, 4.8))
	face(m, crest * cf(0, 0.18, 2.41), 8.6, body.glow)
	for _, s in sides do
		local horn = crest * cf(s * 4.5, 3, 0) * roll(-s * 27)
		stud(m, "Horn", horn, v(1.91, 4.2, 2.7), body.body)
		stud(m, "Point", horn * cf(0, 2.3, 0), v(1.4, 1.1, 2.19), body.cap)
		stud(m, "Binding", crest * roll(s * 45) * cf(0, 0, -2.49), v(0.65, 3.94, 0.37 + s * 0.03), body.base)
	end
end

local function court(m: Inst, hub: Inst)
	portal(m, hub.Gates.Travel_MistwoodLake, V7.iris, -1)
	portal(m, hub.Gates.Travel_GlacierMirror, V7.sky, 1)
	portal(m, hub.Gates.Travel_PebblePond, V7.mint, 0)
	for _, model in hub.Boards:GetChildren() do
		local p = model.Board
		local f = p.CFrame
		local event = model.Name == "EventBoard"
		local c = if event then V7.rose elseif p.Position.X < 0 then V7.iris else V7.sky
		local x, y = p.Size.X / 2, p.Size.Y / 2
		local support = f * cf(0, -p.Position.Y, -0.14)
		for _, s in sides do
			local post = support * cf((x + 1.11) * s, 0, 0)
			Brick.pillar(m, post, c, 1.38, p.Position.Y + y + 1.16)
			Brick.pennant(m, post * cf(s * 2, p.Position.Y + y, 0), c, 2.8, 5.7)
		end
		Brick.trim(m, f * cf(0, -y - 0.46, 0), c, v(2 * x + 1.8, 0.84, 1.5))
		Brick.trim(m, f * cf(0, y + 0.84, 0), V7.sun, v(2 * x + 4, 0.84, 2.26))
		local crest = f * cf(0, y + 1.9, 0)
		if event then
			Brick.crystal(m, crest * cf(0, -0.76, 0), V7.iris, 8)
			Brick.block(m, support * cf(0, 3, 0), V7.rose, v(12, 4.6, 3))
		else
			for j = -1, 1 do
				stud(m, "Crown", crest * cf(j * 1.96, 0, 0) * roll(45), v(2, 2, 1.14), d.gold)
			end
		end
	end
	for _, lamp in hub.PlazaProps:GetChildren() do
		if lamp:GetAttribute("PropId") == "lantern_post_hub" then
			local p = lamp.Post.Position
			Brick.trim(m, cf(p.X, 0.89, p.Z), V7.mint, v(2.65, 1.66, 2.65))
			stud(m, "Collar", cf(p.X, 6.75, p.Z), v(1.72, 0.57, 1.72), d.gold)
		end
	end
	for _, s in sides do
		local x = s * 136
		stud(m, "ShorePath", cf(x, 0.06, -32), v(15, 0.13, 64), d.cream)
		stud(m, "Link", cf(x, 0.1, -94), v(15, 0.12, 12), d.cream)
		for j = 0, 5 do
			local z = -57 + j * 10
			stud(m, "Sleeper", cf(x, 0.18, z), v(14, 0.10, 2), d.lemon)
			if j % 2 == 0 then
				local f = cf(x + s * 9, 0, z)
				Brick.pillar(m, f, V7.mint, 1.6, 4)
				Brick.lantern(m, f * cf(0, 4, 0), V7.sun, 1.68)
			end
		end
		local garden = cf(177 * s, 0, -36) * angle(0, rad(-62 * s), 0)
		mushroom(m, garden, 29, if s < 0 then V7.rose else V7.mint)
		Brick.cluster(m, garden * cf(-8, 0, 6), V7.mint, 6)
		Brick.crystal(m, garden * cf(6, 0, 4), V7.iris, 10)
		-- The central path splits at the event kiosk.
		stud(m, "Crossing", cf(s * 76, 0.21, -100), v(135, 0.09, 10.4), d.cream)
		for _, z in { -94.4, -105.6 } do
			stud(m, "Border", cf(s * 76, 0.23, z), v(134.9, 0.14, 0.8), d.gold)
		end
		for j = 1, 6 do
			local f = cf(s * (j * 18 + 5), 0.31, -100) * angle(0, math.pi / 4, 0)
			local tile = Dom.model("PlazaTile", m)
			tile:SetAttribute("WorldModel", "plaza_tile")
			stud(tile, "Tile", f, v(3.4, 0.09, 3.4), d.plum)
			stud(tile, "Tile", f * cf(0, 0.1, 0), v(2.16, 0.08, 2.16), d.lemon)
		end
		local bed = cf(62 * s, 0, -155)
		Brick.block(m, bed * cf(0, 1, 0), V7.mint, v(17, 2, 11))
		Brick.crystal(m, bed * cf(0, 2, 0), V7.rose, 15)
		Brick.cluster(m, bed * cf(5 * s, 2, 1), V7.mint, 4)
	end
	stud(m, "GatePath", cf(0, 0.22, -106), v(17, 0.09, 24), d.cream)
	for i, c in { d.navy, d.gold, d.cream, d.jade } do
		local w = 22 - i * 3
		stud(m, "Compass", cf(0, 0.31 + 0.10 * i, -107) * angle(0, math.pi / 4, 0), v(w, 0.08, w), c)
	end
	for _, s in sides do
		stud(m, "Needle", cf(0, 0.88 + s * 0.05, -107) * angle(0, rad(s * 45), 0), v(1.65, 0.085, 8.24), d.foam)
	end
end

function Polish.build(map: Inst)
	recolor(map)
	local root = Dom.folder("Polish", map)
	carousel(root)
	Lakes.build(root, map.Perimeter)
	northBank(root)

	boardwalk(root)
	local plaza = Dom.model("Plaza", map.Dressing)
	plazaProps(plaza)
	market(plaza, map.Hub.Shops)
	court(plaza, map.Hub)
	piers(map.Dressing)
	assert(Dom.countParts(map.Dressing.Plaza) <= 1050, "Plaza dressing exceeds its part budget")
	assert(Dom.countParts(map) + 2 <= 9500, "Map exceeds its part budget with both zone volumes")
end

return Polish
