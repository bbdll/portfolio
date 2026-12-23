--!strict
-- İstemciden gelen tüm istekler buradan geçer: RemoteEvent'ler ve ProximityPrompt tetiklemeleri.
-- Her istek: 1) oran sınırı  2) argüman doğrulaması  3) işleyici. Sıra önemli: bozuk istek de hak tüketir.
-- İstemci asla "şu kadar para ver" ya da "şu fiyata al" demez; sadece niyet bildirir, kararı sunucu verir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RateLimiter"))

local Net = {}

local WARN_INTERVAL = 10

local folder = Instance.new("Folder")
folder.Name = "Uzak"
folder.Parent = ReplicatedStorage

local limiters: { RateLimiter.RateLimiter } = {}
local lastWarn: { [number]: number } = {}

-- Aynı oyuncu için en fazla 10 saniyede bir uyarı; kötü niyetli istemci log'u dolduramasın.
local function warnPlayer(player: Player, message: string)
	local now = os.clock()
	local last = lastWarn[player.UserId]
	if last and now - last < WARN_INTERVAL then
		return
	end
	lastWarn[player.UserId] = now
	warn(("[UK:Ag] %s: %s"):format(player.Name, message))
end

local function newRemote(name: string): RemoteEvent
	assert(folder:FindFirstChild(name) == nil, "aynı isimde iki uzak olay: " .. name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

-- Oyuncu başına oran sınırı. Dönen fonksiyon izin varsa true verir; yoksa (seyrek) uyarı loglar.
-- ProximityPrompt işleyicileri de bunu kullanır: istismar araçları prompt'ları da hızlı tetikleyebilir.
function Net.limiter(name: string, burst: number, perSecond: number): (Player) -> boolean
	local limiter = RateLimiter.new(burst, perSecond)
	table.insert(limiters, limiter)
	return function(player: Player): boolean
		if limiter:allow(player.UserId, os.clock()) then
			return true
		end
		warnPlayer(player, name .. " oran sınırına takıldı")
		return false
	end
end

export type HandlerOptions = {
	burst: number, -- art arda en fazla kaç istek
	perSecond: number, -- saniyede kaç yeni hak
	validate: (...any) -> boolean, -- argümanlar geçerli mi (türler, aralıklar)
}

function Net.handle(name: string, options: HandlerOptions, handler: (Player, ...any) -> ())
	local remote = newRemote(name)
	local allow = Net.limiter(name, options.burst, options.perSecond)
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if not allow(player) then
			return
		end
		local ok, valid = pcall(options.validate, ...)
		if not ok or valid ~= true then
			warnPlayer(player, name .. " geçersiz argüman")
			return
		end
		handler(player, ...)
	end)
end

-- Sadece sunucudan istemciye giden olay. İstemci bunu tetiklerse yok sayılır.
function Net.clientEvent(name: string): RemoteEvent
	local remote = newRemote(name)
	remote.OnServerEvent:Connect(function(player: Player)
		warnPlayer(player, name .. " istemciden tetiklendi (yok sayıldı)")
	end)
	return remote
end

local notifyRemote = Net.clientEvent("Bildirim")

-- Oyuncunun ekranında kısa bir bildirim gösterir.
function Net.notify(player: Player, text: string)
	notifyRemote:FireClient(player, text)
end

-- Oyuncunun karakteri verilen noktaya yeterince yakın mı? (Prompt menzilini sunucuda da doğrular.)
function Net.isNear(player: Player, position: Vector3, maxDistance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - position).Magnitude <= maxDistance
end

-- Doğrulayıcı yardımcıları
Net.noArgs = function(...: any): boolean
	return select("#", ...) == 0
end

function Net.start()
	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:forget(player.UserId)
		end
		lastWarn[player.UserId] = nil
	end)
end

return Net
