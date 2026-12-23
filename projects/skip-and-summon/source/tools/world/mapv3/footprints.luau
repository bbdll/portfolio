--!strict

-- Writes top-down footprints from the built Map.rbxm for the preview renderer.
-- lune run tools/world/mapv3/footprints places/main/world/Map.rbxm .pondjobs/preview/footprints.json

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local source = process.args[1] or "places/main/world/Map.rbxm"
local dest = process.args[2] or ".pondjobs/preview/footprints.json"
-- Third arg "all" keeps night-only (transparent) parts, marked hidden, for the night preview.
local keepHidden = process.args[3] == "all"

local models = roblox.deserializeModel(fs.readFile(source))
local root = models[1]
local rows = {}

local function push(part: any)
	if part.Transparency >= 0.98 and not keepHidden then
		return
	end
	local cf = part.CFrame
	local size = part.Size
	local hx = size.X / 2
	local hy = size.Y / 2
	local hz = size.Z / 2
	local points = {}
	for _, sx in { -hx, hx } do
		for _, sy in { -hy, hy } do
			for _, sz in { -hz, hz } do
				local point = cf:PointToWorldSpace(roblox.Vector3.new(sx, sy, sz))
				table.insert(points, { point.X, point.Z })
			end
		end
	end
	local color = part.Color
	table.insert(rows, {
		name = part.Name,
		y = cf.Position.Y,
		r = math.floor(color.R * 255 + 0.5),
		g = math.floor(color.G * 255 + 0.5),
		b = math.floor(color.B * 255 + 0.5),
		points = points,
		variant = part.MaterialVariant,
		hidden = part.Transparency >= 0.98,
		neon = part.Material == roblox.Enum.Material.Neon,
		path = part:GetFullName(),
		corners3 = nil,
	})
	local c3 = {}
	for _, sx in { -hx, hx } do
		for _, sy in { -hy, hy } do
			for _, sz in { -hz, hz } do
				local point = cf:PointToWorldSpace(roblox.Vector3.new(sx, sy, sz))
				table.insert(c3, { point.X, point.Y, point.Z })
			end
		end
	end
	rows[#rows].corners3 = c3
end

if root ~= nil then
	if root:IsA("BasePart") then
		push(root)
	end
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") then
			push(desc)
		end
	end
end

table.sort(rows, function(a, b)
	return a.y < b.y
end)

local folder = string.match(dest, "^(.*)/[^/]+$")
if folder ~= nil and not fs.isDir(folder) then
	fs.writeDir(folder)
end
fs.writeFile(dest, serde.encode("json", rows))
print(string.format("footprints %d", #rows))
