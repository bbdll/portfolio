--!strict

-- Published model template, otherwise the uploaded mesh, otherwise chunky blocks.

local Spacing = require(game:GetService("ReplicatedStorage").Shared.Config.ModelSpacing)
local CreatureLook = require(script.Parent.Parent.Util.CreatureLook)
local UIKit = require(script.Parent.UIKit)

local CreatureStage = {}

local function materialOf(name: string): Enum.Material
	if name == "Neon" then
		return Enum.Material.Neon
	end
	if name == "Metal" then
		return Enum.Material.Metal
	end
	if name == "SmoothPlastic" then
		return Enum.Material.SmoothPlastic
	end
	return Enum.Material.Plastic
end

local function part(name: string): Part
	local block = Instance.new("Part")
	block.Name = name
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = false
	block.TopSurface = Enum.SurfaceType.Smooth
	block.BottomSurface = Enum.SurfaceType.Smooth
	return block
end

local function paintPart(piece: BasePart, color: string, material: string)
	piece.Color = UIKit.hex(color)
	piece.Material = materialOf(material)
	if material == "Plastic" then
		piece.MaterialVariant = "Stud_Studs"
	else
		piece.MaterialVariant = ""
	end
end

local function assemble(creatureId: number, huge: boolean, shiny: boolean?, muts: { number }?): Model?
	local look = CreatureLook.resolve(creatureId, huge, shiny, muts)
	if look == nil then
		return nil
	end
	if look.source == "template" then
		local copy = CreatureLook.clone(creatureId)
		if copy ~= nil then
			copy.Name = `Creature{creatureId}`
			return copy
		end
	end
	local model = Instance.new("Model")
	model.Name = `Creature{creatureId}`
	if look.source == "mesh" or (look.source == "template" and look.meshId ~= "") then
		local mesh = Instance.new("MeshPart")
		mesh.Name = "Body"
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.CastShadow = false
		mesh.Size = Vector3.new(2.4, 1.2, 1.3) * look.scale
		mesh.MeshId = look.meshId
		paintPart(mesh, look.bodyColor, look.material)
		mesh.Parent = model
		model.PrimaryPart = mesh
		return model
	end
	local root: BasePart? = nil
	for _, block in look.blocks do
		local piece = part(block.name)
		piece.Size = Vector3.new(block.sx, block.sy, block.sz) * look.scale
		paintPart(piece, block.color, block.material)
		piece.CFrame = CFrame.new(block.ox * look.scale, block.oy * look.scale, block.oz * look.scale)
		piece.Parent = model
		if root == nil then
			root = piece
		end
	end
	model.PrimaryPart = root
	return model
end

function CreatureStage.build(creatureId: number, huge: boolean, shiny: boolean?, muts: { number }?): Model?
	local model = assemble(creatureId, huge, shiny, muts)
	if model then
		CreatureLook.fit(model, if huge then Spacing.huge else Spacing.normal)
	end
	return model
end

-- Recolour a pooled model. Eye and Glow keep the look's own slots.
function CreatureStage.paint(model: Model, creatureId: number, huge: boolean, shiny: boolean, muts: { number })
	local look = CreatureLook.resolve(creatureId, huge, shiny, muts)
	if look == nil then
		return
	end
	local byName: { [string]: CreatureLook.Block } = {}
	for _, block in look.blocks do
		byName[block.name] = block
	end
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			local spec = byName[child.Name]
			if spec ~= nil then
				paintPart(child, spec.color, spec.material)
			elseif child.Name == "Body" and look.source == "mesh" then
				paintPart(child, look.bodyColor, look.material)
			end
		end
	end
end

function CreatureStage.fillViewport(
	viewport: ViewportFrame,
	creatureId: number,
	huge: boolean,
	shiny: boolean?,
	muts: { number }?
)
	viewport:ClearAllChildren()
	local model = CreatureStage.build(creatureId, huge, shiny, muts)
	if model == nil then
		return
	end
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	model.Parent = world
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.new(Vector3.new(0, 2.4, 7), Vector3.new(0, 0.8, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

return CreatureStage
