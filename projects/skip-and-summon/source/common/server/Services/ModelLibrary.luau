--!strict

-- Loads creator-owned models once the asset id is wired.
-- Id 0 does not call InsertService. A class outside the whitelist drops the whole asset,
-- so a script never reaches ReplicatedStorage or the hub.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CreatureModels = require(ReplicatedStorage.Shared.Config.CreatureModels)

local WorldModels = require(ReplicatedStorage.Shared.Config.WorldModels)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)

local ALLOWED: { [string]: boolean } = {
	Attachment = true,
	Decal = true,
	MeshPart = true,
	Model = true,
	Part = true,
	SurfaceAppearance = true,
	Texture = true,
	WeldConstraint = true,
}

local PART_CLASS: { [string]: boolean } = {
	MeshPart = true,
	Part = true,
}

local ModelLibrary = {}

-- any: a Roblox Instance, or the table double a fake InsertService returns.
local function classOf(node: any): string
	if typeof(node) ~= "Instance" and type(node) ~= "table" then
		return ""
	end
	local className = node.ClassName
	if type(className) ~= "string" then
		return ""
	end
	return className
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

local function destroyNode(node: any)
	local destroy = node.Destroy
	if type(destroy) == "function" then
		destroy(node)
	end
end

-- True when `node` and every descendant is a class this library will parent.
function ModelLibrary.accepted(node: any): boolean
	if ALLOWED[classOf(node)] ~= true then
		return false
	end
	for _, desc in descendantsOf(node) do
		if ALLOWED[classOf(desc)] ~= true then
			return false
		end
	end
	return true
end

local function anchorNode(node: any)
	if PART_CLASS[classOf(node)] == true then
		node.Anchored = true
	end
	for _, desc in descendantsOf(node) do
		if PART_CLASS[classOf(desc)] == true then
			desc.Anchored = true
		end
	end
end

-- Anchors a whitelisted asset. Destroys it and returns nil when a class is off the list.
function ModelLibrary.adopt(node: any): any?
	if not ModelLibrary.accepted(node) then
		destroyNode(node)
		return nil
	end
	anchorNode(node)
	return node
end

local function templates(name: string): Folder
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = ReplicatedStorage
	return folder
end

local function placeLandmark(model: Model)
	local map = Workspace:FindFirstChild("Map")
	local hub = if map ~= nil then map:FindFirstChild("Hub") else nil
	local landmark = if hub ~= nil then hub:FindFirstChild("HubLandmark") else nil
	if landmark == nil or not landmark:IsA("Model") then
		warn("ModelLibrary: HubLandmark is not in Workspace.Map.Hub")
		model:Destroy()
		return
	end
	local bounds = landmark:FindFirstChild("Bounds")
	local cf = landmark:GetPivot()
	if bounds ~= nil and bounds:IsA("BasePart") then
		cf = bounds.CFrame
	end
	model:PivotTo(cf)
	model.Name = "Landmark"
	model.Parent = landmark
end

local function loadRaw(assetId: number): any?
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok then
		return nil
	end
	return loaded
end

local function publish(assetId: number): any?
	if assetId < 1 then
		return nil
	end
	local loaded = loadRaw(assetId)
	if loaded == nil then
		return nil
	end
	return ModelLibrary.adopt(loaded)
end

local function takeModel(assetId: number): Model?
	local adopted = publish(assetId)
	if typeof(adopted) == "Instance" and adopted:IsA("Model") then
		return adopted
	end
	if typeof(adopted) == "Instance" then
		adopted:Destroy()
	end
	return nil
end

local function publishTemplate(folderName: string, name: string, assetId: number)
	local model = takeModel(assetId)
	if model == nil then
		return
	end
	local folder = templates(folderName)
	if folder:FindFirstChild(name) ~= nil then
		model:Destroy()
		return
	end
	model.Name = name
	model.Parent = folder
end

function ModelLibrary.init() end

-- Load every non-zero model id. Zero ids do not call InsertService.
function ModelLibrary.load()
	for _, spec in CreatureModels.byId do
		publishTemplate("CreatureModels", tostring(spec.modelAssetId), spec.modelAssetId)
	end
	for _, def in Pets.list do
		publishTemplate("PetModels", def.key, def.modelAssetId)
	end
	for _, spec in WorldModels do
		publishTemplate("WorldModels", tostring(spec.modelAssetId), spec.modelAssetId)
	end
	local hubId = CreatureModels.hubLandmarkAssetId
	if hubId >= 1 then
		local model = takeModel(hubId)
		if model ~= nil then
			placeLandmark(model)
		end
	end
end

function ModelLibrary.start()
	-- InsertService can yield for seconds per asset. Gameplay starts with local fallbacks.
	task.spawn(ModelLibrary.load)
end

return ModelLibrary
