--!strict

local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Brick = require("./brick")
local Palette = require("./palette")
type Inst = Dom.Inst
type Swatch = Palette.Swatch
local cf, v, stud = Dom.cf, Dom.v3, Brick.stud
local turn = roblox.CFrame.Angles
local D, N = Palette.day, Palette.night
local Kit = {}

local cocoa = Dom.rgb(70, 43, 58)
local fudge = Dom.rgb(111, 63, 60)
local amber = Dom.rgb(255, 145, 24)
local basalt = { base = D.ink, body = cocoa, cap = fudge, shine = D.caramel, glow = D.gold }
local honey = { base = fudge, body = amber, cap = D.gold, shine = D.lemon, glow = D.lemon }
Kit.basalt, Kit.honey = basalt, honey

local function roll(angle: number)
	return turn(0, 0, math.rad(angle))
end

local function glow(m: Inst, f: any, color: any)
	local p = Dom.part("Part", m, "Wick", v(1.9, 1.9, 0.25), f * roll(45), Dom.neon(color))
	Dom.tag(p, "NightGlow")
end
Kit.glow = glow

-- Single rounded tiers keep the distant island silhouettes within the mobile budget.
local function plate(m: Inst, f: any, w: number, h: number, d: number, color: any)
	local tier = stud(m, "Course", f * roll(90), v(h, w, d), color)
	tier.Shape = roblox.Enum.PartType.Cylinder
end
Kit.plate = plate

-- Match the voxel pile's height and keep a separate crest on larger outcrops.
function Kit.rock(m: Inst, f: any, c: Swatch, u: number)
	if u < 44 then
		stud(m, "Rock", f * cf(0, 0.74 * u, 0), v(1.38, 1.48, 1.16) * u, c.cap)
	else
		stud(m, "Rock", f * cf(0.2 * u, 0.52 * u, 0), v(1.5, 1.04, 1.1) * u, c.body)
		stud(m, "Crest", f * cf(-0.08 * u, 1.26 * u, 0.07 * u), v(0.91, 0.44, 0.91) * u, c.cap)
	end
end

function Kit.shard(m: Inst, f: any, c: Swatch, h: number)
	stud(m, "Shard", f * cf(0, h * 0.4, 0), v(0.36, 0.88, 0.36) * h, c.body)
	stud(m, "Facet", f * cf(0, h * 0.84, 0) * roll(45), v(0.25, 0.25, 0.35) * h, c.cap)
end

local function orb(m: Inst, f: any, w: number, c: Swatch)
	local layer = plate
	layer(m, f, w, w * 0.6, w, c.body)
	layer(m, f * cf(0, -0.37 * w, 0), w * 0.83, w * 0.14, w * 0.83, c.base)
	layer(m, f * cf(0, 0.37 * w, 0), w * 0.83, w * 0.14, w * 0.83, c.cap)
	stud(m, "Crown", f * cf(0, 0.47 * w, 0), v(0.58, 0.06, 0.58) * w, c.shine)
	stud(m, "Glint", f * cf(0.22 * w, 0.24 * w, 0.505 * w), v(0.11, 0.09, 0.025) * w, c.shine)
end

-- The distance between pupils is six units. Local +Z faces the docks.
local function face(m: Inst, f: any, u: number, c: Swatch, patched: boolean)
	local function tile(x: number, y: number, z: number, w: number, h: number, color: any, tilt: number?)
		stud(m, "Inlay", f * cf(x * u, y * u, z * u) * roll(tilt or 0), v(w, h, 0.18) * u, color)
	end
	local small = u < 9 and not patched
	for _, s in { -1, 1 } do
		local x = s * 3
		if small then
			tile(x, 0, 0.15, 2.63, 2.79, D.ink)
		else
			tile(x, 0, 0, 2.45, 2.5, c.base)
			tile(x, 0, 0.12, 2.06, 2.79, D.ink)
			tile(x, 0, 0.15, 2.63, 1.94, D.ink)
		end
		if patched and s == 1 then
			tile(x, 0, 0.24, 1.65, 1.65, c.body, 45)
			for _, a in { -45, 45 } do
				tile(x, 0, 0.37 + a / 1000, 0.32, 2.05, D.ink, a)
			end
		else
			tile(x + 0.35, 0.47, 0.28, 0.84, 0.84, D.pearl)
			if not small then
				tile(x, -0.76, 0.26, 1.46, 0.44, c.body)
				tile(x - 0.5, -0.05, 0.28, 0.34, 0.34, c.shine)
			end
		end
		glow(m, f * cf((x + 0.35) * u, 0.47 * u, 0.42 * u), c.glow)
		tile(3.95 * s, -1.72, 0.03, 1.46, 0.63, D.pink)
		if not small then
			tile(4.23 * s, -1.64, 0.15, 0.4, 0.24, D.blush)
			tile(0.57 * s, -1.07, 0.16, 0.34, 0.4, D.cream)
		end
	end
	tile(0, -1.28, 0, 1.93, 0.82, D.ink)
	tile(0, -1.72, 0.01, 1.31, 0.25, D.ink)
	tile(0, -1.58, 0.12, 0.89, 0.29, D.pink)
