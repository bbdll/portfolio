--!strict

local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Brick = require("./brick")
local Letters = require("../letters")
local V7 = require("./palette")
local Lakes = {}

type Inst = Dom.Inst
local cf, v, rgb = Dom.cf, Dom.v3, Dom.rgb
local turn, rad = roblox.CFrame.Angles, math.rad
local stud, glow = Brick.stud, Brick.glow
local d = V7.day
local sides = { -1, 1 }

local leaf: V7.Swatch = {
	base = rgb(22, 116, 97),
	body = rgb(78, 199, 106),
	cap = rgb(170, 240, 95),
	shine = rgb(229, 255, 159),
	glow = d.lemon,
}
local willow: V7.Swatch = {
	base = rgb(43, 55, 100),
	body = rgb(50, 116, 144),
	cap = rgb(57, 196, 190),
	shine = d.foam,
	glow = V7.night.teal,
}
local glacier: V7.Swatch = {
	base = rgb(61, 77, 172),
	body = rgb(93, 159, 246),
	cap = d.ice,
	shine = d.pearl,
	glow = d.ice,
}
local pond = { start = 0, finish = 150, water = { 51, 224, 214 }, ground = leaf, trim = V7.rose }
local marsh = { start = 150, finish = 350, water = { 58, 191, 150 }, ground = willow, trim = V7.sun }
local frost = { start = 350, finish = 700, water = { 72, 181, 255 }, ground = glacier, trim = V7.sky }
type Band = typeof(pond)

function Lakes.band(z: number): Band
	return if z < pond.finish then pond elseif z < marsh.finish then marsh else frost
end

local function roll(degrees: number)
	return turn(0, 0, rad(degrees))
end

-- Local +Z faces the water, with a little turn toward the docks.
local function bank(side: number, x: number, z: number, yaw: number)
	return cf(side * x, 0, z) * turn(0, -side * rad(90 + yaw), 0)
end

local function eyes(m: Inst, f: any, span: number, iris: any)
	for _, s in sides do
		local eye = f * cf(s * span, 0, 0)
		Brick.cushion(m, eye, v(1.05, 1.23, 0.24) * span, d.ink)
		stud(m, "Iris", eye * cf(0, -0.36 * span, 0.13 * span), v(0.66, 0.16, 0.06) * span, iris)
		stud(m, "Catchlight", eye * cf(-0.16 * span, 0.19 * span, 0.14 * span), v(0.32, 0.32, 0.08) * span, d.pearl)
		stud(m, "Spark", eye * cf(0.19 * span, 0, 0.14 * span), v(0.13, 0.13, 0.07) * span, d.pearl)
	end
end

-- Keep the wall geometry, lanterns and interactive eyes in place.
local function wall(m: Inst, model: Inst, band: Band)
	local g, c = band.ground, band.trim
	local colors: { [string]: any } = {
		Wall = g.base,
		Merlon = g.body,
		Coping = g.shine,
		Step = g.cap,
		Cuff = g.body,
		Buttress = g.base,
		Rib = g.body,
		Peak = c.body,
		Flag = c.body,
		Binding = c.base,
		Patch = c.shine,
		Stitch = c.base,
		Wick = c.glow,
		Lip = g.cap,
		Highlight = g.shine,
	}
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") or p.Size.Z > 100 or p.Size.X > 100 then
			continue
		end
		local z = p.Position.Z
		if z < band.start or z >= band.finish then
			continue
		end
		if p.Name == "Point" and p.Parent.Name == "Pennant" then
			p.Color = c.body
		elseif colors[p.Name] then
			p.Color = colors[p.Name]
		end
		if p.Name == "Recess" and z % 90 < 42 then
			local f = p.CFrame * cf(0, 0, 1)
			if band == pond then
				for j = -1, 1 do
					stud(
						m,
						"Petal",
						f * cf(3 * j, -2 + math.abs(j), 0) * roll(-j * 43),
						v(3, 6, 1),
						if j == 0 then d.blush else d.pink
					)
				end
				stud(m, "Lily", f * cf(0, -5, 0), v(12, 1.5, 2), leaf.cap)
			elseif band == marsh then
				stud(m, "Paper", f * cf(0, 1, -0.71), v(7, 9, 0.22), d.peach)
				for _, s in sides do
					stud(m, "Frame", f * cf(0, 1 + 5 * s, 0), v(9, 1.4, 1.8), d.gold)
				end
				stud(m, "Fringe", f * cf(0, -7, 0), v(2, 5, 1), d.pink)
			else
				for j = -1, 1 do
					stud(
						m,
						"Icicle",
						f * cf(j * 3, -4 + math.abs(j) * 1.5, 0) * roll(45),
						v(3.6, 3.6, 1),
						if j == 0 then d.pearl else d.aqua
					)
				end
				stud(m, "Frost", f * cf(0, 7, 0), v(10, 2, 2), d.ice)
			end
		end
	end
