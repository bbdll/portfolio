--!strict

local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Brick = require("./brick")
local Lakes = require("./lakes")
local Palette = require("./palette")

type Inst = Dom.Inst
type Layer = "Under" | "Main" | "Sheen" | "Foam"
local Water = {}
local top = require("../../../common/shared/Config/PondRegions").waterTop
local cf, v, rgb = Dom.cf, Dom.v3, Dom.rgb
local turn, rad = roblox.CFrame.Angles, math.rad
local d, n = Palette.day, Palette.night
local sides = { -1, 1 }
local moon = rgb(213, 246, 255)
local lakes = {
	{
		band = Lakes.band(0),
		deep = rgb(12, 92, 176),
		dark = rgb(39, 142, 153),
		nightDeep = rgb(26, 40, 107),
		light = d.foam,
		glow = n.teal,
	},
	{
		band = Lakes.band(150),
		deep = rgb(8, 94, 119),
		dark = rgb(129, 86, 182),
		nightDeep = rgb(47, 22, 99),
		light = d.mint,
		glow = n.violet,
	},
	{
		band = Lakes.band(350),
		deep = rgb(32, 73, 159),
		dark = rgb(72, 108, 190),
		nightDeep = rgb(24, 39, 102),
		light = d.ice,
		glow = moon,
	},
}

local function lakeIndex(z: number): number
	return if z < lakes[1].band.finish then 1 elseif z < lakes[2].band.finish then 2 else 3
end

local function tint(p: Inst, index: number, layer: Layer, night: any)
	p:SetAttribute("LakeIndex", index)
	p:SetAttribute("Layer", layer)
	p:SetAttribute("DayColor", p.Color)
	p:SetAttribute("NightColor", night)
end

local function surface(root: Inst, index: number)
	local lake = lakes[index]
	local band = lake.band
	local start, length = band.start, band.finish - band.start
	local mid = start + length / 2
	local function strip(
		name: string,
		layer: Layer,
		x: number,
		z: number,
		w: number,
		h: number,
		level: number,
		day: any,
		night: any,
		alpha: number
	)
		local paint = Brick.paint(day)
		if name == "Water" then
			paint = { color = day, material = roblox.Enum.Material.SmoothPlastic, shadow = false }
		end
		paint.transparency = alpha
		local p = Dom.block(root, name, w, 0.04, h, x, top + level, z, paint)
		tint(p, index, layer, night)
	end
	local main = rgb(band.water[1], band.water[2], band.water[3])
	-- Opaque bed and two translucent depth bands. Keep the centre saturated.
	strip("Water", "Under", 0, mid, 320, length, -1.12, lake.deep, lake.nightDeep, 0)
	strip("Water", "Main", 0, mid, 320, length, -0.32, main, lake.dark, 0.51)
	strip("Channel", "Under", 0, mid, 132, length, 0.08, lake.deep, lake.nightDeep, 0.38)
	local steps = math.ceil(length / 48)
	local pitch = length / steps
	for _, side in sides do
		strip("Shoal", "Under", side * 132, mid, 56, length, 0.18, main, lake.glow, 0.48)
		strip("EdgeFoam", "Foam", side * 157.85, mid, 1.15, length, 0.38, d.pearl, moon, 0.11)
		for i = 1, steps do
			local width = 16 + (i * 7 + side * 4) % 15
			local z = start + (i - 0.5) * pitch
			strip("Shelf", "Foam", side * (158 - width / 2), z, width, pitch, 0.28, lake.light, lake.glow, 0.44)
			strip("ShoreRipple", "Foam", side * (158 - width), z, 1.25, pitch * 0.66, 0.38, d.pearl, moon, 0.13)
		end
	end
	local count = math.ceil(length / 17)
	for i = 1, count do
		local k = i + 13 * index
		local z = start + (i - 0.5) * length / count
		local x = (k * 137.4 + 12 * math.sin(k)) % 202 - 101
		local width = 12 + k * 7 % 21
		strip("Pool", "Sheen", x, z, width, 6, 0.48, main, lake.glow, 0.78)
		strip("Caustic", "Sheen", x - 2, z - 1, width * 0.61, 1.15, 0.58, lake.light, lake.glow, 0.48)
		strip("Spark", "Sheen", x + width * 0.25, z + 1.5, 3 + k % 6, 0.68, 0.58, d.pearl, moon, 0.09)
	end
	if index == 1 then
		strip("Foam", "Foam", 0, 1, 313, 1.4, 0.38, d.foam, moon, 0.22)
	elseif index == 3 then
		strip("Foam", "Foam", 0, 699, 313, 1.4, 0.38, d.ice, moon, 0.22)
	end
end