end

local function hoop(m: Inst, f: any, r: number, w: number, color: any, accent: any)
	for i = 0, 7 do
		local a = f * roll(i * 45) * cf(0, r, 0)
		stud(m, "Band", a, v(r * 0.82, w, w), color)
		if i % 4 == 0 then
			stud(m, "Clasp", a, v(w * 1.18, w * 1.27, w * 1.23), accent)
			glow(m, a * cf(0, 0, w * 0.63), accent)
		end
	end
end

function Kit.kettle(parent: Inst, f: any)
	local m = Dom.model("HoneyKettle", parent)
	hoop(m, f * cf(-82, 79, 0), 43, 15, cocoa, D.gold)
	plate(m, f * cf(0, 9, 0), 126, 18, 105, cocoa)
	plate(m, f * cf(0, 21, 0), 146, 6, 119, D.gold)
	plate(m, f * cf(0, 33, 0), 158, 18, 125, fudge)
	plate(m, f * cf(0, 76, 0), 174, 68, 132, amber)
	plate(m, f * cf(0, 113, 0), 168, 6, 128, D.lemon)
	plate(m, f * cf(0, 121, 0), 146, 10, 115, cocoa)
	plate(m, f * cf(0, 130, 0), 158, 8, 123, D.gold)
	plate(m, f * cf(0, 139, 0), 121, 10, 93, D.lemon)
	Brick.block(m, f * cf(0, 152, 0), basalt, v(38, 16, 32))
	for _, s in { -1, 1 } do
		local ear = f * cf(65 * s, 127, 0) * roll(-s * 19)
		Brick.block(m, ear, basalt, v(44, 51, 33))
		Brick.block(m, ear * cf(0, 2, 17), honey, v(29, 32, 5))
		for i = 1, 3 do
			local h = ({ 11, 21, 8 })[i]
			stud(m, "Icing", f * cf(s * (36 + 6 * i), 111 - h / 2, 65), v(6, h, 6), D.lemon)
		end
		Brick.block(m, f * cf(s * 52, 49, 54), honey, v(26, 20, 22))
		for i = -1, 1 do
			stud(m, "Claw", f * cf(s * 52 + i * 6, 45, 65), v(4, 6, 4), D.cream)
		end
	end
	face(m, f * cf(0, 93, 66), 10, Palette.sun, false)
	local core = f * cf(0, 34, 65)
	for i, color in { cocoa, D.gold, D.ink, amber, D.lemon, D.cream } do
		local a = 44 - i * 6
		stud(m, "Heart", core * cf(0, 0, i * 1.6) * roll(45), v(a, a, 5), color)
	end
	for i = 0, 7 do
		glow(m, core * roll(i * 45) * cf(0, 7, 13), D.lemon)
	end
	-- A flared spout empties into the open channel beside the forge.
	Brick.block(m, f * cf(95, 64, 0) * roll(-56), honey, v(35, 56, 36))
	Brick.block(m, f * cf(117, 89, 0) * roll(-19), honey, v(26, 57, 28))
	Brick.trim(m, f * cf(126, 114, 0) * roll(-19), Palette.sun, v(42, 12, 39))
	stud(m, "Syrup", f * cf(137, 116, 0), v(31, 8, 22), amber)
	for i = -1, 1 do
		stud(m, "Pour", f * cf(150 + 2 * i, 45, i * 7), v(12, 145, 7), if i == 0 then D.lemon else D.gold)
	end
	for i, p in { { -9, 169, 17 }, { 6, 185, 23 }, { -3, 207, 29 }, { 13, 211, 14 } } do
		Brick.cluster(m, f * cf(p[1], p[2], 3) * turn(0, i, 0), Palette.sun, p[3] * 0.74)
	end
