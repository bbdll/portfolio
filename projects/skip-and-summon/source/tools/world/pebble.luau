--!strict

-- Map v2 hub. Pond is 320 x 700. Four plots sit on a 64-stud pitch.
-- The plaza stays open: one shop, four boards, three gates, and a thin dressing layer.

local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Brick = require("./v7/brick")
local V7 = require("./v7/palette")
local Kits = require("./kits")
local HubPlots = require("./v7/hub_plots")
local Letters = require("./letters")
local Palette = require("./palette")
local PlotLayout = require("../../common/shared/Config/Plots")
local Regions = require("../../common/shared/Config/PondRegions")
local Zones = require("../../common/shared/Config/Zones")

-- Zone palette comes from the shared theme table (common/shared/Config/Zones.luau).
local function themeColor(zone: string, key: string): any
	local theme = Zones.get(zone) :: any
	local c = theme[key] :: { number }
	return Palette.rgb(c[1], c[2], c[3])
end

local Props = require("./props")

local Pebble = {}

type Inst = Dom.Inst
type Paint = Dom.Paint

local SMOOTH = roblox.Enum.Material.SmoothPlastic

local function ground(pond: Inst)
	local grass = Dom.plastic(themeColor("PebblePond", "ground"), Palette.UNIVERSAL, true)
	local light = Brick.paint(V7.day.mint)
	-- Meadow covers the plaza, the yards, and ends at the waterline.
	Dom.block(pond, "Meadow", 400, 2, 170, 0, -1, -85, grass)
	-- Far shore runs to the north wall so the landmark is not standing on a void.
	Dom.block(pond, "FarShore", 400, 2, 90, 0, -1, 745, grass)
	Dom.block(pond, "Bank", 36, 2, 700, -178, -1, 350, grass)
	Dom.block(pond, "Bank", 36, 2, 700, 178, -1, 350, grass)
	Dom.block(pond, "LightPatch", 13, 0.16, 6, -97, 0.24, -111, light)
	Dom.block(pond, "LightPatch", 20, 0.16, 8, 70, 0.24, -111, light)
	local water: Paint = {
		color = themeColor("PebblePond", "water"),
		material = SMOOTH,
		transparency = 0.35,
		reflectance = 0.1,
		collide = false,
		query = false,
		shadow = false,
	}
	Dom.block(pond, "Water", 320, 0.06, 700, 0, Regions.waterTop - 0.03, 350, water)
	Kits.waterBed(pond, 0, 320, 700, 350)
end

local function buoys(pond: Inst)
	local sets = {
		{ 1, 60, 105, 142.5, 148 },
		{ 2, 140, 245, 332.5, 340 },
		{ 3, 260, 455, 617.5, 630 },
	}
	for _, row in sets do
		local lakeId = row[1]
		Props.buoy(pond, lakeId, "Near", 0, row[2])
		Props.buoy(pond, lakeId, "Mid", 0, row[3])
		Props.buoy(pond, lakeId, "Far", 0, row[4])
		Props.buoy(pond, lakeId, "Shore", 0, row[5])
	end
end

