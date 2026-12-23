--!strict
-- Oyuncu kaydı (Kedi Kafe v1): CafeSave şeması + DataStore. Eski oyunun sağlam veri servisinden uyarlandı:
--  * Veri sadece sunucuda; istemci hiçbir şeyi doğrudan değiştiremez.
--  * Yüklenemeyen kaydın üzerine asla yazılmaz (canSave = false).
--  * Oturum kilidi (SessionLock): aynı oyuncu iki sunucuda birden açık olamaz.
--  * Studio'da canlı veriye dokunulmaz (ayrı store); DataStore yoksa kayıtsız mod.
-- Oyun kuralları (GameActions, IncomeTick…) Selam'ın saf modüllerinde; bu servis yalnızca yükler/kaydeder.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CafeSave = require(Shared:WaitForChild("CafeSave"))
local SessionLock = require(Shared:WaitForChild("SessionLock"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Income = require(Shared:WaitForChild("Income"))
local Progression = require(Shared:WaitForChild("Progression"))
local PawTree = require(Shared:WaitForChild("PawTree"))
local Boxes = require(Shared:WaitForChild("Boxes"))
local Decor = require(Shared:WaitForChild("Decor"))

local IS_STUDIO = RunService:IsStudio()
local JOB_ID = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local STORE_NAME = if IS_STUDIO then CafeSave.STORE_NAME .. "_Studio" else CafeSave.STORE_NAME

local AUTOSAVE_INTERVAL = 60
local LOCK_STALE_SECONDS = 180 -- otomatik kaydın 3 katı
local LOCK_RETRIES = 6
local LOCK_RETRY_WAIT = 5
local STORE_RETRIES = 3

local KICK = {
	elsewhere = "Your café was opened on another server. Please rejoin.",
	updated = "The game was updated. Please rejoin in a few minutes.",
	busy = "Your café is still open on another server. Please rejoin shortly.",
	unavailable = "Couldn't load your café (Roblox servers are not responding). Please rejoin.",
	error = "Couldn't load your café. Please rejoin.",
}

-- CafeSave onarım kuralları (katalog ve ilerleme tablolarından).
local knownMutation: { [string]: boolean } = {}
for _, m in Income.MUTATIONS do
	knownMutation[m.id] = true
end
local upgradeMax: { [string]: number } = {}
for _, u in Progression.UPGRADES do
	upgradeMax[u.id] = u.max
end

local RULES: CafeSave.Rules = {
	startingCash = 300, -- kullanıcı 2026-09-30: oyuna 300 coin ile başlanır (ilk kutular yine Onboarding garantileriyle)
	maxCafeSlots = Progression.MAX_CAT_SLOTS,
	storageCapacity = function(progression)
		local effects = PawTree.effects(CafeSave.toMap(progression.nodes)) -- S5.2 Pati Ağacı (bakım kümesi)
		return math.min(Progression.storageSlots(progression.upgrades.storage or 0, effects), CafeSave.STORAGE_HARD_CAP)
	end,
	maxFuse = Income.MAX_FUSE_LEVEL,
	maxStarTreats = Boxes.MAX_STAR_TREATS,
	isKnownCat = CatCatalog.isKnown,
	isKnownMutation = function(id)
		return type(id) == "string" and knownMutation[id] == true
	end,
	upgradeMax = function(id)
		return upgradeMax[id]
	end,
	validateLayout = Decor.validate, -- ızgara dışı/çakışan parçalar depoya (harita v3: 28 × 22 ızgara)
	validateQuestSet = function(set)
		return type(set) == "table" and type(set.kind) == "string" and type(set.quests) == "table"
	end,
}

type Profile = {
	player: Player,
	key: string,
	data: CafeSave.Data,
	canSave: boolean,
	lastPlayClock: number,
	saving: boolean,
	released: boolean,
}

local CafeData = {}
CafeData.RULES = RULES

-- Big Storage gibi pass'lerin ek deposu: onarım kapasitesine eklenir (yoksa fazla kediler her kayıtta
-- "spa"ya taşınırdı). Main, Store'u yükleyip bunu bağlar.
local storageBonus: (Player) -> number = function()
	return 0
end

function CafeData.setStorageBonus(fn: (Player) -> number)
	storageBonus = fn
end

local function rulesFor(player: Player): CafeSave.Rules
	local bonus = math.max(0, storageBonus(player))
	if bonus <= 0 then
		return RULES
	end
	local rules = table.clone(RULES)
	rules.storageCapacity = function(progression)
		return math.min(RULES.storageCapacity(progression) + bonus, CafeSave.STORAGE_HARD_CAP)
	end
	return rules
end

local store: DataStore? = nil
local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local releasing: { [number]: boolean } = {}
local loadedCallbacks: { (Player, CafeSave.Data) -> () } = {}

local function log(message: string)
	print("[KK:Veri] " .. message)
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	local deadline = os.clock() + 10
	while os.clock() < deadline do
		local ok, budget = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(requestType)
		end)
		if not ok or budget >= 1 then
			return
		end
		task.wait(0.5)
	end