end

function Kit.lantern(m: Inst, f: any, c: Swatch, s: number)
	stud(m, "Bulb", f * cf(0, 0.72 * s, 0), v(1.42, 1.44, 1.42) * s, c.body)
	stud(m, "Hood", f * cf(0, 1.68 * s, 0), v(1.8, 0.48, 1.8) * s, c.cap)
	glow(m, f * cf(0, 0.84 * s, 0.72 * s), c.glow)
end

local function pillar(m: Inst, f: any, c: Swatch, w: number, h: number)
	local b = math.min(w, h / 4)
	stud(m, "Plinth", f * cf(0, b / 2, 0), v(w * 1.48, b, w * 1.48), c.base)
	stud(m, "Shaft", f * cf(0, h / 2, 0), v(w, h - 2 * b, w), c.body)
	stud(m, "Lip", f * cf(0, h - b / 2, 0), v(w * 1.5, b, w * 1.5), c.cap)
end

function Kit.pipe(m: Inst, f: any, h: number)
	pillar(m, f, basalt, 18, h)
	stud(m, "Band", f * cf(0, h * 0.48, 0), v(22, 6, 22), honey.cap)
	local elbow = f * cf(0, h - 6, 0)
	stud(m, "Outlet", elbow * cf(0, 0, 17), v(16, 16, 32), fudge)
	stud(m, "Collar", elbow * cf(0, 0, 31), v(22, 22, 6), D.gold)
	stud(m, "Bore", elbow * cf(0, 0, 34), v(16, 16, 2), cocoa)
	stud(m, "Toffee", elbow * cf(0, -2, 37), v(11, 10, 9), amber)
	stud(m, "Pour", f * cf(0, (h - 9) / 2, 40), v(10, h - 7, 8), D.gold)
	stud(m, "Glint", f * cf(2, (h - 9) / 2, 44), v(3, h - 9, 1), D.lemon)
	Kit.rock(m, f * cf(0, 0, 41), honey, 7)
end

function Kit.waferMill(m: Inst, f: any)
	Brick.block(m, f * cf(0, 33, 0), basalt, v(66, 66, 55))
	Brick.trim(m, f * cf(0, 66, 0), Palette.sun, v(76, 8, 65))
	for _, s in { -1, 1 } do
		local h = 95 + s * 15
		local stack = f * cf(s * 20, 61, -9)
		pillar(m, stack, basalt, 16, h - 42)
		for i = 1, 3 do
			stud(m, "Stripe", stack * cf(0, i * 10, 0), v(17, 4, 17), amber)
		end
		Kit.rock(m, stack * cf(0, h - 42, 0), Palette.sun, 13)
		Kit.lantern(m, f * cf(s * 24, 9, 31), honey, 5)
	end
	Brick.arch(m, f * cf(0, 0, 29), Palette.sun, v(21, 22, 6))
	stud(m, "Oven", f * cf(0, 10, 28), v(21, 20, 2), amber)
	for i = -1, 1 do
		Kit.lantern(m, f * cf(i * 6, 3, 31), Palette.sun, 3)
	end
	local axle = f * cf(0, 68, 42) * roll(24)
	stud(m, "Axle", axle, v(11, 11, 40), cocoa)
	for i = 0, 3 do
		local blade = axle * roll(i * 90)
		stud(m, "Spoke", blade * cf(0, 32, 0), v(6, 65, 6), cocoa)
		stud(m, "Blade", blade * cf(5, 44, 4), v(19, 48, 6), Palette.sun.body)
		for j = -2, 2, 2 do
			stud(m, "Wafer", blade * cf(5, 44 + j * 9, 7.4), v(17, 2, 1.2), D.caramel)
		end
		stud(m, "Wafer", blade * cf(5, 44, 7.6), v(2, 46, 1.2), D.caramel)
	end
	stud(m, "AxleCap", axle * cf(0, 0, 12), v(28, 28, 13), honey.body)
	face(m, f * cf(0, 69, 60.5), 2.3, Palette.sun, true)
