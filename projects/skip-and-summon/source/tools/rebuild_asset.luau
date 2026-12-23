--!strict
-- Rebuilds a Creator Store file into a fresh Model of whitelisted classes only.
-- `lune run tools/rebuild_asset <in> <out.rbxm>` prints a JSON summary and exits 1 when nothing is kept.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

process.env.SKIP_AND_SUMMON_SCAN_CLI = "1"
local ScanAsset = require("./scan_asset")

-- any: @lune/roblox instances are reflection-backed and are not Studio types.
type Dom = any

type Document = {
	format: string,
	xml: boolean,
	roots: { Dom },
	place: Dom?,
}

export type Summary = {
	kept: { [string]: number },
	dropped: { [string]: number },
	assetIds: { string },
	keptTotal: number,
	droppedTotal: number,
}

local PROPS: { [string]: { string } } = {
	Part = {
		"CFrame",
		"Size",
		"Color",
		"Material",
		"MaterialVariant",
		"Transparency",
		"Reflectance",
		"Anchored",
		"CanCollide",
		"Shape",
	},
	MeshPart = {
		"CFrame",
		"Size",
		"Color",
		"Material",
		"MaterialVariant",
		"Transparency",
		"Reflectance",
		"Anchored",
		"CanCollide",
		"MeshId",
		"TextureID",
	},
	SurfaceAppearance = { "Color", "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" },
	Decal = { "Color3", "Transparency", "Texture", "Face", "NormalMap", "RoughnessMap", "MetalnessMap" },
	Texture = {
		"Color3",
		"Transparency",
		"Texture",
		"Face",
		"StudsPerTileU",
		"StudsPerTileV",
		"NormalMap",
		"RoughnessMap",
		"MetalnessMap",
	},
	Attachment = { "CFrame" },
	SpecialMesh = { "MeshId", "TextureId", "Scale", "Offset", "MeshType" },
	Sound = { "SoundId", "Volume", "Looped" },
	ParticleEmitter = {
		"Texture",
		"Color",
		"Size",
		"Transparency",
		"LightEmission",
		"LightInfluence",
		"Brightness",
		"Orientation",
		"ZOffset",
		"Squash",
		"FlipbookLayout",
		"FlipbookMode",
		"FlipbookFramerate",
		"Lifetime",
		"Rate",
		"Speed",
		"Rotation",
		"RotSpeed",
		"SpreadAngle",
		"Acceleration",
		"Drag",
		"EmissionDirection",
		"Shape",
		"ShapeStyle",
		"Enabled",
		"LockedToPart",
	},
}

local ID_PROPS = {
	"MeshId",
	"TextureID",
	"TextureId",
	"Texture",
	"ColorMap",
	"NormalMap",
	"RoughnessMap",
	"MetalnessMap",
	"SoundId",
}

-- Names that look like calls or statements are replaced. "Tree (3)" is a label, not code.
local CODE_PUNCT = "[{}%[%];=\"'`\\]"
local CODE_MARKERS = {
	"require",
	"getfenv",
	"setfenv",
	"loadstring",
	"httpservice",
	"marketplaceservice",
	"teleportservice",
	"insertservice",
	"assetservice",
	"string.char",
	"game:",
	"workspace:",
	"rbxassetid://",
	"http://",
	"https://",
}

local EMPTY_LIST = "__empty_list__"

local RebuildAsset = {}

local function bump(counts: { [string]: number }, className: string)
	counts[className] = (counts[className] or 0) + 1
end

local function total(counts: { [string]: number }): number
	local sum = 0
	for _, count in counts do
		sum += count
	end
	return sum
end