end

local function marker(m: Inst, f: any, index: number, band: Band)
	local c = band.trim
	local sign = Dom.model("Lake" .. index, m)
	sign:SetAttribute("WorldModel", "marker_" .. index)
	sign:SetAttribute("Facing", f.Rotation)
	Brick.trim(sign, f * cf(0, 1, 0), band.ground, v(16, 2.6, 12))
	stud(sign, "Stem", f * cf(0, 6, 0), v(4, 10, 4), band.ground.base)
	local face = f * cf(0, 16, 0)
	Brick.cushion(sign, face, v(16, 18, 4), c.body)
	Brick.cushion(sign, face * cf(0, 0, 2.5), v(13.5, 15.5, 1), d.ink)
	Letters.digit(sign, face * cf(0, 0, 3), index)
	for j = 1, index do
		local pip = f * cf((j - (index + 1) / 2) * 4, 26, 0) * roll(45)
		stud(sign, "Pip", pip, v(3, 3, 3), c.cap)
		glow(sign, pip * cf(0, 0, 1.55), v(1.6, 1.6, 0.2), c.glow)
	end
end

local function shore(m: Inst, perimeter: Inst, index: number, band: Band)
	local g = band.ground
	local length = band.finish - band.start
	for _, side in sides do
		wall(m, if side < 0 then perimeter.WallWest else perimeter.WallEast, band)
		local f = bank(side, 180, band.start + length / 2, 0)
		stud(m, "BankTop", f * cf(0, 0.04, 0), v(length, 0.08, 40), if index == 3 then g.cap else g.body)
		stud(m, "Edge", f * cf(0, 0.18, 19), v(length, 0.36, 3), g.shine)
		stud(m, "WallStripe", f * cf(0, 28, -22.3), v(length, 1.65, 0.9), g.cap)
		marker(m, bank(side, 158, math.max(10, band.start), 36), index, band)
		if index > 1 then
			for j = 1, 6 do
				local diamond = cf(side * (153 - 6 * j), 0.17, band.start) * turn(0, rad(45), 0)
				stud(m, "Threshold", diamond, v(3.6, 0.14, 3.6), band.trim.body)
				if j % 2 == 1 then
					stud(m, "Inset", diamond * cf(0, 0.09, 0), v(2, 0.08, 2), g.shine)
				end
			end
		end
	end
	-- Only flat glints over the throw lanes. Water.build adds them after Polish.
end

-- Pebble Pond
local function pad(m: Inst, f: any, w: number)
	stud(m, "Pad", f, v(1, 0.1, 0.57) * w, leaf.body)
	stud(m, "Leaf", f * cf(0, 0.012 * w, -0.33 * w), v(0.7, 0.09, 0.29) * w, leaf.cap)
	for _, s in sides do
		stud(m, "Lobe", f * cf(s * 0.215 * w, 0.014 * w, 0.34 * w), v(0.34, 0.09, 0.28) * w, leaf.cap)
	end