local function roll(deg: number)
	return turn(0, 0, rad(deg))
end

local function block(m: Inst, name: string, f: any, size: any, color: any, alpha: number?)
	local paint = Brick.paint(color)
	paint.transparency = alpha
	Dom.part("Part", m, name, size, f, paint)
end

local function glow(m: Inst, f: any, size: any, color: any)
	Dom.part("Part", m, "Gleam", size, f, Dom.neon(color))
end

local function lotus(m: Inst, f: any, night: boolean)
	block(m, "Pad", f, v(16, 1.6, 10), if night then n.grape else d.jade)
	for _, s in sides do
		block(m, "Lobe", f * cf(3.3 * s, 0.4, 5), v(5.6, 1.2, 5), if night then n.teal else d.mint)
	end
	for j = 1, 5 do
		local petal = f * turn(0, j * math.pi * 0.4, 0) * cf(3.8, 2.2, 0) * roll(36)
		local color = if night
			then (if j % 2 == 0 then n.amethyst else n.grape)
			elseif j % 2 == 0 then d.pink
			else d.blush
		block(m, "Petal", petal, v(7, 2.6, 4), color)
	end
	if night then
		block(m, "Iris", f * cf(0, 5, 0), v(6, 6, 4), n.violet)
		block(m, "Pupil", f * cf(0, 5.3, 2), v(2.7, 5, 0.8), n.obsidian)
		glow(m, f * cf(-0.7, 6.6, 2.5), v(2, 2, 0.24), n.teal)
		glow(m, f * cf(0.75, 5.1, 2.5), v(0.85, 0.85, 0.24), moon)
	else
		block(m, "Pollen", f * cf(0, 3, 0), v(5, 5, 5), d.gold)
		block(m, "Cap", f * cf(0, 5.8, 0), v(4, 0.6, 4), d.lemon)
		block(m, "Pad", f * cf(9, 0, -5) * turn(0, 0.4, 0), v(6, 1.1, 6), d.mint)
	end
end

local function stones(m: Inst, f: any)
	for j = -1, 1 do
		local w = 8 - 2 * math.abs(j)
		local step = f * cf(j * 7, 0, j * j * 3) * turn(0, j * 0.2, 0)
		block(m, "Stone", step, v(w, w * 0.68, w), d.pine)
		block(m, "Moss", step * cf(0, w * 0.34, 0), v(w - 0.5, 1.2, w - 0.5), if j == 0 then d.mint else d.jade)
	end
end

local function reeds(m: Inst, f: any)
	for j = -1, 1 do
		local a = f * cf(j * 2, 0, j * 1.3) * roll(-j * 17)
		local h = if j == 0 then 12 else 8 + j
		block(m, "Reed", a * cf(0, h / 2, 0), v(1.5, h, 1.5), d.jade)
		block(m, "Cattail", a * cf(0, h + 1, 0), v(2.4, 4, 2.4), if j == 0 then d.gold else d.caramel)
	end
	block(m, "Blade", f * cf(2, 3, 2) * roll(-42), v(2, 9, 1.4), d.mint)
end

local function buoy(m: Inst, f: any)
	f *= roll(8)
	block(m, "Float", f, v(8, 3, 8), d.navy)
	block(m, "Paint", f * cf(0, 2.5, 0), v(6, 2, 6), d.peach)
	block(m, "Stripe", f * cf(0, 4.5, 0), v(6, 2, 6), d.cream)
	block(m, "Paint", f * cf(0, 6.5, 0), v(5, 2, 5), d.peach)
	block(m, "Beacon", f * cf(0, 9, 0) * roll(45), v(3, 3, 3), d.lemon)
end

local function raft(m: Inst, f: any)
	block(m, "Hull", f, v(15, 2.6, 10), d.navy)
	block(m, "Deck", f * cf(0, 1.6, 0), v(14, 0.8, 9), d.peach)
	block(m, "Paper", f * cf(0, 5.5, 0), v(6, 7, 6), d.gold)
	block(m, "Eave", f * cf(0, 9.6, 0), v(9, 1.2, 9), d.plum)
	block(m, "Roof", f * cf(0, 10.8, 0), v(6, 1.2, 6), d.pink)
	block(m, "Finial", f * cf(0, 12.5, 0) * roll(45), v(2, 2, 2), d.lemon)
	glow(m, f * cf(0, 5.6, 3.1) * roll(45), v(1.9, 1.9, 0.24), d.cream)
end

