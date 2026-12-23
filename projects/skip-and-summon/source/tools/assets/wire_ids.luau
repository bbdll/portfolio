--!strict

-- Rewrites literal asset ids from assets/uploaded_assets.json.
-- `lune run tools/assets/wire_ids`
-- Icon ids come from art/icons/{key}_32.png. 512 px badge and plaque files fill largeIds.
-- A creature or hub model is wired only when its registry note is not superseded.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local IconDraw = require("../../common/shared/Config/IconDraw")
local CreatureModels = require("../../common/shared/Config/CreatureModels")

local HUB_FILE = "art/models/hub/hub_landmark.fbx"

local ICONS_FILE = "common/shared/Config/Icons.luau"
local MODELS_FILE = "common/shared/Config/CreatureModels.luau"

local WireIds = {}

local function positiveInt(value: unknown): number
	local id = value
	if type(value) == "string" then
		id = tonumber(value)
	end
	if type(id) ~= "number" then
		return 0
	end
	if id ~= id or id < 1 or id >= 9e15 or id % 1 ~= 0 then
		return 0
	end
	return id
end

-- True when the registry note marks the upload as superseded.
function WireIds.superseded(note: unknown): boolean
	if type(note) ~= "string" then
		return false
	end
	local trimmed = string.match(note, "^%s*(.-)%s*$")
	if trimmed == nil or trimmed == "" then
		return false
	end
	local word = string.match(trimmed, "^(%a+)")
	return word ~= nil and string.lower(word) == "superseded"
end

-- any: one JSON object. Fields are checked before use.
local function record(entry: unknown): any?
	if type(entry) ~= "table" then
		return nil
	end
	return entry
end

-- Image asset id, or 0 when the entry is missing, unapproved, or not an image.
function WireIds.imageAssetId(entry: unknown): number
	local row = record(entry)
	if row == nil then
		return 0
	end
	if row.type ~= "Image" then
		return 0
	end
	if row.moderation ~= nil and row.moderation ~= "Approved" then
		return 0
	end
	return positiveInt(row.assetId)
end

-- Model asset id. Superseded notes, and anything that is not an approved model, stay 0.
function WireIds.modelAssetId(entry: unknown): number
	local row = record(entry)
	if row == nil then
		return 0
	end
	if WireIds.superseded(row.note) then
		return 0
	end
	if row.type ~= "Model" then
		return 0
	end
	if row.moderation ~= nil and row.moderation ~= "Approved" then
		return 0
	end
	return positiveInt(row.assetId)
end

local function fieldName(key: string): string
	if string.match(key, "^[%a_][%w_]*$") ~= nil then
		return key
	end
	return string.format("%q", key)
end

local function replaceBlock(source: string, name: string, body: string): string
	local open = "-- wire:" .. name .. ":start\n"
	local close = "-- wire:" .. name .. ":end\n"
	local startAt = string.find(source, open, 1, true)
	if startAt == nil then
		error("missing marker " .. open)
	end
	local endAt = string.find(source, close, startAt + #open, true)
	if endAt == nil then
		error("missing marker " .. close)
	end
	return string.sub(source, 1, startAt - 1) .. open .. body .. close .. string.sub(source, endAt + #close)
end

local function renderIconTable(localName: string, map: { [string]: number }, keys: { string }): string
	local lines = { "local " .. localName .. ": { [string]: number } = {" }
	for _, key in keys do
		table.insert(lines, string.format("\t%s = %d,", fieldName(key), map[key] or 0))
	end
	table.insert(lines, "}")
	return table.concat(lines, "\n") .. "\n"
end

local function renderModelTable(map: { [number]: number }, order: { number }): string
	local lines = { "local modelAssetIds: { [number]: number } = {" }
	for _, id in order do
		table.insert(lines, string.format("\t[%d] = %d,", id, map[id] or 0))
	end
	table.insert(lines, "}")
	return table.concat(lines, "\n") .. "\n"
end

local function readRegistry(path: string): { [string]: unknown }
	local decoded = serde.decode("json", fs.readFile(path))
	if type(decoded) ~= "table" then
		error("registry is not an object")
	end
	return decoded
end

-- Writes Icons.luau and CreatureModels.luau. Returns icon, large, model, and hub counts.
function WireIds.apply(root: string): (number, number, number, number)
	local registry = readRegistry(root .. "/assets/uploaded_assets.json")

	local iconKeys: { string } = {}
	local iconIds: { [string]: number } = {}
	local iconCount = 0
	for _, entry in IconDraw.entries() do
		table.insert(iconKeys, entry.key)
		local id = WireIds.imageAssetId(registry[`art/icons/{entry.key}_32.png`])
		iconIds[entry.key] = id
		if id > 0 then
			iconCount += 1
		end
	end
	table.sort(iconKeys)
	if #iconKeys == 0 then
		error("IconDraw has no keys")
	end

	local largeKeys: { string } = {}
	local largeIds: { [string]: number } = {}
	for _, key in iconKeys do
		local id = WireIds.imageAssetId(registry[`art/icons/{key}_512.png`])
		if id > 0 then
			largeIds[key] = id
			table.insert(largeKeys, key)
		end
	end

	local order: { number } = {}
	local modelIds: { [number]: number } = {}
	local modelCount = 0
	for id, spec in CreatureModels.byId do
		if type(id) == "number" then
			table.insert(order, id)
			local wired = WireIds.modelAssetId(registry[spec.file])
			modelIds[id] = wired
			if wired > 0 then
				modelCount += 1
			end
		end
	end
	table.sort(order)
	if #order == 0 then
		error("CreatureModels.byId is empty")
	end

	local hubId = WireIds.modelAssetId(registry[HUB_FILE])

	local iconsPath = root .. "/" .. ICONS_FILE
	local icons = fs.readFile(iconsPath)
	icons = replaceBlock(icons, "iconIds", renderIconTable("ids", iconIds, iconKeys))
	icons = replaceBlock(icons, "largeIds", renderIconTable("largeIds", largeIds, largeKeys))
	fs.writeFile(iconsPath, icons)

	local modelsPath = root .. "/" .. MODELS_FILE
	local models = fs.readFile(modelsPath)
	models = replaceBlock(models, "modelAssetIds", renderModelTable(modelIds, order))
	models = replaceBlock(models, "hubLandmarkAssetId", string.format("local HUB_LANDMARK_ASSET_ID = %d\n", hubId))
	fs.writeFile(modelsPath, models)

	return iconCount, #largeKeys, modelCount, if hubId > 0 then 1 else 0
end

if process.env.SKIP_AND_SUMMON_WIRE_CLI ~= "1" then
	local icons, large, models, hub = WireIds.apply(process.cwd)
	print(string.format("icons %d  large %d  models %d  hub %d", icons, large, models, hub))
	process.exit(0)
end

return WireIds