end

function Kit.spring(m: Inst, f: any, h: number)
	pillar(m, f, basalt, 0.61 * h, h)
	Kit.plate(m, f * cf(0, h, 0), h * 0.83, 3, h * 0.83, amber)
	for i = -1, 1 do
		local k = h * (0.68 - i * i * 0.27 + i * 0.09)
		local jet = f * cf(i * h * 0.16, h, 0) * roll(-i * 16)
		stud(m, "Fountain", jet * cf(0, k / 2, 0), v(0.12 * h, k, 0.12 * h), D.gold)
		stud(m, "Drop", jet * cf(0, k, 0), v(0.18, 0.18, 0.18) * h, Palette.sun.cap)
		glow(m, jet * cf(0, k, h * 0.095), D.lemon)
	end
end

local nacre = { base = D.lilac, body = D.ice, cap = D.foam, shine = D.pearl, glow = N.teal }

function Kit.clam(parent: Inst, f: any)
	local m = Dom.model("CrownClam", parent)
	-- The ribs overlap at the hinge and separate into scallops at the rim.
	for i = -4, 4 do
		local k = math.abs(i)
		local ray = f * cf(0, 14, -34 - k * 5) * roll(i * 16)
		local h = 202 - k * k * 3
		local c = if k % 2 == 0 then Palette.rose else Palette.iris
		stud(m, "Valve", ray * cf(0, h * 0.49, 0), v(53, h * 0.98, 20), c.base)
		Brick.block(m, ray * cf(0, h * 0.69, 10), c, v(49, h * 0.67, 18))
		stud(m, "Flute", ray * cf(0, h * 0.65, 21), v(28, h * 0.66, 6), c.cap)
		stud(m, "Ridge", ray * cf(0, h * 0.68, 25), v(7, h * 0.54, 3), c.shine)
		stud(m, "Scallop", ray * cf(0, h, 13), v(36, 24, 23), c.body)
		stud(m, "Jewel", ray * cf(0, h * 0.89, 29) * roll(45), v(13, 13, 6), Palette.sun.body)
		glow(m, ray * cf(0, h * 0.89, 32.3), N.teal)
	end
	plate(m, f * cf(0, 8, 0), 135, 16, 90, D.berry)
	plate(m, f * cf(0, 21, 0), 173, 10, 116, D.pink)
	plate(m, f * cf(0, 32, 0), 204, 12, 142, D.blush)
	plate(m, f * cf(0, 40, 0), 188, 4, 133, D.cream)
	for i = -4, 4 do
		local edge = f * turn(0, math.rad(i * 18), 0)
		stud(m, "Lip", edge * cf(0, 35, 74), v(25, 17, 20), Palette.rose.body)
		stud(m, "Gem", edge * cf(0, 36, 85) * roll(45), v(8, 8, 4), Palette.sun.body)
		glow(m, edge * cf(0, 36, 87.2), N.teal)
	end
	local pearl = f * cf(0, 85, 17)
	orb(m, pearl, 99, nacre)
	face(m, pearl * cf(0, 4, 49.5), 7.8, Palette.iris, false)
	local crown = pearl * cf(0, 52, 0) * roll(-9)
	Brick.trim(m, crown, Palette.sun, v(53, 12, 39))
	for i = -1, 1 do
		local point = crown * cf(i * 18, 13 - i * i * 5, 8) * roll(45)
		stud(m, "Point", point, v(18, 18, 12), Palette.sun.body)
		stud(m, "Gem", point * cf(0, 0, 6), v(10, 10, 5), Palette.mint.body)
		glow(m, point * cf(0, 0, 9), N.teal)
	end
	for _, s in { -1, 1 } do
		Kit.rock(m, f * cf(s * 61, 39, 26), nacre, 19)
		Brick.crystal(m, f * cf(s * 76, 39, -3), Palette.sky, 40)
	end
end