end

local function blossom(m: Inst, f: any, u: number)
	for k = 1, 6 do
		local petal = f * turn(0, k * math.pi / 3, 0) * cf(u * 0.26, u * 0.13, 0) * roll(31)
		stud(m, "Petal", petal, v(0.51, 0.2, 0.32) * u, if k % 2 == 0 then d.pink else d.blush)
		stud(m, "Tip", petal * cf(0.21 * u, 0.05 * u, 0), v(0.11, 0.16, 0.25) * u, d.cream)
	end
	stud(m, "Pollen", f * cf(0, u * 0.21, 0), v(0.31, 0.4, 0.31) * u, d.gold)
	glow(m, f * cf(0, u * 0.41, 0), v(1.9, 0.2, 1.9), d.lemon)
end

local function toad(m: Inst, f: any, u: number)
	local function at(x: number, y: number, z: number)
		return f * cf(x * u, y * u, z * u)
	end
	Brick.block(m, at(0, 9, 0), V7.mint, v(30, 18, 22) * u)
	Brick.cushion(m, at(0, 8, 10), v(23, 15, 5) * u, d.cream)
	stud(m, "Belly", at(0, 6, 12.5), v(12, 2, 0.6) * u, d.lemon)
	Brick.block(m, at(0, 20, 0), leaf, v(36, 15, 24) * u)
	stud(m, "Chin", at(0, 14, 12), v(26, 4, 4) * u, d.cream)
	for _, s in sides do
		Brick.block(m, at(s * 17, 6, -1), leaf, v(12, 12, 16) * u)
		Brick.cushion(m, at(s * 10, 27, 5), v(16, 17, 16) * u, leaf.cap)
		stud(m, "Blush", at(s * 13, 17, 12.2), v(6, 2.6, 1) * u, d.pink)
		stud(m, "Dimple", at(s * 14, 17.2, 12.8), v(1, 1, 0.4) * u, d.pearl)
		stud(m, "Arm", at(s * 13, 7, 10) * roll(-s * 13), v(6, 13, 6) * u, d.jade)
		stud(m, "Paw", at(s * 12, 2, 12), v(9, 4, 7) * u, d.mint)
		for j = -1, 1 do
			stud(m, "Toe", at(s * 12 + j * 2.7, 1.3, 16), v(2.45, 2.6, 3) * u, d.lemon)
		end
	end
	eyes(m, at(0, 27, 13), 10 * u, d.aqua)
	stud(m, "Smile", at(0, 17, 12), v(8, 2.4, 1.4) * u, d.ink)
	stud(m, "Tongue", at(0, 16.5, 12.8), v(4, 1, 0.5) * u, d.pink)
end