end

-- UpdateAsync, geri çekilmeli yeniden denemeyle. transform yield etmemeli, birden çok kez çağrılabilir.
local function updateWithRetry(key: string, transform: (any) -> any): (boolean, string?)
	local activeStore = store
	if activeStore == nil then
		return false, "DataStore yok"
	end
	local lastError = "?"
	for attempt = 1, STORE_RETRIES do
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, err = pcall(function()
			activeStore:UpdateAsync(key, transform)
		end)
		if ok then
			return true, nil
		end
		lastError = tostring(err)
		warn(("[KK:Veri] UpdateAsync hatası (%s, %d/%d): %s"):format(key, attempt, STORE_RETRIES, lastError))
		if attempt < STORE_RETRIES then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

type Outcome = "ok" | "stale" | "busy" | "future" | "unreadable" | "error" | "left"
type LoadResult = { data: CafeSave.Data, fixes: { string }, isNew: boolean }

local function loadRecord(player: Player, key: string): (Outcome, LoadResult?, string?)
	for attempt = 1, LOCK_RETRIES do
		local outcome: Outcome = "error"
		local result: LoadResult? = nil
		local ok, err = updateWithRetry(key, function(stored: any)
			outcome, result = "error", nil
			local record = if type(stored) == "table" then stored else nil
			local raw = if record then record.data else nil
			if CafeSave.isFromFuture(raw) then
				outcome = "future"
				return nil
			end
			if CafeSave.isUnreadable(raw) then
				-- okunamayan kayıt varsayılana sıfırlanıp üstüne yazılmaz: dokunma, oyuncuyu nazikçe çıkar
				outcome = "unreadable"
				return nil
			end
			local now = os.time()
			local state = SessionLock.evaluate(record and record.session, JOB_ID, now, LOCK_STALE_SECONDS)
			if state == "busy" then
				outcome = "busy"
				return nil
			end
			local data, fixes = CafeSave.reconcile(raw, now, rulesFor(player))
			outcome = if state == "stale" then "stale" else "ok"
			result = { data = data, fixes = fixes, isNew = raw == nil }
			return { data = data, session = SessionLock.claim(JOB_ID, now) }
		end)
		if not ok then
			return "error", nil, err
		end
		if outcome ~= "busy" then
			return outcome, result, nil
		end
		log(("%s başka sunucuda açık, bekleniyor (%d/%d)"):format(player.Name, attempt, LOCK_RETRIES))
		if attempt < LOCK_RETRIES then
			task.wait(LOCK_RETRY_WAIT)
		end
		if player.Parent ~= Players then
			return "left", nil, nil
		end
	end
	return "busy", nil, nil
end

-- Oynama süresini GameService sayar (IncomeTick.step, her saniye); burada yalnızca son görülme.
local function accountPlayTime(profile: Profile)
	profile.lastPlayClock = os.clock()
	profile.data.lastSeen = os.time()
end