local function roots(m: Inst, f: any)
	block(m, "Islet", f, v(17, 3, 10), d.pine)
	block(m, "Moss", f * cf(0, 1.8, 0), v(15, 1, 9), d.mint)
	block(m, "Stump", f * cf(0, 5, 0) * roll(-14), v(5, 10, 5), d.navy)
	for _, s in sides do
		block(m, "Root", f * cf(s * 4, 3, 3) * roll(s * 48), v(2.8, 10, 3), d.plum)
		block(m, "Frond", f * cf(s * 4, 8.5, 0), v(3, 7 - s * 2, 3), d.jade)
	end
	block(m, "Crown", f * cf(1, 11.5, 0), v(13, 3, 7), d.mint)
end

local function floe(m: Inst, f: any)
	block(m, "Ice", f, v(19, 4, 12), d.aqua, 0.25)
	block(m, "Snow", f * cf(0, 2, 0), v(16, 1.2, 11), d.pearl)
	local height = 12 + math.abs(f.Z) % 7
	block(m, "Glint", f * cf(-1.25, height * 0.65 + 1.5, 2.04), v(0.6, height * 0.65, 0.16), d.pearl)
	for j = -1, 1 do
		local h = if j == 0 then height else height * 0.5 + j * 2
		local a = f * cf(j * 3, 1.5, j * 1.5) * roll(-j * 21)
		block(m, "Crystal", a * cf(0, h / 2, 0), v(4, h, 4), if j == 0 then d.aqua else d.lilac, 0.24)
		block(m, "Facet", a * cf(0, h, 0) * roll(45), v(2.82, 2.82, 3.96), d.ice, 0.1)
	end
end

local function kelp(m: Inst, f: any)
	-- Walk the tip around a tightening hook, with overlapping joints.
	for i, angle in { 24, -8, -49, -98, -153, -224 } do
		local length = 8 - 0.75 * i
		local a = f * roll(angle)
		block(
			m,
			"Curl",
			a * cf(0, length / 2, 0),
			v(4 - 0.34 * i, length + 1.2, 3),
			if i % 2 == 0 then n.amethyst else n.grape
		)
		if i == 3 then
			glow(m, a * cf(-1, length / 2, 1.6), v(0.7, 5.5, 0.24), n.violet)
		end
		f = a * cf(0, length, 0) * roll(-angle)
	end
	glow(m, f * cf(0, 0, 1.6) * roll(45), v(2, 2, 0.24), n.teal)
end

local function spire(m: Inst, f: any)
	block(m, "Plinth", f, v(9, 4, 9), n.amethyst)
	block(m, "Spire", f * cf(0, 6, 0), v(4, 10, 4), n.grape)
	block(m, "Sill", f * cf(0, 11, 0), v(8, 2, 8), n.violet)
	block(m, "Spirit", f * cf(0, 15, 0), v(6, 6, 6), n.teal, 0.12)
	block(m, "Hood", f * cf(0, 19, 0), v(9, 2, 9), n.grape)
	block(m, "Peak", f * cf(0, 20, 0) * roll(45), v(4, 4, 4), n.violet)
	glow(m, f * cf(0, 15, 3.1) * roll(45), v(2, 2, 0.24), moon)
	glow(m, f * cf(0, 18.5, 4.6), v(7.8, 0.5, 0.24), n.violet)
	for _, s in sides do
		block(m, "Mist", f * cf(4 * s, 5 + 2 * s, 2 * s) * roll(7), v(14, 0.7, 2), n.teal, 0.28)
	end
end

local function bell(m: Inst, f: any)
	block(m, "Foot", f, v(11, 5, 10), n.amethyst)
	block(m, "Pillar", f * cf(-3, 10, 0), v(4, 20, 5), n.grape)
	block(m, "Lintel", f * cf(1, 20, 0), v(15, 3, 7), n.amethyst)
	block(m, "Cornice", f * cf(1, 22, 0), v(12, 1, 5), n.violet)
	glow(m, f * cf(4, 17, 0), v(1, 4, 0.32), moon)
	block(m, "Bell", f * cf(4, 13, 0), v(5, 5, 5), n.violet)
	block(m, "Lip", f * cf(4, 10, 0), v(7, 1.5, 7), n.teal)
	block(m, "Clapper", f * cf(4, 8, 0) * roll(45), v(2.5, 2.5, 2.5), n.violet)
	glow(m, f * cf(4, 10, 3.55), v(7, 0.57, 0.2), n.teal)
end

local function ring(m: Inst, f: any)
	for j = 1, 8 do
		local a = f * turn(0, j * math.pi / 4, 0) * cf(0, 0.36, 10)
		local color = if j % 4 == 0 then moon elseif j % 2 == 0 then n.teal else n.violet
		glow(m, a, v(7.96, 0.16, 0.49), color)
	end
end

