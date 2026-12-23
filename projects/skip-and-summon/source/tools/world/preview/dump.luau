--!strict
-- Full part dump for the Blender preview renderer (tools/world/preview/render.py).
-- lune run tools/world/preview/dump [places/main/world/Map.rbxm] [.pondjobs/preview/parts.json]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local source = process.args[1] or "places/main/world/Map.rbxm"
local dest = process.args[2] or ".pondjobs/preview/parts.json"
local lightingSource = process.args[3] or "places/main/world/Lighting.rbxm"

local function rgb(c: any): { number }
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function attrs(inst: any): { [string]: any }
	local out = {}
	for key, value in inst:GetAttributes() do
		local t = typeof(value)
		if t == "Color3" then
			out[key] = rgb(value)
		elseif t == "number" or t == "string" or t == "boolean" then
			out[key] = value
		end
	end
	return out
end

local parts = {}
local lights = {}
local models = roblox.deserializeModel(fs.readFile(source))
for _, root in models do
	local list = root:GetDescendants()
	table.insert(list, 1, root)
	for _, desc in list do
		if desc:IsA("BasePart") then
			local cf = desc.CFrame
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
			local shape = "Block"
			if desc.ClassName == "Part" then
				shape = desc.Shape.Name
			elseif desc:IsA("WedgePart") then
				shape = "Wedge"
			elseif desc:IsA("CornerWedgePart") then
				shape = "CornerWedge"
			end
			table.insert(parts, {
				path = desc:GetFullName(),
				name = desc.Name,
				class = desc.ClassName,
				shape = shape,
				size = { desc.Size.X, desc.Size.Y, desc.Size.Z },
				cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 },
				color = rgb(desc.Color),
				material = desc.Material.Name,
				variant = desc.MaterialVariant,
				transparency = desc.Transparency,
				attrs = attrs(desc),
				tags = desc:GetTags(),
			})
		elseif desc:IsA("Light") then
			local parent = desc.Parent
			if parent ~= nil and parent:IsA("BasePart") then
				local p = parent.Position
				table.insert(lights, {
					path = desc:GetFullName(),
					class = desc.ClassName,
					pos = { p.X, p.Y, p.Z },
					color = rgb(desc.Color),
					brightness = desc.Brightness,
					range = if desc:IsA("PointLight")
							or desc:IsA("SpotLight")
							or desc:IsA("SurfaceLight")
						then (desc :: any).Range
						else 0,
					enabled = desc.Enabled,
				})
			end
		end
	end
end

local Night = require("../../../common/shared/Config/Night")
local nightLook = {}
for key, value in Night.look do
	nightLook[key] = value
end
local look = { NightLook = nightLook }
if fs.isFile(lightingSource) then
	for _, root in roblox.deserializeModel(fs.readFile(lightingSource)) do
		for _, desc in root:GetDescendants() do
			if desc:IsA("Configuration") then
				look[desc:GetFullName()] = attrs(desc)
			end
		end
	end
end

local folder = string.match(dest, "^(.*)/[^/]+$")
if folder ~= nil and not fs.isDir(folder) then
	fs.writeDir(folder)
end
fs.writeFile(dest, serde.encode("json", { parts = parts, lights = lights, presets = look }, false))
print(string.format(
	"parts %d  lights %d  presets %d",
	#parts,
	#lights,
	(function()
		local n = 0
		for _ in look do
			n += 1
		end
		return n
	end)()
))
