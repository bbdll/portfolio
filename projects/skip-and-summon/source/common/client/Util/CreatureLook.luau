--!strict

-- Uploaded model when ModelLibrary published one. Otherwise the mesh, otherwise chunky blocks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureModels = require(ReplicatedStorage.Shared.Config.CreatureModels)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local Spacing = require(ReplicatedStorage.Shared.Config.ModelSpacing)
local TrueFormParts = require(script.Parent.TrueFormParts)

export type Block = {
	name: string,
	color: string,
	sx: number,
	sy: number,
	sz: number,
	ox: number,
	oy: number,
	oz: number,
	neon: boolean,
	material: string,
}

export type Look = {
	source: string,
	meshId: string,
	file: string,
	scale: number,
	bodyColor: string,
	material: string,
	blocks: { Block },
}

local CreatureLook = {}

local function block(
	name: string,
	color: string,
	sx: number,
	sy: number,
	sz: number,
	ox: number,
	oy: number,
	oz: number,
	neon: boolean
): Block
	return {
		name = name,
		color = color,
		sx = sx,
		sy = sy,
		sz = sz,
		ox = ox,
		oy = oy,
		oz = oz,
		neon = neon,
		material = if neon then "Neon" else "Plastic",
	}
end

-- Second palette: Body, Belly, Fin, and Accent trade places. Eye and Glow stay.
function CreatureLook.second(slots: { [string]: string }): { [string]: string }
	local body = slots.Body or "#6CCB4A"
	local belly = slots.Belly or body
	local fin = slots.Fin or body
	local accent = slots.Accent or fin
	local copy = table.clone(slots)
	copy.Body = fin
	copy.Belly = accent
	copy.Fin = body
	copy.Accent = belly
	return copy
end

-- Golden or Crystal, whichever is listed first. That one drives the body.
function CreatureLook.drive(muts: { number }?): string?
	if muts == nil then
		return nil
	end
	for _, id in muts do
		if id == 2 then
			return "Golden"
		end
		if id == 4 then
			return "Crystal"
		end
	end
	return nil
end

-- Card rim. Golden is the warm metal, Crystal is the pale facet colour. Otherwise the rarity border.
function CreatureLook.rim(muts: { number }?, fallback: string): string
	local which = CreatureLook.drive(muts)
	if which == "Golden" then
		return "#C4A15A"
	end
	if which == "Crystal" then
		return "#D5EEF8"
	end
	-- Tidebell (night mutation 10): teal tide rim.
	if muts ~= nil and table.find(muts, 10) ~= nil then
		return "#2FD6C3"
	end
	return fallback
end

-- any: the Lune ReplicatedStorage stand-in has no FindFirstChild. The live DataModel does.
local function findChild(parent: any, name: string): Instance?
	local finder = parent.FindFirstChild
	if type(finder) ~= "function" then
		return nil
	end
	local result = finder(parent, name)
	if typeof(result) ~= "Instance" then
		return nil
	end
	return result
end

local function published(creatureId: number): Model?
	local spec = CreatureModels.byId[creatureId]
	if spec == nil or spec.modelAssetId < 1 then
		return nil
	end
	local folder = findChild(ReplicatedStorage, "CreatureModels")
	if folder == nil then
		return nil
	end
	local template = findChild(folder, tostring(spec.modelAssetId))
	if template ~= nil and template:IsA("Model") then
		return template
	end
	return nil
end

-- Cloned creature model when the server published one. Nil keeps the mesh or block fallback.
function CreatureLook.clone(creatureId: number): Model?
	local template = published(creatureId)
	if template == nil then
		return nil
	end
	local copy = template:Clone()
	if not copy then
		return nil
	end
	if not copy:IsA("Model") or not copy:FindFirstChildWhichIsA("BasePart", true) then
		copy:Destroy()
		return nil
	end
	TrueFormParts.prepare(copy)
	return copy
end

-- Imported roots can be off-centre or rotated. Measure all parts in the authored axes,
-- including hidden true forms, then retain the original part for effects and labels.
function CreatureLook.fit(model: Model, target: Spacing.Target)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	model.PrimaryPart = nil
	model.WorldPivot = CFrame.identity
	local bounds, size = model:GetBoundingBox()
	model.WorldPivot = bounds * CFrame.new(0, -size.Y / 2, 0)
	model:ScaleTo(model:GetScale() * Spacing.fit(size.X, size.Y, size.Z, target))
	root.PivotOffset = root.CFrame:ToObjectSpace(model:GetPivot())
	model.PrimaryPart = root
	model:PivotTo(CFrame.identity)