local function props(folder: Inst, night: boolean)
	local flag = if night then "NightOnly" else "DayOnly"
	local function place(name: string, x: number, z: number, draw: (Inst, any, boolean) -> ())
		local m = Dom.model(name, folder)
		m:SetAttribute(flag, true)
		m:SetAttribute("LakeIndex", lakeIndex(z))
		-- Face the lane and turn slightly toward the docks.
		draw(m, cf(x, top + 0.15, z) * turn(0, -math.sign(x) * rad(108), 0), night)
		local top = 0
		for _, p in m:GetChildren() do
			-- The preview consumes attributes on parts, the runtime moves whole models.
			p:SetAttribute(flag, true)
			if night then
				p:SetAttribute("NightTransparency", p.Transparency)
				p.Transparency = 1
			end
			local f, half = p.CFrame, p.Size * 0.5
			local extent = f.RightVector:Abs() * half.X + f.UpVector:Abs() * half.Y + f.LookVector:Abs() * half.Z
			local edge = math.abs(f.X)
			assert(edge - extent.X >= 112 and edge + extent.X <= 158, name .. " outside water flank")
			top = math.max(top, f.Y + extent.Y)
		end
		m:SetAttribute("SinkDepth", math.ceil(top) + 2)
	end

	if night then
		place("LotusEye", -125, 34, lotus)
		place("VoidKelp", -133, 108, kelp)
		place("VoidKelp", 139, 36, kelp)
		place("LotusEye", 124, 73, lotus)

		place("SpiritLantern", -128, 208, spire)
		place("VoidKelp", -125, 305, kelp)
		place("VoidKelp", 125, 190, kelp)
		place("SpiritLantern", 125, 261, spire)
		place("SpiritLantern", 124, 316, spire)

		for _, pos in { { -130, 420 }, { 132, 515 }, { -126, 494 }, { 132, 655 } } do
			place("TideBell", pos[1], pos[2], bell)
			place("RippleRing", pos[1], pos[2], ring)
		end
	else
		place("Lotus", -124, 42, lotus)
		place("MarkerBuoy", -122, 59, buoy)
		place("Cattails", -133, 109, reeds)
		place("MossSteps", -124, 129, stones)
		place("MossSteps", 141, 27, stones)
		place("Cattails", 122, 55, reeds)
		place("Lotus", 125, 76, lotus)
		place("MarkerBuoy", 134, 122, buoy)

		place("WillowRoots", -125, 195, roots)
		place("LanternRaft", -126, 234, raft)
		place("LanternRaft", -127, 326, raft)
		place("LanternRaft", 125, 206, raft)
		place("WillowRoots", 126, 263, roots)

		place("CrystalFloe", 139, 378, floe)
		place("CrystalFloe", -131, 414, floe)
		place("CrystalFloe", -126, 495, floe)
		place("CrystalFloe", 127, 524, floe)
		place("CrystalFloe", 137, 585, floe)
		place("CrystalFloe", -132, 662, floe)
	end
end

local function clearLane(pond: Inst, northBank: Inst)
	-- Keep the buoy rings at their throw distances, flush with the surface.
	for _, bead in pond:GetDescendants() do
		if bead.Name == "Bead" and bead:GetAttribute("LakeId") then
			bead.Size = v(2, 0.06, 2)
			bead.CFrame = cf(bead.Position.X, top + 0.71, bead.Position.Z)
			bead.Position = bead.CFrame.Position
			bead.CastShadow = false
		end
	end
	-- The two inner lotus pads at z = 694 share their parent with the whole bank.
	for _, p in northBank:GetDescendants() do
		if p:IsA("BasePart") and math.abs(p.Position.Z - 694) < 5 then
			local x = p.Position.X
			for center, flank in { [55 * 0.78] = -119, [143 * 0.78] = 119 } do
				if math.abs(x - center) < 6 then
					p.CFrame += v(flank - center, 0, 0)
					p.Position = p.CFrame.Position
				end
			end
		end
	end
end

function Water.build(map: Inst)
	local root = Dom.folder("WaterSurface", map)
	local pond = map.Hub.PebblePond
	clearLane(pond, map.Polish.NorthBank)
	tint(pond.Water, 1, "Under", rgb(40, 70, 120))
	for _, p in pond.Regions:GetDescendants() do
		if p.Name == "Water" then
			local index = lakeIndex(p.Position.Z)
			-- Leave split-region anchors invisible and let the depth colour through the other tints.
			if p.Transparency < 1 then
				p.Transparency = 0.78
			end
			tint(p, index, "Under", lakes[index].dark)
		end
	end
	for index in lakes do
		surface(root, index)
	end
	local groups = Dom.folder("WaterProps", map)
	props(Dom.folder("Day", groups), false)
	props(Dom.folder("Night", groups), true)
end

return Water
