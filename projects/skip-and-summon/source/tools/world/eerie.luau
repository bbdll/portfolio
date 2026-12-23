--!strict

-- Map v7 surroundings (Yigit 16 Dec 2026). Builds, under Map:
--   Perimeter  closed stone wall + corner towers + invisible collision caps + outer ground apron
--   Backdrop   voxel groves and hills outside the wall (peek over it), always visible
--   Night      night-only set the client reveals (Moon, Eyes, Lanterns, Bells, Rift, Howl, Silhouettes)
--   NightHorror  night-only decor with per-part reveal targets
--   Dressing   cute-horror props inside (half-sunk toys, toothy signs, watcher flowers, goo drips)
-- Contract (NightController/NightService): folder and part names below, the NightGlow tag, the
-- Lantern Order attribute, and the Howl RiseBy attribute. Gore stays purple/teal; nothing red.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Letters = require("./letters")
local Perimeter = require("../../common/shared/Config/Perimeter")

local Eerie = {}

type Inst = Dom.Inst
type Paint = Dom.Paint

local CFrame = roblox.CFrame

local Brick = require("./v7/brick")
local Horror = require("./v7/night_horror")
local Lakes = require("./v7/lakes")
local V7 = require("./v7/palette")
local d, n = V7.day, V7.night
local cf, v, stud = Dom.cf, Dom.v3, Brick.stud
local function roll(degrees: number)
	return CFrame.Angles(0, 0, math.rad(degrees))
end

local abyss = Dom.rgb(7, 5, 17)
local C = {
	bark = d.navy,
	barkDark = n.slate,
	duck = d.gold,
	beak = d.peach,
	ink = d.ink,
	teddy = d.caramel,
	teddyLight = d.cream,
	goo = n.grape,
	candyPink = d.pink,
	candyMint = d.mint,
	candyLemon = d.lemon,
	gum = d.berry,
	tooth = d.pearl,
	petal = d.blush,
	face = d.lemon,
	stem = d.jade,
	moon = d.orchid,
	riftDeep = n.obsidian,
	eyeWhite = d.ice,
}

-- Deterministic scatter (no math.random so the rbxm is stable).
local seed: number
local function rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function between(a: number, b: number): number
	return a + (b - a) * rand()
end

local solid = Brick.paint
-- Night-only: transparent by day, the client fades it in.
local function hidden(color: any, query: boolean?): Paint
	local p = Brick.paint(color)
	p.transparency = 1
	p.query = query == true
	return p
end

local function hiddenGlow(m: Inst, name: string, f: any, size: any, color: any)
	local p = Brick.glow(m, f, size, color, name)
	p.Transparency = 1
end

local function put(parent: Inst, name: string, sx: number, sy: number, sz: number, frame: any, paint: Paint): Inst
	return Dom.part("Part", parent, name, Dom.v3(sx, sy, sz), frame, paint)
end

local function persistent(model: Inst)
	model.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
end

-- Inward unit normal of a side.
type Side = { name: string, axis: string, fixed: number, from: number, to: number, nx: number, nz: number }

local function sides(): { Side }
	local P = Perimeter
	local t = P.thickness
	return {
		{ name = "South", axis = "x", fixed = P.minZ, from = P.minX - t / 2, to = P.maxX + t / 2, nx = 0, nz = 1 },
		{ name = "North", axis = "x", fixed = P.maxZ, from = P.minX - t / 2, to = P.maxX + t / 2, nx = 0, nz = -1 },
		{ name = "West", axis = "z", fixed = P.minX, from = P.minZ - t / 2, to = P.maxZ + t / 2, nx = 1, nz = 0 },
		{ name = "East", axis = "z", fixed = P.maxX, from = P.minZ - t / 2, to = P.maxZ + t / 2, nx = -1, nz = 0 },
	}
end

-- World point on a side: along = position along the side, inward = offset toward the play area.
local function at(side: Side, along: number, inward: number): (number, number)
	if side.axis == "x" then
		return along, side.fixed + side.nz * inward
	end
	return side.fixed + side.nx * inward, along
end

-- Box aligned with the side: length along the side, depth across it.
local function sideBox(
	parent: Inst,
	name: string,
	side: Side,
	along: number,
	inward: number,
	length: number,
	height: number,
	depth: number,
	y: number,
	paint: Paint
): Inst
	local x, z = at(side, along, inward)
	if side.axis == "x" then
		return put(parent, name, length, height, depth, Dom.cf(x, y, z), paint)
	end
	return put(parent, name, depth, height, length, Dom.cf(x, y, z), paint)
end

-- Facing CFrame at a point on a side, looking inward.
local function facing(side: Side, along: number, inward: number, y: number): any
	local x, z = at(side, along, inward)
	return CFrame.lookAt(roblox.Vector3.new(x, y, z), roblox.Vector3.new(x + side.nx, y, z + side.nz))
end

