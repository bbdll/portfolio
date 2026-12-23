--!strict

-- The glasshouse and its mascot form the ridge. Two sloping wings leave the
-- centre open above the tank and keep the front clear all the way to the plaza.
local roblox = require("@lune/roblox")
local Dom = require("../dom")
local Kits = require("../kits")
local Brick = require("./brick")
local V7 = require("./palette")
local Plots = require("../../../common/shared/Config/Plots")

local HubPlots = {}
type Inst = Dom.Inst
local cf, v, stud = Dom.cf, Dom.v3, Brick.stud
local turn = roblox.CFrame.Angles
local d = V7.day

local function wing(m: Inst, f: any, side: number, c: V7.Swatch)
	local roof = f * cf(14.6 * side, 15.45, 0) * turn(0, 0, -side * math.rad(18))
	stud(m, "Fascia", roof, v(13.8, 0.9, 25.5), c.base)
	stud(m, "Gilt", roof * cf(0, 0.6, 0), v(14.2, 0.3, 26), d.gold)
	stud(m, "Eave", roof * cf(0, 1.14, 0), v(13.6, 0.78, 25), c.body)
	stud(m, "Shingle", roof * cf(-side, 1.98, 0), v(11, 0.9, 22.5), c.cap)
	stud(m, "Crest", roof * cf(-2.1 * side, 2.57, 0), v(8.4, 0.28, 20), c.shine)

	-- The pier's side beams double as open trellises below the rafters.
	for _, z in { -10, 9 } do
		local post = f * cf(12.5 * side, 0, z)
		local foot = if z < 0 then 7.5 else 0.24
		stud(m, "Column", post * cf(0, (16.1 + foot) / 2, 0), v(1.6, 16.1 - foot, 1.6), c.body)
		stud(m, "Capital", post * cf(0, 15, 0), v(2.5, 0.72, 2.5), c.cap)
		stud(m, "Knee", post * cf(3 * side, 12.8, 0) * turn(0, 0, side * math.rad(31)), v(7, 1, 1.1), c.base)
	end
	local flag = f * cf(17.8 * side, 11.9, -12.7)
	local diamond = turn(0, 0, math.pi / 4)
	stud(m, "Banner", flag, v(4.4, 5.2, 0.32), c.body)
	stud(m, "Point", flag * cf(0, -2.6, 0) * diamond, v(3.1, 3.1, 0.16), c.body)
	stud(m, "Patch", flag * cf(0, -0.9, 0) * diamond, v(2.15, 2.15, 0.48), c.base)
	stud(m, "Pearl", flag * cf(0, -0.9, 0) * diamond, v(1.23, 1.23, 0.64), c.shine)
	Brick.lantern(m, f * cf(17.8 * side, 11.15, 11.2), V7.sun, 1.5)
end

function HubPlots.build(plot: Inst, house: Inst, index: number, x: number, tankZ: number)
	local c = V7.plots[index]
	local m = Dom.model("Pavilion", plot)
	m:SetAttribute("WorldModel", "pavilion")
	local f = cf(x, 0, tankZ)
	for _, side in { -1, 1 } do
		for _, z in { -7.92, 7.92 } do
			stud(house, "Mullion", f * cf(side * 7.92, 7.4, z), v(0.64, 14, 0.64), c.base)
		end
		wing(m, f, side, c)
		local sash = f * cf(side * 12.5, 10.9, -0.5)
		Dom.part("Part", m, "Pane", v(0.23, 5.6, 17.4), sash, Brick.glass())
		stud(m, "Mullion", sash, v(0.45, 5.6, 0.38), c.base)
		for _, dy in { -3, 3 } do
			stud(m, "Sill", sash * cf(0, dy, 0), v(0.52, 0.4, 17.4), d.gold)
		end
		-- Carry the two pier lanterns on brackets so the entry needs no gateposts.
		local arm = cf(x + side * 8.5, 7.55, -63.2)
		stud(m, "Bracket", arm, v(9.7, 0.9, 1.8), c.base)
		stud(m, "Brace", arm * cf(1.55 * side, -1.34, 0) * turn(0, 0, -side * math.rad(34)), v(5.3, 0.72, 1), c.body)
		Kits.flowerBed(m, x + side * 17.9, -58, c)
	end
	Dom.model("Fence", plot)
end

-- Map v3 emits its stock enclosure after Pebble builds. At plaza dressing time
-- reuse the four solid walls as the flush edges of the two walkable side decks.
function HubPlots.openDecks(plots: Inst)
	for index = 1, Plots.plots do
		local plot = plots["Plot" .. tostring(index)]
		local x = Plots.dockX(index)
		local fence = plot.Fence
		local c = V7.plots[index]
		fence:SetAttribute("EntranceStuds", 22.8)
		local walls = 0
		for _, part in fence:GetChildren() do
			local dx = part.Position.X - x
			if part.Name == "Wall" then
				walls += 1
				local z = if part.Size.Z > part.Size.X then -31 else -53
				local frame = cf(x + math.sign(dx) * 18, 0.12, z)
				part.CFrame = frame
				part.Position = frame.Position
				part.Size = v(10, 0.24, 22)
				part.Color = if z == -31 then d.cream else V7.night.teal
				part:SetAttribute("StepRise", 0.24)
			elseif
				part.Name == "GatePost"
				or (part.Name == "PostCap" and part.Position.Z < -60)
				or part.Name == "Trim"
				or part.Name == "DockEdge"
			then
				part:Destroy()
			else
				part.CanCollide = false
				part.CanQuery = false
			end
		end
		assert(walls == 4, "Each map v3 plot needs four wall sections for its deck")
		for _, side in { -1, 1 } do
			stud(plot.Pavilion, "Stringer", cf(x + side * 22.3, 0.21, -42), v(1.4, 0.28, 44), c.base)
			stud(plot.Pavilion, "Inlay", cf(x + side * 22.3, 0.38, -42), v(0.54, 0.1, 43.5), c.cap)
		end
	end
end

return HubPlots