function Kit.coral(m: Inst, f: any, h: number, c: Swatch)
	local w = h * 0.16
	local function branch(a: any, length: number, width: number)
		stud(m, "Stem", a * cf(0, length / 2, 0), v(width, length, width), c.body)
		stud(m, "Bud", a * cf(0, length + width * 0.09, 0), v(1.14, 0.83, 1.14) * width, c.cap)
	end
	branch(f, h, w)
	for _, s in { -1, 1 } do
		local fork = f * cf(0, h * (0.39 + s * 0.13), 0) * turn(0, s * 0.26, 0)
		stud(m, "Arm", fork * cf(s * h * 0.18, 0, 0), v(h * 0.45, w * 0.75, w * 0.75), c.body)
		branch(fork * cf(s * h * 0.346, 0, 0), h * (0.38 - s * 0.09), w * 0.74)
	end
	stud(m, "Foot", f * cf(0, h * 0.12, 0), v(0.34, 0.26, 0.28) * h, c.base)
end

function Kit.jelly(m: Inst, f: any, w: number, c: Swatch)
	Kit.plate(m, f, w, w * 0.39, w * 0.81, c.body)
	Kit.plate(m, f * cf(0, w * 0.26, 0), w * 0.8, w * 0.13, w * 0.64, c.cap)
	stud(m, "Cap", f * cf(0, w * 0.35, 0), v(0.55, 0.05, 0.46) * w, c.shine)
	Kit.plate(m, f * cf(0, -w * 0.24, 0), w * 1.09, w * 0.09, w * 0.9, c.base)
	face(m, f * cf(0, 0, w * 0.405), w * 0.076, c, false)
	for i = -2, 2, 2 do
		local tip = f * cf(w * i * 0.18, -w * 0.27, math.cos(i * 2) * w * 0.12)
		for j = 1, 3 do
			local len = w * (0.25 - i * i * 0.026)
			tip *= roll(math.sin(i + j * 2) * 28)
			stud(
				m,
				"Ribbon",
				tip * cf(0, -len / 2, 0),
				v(w * 0.075, len + 1, w * 0.075),
				if j == 2 then c.body else c.cap
			)
			tip *= cf(0, -len, 0)
		end
		stud(m, "Bead", tip, v(0.11, 0.11, 0.11) * w, c.cap)
		glow(m, tip * cf(0, 0, w * 0.058), c.glow)
	end
end

function Kit.conch(m: Inst, f: any, w: number, c: Swatch)
	local shell = f * cf(0, w * 0.43, 0) * roll(-16)
	orb(m, shell, w, c)
	local tip = shell * cf(w * 0.09, -w * 0.05, w * 0.52)
	for i = 1, 8 do
		local length = w * (0.052 + i * 0.0725)
		stud(
			m,
			"Whorl",
			tip * cf(0, length / 2, 0),
			v(0.088 * w, length + 0.084 * w, 0.09 * w),
			if i % 2 == 0 then D.cream else D.gold
		)
		tip *= cf(0, length, 0) * roll(90)
	end
	for i = 1, 3 do
		local k = w * (0.74 - i * 0.16)
		stud(m, "Spire", shell * cf(-w * (0.33 + i * 0.18), 0, 0), v(0.26 * w, k, k), c.body)
	end
end

function Kit.falls(m: Inst, f: any, w: number, h: number)
	-- The frame is on the pool lip. Each ribbon reaches a different splash block.
	Kit.plate(m, f * cf(0, 3 - h, 11), w * 1.48, 6, 44, D.jade)
	Kit.plate(m, f * cf(0, 7 - h, 11), w * 1.32, 2, 39, D.aqua)
	for i = -2, 2 do
		local x = w * i / 5
		local d = math.cos(i * 2) * 3
		local a = f * cf(x, 0, d)
		local color = if i % 2 == 0 then D.ice else D.aqua
		stud(m, "Rapid", a * cf(0, -1, -6), v(w / 5, 5, 27), color)
		stud(m, "Sheet", a * cf(0, 3 - h / 2, 4), v(w / 5, h - 5, 9), color)
		stud(m, "Streak", a * cf(1, -h * 0.31, 8.7), v(w / 36, h * (0.54 + i * 0.03), 0.8), D.foam)
		Kit.rock(m, a * cf(0, 6 - h, 12), nacre, 9 + d)
		if i % 2 == 0 then
			stud(m, "Spray", a * cf(4, 22 - h, 17) * roll(i * 13), v(4, 5, 4), Palette.sky.cap)
			glow(m, a * cf(4, 22 - h, 19.2), N.teal)
		end
	end