local function fountain(root: Inst)
	local m = Dom.model("MudCrownFountain", root)
	local f = bank(-1, 171, 87, 14)
	Brick.block(m, f * cf(0, 2, 4), V7.sun, v(48, 5, 37))
	pad(m, f * cf(0, 6, 0), 48)
	toad(m, f * cf(0, 8.5, 0), 1)
	local crown = f * cf(0, 38, -2)
	Brick.block(m, crown, V7.sun, v(26, 6, 15))
	for j = -2, 2 do
		local p = crown * cf(j * 5, 2, 0) * roll(-j * 13)
		local h = if j == 0 then 14 elseif math.abs(j) == 1 then 7 else 10
		stud(m, "Prong", p * cf(0, h / 2, 0), v(4, h, 6), d.gold)
		stud(m, "Point", p * cf(0, h, 0) * roll(45), v(5, 5, 5), d.lemon)
		stud(m, "Jewel", p * cf(0, h, 2.6) * roll(45), v(3, 3, 0.7), d.jade)
		glow(m, p * cf(0, h, 3.04) * roll(45), v(1.7, 1.7, 0.25), d.ice)
	end
	-- A segmented jet from the lips to a second lily bowl.
	local bowl = f * cf(0, 1.4, 36)
	pad(m, bowl, 24)
	stud(m, "Pool", bowl * cf(0, 1.2, 0), v(17, 0.4, 14), d.aqua)
	local last = v(0, 25.5, 13)
	for j = 1, 7 do
		local t = j / 7
		local p = v(0, 25.5 + 9 * t - 32 * t * t, 13 + 23 * t)
		local frame = f * roblox.CFrame.lookAt((last + p) / 2, p)
		stud(m, "Spout", frame, v(3.6, 3.3, (p - last).Magnitude + 0.95), d.aqua)
		stud(m, "Foam", frame * cf(0.6, 1.6, 0), v(1, 0.4, (p - last).Magnitude + 0.6), d.ice)
		last = p
	end
	for i = 1, 7 do
		local p = bowl * turn(0, i * 2.4, 0) * cf(4 + i % 3, 3 + i % 4, 0) * roll(-32)
		stud(m, "Splash", p, v(1.9, 3, 2), d.foam)
	end
	for _, s in sides do
		for i = 1, 3 do
			local p = f * cf(s * (21 + i * 3), 22 + i * 7, 3 - i * 3) * roll(s * i * 7)
			local w = if i == 2 then 7 else 4
			Brick.cushion(m, p, v(w, w, w), d.aqua)
			stud(m, "BubbleGlint", p * cf(-w * 0.18, w * 0.17, w * 0.5), v(0.26, 0.26, 0.06) * w, d.pearl)
		end
	end
end

local function garden(m: Inst)
	fountain(m)
	for _, row in { { -1, 30, 37 }, { -1, 138, 24 }, { 1, 44, 45 }, { 1, 117, 39 } } do
		local s, z, h = row[1], row[2], row[3]
		local f = bank(s, 179, z, 8)
		pad(m, f * cf(0, 1, 0), math.min(h, 31))
		for j = -1, 1 do
			local flute = f * cf(j * 6, 1, -3) * roll(-j * 10)
			local len = h * (if j == 0 then 1 elseif j < 0 then 0.6 else 0.76)
			stud(m, "Reed", flute * cf(0, len / 2, 0), v(4, len, 4), leaf.cap)
			stud(m, "Lip", flute * cf(0, len, 0), v(5.6, 3, 5.6), d.gold)
			stud(m, "Bore", flute * cf(0, len + 1.5, 0), v(3.4, 0.2, 3.4), d.pine)
			for k = 1, 3 do
				stud(m, "Hole", flute * cf(0, len - 4 * k, 2), v(1.8, 1.8, 0.3), leaf.base)
			end
		end
		blossom(m, f * cf(0, 2.7, 10), 18)
	end
	for _, row in { { 1, 79, 0.75 }, { -1, 48, 0.37 }, { 1, 137, 0.4 } } do
		local f = bank(row[1], 165, row[2], 24)
		pad(m, f * cf(0, 1, 0), 50 * row[3])
		toad(m, f * cf(0, 1 + 2.5 * row[3], 0), row[3])
	end
	for _, row in { { -1, 19 }, { 1, 56 }, { -1, 120 }, { 1, 105 } } do
		local f = bank(row[1], 146, row[2], 32)
		pad(m, f * cf(0, 0.5, 0), 19)
		blossom(m, f * cf(0, 1.5, 0), 12)
	end
end

-- Plinkwillow Lake
local function lantern(m: Inst, f: any, u: number)
	stud(m, "Silk", f, v(1, 1.15, 1) * u, d.peach)
	stud(m, "Paper", f, v(1.1, 0.79, 1.1) * u, d.lemon)
	for _, s in sides do
		stud(m, "Hoop", f * cf(0, s * 0.59 * u, 0), v(0.82, 0.14, 0.82) * u, d.navy)
	end
	glow(m, f * cf(0, 0, u * 0.56) * roll(45), v(1.8, 1.8, 0.25), d.cream)
	stud(m, "Tassel", f * cf(0, -u * 0.92, 0), v(0.24, 0.55, 0.24) * u, d.pink)
