--!strict
-- Mağaza: gamepass sahipliği, satın alma istemi ve geliştirici ürünü makbuzları (MarketplaceService).
-- Etkiler Selam'ın Passes modülünde; burada yalnızca Roblox kimlik eşlemesi ve güvenli teslim.
--  * Pass sahipliği sunucuda sorulur, istemcinin "aldım" demesine bakılmaz.
--  * ProcessReceipt: önce teslim ve oyuncu kaydı, sonra PurchaseGranted; hazır değilse NotProcessedYet.
--    Aynı makbuz iki kez teslim edilmesin diye satın alma geçmişi ayrı DataStore'da.
--  * Kimliği 0 olan ürün henüz Roblox'ta oluşturulmadı: canlıda "yakında", Studio'da test teslimi
--    (pass: yalnızca bellekte; ürün: Studio kaydına yazılır, canlı veriye dokunmaz).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Passes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Passes"))

local Store = {}

-- Creator Hub → Monetization'da oluşturulunca kimlikler buraya yazılır (0 = henüz yok).
Store.PASS_IDS = { -- Creator Hub, Cat Café RNG (universe 10767973530), 2026-09-29
	starter_paws = 2002880260,
	lucky_paws = 1999017562,
	fast_paws = 2001932440,
	big_storage = 2002970261,
	vip = 1998273566,
	cafe_themes = 1997841533,
	double_cash = 2002682441,
} :: { [string]: number }
Store.PRODUCT_IDS = {
	treat_snack = 0,
	treat_potion = 0,
	customer_call = 0,
} :: { [string]: number }
Store.GROUP_ID = 0 -- grup ödülü (Group Kitty + 3 Fancy): grup kurulunca

local IS_STUDIO = RunService:IsStudio()

local owned: { [Player]: { [string]: boolean } } = {}
local changedCallbacks: { (Player) -> () } = {}
local receiptHandler: ((Player, string, string) -> boolean)? = nil
local history: DataStore? = nil

local PASS_BY_ROBLOX: { [number]: string } = {}
for id, robloxId in Store.PASS_IDS do
	if robloxId > 0 then
		PASS_BY_ROBLOX[robloxId] = id
	end
end
local PRODUCT_BY_ROBLOX: { [number]: string } = {}
for id, robloxId in Store.PRODUCT_IDS do
	if robloxId > 0 then
		PRODUCT_BY_ROBLOX[robloxId] = id
	end
end

local function changed(player: Player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

-- Sahip olunan pass'ler ({ [id] = true }). Yüklenmemişse boş.
function Store.owned(player: Player): { [string]: boolean }
	return owned[player] or {}
end

function Store.effects(player: Player): Passes.Effects
	return Passes.effects(owned[player])
end

-- Pass sahipliği değişince (satın alma, giriş sorgusu) çağrılır.
function Store.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

-- Ürün teslimi: GameService verir (useProduct eylemi). true = teslim edildi (ya da bu makbuz zaten
-- oyuncunun kaydında). Üçüncü argüman makbuz kimliği: tekrar çağrılabilir olmalı.
function Store.setReceiptHandler(handler: (Player, string, string) -> boolean)
	receiptHandler = handler
end

-- Tek pass sorgusu: web hatasında geri çekilmeli yeniden dener. nil = hep hata verdi.
local function ownsPass(player: Player, robloxId: number, attempts: number): boolean?
	for attempt = 1, attempts do
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, robloxId)
		if ok then
			return has == true
		end
		if attempt < attempts and player.Parent then
			task.wait(attempt * 2)
		end
	end
	return nil
end

-- Girişte sahiplik sorgusu (yield eder). Pass'ler paralel sorgulanır (yükleme en kötü ~12 sn gecikir);
-- hep hata veren pass arka planda dakikada bir yeniden denenir: ödeme yapmış oyuncu oturum boyu pass'siz kalmasın.
function Store.load(player: Player)
	local set: { [string]: boolean } = owned[player] or {}
	owned[player] = set
	local pending, failed = 0, {} :: { [string]: number }
	for id, robloxId in Store.PASS_IDS do
		if robloxId > 0 then
			pending += 1
			task.spawn(function()
				local has = ownsPass(player, robloxId, 4)
				if has then
					set[id] = true
				elseif has == nil then
					failed[id] = robloxId
				end
				pending -= 1
			end)
		end
	end
	while pending > 0 and player.Parent do
		task.wait(0.1)
	end
	changed(player)
	if next(failed) then
		task.spawn(function()
			while next(failed) and player.Parent and owned[player] == set do
				task.wait(60)
				for id, robloxId in failed do
					local has = ownsPass(player, robloxId, 1)
					if has ~= nil then
						failed[id] = nil
						if has then
							set[id] = true
							changed(player)
						end
					end
				end
			end
		end)
	end