local function lantern(night: Inst, cases: Inst, side: Side, along: number, perimeterDist: number)
	local model = Dom.model(string.format("Lantern%02d", #night:GetChildren() + 1), night)
	model:SetAttribute("Order", perimeterDist)
	local case = Dom.model(model.Name, cases)
	-- Recess the cage into the buttress. The ordered bulb stays on its original hook.
	local f = facing(side, along, Perimeter.thickness / 2 + 1.2, Perimeter.height - 9)
	stud(case, "Cage", f * cf(0, 0, 0.85), v(3.4, 4, 0.68), n.obsidian)
	stud(case, "Cap", f * cf(0, 2.28, 0.28), v(4.5, 0.76, 2.15), n.amethyst)
	stud(case, "Base", f * cf(0, -2.18, 0.3), v(4.1, 0.65, 2), n.slate)
	stud(case, "Lens", f * cf(0, 0, 0.51) * roll(45), v(2.25, 2.25, 0.27), n.violet)
	stud(case, "Drop", f * cf(0, -3, 0.35) * roll(45), v(1.55, 1.55, 1.35), n.teal)
	-- No PointLight in the build (map budget); NightController adds lights by quality tier.
	Brick.glow(model, f * cf(0, 0, 0.3), v(0.4, 1.6, 0.4), n.teal, "Bulb")
end

local function wallSide(wall: Inst, night: Inst, cases: Inst, side: Side, distStart: number)
	local P = Perimeter
	local length = side.to - side.from
	local bays = math.ceil(length / P.bay)
	local bayLen = length / bays
	local model = Dom.model("Wall" .. side.name, wall)
	local mid = (side.from + side.to) / 2
	local function front(a: number)
		return facing(side, a, 0, 0) * CFrame.Angles(0, math.pi, 0)
	end
	local span = front(mid)
	Brick.trim(model, span * cf(0, 32.55, 0), V7.dusk, v(length, 3.2, 8))
	local extra = if side.axis == "x" then 0.16 else 0
	sideBox(model, "Base", side, mid, 0, length - 1, 4 + extra * 2, 8, 2, Brick.paint(d.navy, true))
	sideBox(model, "Sill", side, mid, 0, length, 0.8, 8.6, 4.4, Brick.paint(n.amethyst))
	sideBox(model, "Band", side, mid, 0, length, 1, 7, 28, Brick.paint(d.navy))
	-- Lakes.build skips long parts. Merge only bays with the same lake paint.
	local function wallColor(along: number)
		local z = if side.axis == "z" then along else side.fixed
		local band = Lakes.band(z)
		return if z >= band.start and z < band.finish then band.ground.base else Dom.rgb(87, 82, 139)
	end
	local start = side.from
	for i = 1, bays do
		local a = side.from + (i - 1) * bayLen
		local c = a + bayLen / 2
		local color = wallColor(c)
		if i == bays or color ~= wallColor(c + bayLen) then
			local finish = a + bayLen
			sideBox(
				model,
				"Wall",
				side,
				(start + finish) / 2,
				0,
				finish - start,
				P.height - 4,
				P.thickness + 0.18 + 2 * extra,
				P.height / 2 + 2 + extra,
				Brick.paint(color, true)
			)
			start = finish
		end
		local open = side.name == "North" and math.abs(c) < 44
		local swatch = if side.name == "West"
			then (if c < 370 then V7.rose else V7.sun)
			elseif side.name == "East" then (if c < 370 then V7.mint else V7.sky)
			else V7.iris
		local bay = front(c)
		if not open then
			do
				local h = if i % 3 == 0 then 5 else 3
				local battlement = bay * cf(0, 34.15, 0)
				stud(model, "Merlon", battlement * cf(0, h / 2, 0), v(15, h, 6), n.amethyst)
				stud(model, "Coping", battlement * cf(0, h + 0.46, 0), v(13, 0.92, 5.6), d.lilac)
			end
			if i % 3 == 2 then
				Brick.pennant(model, bay * cf(0, 31, 4.16), swatch, 13, 23)
			else
				-- A dark lancet in alternate bays breaks the run of flags.
				local f = bay * cf(0, 17, 3.16)
				stud(model, "Recess", f, v(9, 13, 0.56), d.navy)
				stud(model, "Point", f * cf(0, 6.4, 0) * roll(45), v(6.38, 6.38, 0.4), d.navy)
				stud(model, "Sill", f * cf(0, -6.5, 0.3), v(12, 1.5, 1.32), n.amethyst)
				Dom.part("Part", model, "Pane", v(4.1, 4.1, 0.24), f * cf(0, 1, 0.45) * roll(45), Brick.glass())
				Brick.glow(model, f * cf(0, 1, 0.7) * roll(45), v(1.86, 1.86, 0.21), swatch.glow)
			end
		end
		if i > 1 then
			local f = front(a)
			-- Keep the eye hitboxes above the coping clear of raised pillars.
			local low = (side.name == "North" and (math.abs(a) < 50 or math.abs(math.abs(a) - 120) < 10))
				or (side.name == "West" and (math.abs(a - 150) < 10 or math.abs(a - 640) < 10))
			local tall = i % 2 == 1 and not low
			local h = if tall then (if i % 4 == 1 then 55 else 46) else 34
			if i % 2 == 0 then
				lantern(night, cases, side, a, distStart + (a - side.from))
				for _, s in { -1, 1 } do
					stud(model, "Rib", f * cf(3.21 * s, 17, 0), v(2, 34, 10), n.slate)
				end
			else
				stud(model, "Buttress", f * cf(0, h / 2, 0), v(9, h, 11), n.slate)
				stud(model, "Inset", f * cf(0, 17, 5.5), v(3, 23, 0.8), d.navy)
			end
			stud(model, "Foot", f * cf(0, 5, 0), v(12, 10, 13), d.navy)
			if tall then
				stud(model, "Shadow", f * cf(0, h - 1.28, 0), v(12, 1.44, 13), swatch.base)
				stud(model, "Lip", f * cf(0, h + 0.72, 0), v(13, 2.56, 14), swatch.cap)
				stud(model, "Peak", f * cf(0, h + 4, 0) * roll(45), v(6.6, 6.6, 7), swatch.body)
				Brick.glow(model, f * cf(0, h + 4.5, 3.55) * roll(45), v(1.95, 1.95, 0.23), swatch.glow)
			else
				stud(model, "Cuff", f * cf(0, 32, 0), v(10, 3.9, 11), n.amethyst)
			end
		end
	end
	-- Collision cap from the wall top to capTop. Invisible, collides, not queryable (throws ignore it).
	local capH = P.capTop - P.height
	local cx, cz = at(side, (side.from + side.to) / 2, 0)
	if side.axis == "x" then
		Dom.safety(model, "Cap", length + P.thickness, capH, P.thickness, Dom.cf(cx, P.height + capH / 2, cz))
	else
		Dom.safety(model, "Cap", P.thickness, capH, length + P.thickness, Dom.cf(cx, P.height + capH / 2, cz))
	end
	return length
end

local function tower(parent: Inst, x: number, z: number, index: number)
	local P = Perimeter
	local s = P.towerSize
	local model = Dom.model("Tower" .. tostring(index), parent)
	local f = cf(x, 0, z)
	local c = if z < 0 then (if x < 0 then V7.rose else V7.mint) elseif x < 0 then V7.sun else V7.sky
	stud(model, "Body", f * cf(0, P.towerHeight / 2, 0), v(s, P.towerHeight, s), n.slate)
	Brick.block(model, f * cf(0, 5, 0), V7.dusk, v(23, 10, 23))
	Brick.trim(model, f * cf(0, 36, 0), V7.dusk, v(22, 4, 22))
	Brick.trim(model, f * cf(0, 54, 0), V7.sun, v(26, 5, 26))
	for j = 0, 3 do
		local face = f * CFrame.Angles(0, j * math.pi / 2, 0) * cf(0, 45, 9)
		stud(model, "Quoin", face * cf(9, -20, 0), v(3, 50, 3), d.plum)
		stud(model, "WindowFrame", face, v(8, 10, 1), n.obsidian)
		Dom.part("Part", model, "Pane", v(6.4, 8, 0.2), face * cf(0, 0, 0.62), Brick.glass())
		stud(model, "Keystone", face * cf(0, 5, 0) * roll(45), v(5.66, 5.66, 0.9), n.obsidian)
		for _, k in { -1, 1 } do
			Brick.glow(model, face * cf(k * 1.75, 0.5, 0.88), v(0.8, 4.8, 0.29), c.glow, "Slit")
		end
	end
	for j = 0, 4 do
		local w = 28 - 4.9 * j
		stud(model, "Shingles", f * cf(0, 59 + j * 5, 0), v(w, 5, w), if j % 2 == 0 then c.body else c.cap)
		stud(model, "Hem", f * cf(0, 57 + j * 5, 0), v(w + 1, 1.2, w + 1), if j == 0 then d.navy else c.base)
	end
	stud(model, "Spire", f * cf(0, 86, 0), v(2, 10, 2), d.gold)
	stud(model, "Finial", f * cf(0, 91, 0) * roll(45), v(6, 6, 5), d.lemon)
	Brick.pennant(model, f * cf(0, 88, 1.2), c, 5, 7)
	-- Caps over the corner too.
	Dom.safety(model, "Cap", s, P.capTop - P.towerHeight, s, Dom.cf(x, (P.capTop + P.towerHeight) / 2, z))
end

local function apron(parent: Inst)
	local P = Perimeter
	local a = P.apron
	local inset = 11.8
	local y = -1.12
	local paint = solid(n.slate, true)
	local x0, x1 = P.minX - a, P.maxX + a
	put(parent, "Apron", x1 - x0, 2, 860 - P.maxZ + inset, Dom.cf(0, y, (860 + P.maxZ - inset) / 2), paint)
	put(parent, "Apron", x1 - x0, 2, a + inset, Dom.cf(0, y, P.minZ + inset - (a + inset) / 2), paint)
	local zs, ze = P.minZ + inset, P.maxZ - inset
	put(parent, "Apron", a + inset, 2, ze - zs, Dom.cf(P.minX + inset - (a + inset) / 2, y, (zs + ze) / 2), paint)
	put(parent, "Apron", a + inset, 2, ze - zs, Dom.cf(P.maxX - inset + (a + inset) / 2, y, (zs + ze) / 2), paint)
end

local function deadTree(parent: Inst, x: number, z: number, h: number, leafy: boolean)
	local model = Dom.model("DeadTree", parent)
	local lean = between(-6, 6)
	local trunk = Dom.cf(x, h / 2, z)
		* CFrame.Angles(math.rad(lean), math.rad(between(0, 360)), math.rad(between(-4, 4)))
	put(model, "Trunk", 2.6, h, 2.6, trunk, solid(C.bark, false))
	for b = 1, 3 do
		local y = h * (0.45 + 0.17 * b) - h / 2
		local len = between(7, 13) * (1.1 - b * 0.15)
		local yaw = between(0, 360)
		local branch = trunk * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(yaw), math.rad(between(40, 65)))
		-- Draw all three angles so pruning the outer forks preserves the treeline scatter.
		if leafy and b ~= 2 then
			continue
		end
		put(model, "Branch", 1.1, len, 1.1, branch * CFrame.new(0, len / 2, 0), solid(C.barkDark, false))
	end
	put(model, "Root", 5, 1.2, 5, Dom.cf(x, 0.4, z), solid(C.barkDark, false))
	return model
end

local function backdrop(parent: Inst)
	-- Start at the original treeline scatter state, independent of the wall detailing.
	seed = 1193434624
	for _, side in sides() do
		local along = side.from + 30
		local i = 0
		while along < side.to - 20 do
			i += 1
			local x, z = at(side, along, -(Perimeter.thickness / 2 + between(14, 70)))
			local h = between(38, 62)
			local tree = deadTree(parent, x, z, h, side.name ~= "North")
			along += between(52, 78)
			if side.name == "North" then
				if z > 860 then
					tree:Destroy()
				end
				continue
			end
			local f = tree.Trunk.CFrame * cf(0, h / 2 - 6, 0)
			local c = if side.name == "West" then V7.iris else V7.mint
			local u = if i % 3 == 0 then 16 else 11
			stud(tree, "Crown", f * cf(0, u * 0.7, 0) * roll(14), v(u * 1.4, u * 1.38, u), c.cap)
			if i % 3 == 0 then
				stud(tree, "Pin", f * cf(0, 25, 0), v(1.8, 12, 1.8), d.cream)
				stud(tree, "Bud", f * cf(0, 32, 0) * roll(45), v(7, 7, 7), d.gold)
			end
		end
	end
	local hills = Dom.model("Hills", parent)
	local function hill(f: any, h: number, w: number, c: V7.Swatch)
		-- Offset shoulders expose the darker rock below each turf cap.
		stud(hills, "Rock", f * cf(0, h * 0.31 - 1, 0), v(w, h * 0.62 + 2, 96), d.navy)
		stud(hills, "Bluff", f * cf(-w * 0.04, h * 0.76, 0), v(w * 0.82, h * 0.28, 86), c.base)
		stud(hills, "Turf", f * cf(-w * 0.12, h * 0.95, 0), v(w * 0.58, h * 0.10, 54), c.cap)
	end
	for _, s in { -1, 1 } do
		for i, z in { -187, -96, 13, 96, 168, 283, 361, 466, 551, 650, 744 } do
			local h = ({ 78, 113, 69, 95, 58, 82, 121, 64, 93, 73, 105 })[if s < 0 then i else 12 - i]
			local c = if i % 4 == 0 then V7.dusk elseif s < 0 then V7.iris else V7.mint
			hill(
				cf(s * (309 + 9 * math.cos(i * 3)), 0, z) * CFrame.Angles(0, -s * math.pi / 2, 0),
				h,
				123 + 17 * math.sin(i * 2),
				c
			)
		end
	end
	for i, x in { -235, -134, -42, 72, 158, 245 } do
		hill(
			cf(x, 0, -291 + 7 * math.sin(i)),
			({ 88, 53, 73, 98, 63, 84 })[i],
			122,
			if i % 2 == 0 then V7.dusk else V7.mint
		)
	end
end

local function silhouettes(night: Inst)
	local model = Dom.model("Silhouettes", night)
	persistent(model)
	for i, s in
		{
			{ -237, 397, 92 },
			{ 232, 271, 75 },
			{ -236, 73, 78 },
			{ 233, 149, 96 },
			{ -230, 663, 107 },
			{ 232, 596, 84 },
		}
	do
		local x, z, h = s[1], s[2], s[3] * 1.45
		local fig = Dom.model(string.format("Figure%d", i), model)
		local f = Dom.look(x, 0, z, 0, 0, 300)
		local function shadow(name: string, frame: any, size: any, color: any)
			return Dom.part("Part", fig, name, size * h, frame, hidden(color))
		end
		shadow("Body", f * cf(0, h * 0.36, 0), v(0.14, 0.73, 0.14), abyss)
		shadow("Mantle", f * cf(0, h * 0.67, 0), v(0.37, 0.14, 0.18), n.slate)
		local head = f * cf(0, h * 0.82, 0) * roll(if i % 2 == 0 then 8 else -9)
		shadow("Head", head, v(0.22, 0.21, 0.19), abyss)
		for _, k in { -1, 1 } do
			shadow("Ear", head * cf(k * h * 0.09, h * 0.135, 0) * roll(-k * 17), v(0.054, 0.15, 0.1), n.obsidian)
			shadow("Arm", f * cf(k * h * 0.187, h * 0.37, 0) * roll(k * 6), v(0.043, 0.66, 0.1), abyss)
			hiddenGlow(
				fig,
				"Eye",
				head * cf(k * h * 0.055, 0, -h * 0.095 - 0.1) * roll(k * 22),
				v(3.2, 1.2, 0.35),
				if i % 2 == 0 then n.teal else n.violet
			)
		end
	end
end

local function eyes(night: Inst)
	local P = Perimeter
	local model = Dom.model("Eyes", night)
	persistent(model)
	local list = sides()
	-- side index, along, height offset above the wall top (negative = in a tree gap below the crown)
	local spots = {
		{ 3, 150, 1.6 },
		{ 3, 420, 1.6 },
		{ 3, 640, 1.6 },
		{ 4, 260, 1.6 },
		{ 4, 520, 1.6 },
		{ 4, 70, 1.6 },
		{ 2, -120, 1.6 },
		{ 2, 120, 1.6 },
		{ 3, 300, 10 },
		{ 4, 380, 12 },
		{ 2, -40, 14 },
		{ 2, 60, 9 },
	}
	for i, s in spots do
		local side = list[s[1]]
		local pair = Dom.model(string.format("Eye%02d", i), model)
		local frame = facing(side, s[2], P.thickness / 2 + 0.5, P.height + s[3])
		put(pair, "Hit", 8, 4, 2, frame, hidden(C.eyeWhite, true))
		for _, dx in { -1.6, 1.6 } do
			local eye = frame * CFrame.new(dx, 0, -0.4) * roll(math.sign(dx) * 17)
			put(pair, "Sclera", 2.2, 1.4, 0.4, eye, hidden(C.eyeWhite))
			put(pair, "Brow", 3.2, 0.8, 1.2, eye * CFrame.new(0, 1, 0), hidden(n.obsidian))
			hiddenGlow(
				pair,
				"Pupil",
				eye * CFrame.new(0, 0, -0.4),
				v(0.9, 0.9, 0.4),
				if i % 2 == 0 then n.teal else n.violet
			)
		end
	end
end

local function bells(night: Inst, dress: Inst)
	local model = Dom.folder("Bells", night)
	local posts = Dom.model("BellPosts", night)
	local frames = Dom.model("BellFrames", dress)
	local spots = { { -182, 120 }, { 182, 300 }, { -182, 480 }, { 182, 640 }, { -70, 760 } }
	for i, s in spots do
		local f = cf(s[1], 0, s[2])
		for _, k in { -1, 1 } do
			stud(frames, "Post", f * cf(2.6 * k, 6, 0), v(1, 12, 1), n.slate)
			stud(frames, "Boot", f * cf(2.6 * k, 1, 0), v(1.6, 2, 1.6), n.amethyst)
		end
		stud(frames, "Beam", f * cf(0, 12.2, 0), v(7, 1, 1.2), n.obsidian)
		stud(frames, "Lintel", f * cf(0, 12.92, 0), v(6, 0.44, 1.4), n.teal)
		local bell = stud(model, string.format("Bell%d", i), f * cf(0, 9.4, 0), v(3.2, 3.6, 3.2), n.amethyst)
		bell.CanQuery = true
		stud(posts, "Lip", f * cf(0, 7.6, 0), v(4, 0.6, 4), n.obsidian)
		stud(frames, "Yoke", f * cf(0, 11.36, 0), v(2.45, 0.69, 2.45), n.slate)
		Brick.glow(posts, f * cf(0, 7.05, 0) * roll(45), v(1.3, 1.3, 0.38), n.teal, "Clapper")
	end
end

local function rift(night: Inst)
	local model = Dom.model("Rift", night)
	persistent(model)
	local cx, cz, y = 0, 420, 0.12
	Dom.pivot(model, cx, y, cz)
	put(model, "Core", 14, 0.2, 14, Dom.cf(cx, y + 0.02, cz), hidden(n.obsidian))
	for j = 0, 7 do
		local f = cf(cx, y, cz) * CFrame.Angles(0, j * math.pi / 4, 0)
		local h = if j % 2 == 0 then 15 else 9
		local root = f * cf(0, 0, 22)
		put(model, "Jaw", 18.4, 0.32, 13, f * cf(0, 0.06 * (j % 2), 16), hidden(n.grape))
		local fang = root * CFrame.Angles(-0.36, 0, 0)
		Dom.part(
			"WedgePart",
			model,
			"Fang",
			v(4, h, 6),
			fang * cf(0, h / 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
			hidden(d.orchid)
		)
		local hook = root * cf(4, 0, 4) * CFrame.Angles(0.44, 0, 0)
		put(model, "Hook", 5, h * 1.5, 5, hook * cf(0, h * 0.68, 0), hidden(n.obsidian))
		put(model, "Barb", 4, 7, 4, hook * cf(0, h * 1.45, -2) * CFrame.Angles(-1, 0, 0), hidden(n.violet))
		hiddenGlow(model, "Glint", hook * cf(0, h * 0.97, -2.55), v(0.64, 6, 0.24), n.teal)
	end
end

local function howl(night: Inst)
	local model = Dom.model("Howl", night)
	persistent(model)
	local x, z, sink = 0, 880, -150
	Dom.pivot(model, x, sink, z)
	model:SetAttribute("RiseBy", 150)
	local f = cf(x, sink, z)
	-- Keep the horn tips below the waterline at rest, even at full tilt.
	stud(model, "Body", f * cf(0, 51, 0), v(58, 102, 26), abyss)
	stud(model, "Shoulders", f * cf(0, 87, 0), v(109, 22, 25), n.obsidian)
	stud(model, "Head", f * cf(0, 112, 0), v(63, 45, 28), n.obsidian)
	stud(model, "Crown", f * cf(0, 136, 0), v(46, 5, 23), n.grape)
	stud(model, "Maw", f * cf(0, 102, -15), v(55, 25, 5), abyss)
	for j = -3, 3 do
		local h = if math.abs(j) == 2 then 17 else 10
		local yaw = if j < 0 then math.pi / 2 else -math.pi / 2
		Dom.part(
			"WedgePart",
			model,
			"Fang",
			v(3, h, 7),
			f * cf(j * 7.5, 114 - h / 2, -18) * CFrame.Angles(0, yaw, math.pi),
			solid(d.pearl)
		)
		if j < 3 then
			Dom.part(
				"WedgePart",
				model,
				"Fang",
				v(3, 8, 6),
				f * cf((j + 0.5) * 7.5, 94, -18) * CFrame.Angles(0, yaw, 0),
				solid(d.orchid)
			)
		end
	end
	for _, k in { -1, 1 } do
		local ear = f * cf(k * 29, 134, 0) * roll(-k * 30)
		stud(model, "Ear", ear, v(10, 28, 12), abyss)
		stud(model, "Lining", ear * cf(0, 0, -6), v(4, 23, 1), n.violet)
		local eye = f * cf(k * 15, 123, -15) * roll(k * 21)
		stud(model, "Mask", eye, v(25, 10, 3), abyss)
		stud(model, "Brow", eye * cf(0, 5, -1), v(32, 3, 4), n.grape)
		stud(model, "Iris", eye * cf(0, 0, -1.6), v(17, 4, 0.6), n.teal)
		Brick.glow(model, eye * cf(0, 0, -2), v(0.71, 5.5, 0.34), d.ice, "Eye")
		Brick.glow(model, eye * cf(k * 5, 0, -2), v(7, 0.55, 0.35), n.teal)
		stud(model, "Arm", f * cf(k * 53, 55, 0) * roll(k * 11), v(16, 79, 18), abyss)
		for j = 1, 3 do
			local spine = f * cf(k * (29 + 10 * j), 112 - 6 * j, -6) * roll(-k * (j * 14 + 7))
			stud(model, "Spine", spine, v(10, 51 - 5 * j, 11), if j == 2 then n.grape else n.slate)
			local rib = f * cf(k * 17, 86 - j * 11, -14) * roll(k * 27)
			stud(model, "Rib", rib, v(34, 5, 4), n.slate)
			Brick.glow(model, rib * cf(-k * 5, 0, -2.06), v(10, 0.39, 0.24), n.violet)
		end
	end
	local gem = f * cf(0, 77, -17) * roll(45)
	stud(model, "Heart", gem, v(14, 14, 4), n.grape)
	stud(model, "Inset", gem * cf(0, 0, -2), v(9, 9, 1), n.teal)
	Brick.glow(model, gem * cf(0, 0, -2.6), v(1.95, 1.95, 0.3), n.violet)
end

local function moon(night: Inst)
	local model = Dom.model("Moon", night)
	persistent(model)
	local cx, cy, cz = 0, 240, 1060
	local disc = put(model, "Disc", 130, 130, 130, Dom.cf(cx, cy, cz), hidden(C.moon))
	disc.Shape = roblox.Enum.PartType.Ball
	local cracks = { { -10, 20, 50, 28 }, { 18, -8, 40, -35 }, { -24, -26, 30, 60 }, { 30, 30, 26, -70 } }
	for _, c in cracks do
		put(
			model,
			"Crack",
			3,
			c[3],
			2,
			Dom.cf(cx + c[1], cy + c[2], cz - 64) * CFrame.Angles(0, 0, math.rad(c[4])),
			hidden(C.riftDeep)
		)
	end
end

local function duck(parent: Inst, x: number, z: number, tilt: number)
	local model = Dom.model("SunkDuck", parent)
	local base = Dom.cf(x, -0.4, z) * CFrame.Angles(math.rad(tilt), math.rad(between(0, 360)), math.rad(tilt * 0.6))
	put(model, "Body", 5, 3.4, 6.5, base, solid(C.duck))
	put(model, "Head", 3.4, 3.2, 3.2, base * CFrame.new(0, 2.6, -2.4), solid(C.duck))
	put(model, "Beak", 2.2, 0.9, 1.6, base * CFrame.new(0, 2.2, -4.5), solid(C.beak))
	for _, dx in { -0.9, 0.9 } do
		-- X eyes: two crossed dark bars.
		put(
			model,
			"EyeX",
			0.25,
			1.1,
			0.25,
			base * CFrame.new(dx, 3.1, -4.05) * CFrame.Angles(0, 0, math.rad(45)),
			solid(C.ink)
		)
		put(
			model,
			"EyeX",
			0.25,
			1.1,
			0.25,
			base * CFrame.new(dx, 3.1, -4.05) * CFrame.Angles(0, 0, math.rad(-45)),
			solid(C.ink)
		)
	end
	put(model, "Goo", 1.2, 0.3, 2.4, base * CFrame.new(0.8, 1.75, 0.6), solid(C.goo))
end

local function teddy(parent: Inst, x: number, z: number)
	local model = Dom.model("SunkTeddy", parent)
	local base = Dom.cf(x, 0.6, z) * CFrame.Angles(math.rad(-14), math.rad(between(0, 360)), math.rad(9))
	put(model, "Head", 4.4, 4, 3.8, base, solid(C.teddy))
	put(model, "Ear", 1.6, 1.6, 1, base * CFrame.new(-1.8, 2.2, 0), solid(C.teddy))
	put(model, "Ear", 1.6, 1.6, 1, base * CFrame.new(1.8, 2.2, 0), solid(C.teddy))
	put(model, "Muzzle", 2, 1.4, 1, base * CFrame.new(0, -0.6, -2.2), solid(C.teddyLight))
	put(model, "Button", 0.8, 0.8, 0.3, base * CFrame.new(-1, 0.6, -2.0), solid(C.ink))
	put(
		model,
		"Stitch",
		0.3,
		1.2,
		0.3,
		base * CFrame.new(1, 0.6, -2.0) * CFrame.Angles(0, 0, math.rad(45)),
		solid(C.ink)
	)
	put(
		model,
		"Stitch",
		0.3,
		1.2,
		0.3,
		base * CFrame.new(1, 0.6, -2.0) * CFrame.Angles(0, 0, math.rad(-45)),
		solid(C.ink)
	)
	put(
		model,
		"Arm",
		1.4,
		4.4,
		1.4,
		base * CFrame.new(3, 1.2, 0.5) * CFrame.Angles(0, 0, math.rad(-30)),
		solid(C.teddy)
	)
	put(model, "Stuffing", 1.2, 0.8, 1.2, base * CFrame.new(-2.5, -1.6, 0.4), solid(C.goo))
end

-- Candy sign with a grin of too many teeth, ominous text, and goo dripping from the bottom edge.
local function sign(parent: Inst, x: number, z: number, toward: number, color: any, line1: string, line2: string)
	local model = Dom.model("CandySign", parent)
	local back = z - toward * 0.8
	put(model, "Post", 1.2, 12, 1.2, Dom.cf(x - 13, 6, back), solid(C.candyLemon))
	put(model, "Post", 1.2, 12, 1.2, Dom.cf(x + 13, 6, back), solid(C.candyLemon))
	put(model, "Board", 28, 10, 1, Dom.cf(x, 9, back), solid(color))
	Letters.word(model, line1, x, 11.6, z + toward * 0.16, { toward = toward, maxWidth = 25 })
	Letters.word(model, line2, x, 7.6, z + toward * 0.16, { toward = toward, maxWidth = 25, cellH = 0.7 })
	put(model, "Gum", 26, 1.4, 0.6, Dom.cf(x, 4.6, z - toward * 0.1), solid(C.gum))
	for k = 0, 7 do
		local tx = x - 12 + k * 3.2
		put(model, "Tooth", 1.75, 1.1, 0.5, Dom.cf(tx, 3.7, z - toward * 0.1), solid(C.tooth))
	end
	for _, drip in { { -9, 2.2 }, { -3, 3.4 }, { 5, 1.6 }, { 10, 2.8 } } do
		put(model, "Goo", 0.9, drip[2], 0.5, Dom.cf(x + drip[1], 4 - drip[2] / 2, back - toward * 0.2), solid(C.goo))
	end
end

-- Cute flower statue with a toothy grin. The client turns it to watch the local player.
local function watcher(parent: Inst, x: number, z: number, index: number)
	local model = Dom.model(string.format("Watcher%d", index), parent)
	Dom.pivot(model, x, 0, z)
	local base = Dom.cf(x, 0, z)
	put(model, "Pot", 4, 3, 4, base * CFrame.new(0, 1.5, 0), solid(C.candyPink))
	put(model, "Stem", 0.8, 7, 0.8, base * CFrame.new(0, 6.5, 0), solid(C.stem))
	local head = base * CFrame.new(0, 11, 0)
	put(model, "Face", 5, 5, 1, head, solid(C.face))
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		put(
			model,
			"Petal",
			2.2,
			2.2,
			0.8,
			head * CFrame.new(math.cos(a) * 3.6, math.sin(a) * 3.6, 0.15),
			solid(C.petal)
		)
	end
	put(model, "Eye", 0.7, 1, 0.3, head * CFrame.new(-1, 0.8, -0.6), solid(C.ink))
	put(model, "Eye", 0.7, 1, 0.3, head * CFrame.new(1, 0.8, -0.6), solid(C.ink))
	put(model, "Mouth", 3.6, 1.2, 0.3, head * CFrame.new(0, -1, -0.6), solid(C.gum))
	for k = 0, 6 do
		put(model, "Tooth", 0.4, 0.6, 0.3, head * CFrame.new(-1.5 + k * 0.5, -0.8, -0.75), solid(C.tooth))
	end
	put(model, "Goo", 0.4, 1.2, 0.3, head * CFrame.new(0.6, -2, -0.6), solid(C.goo))
end

local function dressing(parent: Inst)
	-- Half-sunk toys at the lake sides, clear of the throw lanes (|x| <= 110).
	duck(parent, -136, 165, 24)
	duck(parent, 132, 330, -20)
	duck(parent, -128, 520, 30)
	duck(parent, 138, 600, -26)
	duck(parent, -142, 395, 18)
	duck(parent, 126, 95, -16)
	teddy(parent, -124, 612)
	teddy(parent, 128, 455)
	sign(parent, 0, -171.5, 1, C.candyPink, "WELCOME FRIEND", "YOU CAN NEVER LEAVE")
	sign(parent, -92, 712, -1, C.candyMint, "DONT SWIM", "AT NIGHT")
	sign(parent, 92, 712, -1, C.candyLemon, "SMILE", "IT IS WATCHING")
	local watchers = Dom.model("Watchers", parent)
	watcher(watchers, -184, -100, 1)
	watcher(watchers, 184, -100, 2)
	watcher(watchers, -184, 60, 3)
	watcher(watchers, 184, 200, 4)
end

function Eerie.build(map: Inst)
	local perimeter = Dom.model("Perimeter", map)
	persistent(perimeter)
	local night = Dom.model("Night", map)
	-- The 500-part Night budget includes the interactive bulbs and bells. Their
	-- permanent housings and supports belong to the daytime dressing.
	local dress = Dom.model("Dressing", map)
	local cases = Dom.model("LanternCases", dress)
	persistent(cases)
	local lanterns = Dom.model("Lanterns", night)
	persistent(lanterns)
	apron(perimeter)
	local dist = 0
	for _, side in sides() do
		dist += wallSide(perimeter, lanterns, cases, side, dist)
	end
	local P = Perimeter
	local i = 0
	for _, x in { P.minX, P.maxX } do
		for _, z in { P.minZ, P.maxZ } do
			i += 1
			tower(perimeter, x, z, i)
		end
	end
	local back = Dom.model("Backdrop", map)
	backdrop(back)
	-- Owl call spot for lake 2 ambience (SoundController finds SpotOwl under Map).
	local owl = Dom.invisible(back, "SpotOwl", 1, 1, 1, Dom.cf(-240, 40, 300), false)
	local spot = roblox.Instance.new("Attachment")
	spot.Name = "Spot"
	spot.Parent = owl
	silhouettes(night)
	eyes(night)
	bells(night, dress)
	rift(night)
	howl(night)
	moon(night)
	Horror.build(map)
	dressing(dress)
end

Eerie.sides = sides

return Eerie
