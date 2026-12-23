--!strict
-- Brick builders return a Model. First arguments are parent, local-to-world CFrame, Swatch
-- from v7/palette (base, body, cap, shine, glow). Sizes are Vector3 in studs. Front is +Z.
-- glow(parent, frame, size, color, name?) tagged Neon accent.
-- cushion(parent, frame, size, color) brick with stepped corners in the XY plane.
-- block(parent, frame, swatch, size) stepped chamfer, centred on frame.
-- pillar(..., width, height) square shaft from floor to crown.
-- cluster(..., unit) five offset cubes, base at frame. Scale unit for rock, bush or canopy.
-- trim(..., size) three-course cornice centred on frame.
-- dock(..., width, length) plank skin on top of a walkable surface, length along Z.
-- lantern(..., scale) bottom centre, five parts. Diamond faces +Z.
-- pennant(..., width, height) hanger at top centre, hangs down.
-- sign(..., size) Board centred on frame with an inset Trim. Use Board for a SurfaceGui.
-- crystal(..., height) three leaning shards rooted at frame.
-- arch(..., opening) bottom centre. opening.Z sets frame depth. Jambs sit outside clear width.
-- Models are passive. paint(color, solid?) also serves structural floors.
-- stud(parent, name, frame, size, color) adds a single passive detail Part.

local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Palette = require("./palette")
type Inst = Dom.Inst
type Swatch = Palette.Swatch
local cf, v = Dom.cf, Dom.v3
local turn = roblox.CFrame.Angles
local Brick = {}

function Brick.paint(color: any, solid: boolean?): Dom.Paint
	local p = Dom.plastic(color, "Stud_Studs", solid)
	p.shadow = false
	return p
end

function Brick.glass(solid: boolean?): Dom.Paint
	return {
		color = Dom.rgb(109, 235, 248),
		material = roblox.Enum.Material.Glass,
		transparency = 0.59,
		reflectance = 0.08,
		collide = solid == true,
		shadow = false,
	}
end

local function stud(m: Inst, name: string, f: any, size: any, color: any)
	local p = Brick.paint(color)
	p.shadow = math.min(size.X, size.Y, size.Z) >= 4
	return Dom.part("Part", m, name, size, f, p)
end

Brick.stud = stud

function Brick.glow(m: Inst, f: any, size: any, color: any, name: string?): Inst
	local p = Dom.part("Part", m, name or "Wick", size, f, Dom.neon(color))
	Dom.tag(p, "NightGlow")
	return p
end

function Brick.cushion(parent: Inst, f: any, size: any, color: any): Inst
	local m = Dom.model("Cushion", parent)
	local w, h, t = size.X, size.Y, size.Z
	if f.Z > 300 then
		stud(m, "Centre", f, size, color)
		return m
	end
	local b = math.min(w, h) * 0.16
	stud(m, "Centre", f, v(w, h - 2 * b, t), color)
	for _, s in { -1, 1 } do
		stud(m, "Edge", f * cf(0, s * (h - b) / 2, 0), v(w - 2 * b, b, t * 0.96), color)
	end
	return m
end

function Brick.block(parent: Inst, f: any, c: Swatch, size: any): Inst
	local m = Dom.model("Chamfer", parent)
	local x, y, z = size.X, size.Y, size.Z
	if f.Z > 260 then
		stud(m, "Body", f, size, c.body)
		return m
	end
	local b = math.min(x, y, z) * 0.14
	stud(m, "Foot", f * cf(0, (b - y) / 2, 0), v(x - b, b, z - b), c.base)
	stud(m, "Body", f * cf(0, -b * 0.2, 0), v(x, y - 2.4 * b, z), c.body)
	stud(m, "Bevel", f * cf(0, y / 2 - 0.9 * b, 0), v(x - b, b, z - b), c.cap)
	stud(m, "Gloss", f * cf(0, y / 2 - 0.2 * b, 0), v(x - 2 * b, 0.4 * b, z - 2 * b), c.shine)
	return m
end

