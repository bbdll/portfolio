--!strict
-- Kafe içi dekor çizimi: Decor yerleşimini (ızgara hücreleri, 2 × 2 stud) iç mekâna basar. Modeller
-- DecorModels'ten (kütüphane modeli ya da parça modeli, ayak izine sığdırılmış; istemcideki yerleştirme
-- hayaletiyle birebir aynı). Kuralları Decor (saf modül) verir; burası yalnızca görsel.
-- Yerel eksen CafeShell ile aynı: x 0..56, z 0..44, kapı z = 0'da. rot 0'da eşyanın önü kapıya bakar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Decor = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Decor"))
local DecorModels = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("DecorModels"))
local MapKit = require(script.Parent:WaitForChild("MapKit"))

local CafeDecor = {}

CafeDecor.COUNTER_KIT = "BL_shell_counter" -- Blender (tools/blender/decor.py shell_counter), gerçek ölçü

local function find(name: string): Instance?
	return MapKit.find(name)
end

-- Yerleşimi çizer; "Dekor" klasörü her seferinde yeniden kurulur. Modeli olmayan eşya atlanır.
-- Her model DecorIndex özniteliği taşır (yerleştirme modunda tıklanınca seçilir).
function CafeDecor.render(parent: Instance, frame: CFrame, layout: { Decor.LayoutItem })
	local old = parent:FindFirstChild("Dekor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Dekor"
	for index, entry in layout do
		local item = Decor.item(entry.item)
		if item and item.w > 0 then
			local m = DecorModels.create(entry.item, item.w, item.d, find)
			if m then
				local at = DecorModels.localFrame(entry.x, entry.z, entry.rot or 0, item.w, item.d)
				m:PivotTo(frame * at * m:GetPivot())
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.CanCollide = not item.flat and not item.hang
						d.CanQuery = true
					end
				end
				m.Name = ("%d_%s"):format(index, entry.item)
				m:SetAttribute("DecorIndex", index)
				m.Parent = folder
			end
		end
	end
	folder.Parent = parent
	return folder
end

-- Sabit tezgâh (Decor.RESERVED: x 0..5, z 17..21 hücre). Kütüphane modeli varsa basit tezgâhın yerine geçer.
function CafeDecor.counter(parent: Instance, frame: CFrame): Model?
	if not MapKit.has(CafeDecor.COUNTER_KIT) then
		return nil
	end
	local world = frame:PointToWorldSpace(Vector3.new(6, 0, 40)) -- Decor tezgâh bölgesi (x 0..12, z 34..44)
	return MapKit.place(parent, CafeDecor.COUNTER_KIT, world, { scale = 1, yaw = 180, collide = true })
end

return CafeDecor