local function dressing(pond: Inst)
	local props = Dom.model("Props", pond)
	local rows: { Props.Placement } = {
		{ id = "lily_pad", zone = "PebblePond", x = -140, y = Regions.waterTop + 0.08, z = 48 },
		{ id = "lily_pad", zone = "PebblePond", x = 138, y = Regions.waterTop + 0.08, z = 90 },
		{ id = "lily_pad", zone = "PebblePond", x = -132, y = Regions.waterTop + 0.08, z = 180 },
		{ id = "lily_pad", zone = "PebblePond", x = 144, y = Regions.waterTop + 0.08, z = 260 },
		{ id = "lily_pad", zone = "PebblePond", x = -136, y = Regions.waterTop + 0.08, z = 360 },
		{ id = "lily_pad", zone = "PebblePond", x = 130, y = Regions.waterTop + 0.08, z = 470 },
		{ id = "lily_pad", zone = "PebblePond", x = -142, y = Regions.waterTop + 0.08, z = 560 },
		{ id = "lily_pad", zone = "PebblePond", x = 136, y = Regions.waterTop + 0.08, z = 640 },
		{ id = "reed_cluster", zone = "PebblePond", x = -168, y = 0, z = 40, yaw = 12 },
		{ id = "reed_cluster", zone = "PebblePond", x = 168, y = 0, z = 110, yaw = -8 },
		{ id = "reed_cluster", zone = "PebblePond", x = -170, y = 0, z = 200, yaw = 16 },
		{ id = "reed_cluster", zone = "PebblePond", x = 166, y = 0, z = 300, yaw = -14 },
		{ id = "reed_cluster", zone = "PebblePond", x = -164, y = 0, z = 420, yaw = 8 },
		{ id = "reed_cluster", zone = "PebblePond", x = 172, y = 0, z = 510, yaw = -10 },
		{ id = "reed_cluster", zone = "PebblePond", x = -172, y = 0, z = 600, yaw = 18 },
		{ id = "reed_cluster", zone = "PebblePond", x = 164, y = 0, z = 680, yaw = -6 },
		{ id = "rock_pebble_s", zone = "PebblePond", x = -152, y = 0, z = 70 },
		{ id = "rock_pebble_s", zone = "PebblePond", x = 154, y = 0, z = 220 },
		{ id = "rock_pebble_m", zone = "PebblePond", x = -175, y = 0, z = 150 },
		{ id = "rock_pebble_m", zone = "PebblePond", x = 176, y = 0, z = 340 },
		{ id = "rock_pebble_l", zone = "PebblePond", x = -158, y = 0, z = 480 },
		{ id = "rock_pebble_l", zone = "PebblePond", x = 160, y = 0, z = 620 },
		{ id = "rock_pebble_m", zone = "PebblePond", x = -110, y = 0, z = 760 },
		{ id = "rock_pebble_s", zone = "PebblePond", x = 120, y = 0, z = 768 },
		{ id = "tree_round_m", zone = "PebblePond", x = -130, y = 0, z = 766 },
		{ id = "tree_round_l", zone = "PebblePond", x = -155, y = 0, z = 772 },
		{ id = "tree_round_m", zone = "PebblePond", x = 125, y = 0, z = 770 },
		{ id = "tree_round_l", zone = "PebblePond", x = 155, y = 0, z = 764 },
	}
	Props.place(props, rows)
end

local function huge(plot: Inst, x: number, tankZ: number)
	local model = Dom.model("HugeClearance", plot)
	local post = Brick.paint(V7.day.gold)
	for _, px in { -3.6, 3.6 } do
		for _, pz in { -6, 6 } do
			Dom.block(model, "Post", 0.4, 6, 0.4, x + px, 17, tankZ + pz, post)
		end
	end
end

local function plotSigns(plot: Inst, index: number, x: number, tankZ: number)
	Letters.board(plot, "PlotSign" .. tostring(index), 10, 3.2, 0.5, x, 11, tankZ + 8.6, V7.day.cream, Palette.ink, {
		Letters.line("Aquarium", Palette.ink, Letters.builder, "Name"),
		Letters.line("", Palette.ink, Letters.builder, "Title"),
	})
	Letters.board(plot, "IncomeBadge" .. tostring(index), 8, 2.6, 0.5, x, 12, tankZ - 8.6, V7.day.cream, Palette.ink, {

		Letters.line("+0/s", V7.day.jade, Letters.pixel, "Rate"),
	}, -1)
	Letters.board(plot, "UpgradeSign" .. tostring(index), 6.4, 3.2, 0.5, x + 6.5, 3.2, -28, V7.day.cream, Palette.ink, {
		Letters.line("Add Slot 500", Palette.ink, Letters.pixel, "Slot"),
		Letters.line("Filter 1,000", Palette.ink, Letters.pixel, "Filter"),
	})
	Letters.word(plot, tostring(index), x - 6.6, 11, tankZ + 8.96, { maxWidth = 1.7, cellW = 0.42, cellH = 0.64 })
end