function Brick.trim(parent: Inst, f: any, c: Swatch, size: any): Inst
	local m = Dom.model("Cornice", parent)
	local x, y, z = size.X, size.Y, size.Z
	local b = math.min(x, y, z) * 0.25
	stud(m, "Shadow", f * cf(0, -0.32 * y, 0), v(x - b, 0.36 * y, z - b), c.base)
	stud(m, "Lip", f * cf(0, 0.1 * y, 0), v(x, 0.48 * y, z), c.cap)
	stud(m, "Highlight", f * cf(0, 0.42 * y, 0), v(x - b * 2, 0.16 * y, z - b * 2), c.shine)
	return m
end

function Brick.pillar(parent: Inst, f: any, c: Swatch, w: number, h: number): Inst
	local m = Dom.model("Pillar", parent)
	local b = math.min(w, h / 4)
	stud(m, "Plinth", f * cf(0, b * 0.4, 0), v(w * 1.48, b * 0.8, w * 1.48), c.base)
	stud(m, "Collar", f * cf(0, b * 0.95, 0), v(w * 1.24, b * 0.3, w * 1.24), c.cap)
	stud(m, "Shaft", f * cf(0, (h + b * 0.1) / 2, 0), v(w, h - 2.1 * b, w), c.body)
	Brick.trim(m, f * cf(0, h - b / 2, 0), c, v(w * 1.5, b, w * 1.5))
	return m
end

function Brick.cluster(parent: Inst, f: any, c: Swatch, u: number, far: boolean?): Inst
	local m = Dom.model("Cluster", parent)
	local function cube(x: number, y: number, z: number, w: number, color: any)
		stud(m, "Voxel", f * cf(x * u, (y + w / 2) * u, z * u), v(w, w, w) * u, color)
	end
	cube(0, 0, 0, 1, c.base)
	if not far then
		cube(-0.56, 0.18, 0.12, 0.74, c.body)
	end
	cube(0.52, 0.14, -0.15, 0.9, c.body)
	cube(-0.08, 0.57, 0.07, 0.91, c.cap)
	if not far then
		cube(0.38, 0.65, 0.38, 0.52, c.shine)
	end
	return m
end

function Brick.dock(parent: Inst, f: any, c: Swatch, w: number, l: number): Inst
	local m = Dom.model("Planks", parent)
	local count = math.max(2, math.round(l / 2))
	local pitch = l / count
	for i = 1, count do
		local z = (i - (count + 1) / 2) * pitch
		stud(m, "Plank", f * cf(0, 0.07, z), v(w * 0.92, 0.14, pitch * 0.96), if i % 3 == 0 then c.cap else c.body)
	end
	for _, s in { -1, 1 } do
		stud(m, "Stringer", f * cf(s * w * 0.48, 0.09, 0), v(w * 0.04, 0.18, l), c.base)
		stud(m, "Inlay", f * cf(s * w * 0.48, 0.23, 0), v(w * 0.012, 0.10, l), c.shine)
	end
	return m
end

function Brick.lantern(parent: Inst, f: any, c: Swatch, s: number): Inst
	local m = Dom.model("Lantern", parent)
	Dom.tag(m, "SwayLantern")
	m:SetAttribute("WorldModel", "lantern")
	stud(m, "Sill", f * cf(0, 0.12 * s, 0), v(1.7, 0.24, 1.7) * s, c.base)
	stud(m, "Bulb", f * cf(0, 0.84 * s, 0), v(1.42, 1.2, 1.42) * s, c.body)
	stud(m, "Hood", f * cf(0, 1.58 * s, 0), v(1.8, 0.28, 1.8) * s, c.cap)
	stud(m, "Crown", f * cf(0, 1.82 * s, 0), v(1.24, 0.2, 1.24) * s, c.shine)
	local a = math.min(0.65 * s, 1.9)
	Brick.glow(m, f * cf(0, 0.84 * s, 0.72 * s) * turn(0, 0, math.pi / 4), v(a, a, 0.16), c.glow)
	return m
end