end

local function tree(m: Inst, f: any, h: number)
	local u = h / 50
	local function at(x: number, y: number, z: number)
		return f * cf(x * u, y * u, z * u)
	end
	Brick.block(m, at(0, 1, 0), willow, v(29, 3.5, 23) * u)
	stud(m, "Bark", at(0, 17, 0) * roll(9), v(8, 33, 8) * u, d.navy)
	for _, s in sides do
		stud(m, "Root", at(s * 6, 5, 3) * roll(s * 53), v(5, 15, 6) * u, d.plum)
		stud(m, "Bough", at(s * 8, 27, 0) * roll(-s * 46), v(5, 23, 6) * u, d.navy)
		stud(m, "Leaves", at(s * 13, 34, 0), v(21, 8, 21) * u, willow.body)
		stud(m, "Crest", at(s * 12, 39, 0), v(17, 3, 17) * u, willow.cap)
	end
	Brick.block(m, at(-2, 42, 0), willow, v(26, 13, 23) * u)
	for _, j in { -4, -2, 0, 2, 3, 4 } do
		local drop = (15 + (j * 7) % 13) * u
		local branch = at(j * 5, if math.abs(j) < 3 then 41 else 36, if math.abs(j) < 3 then 11 else 9)
		if j == -2 or j == 3 then
			stud(m, "Cord", branch * cf(0, -drop / 2, 0), v(0.6, drop, 0.6), d.gold)
			lantern(m, branch * cf(0, -drop - 3 * u, 0), 6 * u)
		else
			stud(
				m,
				"Frond",
				branch * cf(0, -drop / 2, 0),
				v(3.6 * u, drop, 4 * u),
				if j % 2 == 0 then willow.cap else d.jade
			)
			stud(m, "LeafTip", branch * cf(0, -drop, 0), v(2.8, 5, 3) * u, d.mint)
		end
	end
end

local function beacon(root: Inst)
	local m = Dom.model("FogLantern", root)
	local f = bank(1, 175, 228, 17)
	Brick.block(m, f * cf(0, 2, 0), willow, v(42, 5, 32))
	for i = 0, 3 do
		local w = 29 - i * 3
		local tower = f * cf(0, 9 + i * 10, 0)
		stud(m, "Tower", tower, v(w, 10, w), if i % 2 == 0 then d.plum else d.orchid)
		Brick.trim(m, tower * cf(0, 4.8, 0), if i % 2 == 0 then V7.iris else willow, v(w + 1, 1.8, w + 1))
		for _, s in sides do
			local window = tower * cf(s * w * 0.27, 0, w / 2)
			stud(m, "WindowFrame", window, v(4, 6, 1), d.navy)
			Dom.part("Part", m, "Pane", v(2.6, 4.5, 0.22), window * cf(0, 0, 0.61), Brick.glass())
			glow(m, window * cf(0, 0, 0.85), v(0.85, 3.8, 0.2), d.cream)
		end
	end
	Brick.trim(m, f * cf(0, 46, 0), V7.sun, v(38, 5, 32))
	local lamp = f * cf(0, 61, 0)
	Brick.block(m, lamp, V7.sun, v(29, 26, 24))
	Brick.cushion(m, lamp * cf(0, 0, 12), v(25, 21, 2), d.lemon)
	eyes(m, lamp * cf(0, 0, 13), 6.2, d.pink)
	stud(m, "Smile", lamp * cf(0, -3, 13.1), v(4, 2, 0.8), d.ink)
	stud(m, "Tongue", lamp * cf(0, -3.5, 13.6), v(2.6, 1, 0.3), d.pink)
	for _, s in sides do
		stud(m, "Cheek", lamp * cf(s * 8, -4.8, 13.1), v(4, 1.7, 0.6), d.pink)
		for _, k in sides do
			stud(m, "Frame", lamp * cf(s * 15, 0, k * 12), v(2.4, 26, 2.4), d.navy)
			stud(m, "Gilt", lamp * cf(s * 15, 0, k * 13.2), v(1.2, 23, 0.4), d.gold)
		end
		stud(m, "Bracket", lamp * cf(s * 20, 14, 0) * roll(s * 23), v(14, 3, 6), d.plum)
		stud(m, "Cord", lamp * cf(s * 24, 10, 0), v(0.8, 11, 0.8), d.gold)
		lantern(m, lamp * cf(s * 24, 0, 0), 8)
	end
	for i = 0, 3 do
		local w = 42 - i * 9
		stud(m, "Eave", f * cf(0, 75 + i * 3, 0), v(w, 3, w * 0.79), if i == 0 then d.navy else d.plum)
		stud(
			m,
			"Copper",
			f * cf(0, 76.4 + i * 3, 0),
			v(w + 0.4, 0.8, w * 0.79 + 0.4),
			if i == 0 then d.gold else d.lilac
		)
	end
	stud(m, "Finial", f * cf(0, 89, 0), v(3, 7, 3), d.gold)
	-- Open crescent, with a single star in the gap.
	for j = 0, 8 do
		local p = f * cf(0, 100, 0) * roll(60 + j * 30) * cf(9, 0, 0)
		local w = 5.4 - math.abs(j - 4)
		stud(m, "Moon", p, v(w, 5.5, w), if j % 2 == 0 then d.lemon else d.gold)
	end
	stud(m, "Star", f * cf(6, 101, 0) * roll(45), v(5, 5, 4), d.cream)
	glow(m, f * cf(6, 101, 2.1) * roll(45), v(1.9, 1.9, 0.3), d.lemon)
