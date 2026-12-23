--!strict
-- Kafe kedilerini ve dekor düzenini istemcilere çoğaltır (CatAnimator okur). Kafe modeli altında:
--   Kediler/<uid> (Configuration; öznitelikler: catId, size, mutation, slot)
--   Kafe öznitelikleri: Tohum (CatBehavior seed), Duzen (dekor yerleşimi, JSON)
-- Veri değiştiren yok: yalnızca kayıttaki gerçeği yansıtır. Kurallar Selam'ın saf modüllerinde.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CafeSave = require(Shared:WaitForChild("CafeSave"))
local CatBehavior = require(Shared:WaitForChild("CatBehavior"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Decor = require(Shared:WaitForChild("Decor"))

local CafeCats = {}

CafeCats.DEMO_COUNT = 8 -- yalnızca Studio: kedisi olmayan oyuncuya gösterim kedileri (kayda yazılmaz)

type CatEntry = { uid: string, catId: string, size: number, mutation: string, slot: number?, acc: string?, vitrin: boolean? }

local function demoCats(): { CatEntry }
	local list: { CatEntry } = {}
	local seenBreed: { [string]: boolean } = {}
	for _, cat in CatCatalog.CATS do
		local breed = cat.visual and cat.visual.breed
		if breed and not seenBreed[breed] and cat.tier ~= "Unique" then
			seenBreed[breed] = true
			table.insert(list, {
				uid = "demo" .. #list + 1,
				catId = cat.id,
				size = 1 + (#list % 3) * 0.15,
				mutation = "none",
				slot = #list + 1,
			})
			if #list >= CafeCats.DEMO_COUNT then
				break
			end
		end
	end
	return list
end

local function desired(userId: number, data: CafeSave.Data?): ({ CatEntry }, boolean)
	local cats: { CatEntry } = {}
	if data then
		local worn = (data :: any).accessories and (data :: any).accessories.worn or {}
		local showcase = (data :: any).social and (data :: any).social.showcase or {}
		for _, c in CafeSave.cafeCats(data) do
			-- S5.3 aksesuarlar: "yuva=kimlik" listesi (sıralı; istemci CatRig.attach ile giydirir)
			local parts = {}
			for slot, id in worn[c.uid] or {} do
				table.insert(parts, slot .. "=" .. id)
			end
			table.sort(parts)
			local acc = table.concat(parts, ",")
			table.insert(cats, {
				uid = c.uid,
				catId = c.catId,
				size = c.size,
				mutation = c.mutation,
				slot = c.slot,
				acc = acc,
				vitrin = table.find(showcase, c.uid) ~= nil, -- S5.5: ziyaretçiye öne çıkan kedi
			})
		end
	end
	if #cats == 0 and RunService:IsStudio() then
		return demoCats(), true
	end
	return cats, false
end

local function write(cfg: Instance, c: CatEntry)
	cfg:SetAttribute("catId", c.catId)
	cfg:SetAttribute("size", c.size)
	cfg:SetAttribute("mutation", c.mutation)
	cfg:SetAttribute("slot", c.slot or 0)
	cfg:SetAttribute("acc", c.acc or "")
	cfg:SetAttribute("vitrin", if c.vitrin then true else nil)
end

-- Kafe modeline yazar. Klasör varsa yalnızca farkı uygular (yeni kedi eklenir, giden silinir,
-- değişen öznitelik güncellenir); istemci her kutuda bütün kedileri yeniden kurmasın.
function CafeCats.publish(cafe: Model, userId: number, data: CafeSave.Data?)
	local cats, demo = desired(userId, data)
	local folder = cafe:FindFirstChild("Kediler")
	if folder and folder:GetAttribute("Demo") ~= (if demo then true else nil) then
		folder:Destroy()
		folder = nil
	end
	local isNew = folder == nil
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Kediler"
		if demo then
			folder:SetAttribute("Demo", true)
		end
	end
	local target = folder :: Instance
	local keep: { [string]: boolean } = {}
	for _, c in cats do
		keep[c.uid] = true
		local cfg = target:FindFirstChild(c.uid)
		if cfg then
			if
				cfg:GetAttribute("catId") ~= c.catId
				or cfg:GetAttribute("size") ~= c.size
				or cfg:GetAttribute("mutation") ~= c.mutation
				or (cfg:GetAttribute("acc") or "") ~= (c.acc or "")
			then
				cfg:Destroy() -- görünüm değişti (birleştirme, mutasyon): istemci yeniden kursun
				cfg = nil
			else
				cfg:SetAttribute("slot", c.slot or 0)
				cfg:SetAttribute("vitrin", if c.vitrin then true else nil)
			end
		end
		if not cfg then
			local made = Instance.new("Configuration")
			made.Name = c.uid
			write(made, c)
			made.Parent = target
		end
	end
	for _, child in target:GetChildren() do
		if not keep[child.Name] then
			child:Destroy()
		end
	end
	local layout = if data and data.cafe then data.cafe.layout else Decor.DEFAULT_LAYOUT
	local encoded = HttpService:JSONEncode(layout)
	if cafe:GetAttribute("Duzen") ~= encoded then
		cafe:SetAttribute("Duzen", encoded)
	end
	cafe:SetAttribute("Tohum", CatBehavior.seedFromUserId(userId))
	if isNew then
		target.Parent = cafe
	end
end

-- Sahibi gidince kedileri kaldırır.
function CafeCats.clear(cafe: Model)
	local folder = cafe:FindFirstChild("Kediler")
	if folder then
		folder:Destroy()
	end
	cafe:SetAttribute("Duzen", nil)
	cafe:SetAttribute("Tohum", nil)
	cafe:SetAttribute("Musteri", nil)
	cafe:SetAttribute("Servis", nil)
end

return CafeCats