end

function Store.release(player: Player)
	owned[player] = nil
end

-- İstemcinin satın alma isteği (Net doğrular; burada kural kontrolü). reason: Passes.canBuy nedeni ya da "soon".
function Store.prompt(player: Player, id: string, data: { firstJoin: number }, now: number): (boolean, string?)
	local ok, reason = Passes.canBuy(id, data, now, owned[player])
	if not ok then
		return false, reason
	end
	local item = Passes.item(id) :: Passes.Item
	local robloxId = if item.kind == "pass" then Store.PASS_IDS[id] else Store.PRODUCT_IDS[id]
	if robloxId and robloxId > 0 then
		if item.kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, robloxId)
		else
			MarketplaceService:PromptProductPurchase(player, robloxId)
		end
		return true, nil
	end
	if not IS_STUDIO then
		return false, "soon"
	end
	-- Studio testi: Roblox'ta henüz yok; bellekte teslim (kayda yazılmaz)
	if item.kind == "pass" then
		local set = owned[player] or {}
		owned[player] = set
		set[id] = true
		warn(("[KK:Magaza] Studio test pass'i verildi: %s → %s"):format(player.Name, id))
		changed(player)
	elseif receiptHandler then
		receiptHandler(player, id, ("studio_%s"):format(HttpService:GenerateGUID(false)))
		warn(("[KK:Magaza] Studio test ürünü teslim edildi: %s → %s"):format(player.Name, id))
	end
	return true, "studio"
end

-- Makbuz: aynı makbuz iki kez teslim edilmez.
--  1. Geçmişte (makbuz deposu) varsa: teslim edilmiş.
--  2. Teslim (GameService): makbuz kimliği oyuncunun kaydında varsa yeniden verilmez; verilince kayda eklenir.
--     Böylece teslim ve iz aynı oyuncu kaydında: kayıt yazılamayıp oyuncu çıksa bile çıkış kaydı ikisini birden
--     yazar, başka sunucudaki yeniden deneme ürünü tekrar vermez (yayın denetimi 2026-09-28).
--  3. Oyuncu kaydı hemen yazılır; başarılıysa geçmişe yazılır ve PurchaseGranted. Aksi hâlde NotProcessedYet.
local saveHook: ((Player) -> boolean)? = nil

function Store.setSaveHook(hook: (Player) -> boolean)
	saveHook = hook
end

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local id = PRODUCT_BY_ROBLOX[info.ProductId]
	local store = history
	if not player or not id or not receiptHandler or not store or not saveHook then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = ("%d_%s"):format(info.PlayerId, tostring(info.PurchaseId))
	local okGet, recorded = pcall(store.GetAsync, store, key)
	if not okGet then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if recorded then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if not (receiptHandler :: (Player, string, string) -> boolean)(player, id, key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not (saveHook :: (Player) -> boolean)(player) then
		warn(("[KK:Magaza] makbuz %s: kayıt yazılamadı, yeniden denenecek"):format(key))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local okSet = pcall(store.SetAsync, store, key, { product = id, at = os.time() })
	if not okSet then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- teslim ve kayıt tamam; yeniden denemede kayıttan görülür
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Store.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(if IS_STUDIO then "KediKafesi_Makbuz_Studio" else "KediKafesi_Makbuz")
	end)
	history = if ok then result else nil
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, robloxId: number, purchased: boolean)
			local id = PASS_BY_ROBLOX[robloxId]
			if purchased and id then
				local set = owned[player] or {}
				owned[player] = set
				set[id] = true
				changed(player)
			end
		end
	)
	Players.PlayerRemoving:Connect(Store.release)
end

return Store