end

local function finish(blocks: { Block }, drive: string?): (string, string)
	local bodyColor = "#6CCB4A"
	local material = "Plastic"
	for _, piece in blocks do
		if piece.name == "Body" then
			bodyColor = piece.color
		end
	end
	if drive == "Golden" then
		bodyColor = "#C4A15A"
		material = "Metal"
		for _, piece in blocks do
			if piece.name == "Body" then
				piece.color = bodyColor
				piece.material = "Metal"
				piece.neon = false
			end
		end
	elseif drive == "Crystal" then
		material = "SmoothPlastic"
		for _, piece in blocks do
			if not piece.neon then
				piece.material = "SmoothPlastic"
			end
		end
	end
	return bodyColor, material
end

function CreatureLook.resolve(creatureId: number, huge: boolean, shiny: boolean?, muts: { number }?): Look?
	local spec = CreatureModels.byId[creatureId]
	if spec == nil then
		return nil
	end
	local scale = if huge then CreatureModels.hugeScale else 1
	local slots = if shiny == true then CreatureLook.second(spec.slots) else spec.slots
	local drive = CreatureLook.drive(muts)
	local templateReady = published(creatureId) ~= nil
	local meshId = if spec.meshAssetId ~= 0 then `rbxassetid://{spec.meshAssetId}` else ""
	if spec.meshAssetId ~= 0 and not templateReady then
		local bodyColor = slots.Body or "#6CCB4A"
		local material = "Plastic"
		if drive == "Golden" then
			bodyColor = "#C4A15A"
			material = "Metal"
		elseif drive == "Crystal" then
			material = "SmoothPlastic"
		end
		return {
			source = "mesh",
			meshId = meshId,
			file = spec.file,
			scale = scale,
			bodyColor = bodyColor,
			material = material,
			blocks = {},
		}
	end
	local body = slots.Body or "#6CCB4A"
	local blocks: { Block } = {
		block("Body", body, 2.4, 1.2, 1.3, 0, 0.6, 0, false),
	}
	local belly = slots.Belly
	if belly ~= nil then
		table.insert(blocks, block("Belly", belly, 1.5, 0.4, 0.9, 0, 0.25, 0.15, false))
	end
	local fin = slots.Fin
	if fin ~= nil then
		table.insert(blocks, block("Fin", fin, 0.35, 0.9, 0.55, 0, 1.3, -0.4, false))
	end
	local eye = slots.Eye
	if eye ~= nil then
		table.insert(blocks, block("Eye", eye, 0.28, 0.28, 0.12, 0.4, 0.85, 0.6, false))
	end
	local accent = slots.Accent
	if accent ~= nil then
		table.insert(blocks, block("Accent", accent, 0.35, 0.35, 0.35, -0.5, 1.15, 0.2, false))
	end
	-- v4 meshes dropped the Rarity material. The stud uses the roster colour.
	local rarity = slots.Rarity
	if rarity == nil then
		local def = Creatures.byId[creatureId]
		local tier = if def ~= nil then Rarities.byTier[def.tier] else nil
		rarity = if tier ~= nil then tier.color else nil
	end
	if rarity ~= nil then
		table.insert(blocks, block("Rarity", rarity, 0.22, 0.22, 0.22, 0.7, 1.2, 0, false))
	end
	local glow = slots.Glow
	if glow ~= nil then
		table.insert(blocks, block("Glow", glow, 0.2, 0.2, 0.2, 0, 1.45, 0.3, true))
	end
	local blush = slots.Blush
	if blush ~= nil then
		table.insert(blocks, block("Blush", blush, 0.16, 0.12, 0.08, -0.72, 0.62, 0.62, false))
		table.insert(blocks, block("Blush", blush, 0.16, 0.12, 0.08, 0.72, 0.62, 0.62, false))
	end
	local teal = slots.Teal
	if teal ~= nil then
		table.insert(blocks, block("Teal", teal, 0.2, 0.14, 0.14, -0.72, 1.05, 0.2, false))
	end
	local bodyColor, material = finish(blocks, drive)
	return {
		source = if templateReady then "template" else "blocks",
		meshId = meshId,
		file = spec.file,
		scale = scale,
		bodyColor = bodyColor,
		material = material,
		blocks = blocks,
	}
end

return CreatureLook