end

local function grove(m: Inst)
	beacon(m)
	for _, row in { { -1, 186, 46 }, { -1, 250, 63 }, { -1, 328, 41 }, { 1, 172, 36 }, { 1, 277, 42 }, { 1, 325, 50 } } do
		tree(m, bank(row[1], 181, row[2], 6), row[3])
	end
	for _, row in { { -1, 214 }, { -1, 292 }, { 1, 199 }, { 1, 254 }, { 1, 306 } } do
		local f = bank(row[1], 151, row[2], 12)
		stud(m, "Raft", f * cf(0, 0.7, 0), v(16, 1.7, 11), d.navy)
		stud(m, "Deck", f * cf(0, 1.8, 0), v(15, 0.6, 10), d.peach)
		lantern(m, f * cf(0, 6.6, 0), 7)
		for _, s in sides do
			stud(m, "Prow", f * cf(8 * s, 2, 0) * roll(s * 34), v(5, 1.7, 11), d.plum)
			local wisp = stud(m, "Mist", f * cf(11 * s, 3 + s, 9), v(22, 1.4, 3.5), d.orchid)
			wisp.Transparency = 0.56
		end
	end
end

-- Blinkfrost Lake
local function floe(m: Inst, f: any, w: number)
	stud(m, "Keel", f * cf(0, 0.03 * w, 0), v(1, 0.12, 0.6) * w, glacier.body)
	stud(m, "Snow", f * cf(0, 0.1 * w, 0), v(0.97, 0.06, 0.57) * w, d.pearl)
	for _, s in sides do
		stud(m, "Ice", f * cf(0, 0.05 * w, s * 0.36 * w), v(0.66, 0.14, 0.2) * w, d.ice)
	end
end