local function decor(plot: Inst, x: number, tankZ: number)
	local spots = {
		{ -11, 0 },
		{ 11, 0 },
		{ -11, -6 },
		{ 11, -6 },
		{ 0, -11 },
		{ -9, 9 },
	}
	for i, spot in spots do
		Dom.invisible(plot, "DecorSpot" .. tostring(i), 2, 0.2, 2, Dom.cf(x + spot[1], 0.6, tankZ + spot[2]), false)
	end
end

local function plots(hub: Inst)
	local folder = Dom.model("Plots", hub)
	for index = 1, PlotLayout.plots do
		local x = PlotLayout.dockX(index)
		local tankZ = select(6, PlotLayout.tank(index))
		local plot = Dom.model("Plot" .. tostring(index), folder)
		Props.plotDock(plot, x, V7.plots[index])
		local sx, sy, sz = PlotLayout.spawn(index)
		Dom.invisible(plot, "DockSpawn", 2, 0.2, 2, Dom.look(sx, sy, sz, sx, sy, sz + 8), false)
		local house = Props.spawn(plot, "AquariumHouse", "tank_glass_large", "Hub", x, 0, tankZ, 0, 1, nil)
		HubPlots.build(plot, house, index, x, tankZ)
		huge(plot, x, tankZ)
		Dom.invisible(plot, "TankOrigin", 1, 0.2, 1, Dom.cf(x, 0.5, tankZ), false)
		Dom.invisible(plot, "VisitPoint", 2, 0.2, 2, Dom.cf(x, 1.1, -26), false)
		decor(plot, x, tankZ)
		plotSigns(plot, index, x, tankZ)
	end
end

local function walkway(hub: Inst)
	local model = Dom.model("Walkway", hub)
	local dirt = Brick.paint(V7.day.plum, true)
	-- The six extra studs behind the runner take the lamps off the crossing.
	Dom.block(model, "Path", 300, 0.3, 30, 0, 0.15, -79, dirt)
	local edge = Brick.paint(V7.day.gold)
	for x = -145, 145, 10 do
		local border = Dom.model("BorderTrim", model)
		border:SetAttribute("WorldModel", "border_trim")
		Dom.block(border, "Edge", 10, 0.32, 1.4, x, 0.46, -89.3, edge)
	end
	Dom.block(model, "Edge", 300, 0.32, 0.4, 0, 0.46, -64, edge)
	-- Follow the open strips between decks from the promenade to the water.
	for index = 1, PlotLayout.plots - 1 do
		local x = PlotLayout.dockX(index) + PlotLayout.pitch / 2
		Dom.block(model, "ShorePath", 11, 0.12, 60, x, 0.06, -34, Brick.paint(V7.day.mint))
		for _, z in { -54, -38, -22 } do
			Dom.block(model, "Tile", 4.4, 0.1, 4.4, x, 0.17, z, Brick.paint(V7.day.foam), 45)
		end
		Dom.block(model, "Inset", 2.6, 0.10, 2.6, x, 0.27, -38, edge, 45)
		Dom.block(model, "Pearl", 1.5, 0.1, 1.5, x, 0.37, -38, Brick.paint(V7.day.cream), 45)
	end
end

