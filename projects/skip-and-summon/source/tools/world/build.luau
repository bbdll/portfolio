--!strict

-- `lune run tools/world/build` writes the hub, the pond, the perimeter wall and night set, lighting presets, and stud MaterialVariants.
-- Map.rbxm is Workspace content (Rojo hoists the folder's children). Lighting.rbxm and Materials.rbxm hoist the same way.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Dom = require("./dom")
local Lighting = require("./lighting")
local Pebble = require("./pebble")
local Zones = require("../../common/shared/Config/Zones")
local Eerie = require("./eerie")
local Polish = require("./polish")
local Water = require("./v7/water")
local Outer = require("./outer")
local Horizon = require("./horizon")
local MapV3 = require("./mapv3/apply")
local PlotLayout = require("../../common/shared/Config/Plots")
local ZoneMap = require("../../common/shared/Util/ZoneMap")

local Letters = require("./letters")
local WorldModels = require("../../common/shared/Config/WorldModels")
local clearFaces = require("./v7/clearance")
local Build = {}

function Build.verifyClearance(map: Dom.Inst)
	clearFaces(map, true)
end

export type Built = {
	workspace: Dom.Inst,
	lighting: Dom.Inst,
	materials: Dom.Inst,
	counts: { hub: number, pebble: number, perimeter: number, night: number, total: number },
}

-- Full MVP world. Does not write files.
function Build.build(): Built
	local workspace = Dom.folder("WorkspaceContent", nil)
	local map = Dom.folder("Map", workspace)
	Pebble.build(map)
	MapV3.apply(map)
	Eerie.build(map)
	Polish.build(map)
	Water.build(map)
	Outer.build(map)
	Horizon.build(map)
	-- Stream mounted lettering separately from the persistent gameplay models.
	local typeRoot = Dom.folder("Lettering", map)
	for _, title in map.Hub:GetDescendants() do
		if title:GetAttribute("Inscription") and not title:IsDescendantOf(map.Hub.Shops) then
			title.Parent = typeRoot
		end
	end
	local post = Dom.model("Signpost", typeRoot)
	post:SetAttribute("WorldModel", "signpost")
	for _, x in { -5, 5 } do
		Dom.block(post, "Post", 0.8, 10, 0.8, x, 5, -132, Dom.plastic(Dom.rgb(91, 42, 134), "Stud_Studs"))
	end
	Dom.block(post, "Bar", 11, 0.6, 0.95, 0, 10, -132, Dom.plastic(Dom.rgb(255, 206, 69), "Stud_Studs"))
	Letters.word(typeRoot, "Hub", 0, 8, -132.82, { toward = -1, maxWidth = 9 })
	for _, item in map:GetDescendants() do
		local key = item:GetAttribute("WorldModel")
		if key then
			assert(WorldModels[key], "Missing world asset " .. key)
			Dom.tag(item, "WorldModel")
		end
	end
	local zones = Dom.folder("Zones", map)
	for _, id in ZoneMap.ids do
		local rect = ZoneMap.bounds[id]
		local sx = rect.maxX - rect.minX
		local sz = rect.maxZ - rect.minZ
		local cx = (rect.minX + rect.maxX) * 0.5
		local cz = (rect.minZ + rect.maxZ) * 0.5
		local volume = Dom.invisible(zones, id, sx, 48, sz, Dom.cf(cx, 24, cz), false)
		volume:SetAttribute("AmbientCue", Zones.get(id).ambientCue)
		volume:SetAttribute("Theme", Zones.themeName)
	end
	local plots = Dom.folder("Plots", workspace)
	plots:SetAttribute("Mirrors", "Map.Hub.Plots")
	for index = 1, PlotLayout.plots do
		local x, y, z = PlotLayout.spawn(index)
		local plot = Dom.model("Plot" .. tostring(index), plots)
		Dom.invisible(plot, "DockSpawn", 2, 0.2, 2, Dom.look(x, y, z, x, y, z + 8), false)
	end
	clearFaces(map)
	assert(Dom.countParts(map) <= 12000, "Map exceeds 12,000 parts")
	local hub = map:FindFirstChild("Hub")
	local pebble = if hub ~= nil then hub:FindFirstChild("PebblePond") else nil
	local perimeter = map:FindFirstChild("Perimeter")
	local night = map:FindFirstChild("Night")
	return {
		workspace = workspace,
		lighting = Lighting.build(),
		materials = Lighting.materials(),
		counts = {
			hub = Dom.countParts(hub),
			pebble = Dom.countParts(pebble),
			perimeter = Dom.countParts(perimeter),
			night = Dom.countParts(night),
			total = Dom.countParts(map),
		},
	}
end

local function ensureDir(path: string)
	if not fs.isDir(path) then
		fs.writeDir(path)
	end
end

-- Writes places/main/world/{Map,Lighting,Materials}.rbxm under `root`.
function Build.write(root: string, built: Built)
	local outDir = root .. "/places/main/world"
	ensureDir(outDir)
	fs.writeFile(outDir .. "/Map.rbxm", roblox.serializeModel({ built.workspace }))
	fs.writeFile(outDir .. "/Lighting.rbxm", roblox.serializeModel({ built.lighting }))
	fs.writeFile(outDir .. "/Materials.rbxm", roblox.serializeModel({ built.materials }))
end

local function cli(): number
	local built = Build.build()
	Build.write(process.cwd, built)
	local counts = built.counts
	print(
		string.format(
			"hub %d  pebble %d  perimeter %d  night %d  map %d",
			counts.hub,
			counts.pebble,
			counts.perimeter,
			counts.night,
			counts.total
		)
	)
	return 0
end

if process.env.SKIP_AND_SUMMON_WORLD_CLI ~= "1" then
	process.exit(cli())
end

return Build