local function narwhal(root: Inst)
	local m = Dom.model("PrismNarwhal", root)
	local f = bank(-1, 171, 550, 9)
	floe(m, f, 58)
	-- A column of broken ice supports the breaching whale.
	for j = -2, 2 do
		local h = 30 - 5 * math.abs(j)
		local p = f * cf(j * 8, 5, 0) * roll(-j * 14)
		stud(m, "Wave", p * cf(0, h / 2, 0), v(11, h, 16), if j % 2 == 0 then d.aqua else glacier.body)
		Brick.trim(m, p * cf(0, h, 0), V7.sky, v(13, 6, 18))
		stud(m, "Streak", p * cf(-2, h / 2, 8), v(2, h * 0.72, 0.8), d.ice)
	end
	local head = f * cf(-6, 47, 0) * roll(12)
	Brick.block(m, head, V7.iris, v(50, 39, 34))
	Brick.cushion(m, head * cf(0, -9, 15), v(44, 19, 8), d.cream)
	stud(m, "Belly", head * cf(0, -17, 7), v(37, 7, 21), d.pearl)
	eyes(m, head * cf(0, 1, 18), 11, d.lilac)
	for _, s in sides do
		stud(m, "Blush", head * cf(14 * s, -6, 19), v(7, 3, 1), d.pink)
		for j = -1, 1 do
			stud(m, "Freckle", head * cf(s * 14 + 2 * j, -6, 19.5) * roll(-12), v(0.9, 1.8, 0.3), d.blush)
		end
		local fin = head * cf(s * 26, -10, 6) * roll(-s * 33)
		Brick.block(m, fin, V7.sky, v(20, 8, 13))
		stud(m, "Tip", fin * cf(s * 10, 0, 0), v(5, 6, 9), d.ice)
		for j = 1, 3 do
			local spot = head * cf(s * (5 + j * 4.5), 11 + j % 2 * 2, 17) * roll(45)
			stud(m, "Scale", spot, v(3.5, 3.5, 1), if j == 2 then d.ice else d.orchid)
		end
	end
	stud(m, "Grin", head * cf(0, -6, 19), v(8, 3.6, 1), d.ink)
	stud(m, "Tongue", head * cf(0, -6.8, 19.6), v(4.5, 1.7, 0.5), d.pink)
	for _, s in sides do
		stud(m, "Tooth", head * cf(3 * s, -4.8, 19.6), v(1.5, 1.9, 0.6), d.pearl)
	end
	local horn = head * cf(-4, 19, 6) * roll(10)
	Brick.trim(m, horn, V7.sun, v(16, 5, 15))
	for j = 0, 7 do
		local w = 12 - j * 1.25
		local p = horn * cf(0, 4 + j * 4, 0) * turn(0, rad(j * 17), 0)
		stud(m, "Spiral", p, v(w, 4.2, w), if j % 2 == 0 then d.aqua else d.ice)
		stud(m, "Gilt", p * cf(0, 1.7, 0), v(w + 0.2, 0.8, w + 0.2), d.lemon)
	end
	stud(m, "Prism", horn * cf(0, 36, 0) * roll(45), v(5, 5, 5), d.pearl)
	glow(m, horn * cf(0, 36, 2.6) * roll(45), v(1.9, 1.9, 0.3), d.ice)
	local tail = f * cf(21, 42, -10)
	Brick.block(m, tail * roll(22), V7.iris, v(27, 16, 16))
	Brick.block(m, tail * cf(13, 11, 0) * roll(-17), V7.iris, v(12, 21, 13))
	for _, s in sides do
		local fluke = tail * cf(16 + s * 9, 23, 0) * roll(s * 33)
		Brick.block(m, fluke, V7.sky, v(23, 10, 13))
		stud(m, "Tip", fluke * cf(s * 11, 0, 0), v(6, 7, 9), d.ice)
	end
	for _, s in sides do
		Brick.crystal(m, f * cf(s * 22, 5, 11), V7.sky, 18)
		for j = 1, 4 do
			local p = f * cf(s * (29 + 5 * j), 12 + 5 * j, 10 - j * 2) * roll(s * 32)
			stud(m, "Spray", p, v(4, 6, 4), if j % 2 == 0 then d.ice else d.pearl)
		end
	end
end