local function shops(hub: Inst)
	local model = Dom.model("Shops", hub)
	local ox, oz = -78, -122
	local wall = Brick.paint(V7.day.plum)
	local roof = Brick.paint(V7.day.lilac)
	Dom.block(model, "Floor", 22, 0.24, 8, ox, 0.28, oz, Brick.paint(V7.day.cream, true))
	for _, side in { -1, 1 } do
		Dom.block(model, "Wall", 0.55, 8.5, 7.28, ox + side * 10.72, 4.65, oz + 0.36, wall)
		local slope = Dom.cf(ox + side * 6, 11.85, oz) * roblox.CFrame.Angles(0, 0, -side * 0.39)
		Dom.part("Part", model, "Roof", Dom.v3(12.55, 0.52, 10), slope, roof)
	end
	Dom.block(model, "Sill", 22, 2, 0.62, ox, 1.4, oz - 3.69, wall)
	Dom.block(model, "Lintel", 22, 1.35, 0.62, ox, 8.125, oz - 3.69, wall)
	for _, dx in { -10.5, -3.5, 3.5, 10.5 } do
		Dom.block(model, "Post", 1, 5.05, 0.62, ox + dx, 4.925, oz - 3.69, wall)
	end
	local trim = Brick.paint(V7.day.gold)
	Dom.block(model, "Trim", 23, 0.5, 0.4, ox, 0.55, oz + 4.1, trim)
	Dom.block(model, "Trim", 23, 0.5, 0.4, ox, 8.7, oz + 4.1, trim)
	Brick.trim(model, Dom.cf(ox, 10, oz), V7.sun, Dom.v3(25, 1.2, 11))
	local bays = {
		{ "Shop_Stones", -7, "Stones", 6.2 },
		{ "Shop_Launchers", 0, "Launchers", 6.4 },
		{ "Shop_TankDecor", 7, "Tank", 5.2 },
	}
	for i, bay in bays do
		local stallName = bay[1] :: string
		local stallWord = bay[3] :: string
		local stallWidth = bay[4] :: number
		local stall = Dom.model(stallName, model)
		stall:SetAttribute("WorldModel", "stall_" .. stallWord:lower())
		local sx = ox + (bay[2] :: number)
		local sz = oz + 6
		Dom.block(stall, "Pane", 6, 5.05, 0.23, sx, 4.925, oz - 3.69, Brick.glass())
		Dom.block(stall, "Mullion", 0.2, 5.05, 0.22, sx, 4.925, oz - 3.46, wall)
		Dom.block(stall, "Pad", 6, 0.16, 3, sx, 0.24, sz, Brick.paint(V7.day.cream, true))
		for stripe = 0, 2 do
			local color = if stripe % 2 == 0 then ({ V7.day.pink, V7.day.aqua, V7.day.gold })[i] else V7.day.cream
			Dom.block(stall, "Awning", 2, 0.35, 3, sx - 2 + stripe * 2, 7.3, sz + 0.4, Brick.paint(color))
		end
		local lip = Brick.paint(V7.day.gold)
		Dom.block(stall, "Trim", 6, 0.3, 0.3, sx, 7.05, sz, lip)
		Letters.word(stall, stallWord, sx, 9.05, sz + 1.45, { maxWidth = stallWidth, cellW = 0.55, cellH = 0.64 })
	end
end

local function boards(hub: Inst)
	local model = Dom.model("Boards", hub)
	local titles = {
		{ "Board_LongestChain", -108, "Longest Chain" },
		{ "Board_AquariumValue", -36, "Aquarium Value" },
		{ "Board_RarestCatch", 36, "Rarest Catch" },
		{ "Board_TopAquariums", 108, "Top Aquariums" },
	}
	for _, row in titles do
		Kits.leaderboard(model, row[1] :: string, row[2] :: number, 5, -148, row[3] :: string)
	end
	Letters.board(model, "EventBoard", 18, 5, 1, 0, 8, -128, V7.day.navy, V7.day.gold, {
		Letters.line("Saturday 15:00 UTC", Palette.letter, Letters.builder, "Saturday"),
		Letters.line("Blood Moon Weekend", Palette.letter, Letters.builder, "BloodMoon"),
		Letters.line("Golden Tide", Palette.letter, Letters.builder, "GoldenTide"),
		Letters.line("—", Palette.letter, Letters.builder, "Countdown"),
	})
end

