--!strict
-- Pet görünümleri (S5.4): Blender modelleri (tools/blender/pets.py → assemble.py canlilar), ServerStorage.HaritaKit
-- "Evcil_<id>" → sunucu ReplicatedStorage.EvcilKit'e "<id>" adıyla kopyalar (Main). Model yoksa pet renginde küçük
-- CatPuppet kedisi (yedek). İkisi de kediler gibi -Z'ye bakar; PivotTo(CFrame.lookAt(...)) ile yönlenir.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared:WaitForChild("Pets"))
local CatPuppet = require(script.Parent:WaitForChild("CatPuppet"))
local CatRig = require(script.Parent:WaitForChild("CatRig"))

local PetModels = {}

PetModels.HEIGHT = 2.4 -- yapay zekâ modelinin boyu (stud); kafe kedisi oturunca ~2
-- Modelin önünün baktığı yön (yerel eksen): Blender modelleri +Z ("Blender" özniteliği), eski yapay zekâ
-- modelleri +X (generate_mesh çıktısı)
PetModels.FRONT = {} :: { [string]: Vector3 }
local DEFAULT_FRONT = Vector3.new(1, 0, 0)
local BLENDER_FRONT = Vector3.new(0, 0, 1)

function PetModels.color(id: string): Color3
	local pet = Pets.get(id)
	local ok, c = pcall(Color3.fromHex, if pet then pet.color else "#FFD6E8")
	return if ok then c else Color3.fromRGB(255, 214, 232)
end

-- Pet modeli: boyu HEIGHT, pivot tabanın ortasında, -Z'ye bakar; sabit, çarpışmasız, gölgesiz.
function PetModels.mesh(id: string, parent: Instance?): Model?
	local kit = ReplicatedStorage:FindFirstChild("EvcilKit")
	local src = kit and kit:FindFirstChild(id)
	if not src or not src:IsA("Model") then
		return nil
	end
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
		end
	end
	local cf, size = m:GetBoundingBox()
	m:ScaleTo(m:GetScale() * PetModels.HEIGHT / math.max(size.Y, 0.05))
	cf, size = m:GetBoundingBox()
	-- pivotun bakışı (LookVector) modelin önü olsun: PivotTo(CFrame.lookAt(p, p + yön)) peti yöne çevirir
	local front = PetModels.FRONT[id] or (if src:GetAttribute("Blender") then BLENDER_FRONT else DEFAULT_FRONT)
	local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
	m.WorldPivot = CFrame.lookAt(base, base + front)
	m:PivotTo(CFrame.new())
	m.Parent = parent
	return m
end

-- Yedek: pet renginde yavru kedi (CatPuppet iskeleti; yürür, oturur)
function PetModels.puppet(id: string, size: number, parent: Instance): CatRig.Rig?
	local c = PetModels.color(id)
	local function rgb(x: Color3): { number }
		return { math.floor(x.R * 255 + 0.5), math.floor(x.G * 255 + 0.5), math.floor(x.B * 255 + 0.5) }
	end
	local fake = {
		id = "pet_" .. id,
		visual = {
			breed = "Tabby",
			fur = rgb(c:Lerp(Color3.new(1, 1, 1), 0.25)),
			accent = rgb(c:Lerp(Color3.new(0, 0, 0), 0.12)),
			chest = rgb(c:Lerp(Color3.new(1, 1, 1), 0.75)),
		},
	}
	return CatPuppet.build(fake, size, nil, parent)
end

return PetModels
