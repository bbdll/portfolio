--!strict
-- Kafe dünyası: oyunculara kafe dağıtımı (8 kişilik sunucu, kişi başı bir kafe), kapı ışınlamaları
-- (Adopt Me gibi: dış kulübe ↔ büyük iç mekân) ve ışınlanma paneli (Cloud Lounge, kendi kafesi, meydan).
-- İstemci sadece niyet bildirir ("Isinla", hedef adı); hedefi ve konumu sunucu hesaplar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlotAllocator = require(Shared:WaitForChild("PlotAllocator"))

local Server = script.Parent
local Net = require(Server:WaitForChild("Net"))
local CatTreeMap = require(Server:WaitForChild("CatTreeMap"))
local CafeShell = require(Server:WaitForChild("CafeShell"))
local CafeExterior = require(Server:WaitForChild("CafeExterior"))

local CafeWorld = {}

CafeWorld.DESTINATIONS = { "top", "cafe", "plaza" }
local DOOR_COOLDOWN = 1.5 -- kapı tetikleyicisi aynı oyuncuyu art arda ışınlamasın
local FADE_SECONDS = 0.3 -- istemci ekranı kararttıktan sonra ışınla

local allocator = PlotAllocator.new(CatTreeMap.CAFE_COUNT)
local cafes: { Model } = {}
local lastDoor: { [Player]: number } = {}
local transitionRemote: RemoteEvent? = nil
local tierCallbacks: { (number) -> () } = {}

local function setSign(cafe: Model, text: string)
	for _, name in { "Dis", "Ic" } do
		local shell = cafe:FindFirstChild(name)
		-- tabela: eski parça tabela ("Tabela") ya da Blender tabelasının levhası ("BL_shell_sign" → "signPlate")
		local blSign = shell and shell:FindFirstChild("BL_shell_sign")
		local board = shell and (shell:FindFirstChild("Tabela") or (blSign and blSign:FindFirstChild("signPlate")))
		local gui = board and board:FindFirstChildWhichIsA("LayerCollector")
		local label = gui and gui:FindFirstChild("Yazi")
		if label and label:IsA("TextLabel") then
			label.Text = text
		end
		if gui and gui:IsA("BillboardGui") then
			gui.Enabled = text ~= "" -- boş kafede tabela gizli; sahibi gelince adı görünür
		end
	end
end

local function cafeTitle(player: Player): string
	return player.DisplayName .. "'s Café"
end

-- Hedef konumlar ------------------------------------------------------------------------------------

function CafeWorld.interiorSpawn(index: number): CFrame
	local f = CatTreeMap.interiorFrame(index)
	local pos = f:PointToWorldSpace(Vector3.new(CafeShell.W / 2, 3, 9))
	return CFrame.lookAt(pos, pos + f.LookVector * -1) -- iç mekânda +z odanın içi
end

function CafeWorld.porchSpawn(index: number): CFrame
	local f = CatTreeMap.cafeFrame(index)
	local pos = f:PointToWorldSpace(Vector3.new(CatTreeMap.COTTAGE_W / 2, 3, -9))
	local toward = f:PointToWorldSpace(Vector3.new(CatTreeMap.COTTAGE_W / 2, 3, -40))
	return CFrame.lookAt(pos, toward)
end

function CafeWorld.topSpawn(): CFrame
	local a = math.rad(CatTreeMap.rampEnd() + 20)
	local pos = Vector3.new(math.cos(a) * 72, CatTreeMap.TERRACE_Y + 3, math.sin(a) * 72)
	return CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
end

function CafeWorld.plazaSpawn(): CFrame
	return CatTreeMap.spawnCFrame() + Vector3.new(0, 3, 0)
end

-- Işınlama ----------------------------------------------------------------------------------------

function CafeWorld.teleport(player: Player, target: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then
		return
	end
	if transitionRemote then
		transitionRemote:FireClient(player)
	end
	task.delay(FADE_SECONDS, function()
		pcall(function()
			player:RequestStreamAroundAsync(target.Position)
		end)
		if player.Character == character and character.Parent then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.SeatPart then
				humanoid.Sit = false
			end
			character:PivotTo(target)
		end
	end)
end

function CafeWorld.cafeOf(player: Player): number?
	return allocator:plotOf(player.UserId)
end

function CafeWorld.ownerOf(index: number): Player?
	local userId = allocator:ownerOf(index)
	return if userId then Players:GetPlayerByUserId(userId) else nil
end

function CafeWorld.cafeModel(index: number): Model?
	return cafes[index]
end

-- Kapılar: dokunan oyuncuyu karşı tarafa ışınlar (her kafeye ziyaret serbest; çalma/kilit yok).
local visitHandlers: { (Player, number) -> () } = {}
-- Başkasının kafesine giriş (S5.5 kafe ziyareti hediyesi): (ziyaretçi, kafe sırası).
function CafeWorld.onVisit(callback: (Player, number) -> ())
	table.insert(visitHandlers, callback)
end

local function bindDoor(trigger: BasePart, getTarget: () -> CFrame, visitIndex: number?)
	trigger.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		if lastDoor[player] and now - lastDoor[player] < DOOR_COOLDOWN then
			return
		end
		lastDoor[player] = now
		CafeWorld.teleport(player, getTarget())
		if visitIndex then
			local owner = allocator:ownerOf(visitIndex)
			if owner and owner ~= player.UserId then
				for _, cb in visitHandlers do
					task.spawn(cb, player, visitIndex)
				end
			end
		end
	end)