end

-- Stack uneven basalt faces against a shore. The frame sits at the waterline.
function Kit.cliff(m: Inst, f: any, w: number, h: number, c: Swatch)
	if h <= 120 then
		stud(m, "Reef", f * cf(0, h / 2 - 3, 0), v(w, h + 6, w * 0.79), c.body)
		return
	end
	stud(m, "Reef", f * cf(0, h * 0.18 - 3, 0), v(w, h * 0.36 + 6, w * 0.79), c.base)
	stud(m, "Bluff", f * cf(0, h * 0.66, -w * 0.05), v(w * 0.86, h * 0.68, w * 0.74), c.body)
end

-- The pale tread repeats across the three lakes. A diamond marks turns and landings.
function Kit.step(m: Inst, f: any, w: number, depth: number, h: number, c: Swatch, marker: boolean)
	stud(m, "Riser", f * cf(0, -h / 2 - 1.5, 0), v(w + 1, h + 1, depth + 1), c.base)
	stud(m, "Tread", f * cf(0, -0.5, 0), v(w - 2, 1, depth - 1), c.shine)
	if marker then
		local a = f * turn(-math.pi / 2, 0, 0)
		stud(m, "Waymark", a * roll(45), v(7, 7, 0.5), c.body)
		glow(m, a * cf(0, 0, 0.35), c.glow)
	end
end

function Kit.island(m: Inst, f: any, w: number, c: Swatch)
	Kit.plate(m, f * cf(0, -w * 0.13, 0), w * 0.83, w * 0.15, w * 0.64, N.slate)
	Kit.plate(m, f * cf(0, -w * 0.055, 0), w, w * 0.066, w * 0.8, c.base)
	Kit.plate(m, f * cf(0, -w * 0.011, 0), w * 0.94, w * 0.022, w * 0.74, c.cap)
	for i = -2, 2 do
		if math.abs(i) == 1 then
			continue
		end
		local k = w * (0.39 - i * i * 0.058 + 0.064 * math.sin(i * 3.9))
		local a = f * cf(i * w * 0.157, -w * 0.15, w * math.cos(i * 2) * 0.12)
		stud(
			m,
			"Root",
			a * cf(0, -k * 0.39, 0),
			v(w * 0.27, k * 0.81, w * 0.29),
			if i % 2 == 0 then N.obsidian else N.slate
		)
		if i % 2 == 0 then
			stud(m, "Pendant", a * cf(0, -k * 0.81, 0) * roll(45), v(0.11, 0.11, 0.16) * w, c.body)
			glow(m, a * cf(0, -k * 0.81, w * 0.082), c.glow)
		end
	end
end

function Kit.spark(m: Inst, f: any, w: number, c: Swatch)
	if w >= 18 then
		stud(m, "Ray", f, v(w * 0.18, w, w * 0.15), c.cap)
		stud(m, "Ray", f, v(w * 0.75, w * 0.18, w * 0.17), c.shine)
	end
	stud(m, "Flare", f * roll(45), v(0.34, 0.34, 0.24) * w, c.body)
	glow(m, f * cf(0, 0, 0.13 * w), c.glow)
end

