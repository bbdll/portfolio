--!strict
-- Kedi Kafe sunucu girişi: dünyayı kurar, servisleri başlatır, oyuncu giriş/çıkışını yönetir.
-- Sıra: ışık → harita (gökyüzü adası, kedi ağacı, 8 kafe) → ağ → kafe dünyası → kayıt → oyuncular.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Server = script.Parent
local WorldLook = require(Server:WaitForChild("WorldLook"))
local CatTreeMap = require(Server:WaitForChild("CatTreeMap"))
local Net = require(Server:WaitForChild("Net"))
local CafeWorld = require(Server:WaitForChild("CafeWorld"))
local CafeData = require(Server:WaitForChild("CafeData"))
local MapKit = require(Server:WaitForChild("MapKit"))
local CafeCats = require(Server:WaitForChild("CafeCats"))
local CafeDecor = require(Server:WaitForChild("CafeDecor"))
local GameService = require(Server:WaitForChild("GameService"))
local Store = require(Server:WaitForChild("Store"))
local LeaderboardService = require(Server:WaitForChild("LeaderboardService"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CatKit = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("CatKit"))
local DecorModels = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("DecorModels"))

WorldLook.apply()
MapKit.ensure()
-- Müşteri hayvanları istemcide canlanır: kütüphaneden ReplicatedStorage.MusteriKit'e kopyalanır.
do
	local kit = game:GetService("ServerStorage"):FindFirstChild(MapKit.FOLDER)
	local shared = Instance.new("Folder")
	shared.Name = "MusteriKit"
	if kit then
		for _, m in kit:GetChildren() do
			-- müşteri fincanı (Blender BL_cup) MusteriKit'e "Fincan" adıyla
			local species = if m.Name == "BL_cup" then "Fincan" else string.match(m.Name, "^Musteri_(.+)$")
			if species and m:IsA("Model") then
				local copy = m:Clone()
				copy.Name = species
				for _, d in copy:GetDescendants() do
					if d:IsA("Script") or d:IsA("LocalScript") then
						d:Destroy()
					end
				end
				copy.Parent = shared
			end
		end
	end
	shared.Parent = ReplicatedStorage
	-- S5.4 petleri: HaritaKit "Evcil_<id>" → ReplicatedStorage.EvcilKit "<id>" (PetModels; yoksa renkli yavru kedi)
	local petKit = Instance.new("Folder")
	petKit.Name = "EvcilKit"
	if kit then
		for _, m in kit:GetChildren() do
			local id = string.match(m.Name, "^Evcil_(.+)$")
			-- Scarf Kitten eski yapay zekâ modeli (fazla gerçekçi): kafe kedileriyle aynı iskelet kullanılır
			if id and id ~= "scarf_kitten" and m:IsA("Model") then
				local copy = m:Clone()
				copy.Name = id
				for _, d in copy:GetDescendants() do
					if d:IsA("Script") or d:IsA("LocalScript") then
						d:Destroy()
					end
				end
				copy.Parent = petKit
			end
		end
	end
	petKit.Parent = ReplicatedStorage
	-- Katalog görünümleri: HaritaKit "KS_<görünüm>_<nokta>" → ReplicatedStorage.KediSusKit (AccessoryModels.attachLook)
	local lookKit = Instance.new("Folder")
	lookKit.Name = "KediSusKit"
	if kit then
		for _, m in kit:GetChildren() do
			if m:IsA("Model") and string.sub(m.Name, 1, 3) == "KS_" then
				m:Clone().Parent = lookKit
			end
		end
	end
	lookKit.Parent = ReplicatedStorage
	-- Mythic+ yaratıklar: HaritaKit "CR_<kedi>" → ReplicatedStorage.YaratikKit "<kedi>" (CatPuppet/CatRig)
	local creatureKit = Instance.new("Folder")
	creatureKit.Name = "YaratikKit"
	if kit then
		for _, m in kit:GetChildren() do
			local id = string.match(m.Name, "^CR_(.+)$")
			if id and m:IsA("Model") then
				local copy = m:Clone()
				copy.Name = id
				copy.Parent = creatureKit
			end
		end
	end
	creatureKit.Parent = ReplicatedStorage
	-- Blender aksesuarları: HaritaKit "AK_<stil>" → ReplicatedStorage.AksesuarKit (AccessoryModels)
	local accKit = Instance.new("Folder")
	accKit.Name = "AksesuarKit"
	if kit then
		for _, m in kit:GetChildren() do
			if m:IsA("Model") and string.sub(m.Name, 1, 3) == "AK_" then
				m:Clone().Parent = accKit
			end
		end
	end
	accKit.Parent = ReplicatedStorage
	-- Kediler (kafe, evcil, paneller) Blender parçalı iskelet (CatKit); yapay zekâ ırk modelleri artık
	-- istemciye gönderilmez (kullanıcı 2026-09-27: fazla gerçekçi).
	-- Dekor modelleri → ReplicatedStorage.DekorKit (yerleştirme modunun hayaleti ve küçük resimleri)
	local decor = Instance.new("Folder")
	decor.Name = "DekorKit"
	if kit then
		for _, name in DecorModels.kitNames() do
			local m = kit:FindFirstChild(name)
			if m and m:IsA("Model") then
				local copy = m:Clone()
				for _, d in copy:GetDescendants() do
					if d:IsA("Script") or d:IsA("LocalScript") then
						d:Destroy()
					end
				end
				copy.Parent = decor
			end
		end
	end
	decor.Parent = ReplicatedStorage
