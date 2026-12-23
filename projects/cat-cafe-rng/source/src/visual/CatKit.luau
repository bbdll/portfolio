--!strict
-- Kedi parça şablonları: CatMeshData'daki yüklenmiş mesh kimliklerinden MeshPart üretir.
-- Sunucu açılışta CatKit.preload() ile ReplicatedStorage.CatKit klasörünü doldurur (istemcilere
-- çoğalır); istemci CatKit.get(ad) ile oradan klonlar. Studio önizlemesinde de aynı yol çalışır.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CatMeshData = require(script.Parent.CatMeshData)

local CatKit = {}

local FOLDER_NAME = "CatKit"

local function create(name: string): MeshPart
	local info = CatMeshData.meshes[name]
	assert(info and info.id ~= "", "mesh kimliği yok: " .. name)
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(info.id), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Automatic,
	})
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- Tüm parçaları paralel yükle (sunucu). Zaten varsa dokunmaz.
function CatKit.preload(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if folder == nil then
		local newFolder = Instance.new("Folder")
		newFolder.Name = FOLDER_NAME
		folder = newFolder
	end
	assert(folder)
	local pending = 0
	local failures = {}
	for name, info in CatMeshData.meshes do
		local existing = folder:FindFirstChild(name)
		if existing and existing:IsA("MeshPart") and existing.MeshId ~= info.id then
			existing:Destroy() -- kütüphane yenilendi (tools/blender/cats.py): eski parça atılır
			existing = nil
		end
		if existing == nil then
			pending += 1
			task.spawn(function()
				local ok, result = pcall(create, name)
				if ok then
					result.Parent = folder
				else
					table.insert(failures, name .. ": " .. tostring(result))
				end
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
	folder.Parent = ReplicatedStorage
	if #failures > 0 then
		warn("[CatKit] yüklenemeyen parçalar: " .. table.concat(failures, "; "))
	end
	return folder
end

-- Şablon MeshPart (klonlanmak için). İstemcide sunucunun klasörünü bekler.
function CatKit.get(name: string): MeshPart
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder == nil and RunService:IsClient() then
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	end
	if folder then
		local part = folder:FindFirstChild(name)
			or (if RunService:IsClient() then folder:WaitForChild(name, 10) else nil)
		if part and part:IsA("MeshPart") then
			return part
		end
	end
	return create(name)
end

return CatKit