local function aurora(m: Inst, f: any, h: number)
	local u = h / 50
	for _, s in sides do
		local p = f * cf(s * 24 * u, 0, 0)
		Brick.crystal(m, p, glacier, 31 * u)
	end
	-- Each strip follows the same arc, one course above the previous strip.
	for j = -3, 3 do
		local p = f * cf(0, 18 * u, 0) * roll(j * 26)
		for k, color in { d.lilac, d.mint } do
			local radius = 20 + k * 3
			stud(m, "Aurora", p * cf(0, radius * u, 0), v(radius * 0.44, 3.1, 6 - k * 0.14 + (j % 2) * 0.1) * u, color)
		end
		if j % 2 == 0 then
			stud(m, "Star", p * cf(0, 20 * u, 3.1 * u) * roll(45), v(3, 3, 1) * u, d.pearl)
			glow(m, p * cf(0, 20 * u, 3.7 * u) * roll(45), v(1.75, 1.75, 0.24), d.ice)
		end
	end
end

local function igloo(m: Inst, f: any)
	floe(m, f, 40)
	for i = 0, 4 do
		local w = 32 - i * (i + 1)
		stud(m, "Course", f * cf(0, 7 + i * 4, 0), v(w, 4, w * 0.78), if i % 2 == 0 then d.pearl else d.ice)
		stud(m, "Mortar", f * cf(0, 5 + i * 4, 0), v(w + 0.25, 0.45, w * 0.78 + 0.25), glacier.body)
	end
	local door = f * cf(0, 10, 14)
	Brick.cushion(m, door, v(17, 14, 9), glacier.body)
	Brick.cushion(m, door * cf(0, 0, 4.5), v(13, 12, 1), d.navy)
	-- Rime seal peering out of the tunnel.
	local seal = door * cf(0, -0.3, 6)
	Brick.cushion(m, seal, v(10, 8, 6), d.pearl)
	for _, s in sides do
		stud(m, "Eye", seal * cf(s * 2.7, 0.6, 3), v(1.5, 1.9, 0.6), d.ink)
		stud(m, "Spark", seal * cf(s * 2.7 - 0.25, 1, 3.35), v(0.65, 0.65, 0.2), d.ice)
		stud(m, "Flipper", seal * cf(s * 5, -3, 1) * roll(-s * 21), v(4, 2, 3), d.ice)
	end
	stud(m, "Snout", seal * cf(0, -1, 3), v(4, 2, 2), d.cream)
	stud(m, "Nose", seal * cf(0, -0.3, 4), v(1.8, 1, 0.6), d.navy)
end

local function iceField(m: Inst)
	narwhal(m)
	for _, row in { { -1, 394, 47 }, { 1, 458, 65 }, { 1, 594, 51 }, { -1, 666, 42 } } do
		aurora(m, bank(row[1], 179, row[2], 7), row[3])
	end
	for _, row in { { 1, 397 }, { -1, 448 }, { 1, 538 }, { -1, 613 }, { 1, 670 } } do
		igloo(m, bank(row[1], 175, row[2], 14))
	end
	local shards = {
		{ -1, 369 },
		{ 1, 423 },
		{ -1, 492 },
		{ 1, 503 },
		{ -1, 588 },
		{ 1, 562 },
		{ -1, 640 },
		{ 1, 628 },
	}
	for i, row in shards do
		local f = bank(row[1], 154, row[2], i * 19 % 40)
		floe(m, f, 20)
		Brick.crystal(m, f * cf(0, 2.4, 0), if i % 2 == 0 then V7.iris else V7.sky, 12 + i % 4 * 4)
	end
end

function Lakes.build(root: Inst, perimeter: Inst)
	local pebble = Dom.model("PebbleGarden", root)
	local plink = Dom.model("Plinkwillow", root)
	local blink = Dom.model("Blinkfrost", root)
	shore(pebble, perimeter, 1, pond)
	shore(plink, perimeter, 2, marsh)
	shore(blink, perimeter, 3, frost)
	garden(pebble)
	grove(plink)
	iceField(blink)
end

return Lakes