local function gates(hub: Inst)
	local model = Dom.model("Gates", hub)
	Kits.gate(model, "Travel_MistwoodLake", {
		cx = -120,
		cy = 7,
		cz = -108,
		openX = 12,
		openY = 14,
		depth = 2,
		colors = V7.iris,
		title = "Plinkwillow Lake",
		titleWidth = 22,
		gui = "600K + 6/10 Pebble",
		barrier = true,
		chains = true,
	})
	Kits.gate(model, "Travel_GlacierMirror", {
		cx = 120,
		cy = 7,
		cz = -108,
		openX = 12,
		openY = 14,
		depth = 2,
		colors = V7.sky,
		title = "Blinkfrost Lake",
		titleWidth = 22,
		gui = "350M + 6/10 Plinkwillow",
		barrier = true,
		chains = true,
	})
	Kits.gate(model, "Travel_PebblePond", {
		cx = 0,
		cy = 5,
		cz = -94,
		openX = 8,
		openY = 10,
		depth = 2,
		colors = V7.mint,
		title = "Pebble Pond",
		titleWidth = 16,
		gui = "You are here",
		barrier = false,
		chains = false,
	})
end

local function plazaDress(hub: Inst)
	local props = Dom.model("PlazaProps", hub)
	local rows: { Props.Placement } = {}
	for _, side in { -1, 1 } do
		for _, x in { 54, 104 } do
			table.insert(rows, { id = "lantern_post_hub", zone = "Hub", x = side * x, y = 0, z = -91 })
		end
		table.insert(rows, { id = "flower_bed", zone = "Hub", x = side * 48, y = 0.3, z = -91, scale = 1.25 })
		table.insert(rows, { id = "tree_round_m", zone = "Hub", x = side * 153, y = 0, z = -152, scale = 1.24 })
		table.insert(rows, { id = "tree_round_l", zone = "Hub", x = side * 158, y = 0, z = -111 })
	end
	Props.place(props, rows)
end

local function tide(hub: Inst)
	local model = Dom.model("TideGauge", hub)
	Brick.trim(model, Dom.cf(168, 0.75, -58.55), V7.sky, Dom.v3(2.82, 1.5, 2.82))
	local post = Brick.paint(V7.day.navy)
	Dom.block(model, "Post", 1, 10, 1, 168, 5, -58.55, post)
	Dom.block(model, "Glow", 0.3, 8, 0.3, 168, 5, -59.16, Dom.neon(V7.night.teal))
	Letters.board(model, "Readout", 3.2, 1.4, 0.4, 168, 8.2, -59.3, V7.day.navy, V7.day.gold, {
		Letters.line("0/300", Palette.letter, Letters.pixel, "Count"),
	}, -1)
end

-- Builds Workspace.Map.Hub and returns it. Streaming stays Persistent.
function Pebble.build(map: Inst): Inst
	local hub = Dom.model("Hub", map)
	hub.ModelStreamingMode = roblox.Enum.ModelStreamingMode.Persistent
	Dom.pivot(hub, 0, 0, 0)
	local pond = Dom.model("PebblePond", hub)
	ground(pond)
	Kits.gapRails(pond, 0)
	Kits.markers(pond, 0, "PebblePond", 320)
	buoys(pond)
	dressing(pond)
	plots(hub)
	walkway(hub)
	shops(hub)
	boards(hub)
	local bird = Dom.invisible(hub, "SpotBird", 1, 1, 1, Dom.cf(150, 14, -150), false)
	local birdSpot = roblox.Instance.new("Attachment")
	birdSpot.Name = "Spot"
	birdSpot.Parent = bird
	gates(hub)
	plazaDress(hub)
	tide(hub)
	-- Far shore, bottom-centre, front toward -Z (the docks). Assembly 39.6 × 50.55 × 27.96.
	local landmark = Dom.model("HubLandmark", hub)
	local facing = Dom.look(0, 0, 740, 0, 0, 0)
	Dom.pivot(landmark, 0, 0, 740)
	local anchor = landmark.PrimaryPart
	anchor.CFrame = facing
	anchor.Position = facing.Position
	landmark.WorldPivot = facing
	landmark:SetAttribute("CollisionFidelity", "Box")
	landmark:SetAttribute("Import", "art/models/hub/hub_landmark.fbx")
	Dom.invisible(landmark, "Bounds", 39.6, 50.55, 27.96, Dom.cf(0, 25.275, 740), false)
	Dom.invisible(hub, "ThumbnailCamera", 1, 1, 1, Dom.look(0, 36, -150, 0, 10, 80), false)
	return hub
end

return Pebble