function Brick.pennant(parent: Inst, f: any, c: Swatch, w: number, h: number): Inst
	local m = Dom.model("Pennant", parent)
	local tip = math.min(w / 2, h * 0.42)
	stud(m, "Binding", f * cf(0, -h * 0.06, 0), v(w * 1.08, h * 0.12, 0.36), c.base)
	stud(m, "Flag", f * cf(0, -(h - tip) / 2, 0), v(w, h - tip, 0.24), c.body)
	stud(
		m,
		"Point",
		f * cf(0, tip - h, 0) * turn(0, 0, math.pi / 4),
		v(tip * math.sqrt(2), tip * math.sqrt(2), 0.1),
		c.body
	)
	if w > 5 or w < 3.5 then
		return m
	end
	local d = tip * 0.96
	stud(m, "Patch", f * cf(0, -h * 0.55, 0) * turn(0, 0, math.pi / 4), v(d, d, 0.4), c.shine)
	for _, s in { -1, 1 } do
		stud(
			m,
			"Stitch",
			f * cf(0, -h * 0.55, 0) * turn(0, 0, s * math.pi / 4),
			v(d * 0.19, d * 0.83, 0.64 + s * 0.08),
			c.base
		)
	end
	return m
end

function Brick.sign(parent: Inst, f: any, c: Swatch, size: any): Inst
	local m = Dom.model("SignBoard", parent)
	stud(m, "Board", f, size, c.body)
	stud(
		m,
		"Trim",
		f * cf(0, 0, -size.Z / 2 - math.min(0.11, size.Z * 0.275)),
		v(size.X + 0.5, size.Y + 0.5, math.min(0.22, size.Z * 0.55)),
		c.base
	)
	if size.Y >= 4 then
		stud(
			m,
			"Crest",
			f * cf(0, size.Y / 2 + 0.38, 0),
			v(math.max(size.X - 0.4, size.X * 0.8), 0.22, size.Z + 0.25),
			c.cap
		)
	end
	return m
end

function Brick.crystal(parent: Inst, f: any, c: Swatch, h: number): Inst
	local m = Dom.model("Crystals", parent)
	for i = -1, 1 do
		if f.Z > 300 and i ~= 0 then
			continue
		end
		local k = if i == 0 then h else h * (0.59 + 0.1 * i)
		local a = f * cf(i * h * 0.09, 0, 0) * turn(0, 0, -i * 0.39)
		local w = k * (if f.Z > 300 then 0.57 else 0.32)
		stud(m, "Shard", a * cf(0, k * 0.4, 0), v(w, k * 0.88, w), if i == 0 then c.body else c.base)
		stud(m, "Facet", a * cf(0, k * 0.84, 0) * turn(0, 0, math.pi / 4), v(w * 0.707, w * 0.707, w * 0.86), c.cap)
		stud(
			m,
			"Glint",
			a * cf(-w * 0.32, k * 0.59, w * 0.5 + 0.08),
			v(w * 0.12, k * 0.47, math.max(0.15, w * 0.09)),
			c.shine
		)
	end
	return m
end

function Brick.arch(parent: Inst, f: any, c: Swatch, opening: any): Inst
	local m = Dom.model("Arch", parent)
	local w, h, d = opening.X, opening.Y, opening.Z
	for _, s in { -1, 1 } do
		stud(m, "Post", f * cf(s * (w / 2 + 0.7), h / 2, 0), v(1.4, h, d), c.body)
		stud(m, "Boot", f * cf(s * (w / 2 + 1.2), 1, 0), v(2.4, 2, d + 1), c.base)
		stud(m, "Flare", f * cf(s * (w / 2 + 1.4), h - 0.9, 0), v(2.8, 1.8, d + 1), c.cap)
	end
	stud(m, "Header", f * cf(0, h + 0.7, 0), v(w + 2.8, 1.4, d), c.base)
	stud(m, "Trim", f * cf(0, h + 1.6, 0), v(w + 3.2, 0.4, d + 0.3), c.shine)
	return m
end

return Brick