-- release = true: oyuncu çıkıyor, kilidi bırak.
local function saveProfile(profile: Profile, release: boolean): boolean
	while profile.saving do
		task.wait()
	end
	if profile.released or not profile.canSave or store == nil then
		return false
	end
	profile.saving = true
	accountPlayTime(profile)
	-- Kaydetmeden önce onarım: oturumda ondalık zaman (GetServerTimeNow) tam sayıya iner, bozuk alan yazılmaz.
	-- Hata olursa kayıt bayrağı takılı kalmasın.
	local okSnap, snapshot = pcall(function()
		return (CafeSave.reconcile(CafeSave.copy(profile.data), os.time(), rulesFor(profile.player)))
	end)
	if not okSnap then
		profile.saving = false
		warn(("[KK:Veri] %s anlık görüntü hatası: %s"):format(profile.player.Name, tostring(snapshot)))
		return false
	end
	local lostLock = false
	local ok, err = updateWithRetry(profile.key, function(stored: any)
		lostLock = false
		local session = if type(stored) == "table" then stored.session else nil
		if not SessionLock.isOwnedBy(session, JOB_ID) then
			lostLock = true
			return nil
		end
		return { data = snapshot, session = if release then nil else SessionLock.claim(JOB_ID, os.time()) }
	end)
	profile.saving = false
	if release then
		profile.released = true
	end
	if not ok then
		warn(("[KK:Veri] %s KAYDEDİLEMEDİ: %s"):format(profile.player.Name, tostring(err)))
		return false
	end
	if lostLock then
		profile.canSave = false
		warn(("[KK:Veri] %s kilidi kaybedildi, kayıt durduruldu"):format(profile.player.Name))
		if not release then
			profile.player:Kick(KICK.elsewhere)
		end
		return false
	end
	return true
end

local function loadPlayer(player: Player)
	while releasing[player.UserId] do
		task.wait(0.1)
	end
	local key = "u_" .. player.UserId
	local profile: Profile = {
		player = player,
		key = key,
		data = CafeSave.default(os.time(), RULES),
		canSave = false,
		lastPlayClock = os.clock(),
		saving = false,
		released = false,
	}
	if store ~= nil then
		local outcome, result, err = loadRecord(player, key)
		if outcome == "left" then
			return
		elseif outcome == "ok" or outcome == "stale" then
			local loaded = result :: LoadResult
			profile.data = loaded.data
			profile.canSave = true
			for _, fix in loaded.fixes do
				warn(("[KK:Veri] %s kaydı onarıldı: %s"):format(player.Name, fix))
			end
			if player.Parent ~= Players then
				profiles[player] = profile
				releasing[player.UserId] = true
				saveProfile(profile, true)
				profiles[player] = nil
				releasing[player.UserId] = nil
				return
			end
			log(("%s yüklendi (yeni=%s, kedi=%d)"):format(player.Name, tostring(loaded.isNew), #loaded.data.cats))
		elseif IS_STUDIO and outcome == "error" then
			store = nil
			warn("[KK:Veri] DataStore kullanılamıyor, KAYITSIZ MOD: " .. tostring(err))
		else
			local reason = if outcome == "future"
				then KICK.updated
				elseif outcome == "busy" then KICK.busy
				elseif outcome == "unreadable" then KICK.error
				else KICK.unavailable
			warn(("[KK:Veri] %s yüklenemedi (%s): %s"):format(player.Name, outcome, tostring(err)))
			player:Kick(reason)
			return
		end
	end
	profiles[player] = profile
	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profile.data)
	end
end

-- Yükleme bitince çağrılır (servisler burada oyuncuyu kurar). start()'tan önce kaydedilmeli.
function CafeData.onLoaded(callback: (Player, CafeSave.Data) -> ())
	table.insert(loadedCallbacks, callback)
end

function CafeData.load(player: Player)
	if loading[player] or profiles[player] then
		return
	end
	loading[player] = true
	local ok, err = pcall(loadPlayer, player)
	loading[player] = nil
	if not ok then
		warn(("[KK:Veri] %s yüklenirken hata: %s"):format(player.Name, tostring(err)))
		player:Kick(KICK.error)
	end
end

function CafeData.release(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	releasing[player.UserId] = true
	saveProfile(profile, true)
	profiles[player] = nil
	releasing[player.UserId] = nil
end

-- Sunucudaki tek gerçek kopya (yüklenmemişse nil). Değişiklikler yalnızca saf modüller üzerinden.
function CafeData.get(player: Player): CafeSave.Data?
	local profile = profiles[player]
	return if profile then profile.data else nil
end

-- Hemen kaydeder (ürün makbuzu gibi kaybolmaması gereken değişikliklerden sonra). Yield eder.
function CafeData.save(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and saveProfile(profile, false)
end

function CafeData.isSaving(): boolean
	return store ~= nil
end

function CafeData.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[KK:Veri] DataStore alınamadı, KAYITSIZ MOD: " .. tostring(result))
	end
	log(("başladı (store=%s)"):format(if store then STORE_NAME else "YOK"))

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, profile in profiles do
				task.spawn(saveProfile, profile, false)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, profile in profiles do
			pending += 1
			task.spawn(function()
				saveProfile(profile, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return CafeData