end

-- Kulübeyi sahibinin kafe basamağına göre yeniden kurar (giriş ve basamak atlayınca). Kapı yeniden bağlanır,
-- tabela sahibinin adını gösterir. tier nil ise temel kulübe (sahibi çıktı).
function CafeWorld.setTier(index: number, tier: number?)
	local cafe = cafes[index]
	if not cafe then
		return
	end
	local want = tier or 1
	if cafe:GetAttribute("DisTier") == want then
		return
	end
	cafe:SetAttribute("DisTier", want)
	local _, enter = CafeExterior.build(cafe, CatTreeMap.cafeFrame(index), want, nil)
	enter:SetAttribute("CafeIndex", index)
	bindDoor(enter, function()
		return CafeWorld.interiorSpawn(index)
	end, index)
	-- iç mekân: basamak teması (zemin, duvar kâğıdı, ışık); çıkış kapısı yeniden bağlanır
	local _, exit = CafeShell.build(cafe, CatTreeMap.interiorFrame(index), want, nil)
	exit:SetAttribute("CafeIndex", index)
	bindDoor(exit, function()
		return CafeWorld.porchSpawn(index)
	end)
	local owner = CafeWorld.ownerOf(index)
	setSign(cafe, if owner then cafeTitle(owner) else "")
	for _, cb in tierCallbacks do
		task.spawn(cb, index)
	end
end

-- Kulübe/iç mekân yeniden kurulunca (dekor yeniden çizilsin diye) çağrılır.
function CafeWorld.onRebuilt(callback: (number) -> ())
	table.insert(tierCallbacks, callback)
end

-- Giriş/çıkış ------------------------------------------------------------------------------------

-- Oyuncuya kafe verir. Yer yoksa false (6 kişilik sunucuda olmamalı).
function CafeWorld.assign(player: Player): boolean
	local index = allocator:claim(player.UserId)
	if not index then
		return false
	end
	local cafe = cafes[index]
	cafe:SetAttribute("OwnerUserId", player.UserId)
	player:SetAttribute("CafeIndex", index)
	setSign(cafe, cafeTitle(player))
	return true
end

function CafeWorld.release(player: Player)
	local index = allocator:release(player.UserId)
	lastDoor[player] = nil
	if index then
		local cafe = cafes[index]
		cafe:SetAttribute("OwnerUserId", nil)
		setSign(cafe, "")
		task.defer(CafeWorld.setTier, index, nil)
	end
end

-- Karakter doğunca kendi kafesinin içinde başlar (Adopt Me: evinde doğarsın).
local function onCharacter(player: Player, character: Model)
	local index = CafeWorld.cafeOf(player)
	if not index then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.1)
	pcall(function()
		player:RequestStreamAroundAsync(CafeWorld.interiorSpawn(index).Position)
	end)
	character:PivotTo(CafeWorld.interiorSpawn(index))
end

function CafeWorld.onJoin(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

function CafeWorld.start(cafeModels: { Model })
	cafes = cafeModels
	for index, cafe in cafes do
		setSign(cafe, "")
		local enter = cafe:FindFirstChild("Dis") and (cafe.Dis :: Instance):FindFirstChild("KapiTetik")
		local exit = cafe:FindFirstChild("Ic") and (cafe.Ic :: Instance):FindFirstChild("CikisTetik")
		if enter and enter:IsA("BasePart") then
			bindDoor(enter, function()
				return CafeWorld.interiorSpawn(index)
			end, index)
		end
		if exit and exit:IsA("BasePart") then
			bindDoor(exit, function()
				return CafeWorld.porchSpawn(index)
			end)
		end
	end

	transitionRemote = Net.clientEvent("Gecis")
	Net.handle("Isinla", {
		burst = 3,
		perSecond = 0.5,
		validate = function(...: any): boolean
			local destination = ...
			return select("#", ...) == 1 and table.find(CafeWorld.DESTINATIONS, destination) ~= nil
		end,
	}, function(player: Player, destination: string)
		if destination == "top" then
			CafeWorld.teleport(player, CafeWorld.topSpawn())
		elseif destination == "plaza" then
			CafeWorld.teleport(player, CafeWorld.plazaSpawn())
		elseif destination == "cafe" then
			local index = CafeWorld.cafeOf(player)
			if index then
				CafeWorld.teleport(player, CafeWorld.interiorSpawn(index))
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastDoor[player] = nil
	end)
end

return CafeWorld