local function isCodeLikeName(name: string): boolean
	if #name > 240 then
		return true
	end
	if string.find(name, "\n", 1, true) ~= nil or string.find(name, "\r", 1, true) ~= nil then
		return true
	end
	if string.find(name, "\0", 1, true) ~= nil then
		return true
	end
	if string.find(name, "%a[%w_%.]*%(") ~= nil then
		return true
	end
	if string.find(name, CODE_PUNCT) ~= nil then
		return true
	end
	local lower = string.lower(name)
	for _, marker in CODE_MARKERS do
		if string.find(lower, marker, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function addAssetId(raw: string, bucket: { [string]: boolean })
	if raw == "" then
		return
	end
	local found = false
	for id in string.gmatch(raw, "rbxassetid://(%d+)") do
		bucket["rbxassetid://" .. id] = true
		found = true
	end
	for id in string.gmatch(raw, "id=(%d+)") do
		bucket["rbxassetid://" .. id] = true
		found = true
	end
	if not found and string.match(raw, "^%d+$") ~= nil then
		bucket["rbxassetid://" .. raw] = true
		found = true
	end
	if not found and string.sub(raw, 1, 11) == "rbxasset://" then
		bucket[raw] = true
	end
end

local function collectIds(inst: Dom, bucket: { [string]: boolean })
	for _, prop in ID_PROPS do
		local ok, value = pcall(function()
			return inst[prop]
		end)
		if ok and type(value) == "string" then
			addAssetId(value, bucket)
		end
	end
end

local function copyProps(source: Dom, target: Dom, props: { string })
	for _, prop in props do
		local ok, value = pcall(function()
			return source[prop]
		end)
		if ok and value ~= nil then
			pcall(function()
				target[prop] = value
			end)
		end
	end
end

local function rootsOf(doc: Document): { Dom }
	if doc.format == "place" and doc.place ~= nil then
		return { doc.place }
	end
	if doc.roots == nil then
		return {}
	end
	return doc.roots
end

local function containerName(roots: { Dom }): string
	if #roots == 1 and roots[1].ClassName == "Model" then
		local name = roots[1].Name
		if type(name) == "string" and name ~= "" and not isCodeLikeName(name) then
			return name
		end
	end
	return "Rebuilt"
end

local function isInside(model: Dom, inst: Dom?): boolean
	if inst == nil then
		return false
	end
	if inst == model then
		return true
	end
	local ok, inside = pcall(function()
		return inst:IsDescendantOf(model)
	end)
	return ok and inside == true
end

-- Copies whitelisted instances from `doc` into a new Model. Does not modify `doc`.
function RebuildAsset.rebuild(doc: Document): (Dom, Summary)
	local roots = rootsOf(doc)
	local fresh = roblox.Instance.new("Model")
	fresh.Name = containerName(roots)

	local kept: { [string]: number } = {}
	local dropped: { [string]: number } = {}
	local idSet: { [string]: boolean } = {}
	local copyOf: { [Dom]: Dom } = {}
	local welds: { Dom } = {}
	local fallbacks: { [string]: number } = {}

	local function safeName(raw: any, className: string): string
		local name = if type(raw) == "string" then raw else ""
		if name ~= "" and not isCodeLikeName(name) then
			return name
		end
		local n = (fallbacks[className] or 0) + 1
		fallbacks[className] = n
		if n == 1 then
			return className
		end
		return className .. "_" .. tostring(n)
	end

	local function nearestKept(inst: Dom): Dom
		local parent = inst.Parent
		while parent ~= nil do
			local copied = copyOf[parent]
			if copied ~= nil then
				return copied
			end
			parent = parent.Parent
		end
		return fresh
	end

	local function visit(inst: Dom)
		local className = inst.ClassName
		if className == "WeldConstraint" then
			table.insert(welds, inst)
		else
			local props = PROPS[className]
			if props == nil then
				bump(dropped, className)
			else
				local created, copy = pcall(function()
					return roblox.Instance.new(className)
				end)
				if not created or copy == nil then
					bump(dropped, className)
				else
					copyProps(inst, copy, props)
					copy.Name = safeName(inst.Name, className)
					copy.Parent = nearestKept(inst)
					copyOf[inst] = copy
					bump(kept, className)
					collectIds(copy, idSet)
				end
			end
		end
		for _, child in inst:GetChildren() do
			visit(child)
		end
	end

	for _, root in roots do
		visit(root)
	end

	local function copiedPart(source: Dom?): Dom?
		if typeof(source) ~= "Instance" then
			return nil
		end
		local copy = copyOf[source]
		if copy == nil or not copy:IsA("BasePart") or not isInside(fresh, copy) then
			return nil
		end
		return copy
	end

	local function readRef(inst: Dom, prop: string): Dom?
		local ok, value = pcall(function()
			return inst[prop]
		end)
		if not ok then
			return nil
		end
		return value
	end

	for _, weld in welds do
		local part0 = copiedPart(readRef(weld, "Part0"))
		local part1 = copiedPart(readRef(weld, "Part1"))
		if part0 ~= nil and part1 ~= nil then
			local copy = roblox.Instance.new("WeldConstraint")
			copy.Name = safeName(weld.Name, "WeldConstraint")
			copy.Part0 = part0
			copy.Part1 = part1
			copy.Parent = nearestKept(weld)
			bump(kept, "WeldConstraint")
		else
			bump(dropped, "WeldConstraint")
		end
	end

	local assetIds = {}
	for id in idSet do
		table.insert(assetIds, id)
	end
	table.sort(assetIds)

	return fresh,
		{
			kept = kept,
			dropped = dropped,
			assetIds = assetIds,
			keptTotal = total(kept),
			droppedTotal = total(dropped),
		}
end

-- One JSON object: kept, dropped, assetIds, keptTotal, droppedTotal.
function RebuildAsset.encodeSummary(summary: Summary): string
	local payload = {
		kept = summary.kept,
		dropped = summary.dropped,
		assetIds = if #summary.assetIds == 0 then { EMPTY_LIST } else summary.assetIds,
		keptTotal = summary.keptTotal,
		droppedTotal = summary.droppedTotal,
	}
	local encoded = serde.encode("json", payload)
	if #summary.assetIds == 0 then
		local marker = serde.encode("json", EMPTY_LIST)
		encoded = string.gsub(encoded, '"assetIds":%[' .. marker .. "%]", '"assetIds":[]', 1)
	end
	return encoded
end

-- Writes `model` as an rbxm or rbxmx file. The extension picks the format.
function RebuildAsset.save(model: Dom, path: string)
	local parent = string.match(path, "^(.*)[/\\][^/\\]+$")
	if parent ~= nil and parent ~= "" and not fs.isDir(parent) then
		fs.writeDir(parent)
	end
	ScanAsset.savePath({
		format = "model",
		xml = false,
		roots = { model },
		place = nil,
	}, path)
end

local function outputExtension(path: string): string
	local ext = string.match(path, "(%.[^%./\\]+)$")
	if ext == nil then
		return ""
	end
	return string.lower(ext)
end

local function cli(args: { string }): number
	if #args ~= 2 then
		print("usage: lune run tools/rebuild_asset <in> <out.rbxm>")
		return 1
	end
	local outPath = args[2]
	local ext = outputExtension(outPath)
	if ext ~= ".rbxm" and ext ~= ".rbxmx" then
		print("output must be an .rbxm or .rbxmx file")
		return 1
	end
	local ok, loaded = pcall(ScanAsset.loadPath, args[1])
	if not ok then
		print("failed to read " .. args[1] .. ": " .. tostring(loaded))
		return 1
	end
	local model, summary = RebuildAsset.rebuild(loaded :: Document)
	local saved, saveErr = pcall(RebuildAsset.save, model, outPath)
	if not saved then
		print("failed to write " .. outPath .. ": " .. tostring(saveErr))
		return 1
	end
	print(RebuildAsset.encodeSummary(summary))
	if summary.keptTotal == 0 then
		return 1
	end
	return 0
end

if process.env.SKIP_AND_SUMMON_REBUILD_CLI ~= "1" then
	process.exit(cli(process.args))
end

return RebuildAsset
