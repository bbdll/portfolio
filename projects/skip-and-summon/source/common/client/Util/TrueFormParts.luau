--!strict

-- v3 creature meshes ship with the true form visible. Hide those parts on clone
-- and show them only for the reveal or tank turn.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureModels = require(ReplicatedStorage.Shared.Config.CreatureModels)

local TrueFormParts = {}

local PART_CLASS: { [string]: boolean } = {
	CornerWedgePart = true,
	MeshPart = true,
	Part = true,
	SpawnLocation = true,
	TrussPart = true,
	UnionOperation = true,
	WedgePart = true,
}

-- any: a live BasePart, or a fake part table in Lune. Both expose the same fields.
type Record = {
	part: any,
	transparency: number,
	modifier: number,
	canCollide: boolean,
	canQuery: boolean,
}

-- any: keyed by the model, real or the Lune fake. Originals are captured once.
local savedOf: { [any]: { Record } } = setmetatable({}, { __mode = "k" })

local function classOf(node: any): string
	local className = node.ClassName
	if type(className) ~= "string" then
		return ""
	end
	return className
end

local function isPart(node: any): boolean
	local isa = node.IsA
	if type(isa) == "function" then
		return isa(node, "BasePart") == true
	end
	return PART_CLASS[classOf(node)] == true
end

local function descendantsOf(node: any): { any }
	local get = node.GetDescendants
	if type(get) ~= "function" then
		return {}
	end
	local list = get(node)
	if type(list) ~= "table" then
		return {}
	end
	return list
end

local function endsWith(name: string, suffix: string): boolean
	if #name < #suffix then
		return false
	end
	return string.sub(name, -#suffix) == suffix
end

-- True for `_TrueForm`, `_JawL`, `_JawR`, and `_Teeth`, including Glow siblings' neighbours.
function TrueFormParts.matches(name: string): boolean
	if type(name) ~= "string" or name == "" then
		return false
	end
	local marker = CreatureModels.trueFormSuffix()
	if marker ~= "" and string.find(name, marker, 1, true) ~= nil then
		return true
	end
	return endsWith(name, "_JawL") or endsWith(name, "_JawR") or endsWith(name, "_Teeth")
end

-- Morph and the hold show the true form. Squash, return, blink, and done stay cute.
function TrueFormParts.shownForPhase(phase: string): boolean
	return phase == "morph" or phase == "hold"
end

local function collect(root: any): { any }
	local found: { any } = {}
	if isPart(root) and TrueFormParts.matches(root.Name) then
		table.insert(found, root)
	end
	for _, desc in descendantsOf(root) do
		if isPart(desc) and TrueFormParts.matches(desc.Name) then
			table.insert(found, desc)
		end
	end
	return found
end

-- The model includes a published true-form set, so the code jaws stay hidden.
function TrueFormParts.hasSet(root: any): boolean
	return #collect(root) > 0
end

local function numberOf(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	return value
end

local function boolOf(value: any, fallback: boolean): boolean
	if type(value) ~= "boolean" then
		return fallback
	end
	return value
end

local function capture(part: any): Record
	return {
		part = part,
		transparency = numberOf(part.Transparency, 0),
		modifier = numberOf(part.LocalTransparencyModifier, 0),
		canCollide = boolOf(part.CanCollide, true),
		canQuery = boolOf(part.CanQuery, true),
	}
end

local function writable(part: any): boolean
	return part.Parent ~= nil
end

local function writeHide(part: any)
	if not writable(part) then
		return
	end
	part.Transparency = 1
	part.LocalTransparencyModifier = 1
	part.CanCollide = false
	part.CanQuery = false
end

local function writeShow(row: Record)
	local part = row.part
	if not writable(part) then
		return
	end
	part.Transparency = row.transparency
	part.LocalTransparencyModifier = row.modifier
	part.CanCollide = false
	part.CanQuery = false
end

local function conceal(records: { Record })
	for _, row in records do
		writeHide(row.part)
	end
end

-- First clone captures the file transparency, then hides every true-form part.
function TrueFormParts.prepare(root: any): { Record }
	local records = savedOf[root]
	if records == nil then
		records = {}
		for _, part in collect(root) do
			if writable(part) then
				table.insert(records, capture(part))
			end
		end
		savedOf[root] = records
	end
	conceal(records)
	return records
end

-- Back to the cute form. Originals stay saved for the next reveal.
function TrueFormParts.hide(root: any)
	local records = savedOf[root]
	if records == nil then
		TrueFormParts.prepare(root)
		return
	end
	conceal(records)
end

-- Reveal and the tank turn. Collision stays off; the cute body already collides.
function TrueFormParts.show(root: any)
	local records = savedOf[root]
	if records == nil then
		TrueFormParts.prepare(root)
		records = savedOf[root]
	end
	if records == nil then
		return
	end
	for _, row in records do
		writeShow(row)
	end
end

return TrueFormParts