function Kit.star(parent: Inst, f: any)
	local m = Dom.model("FallenStar", parent)
	plate(m, f * cf(0, 5, 0), 193, 10, 133, N.grape)
	plate(m, f * cf(0, 11, 0), 158, 3, 104, N.teal)
	plate(m, f * cf(0, 14, 0), 144, 3, 92, N.obsidian)
	local star = f * cf(0, 106, 0) * roll(-12)
	-- Nested stepped points keep the gold outline visible around the cream face.
	for i = 0, 4 do
		local ray = star * roll(72 * i)
		for j = 0, 4 do
			local a = ray * cf(0, 47 + 15 * j, 0)
			local w = 80 - j * 15
			stud(m, "Shadow", a, v(w, 15, 54 - j * 6), D.caramel)
			stud(m, "Gold", a * cf(0, 0, 8), v(w - 3, 15, 51 - j * 6), D.gold)
			stud(m, "Light", a * cf(0, 0, 17), v(w - 13, 15, 42 - j * 6), D.lemon)
		end
		local jewel = ray * cf(0, 81, 33) * roll(45)
		stud(m, "Jewel", jewel, v(15, 15, 7), Palette.mint.body)
		glow(m, jewel * cf(0, 0, 4), N.teal)
	end
	plate(m, star * turn(math.pi / 2, 0, 0), 127, 78, 120, D.lemon)
	plate(m, star * cf(0, 0, 39) * turn(math.pi / 2, 0, 0), 110, 6, 102, D.cream)
	face(m, star * cf(0, 2, 42), 10.7, Palette.iris, true)
	local seam = star * cf(-14, 36, 43) * roll(17)
	stud(m, "Seam", seam, v(34, 2, 3), D.caramel)
	for i = -2, 2 do
		stud(m, "Stitch", seam * cf(i * 7, 0, 2) * roll(19), v(3, 9, 2), N.slate)
	end
	for _, s in { -1, 1 } do
		Brick.crystal(m, f * cf(s * 87, 6, -12), Palette.mint, 58 + s * 17)
		Kit.shard(m, f * cf(s * 60, 8, 38), Palette.iris, 33)
		for i = 1, 3 do
			Kit.spark(
				m,
				f * cf(s * (114 + 21 * math.sin(i * 4)), i * 47 + 23 + s * 17, 24 + i * 4),
				9 + i * 6,
				if i == 2 then Palette.mint else Palette.iris
			)
		end
	end
end

function Kit.planet(m: Inst, f: any, w: number, c: Swatch)
	orb(m, f, w, c)
	hoop(m, f * roll(-19) * turn(math.rad(103), 0, 0), w * 0.82, w * 0.082, D.gold, D.cream)
	face(m, f * cf(0, 0.09 * w, w * 0.5), w * 0.073, c, false)
end

function Kit.scope(m: Inst, f: any)
	Kit.plate(m, f * cf(0, 14, 0), 94, 28, 86, N.slate)
	Kit.plate(m, f * cf(0, 31, 0), 105, 6, 95, D.lilac)
	for i = -2, 2 do
		Kit.lantern(m, f * cf(i * 14, 9, if math.abs(i) == 2 then 36 else 44), Palette.mint, 5)
	end
	pillar(m, f * cf(0, 34, 0), Palette.iris, 27, 37)
	local barrel = f * cf(0, 82, 0) * turn(0, math.rad(53), 0) * turn(-0.51, 0, 0)
	for i = 0, 3 do
		local w = 27 + i * 10
		stud(m, "Barrel", barrel * cf(0, 0, i * 28 - 50), v(w, w, 30), Palette.dusk.body)
		stud(m, "Band", barrel * cf(0, 0, i * 28 - 36), v(w + 6, w + 6, 6), Palette.sun.body)
	end
	stud(m, "Lens", barrel * cf(0, 0, 53), v(49, 49, 8), Palette.sky.body)
	Kit.spark(m, barrel * cf(0, 0, 58), 30, Palette.mint)
	for _, s in { -1, 1 } do
		stud(m, "Pivot", barrel * cf(25 * s, 0, 0), v(9, 22, 22), Palette.iris.body)
	end
end

function Kit.prism(m: Inst, f: any, h: number, c: Swatch)
	Brick.crystal(m, f, c, h)
	local core = f * cf(0, h * 0.55, h * 0.16)
	stud(m, "Rune", core * roll(45), v(0.13, 0.13, 0.025) * h, c.base)
	Kit.spark(m, core * cf(0, 0, h * 0.014), h * 0.12, c)
	for i = -1, 1 do
		glow(m, f * cf(i * h * 0.025, h * (0.81 + i * 0.035), h * 0.161), c.glow)
	end
	hoop(m, f * cf(0, h * 0.74, 0) * roll(16) * turn(math.rad(73), 0, 0), h * 0.313, h * 0.035, c.cap, c.glow)
end

return Kit