end
-- parlak kedi tüyü (CatRig.GLOSS): place'te yoksa kurulur
do
	local MaterialService = game:GetService("MaterialService")
	local CatRig = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("CatRig"))
	if not MaterialService:FindFirstChild(CatRig.GLOSS) then
		pcall(function()
			local mv = Instance.new("MaterialVariant")
			mv.Name = CatRig.GLOSS
			mv.BaseMaterial = Enum.Material.SmoothPlastic
			mv.RoughnessMap = CatRig.GLOSS_ROUGHNESS
			mv.Parent = MaterialService
		end)
	end
end
Workspace.Terrain:Clear()
local map = CatTreeMap.build()

Net.start()
CafeWorld.start(map.cafes)
GameService.start() -- kutu, gelir, AUTO, mağaza, HUD verisi
LeaderboardService.start() -- meydanda haftalık Café Points tabelası
task.spawn(CatKit.preload) -- kedi mesh parçaları (istemci CatAnimator bekler)

-- Kayıt yüklenince: kafedeki kediler ve dekor düzeni istemcilere çoğaltılır, iç mekân dekoru çizilir.
CafeData.onLoaded(function(player, data)
	local index = CafeWorld.cafeOf(player)
	local cafe = index and CafeWorld.cafeModel(index)
	if not index or not cafe then
		return
	end
	GameService.onLoaded(player, data) -- önce giriş eylemi (ilk kafenin dekoru, çevrimdışı kazanç)
	CafeCats.publish(cafe, player.UserId, data)
	local interior = cafe:FindFirstChild("Ic")
	if interior and #data.cafe.layout > 0 then
		CafeDecor.render(interior, CatTreeMap.interiorFrame(index), data.cafe.layout)
	end
end)
CafeData.setStorageBonus(function(player)
	return Store.effects(player).storage
end)
CafeData.start()

local joined: { [Player]: boolean } = {}

local function onJoin(player: Player)
	if joined[player] then
		return
	end
	joined[player] = true
	if not CafeWorld.assign(player) then
		player:Kick("This server is full. Please join another server.")
		return
	end
	CafeWorld.onJoin(player)
	-- Pass'ler kayıttan ÖNCE: onarım Big Storage'ı bilsin, çevrimdışı kazanç 2× Cash'i görsün.
	Store.load(player)
	if player.Parent ~= Players then
		return
	end
	CafeData.load(player)
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end

Players.PlayerRemoving:Connect(function(player)
	joined[player] = nil
	local index = CafeWorld.cafeOf(player)
	local cafe = index and CafeWorld.cafeModel(index)
	if cafe then
		CafeCats.clear(cafe)
	end
	CafeWorld.release(player)
	CafeData.release(player)
end)
