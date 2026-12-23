--!strict

-- Use the same replicated template convention as CreatureLook. Retain all
-- interactions and collision on the original parts, including the glass panes.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local models: { [string]: { file: string, modelAssetId: number } } =
	require(ReplicatedStorage.Shared.Config.WorldModels)

local function mount(instance: Instance)
	if not instance:IsA("Model") or not instance:IsDescendantOf(workspace) or instance:FindFirstChild("Published") then
		return
	end
	local key = instance:GetAttribute("WorldModel")
	if type(key) ~= "string" then
		return
	end
	local spec = models[key]
	if not spec or spec.modelAssetId <= 0 then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("WorldModels")
	local template = folder and folder:FindFirstChild(tostring(spec.modelAssetId))
	if not template or not template:IsA("Model") or not template:FindFirstChildWhichIsA("MeshPart", true) then
		return
	end
	local copy = template:Clone()
	if not copy then
		return
	end
	copy.Name = "Published"
	for _, child in copy:GetDescendants() do
		if child:IsA("LuaSourceContainer") or child:IsA("Tool") then
			copy:Destroy()
			return
		elseif child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CanQuery = false
			child.CanTouch = false
			if child.Name:find("_glass") then
				child.Material = Enum.Material.Glass
				child.Transparency = 0.59
				child.Color = Color3.fromHex("B1F2F7")
			elseif child.Name:find("_gleam") then
				child.Material = Enum.Material.Neon
			end
		end
	end
	local frame, target = instance:GetBoundingBox()
	local size = copy:GetExtentsSize()
	if size.X <= 0 or size.Y <= 0 or target.X <= 0 or target.Y <= 0 then
		copy:Destroy()
		return
	end
	local sign = instance:GetAttribute("Inscription") ~= nil
	local ratio = if sign then math.min(target.X / size.X, target.Y / size.Y) else target.Y / size.Y
	if key == "border_trim" or key == "plaza_tile" then
		ratio = target.X / size.X
	end
	copy:ScaleTo(copy:GetScale() * ratio)
	local box = copy:GetBoundingBox()
	local rotation = instance:GetAttribute("Facing") or CFrame.identity
	if instance:GetAttribute("Front") == -1 then
		rotation *= CFrame.Angles(0, math.pi, 0)
	end
	copy:PivotTo(CFrame.new(frame.Position) * rotation * box:ToObjectSpace(copy:GetPivot()))
	for _, child in instance:GetDescendants() do
		if child:IsA("BasePart") and not child:FindFirstChildOfClass("SurfaceGui") then
			local owner = child:FindFirstAncestorOfClass("Model")
			while owner and owner ~= instance and not owner:GetAttribute("WorldModel") and owner.Name ~= "Published" do
				owner = owner:FindFirstAncestorOfClass("Model")
			end
			if owner == instance then
				child.LocalTransparencyModifier = 1
			end
		end
	end
	copy.Parent = instance
end

return function()
	for _, spec in models do
		if spec.modelAssetId > 0 then
			CollectionService:GetInstanceAddedSignal("WorldModel"):Connect(mount)
			ReplicatedStorage.DescendantAdded:Connect(function(node)
				if node:IsA("MeshPart") and node:FindFirstAncestor("WorldModels") then
					local template = node:FindFirstAncestorOfClass("Model")
					while template and template.Parent and template.Parent:IsA("Model") do
						template = template.Parent
					end
					if template then
						local id = tonumber(template.Name)
						for _, instance in CollectionService:GetTagged("WorldModel") do
							local entry = models[instance:GetAttribute("WorldModel")]
							if entry and entry.modelAssetId == id then
								task.defer(mount, instance)
							end
						end
					end
				end
			end)
			for _, instance in CollectionService:GetTagged("WorldModel") do
				mount(instance)
			end
			break
		end
	end
end
