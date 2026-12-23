--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local AntiCheat = require(script.Parent.Parent.Config.AntiCheat)
local CatchToAquarium = require(script.Parent.Parent.Pipeline.CatchToAquarium)
local EconomyService = require(script.Parent.EconomyService)
local Offline = require(script.Parent.Parent.Offline)
local PolicyGate = require(script.Parent.PolicyGate)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local Referral = require(script.Parent.Parent.Referral)
local ReceiptHandler = require(script.Parent.Parent.ReceiptHandler)
local Settings = require(script.Parent.Parent.Settings)
local TankRate = require(script.Parent.Parent.TankRate)
local BucketHold = require(script.Parent.Parent.Pipeline.BucketHold)
local Snapshot = require(script.Parent.Parent.Util.Snapshot)

-- Wally's server package is `profilestore` (lowercase).
local ProfileStore = require(ServerScriptService.ServerPackages.profilestore)

type PlayerProfile = ProfileSchema.ProfileData
type Decision = ReceiptHandler.Decision
type ProductEntry = ReceiptHandler.ProductEntry
type ReceiptInfo = ReceiptHandler.ReceiptInfo
type ReceiptArchive = ReceiptHandler.ReceiptArchive
type ArchiveRecord = ReceiptHandler.ArchiveRecord

type Disconnectable = {
	Disconnect: (self: Disconnectable) -> (),
}

type EndSignal = {
	Connect: (self: EndSignal, listener: () -> ()) -> Disconnectable,
}

type SaveSignal = {
	Connect: (self: SaveSignal, listener: (saved: PlayerProfile) -> ()) -> Disconnectable,
}

type CriticalSignal = {
	Connect: (self: CriticalSignal, listener: (isCritical: boolean) -> ()) -> Disconnectable,
}

type FriendMessage = { kind: string, invitee: number }
type ProfileSession = {
	MessageHandler: (self: ProfileSession, handler: (FriendMessage, () -> ()) -> ()) -> (),
	Data: PlayerProfile,
	LastSavedData: PlayerProfile,
	IsActive: (self: ProfileSession) -> boolean,
	Save: (self: ProfileSession) -> (),
	EndSession: (self: ProfileSession) -> (),
	AddUserId: (self: ProfileSession, userId: number) -> (),
	Reconcile: (self: ProfileSession) -> (),
	OnSessionEnd: EndSignal,
	OnAfterSave: SaveSignal,
}

type ProfileStoreObject = {
	Mock: ProfileStoreObject,
	MessageAsync: (self: ProfileStoreObject, key: string, message: FriendMessage) -> boolean,
	StartSessionAsync: (self: ProfileStoreObject, key: string, params: { Cancel: () -> boolean }) -> ProfileSession?,
}

type ProfileStoreModule = {
	New: (name: string, template: PlayerProfile) -> ProfileStoreObject,
	OnCriticalToggle: CriticalSignal,
}

local ProfileStoreApi = ProfileStore :: ProfileStoreModule

local LOAD_TIMEOUT = 30
local READY_WAIT = 10
local SAVE_TIMEOUT = AntiCheat.saveProofTimeoutSec

local store = ProfileStoreApi.New("SkipSummon_PlayerData", ProfileSchema.template())
if RunService:IsStudio() then
	-- Studio sessions stay off live keys, including when API access is enabled.
	store = store.Mock
end

local receiptArchive: ReceiptArchive = ReceiptHandler.memoryArchive()
if not RunService:IsStudio() then
	local receiptStore = DataStoreService:GetDataStore("SkipSummon_Receipts")
	receiptArchive = {
		lookup = function(_self: ReceiptArchive, purchaseId: string): (ArchiveRecord?, string)
			local ok, result = pcall(function()
				return receiptStore:GetAsync("Purchase_" .. purchaseId)
			end)
			if not ok or (result ~= nil and type(result) ~= "table") then
				return nil, "unproven"
			end
			if result == nil then
				return nil, "miss"
			end
			return result :: ArchiveRecord, "hit"
		end,
		write = function(_self: ReceiptArchive, purchaseId: string, record: ArchiveRecord): boolean
			local ok, saved = pcall(function()
				return receiptStore:UpdateAsync("Purchase_" .. purchaseId, function(old)
					if type(old) == "table" then
						return old
					end
					return record
				end)
			end)
			return ok and type(saved) == "table"
		end,
		consume = function(_self: ReceiptArchive, purchaseId: string, record: ArchiveRecord): boolean
			local ok, saved = pcall(function()
				return receiptStore:UpdateAsync("Purchase_" .. purchaseId, function(old)
					local incoming = record.serverLuck
					local consumed = if type(incoming) == "table"
						then {
							state = "Consumed",
							activatedAt = incoming.activatedAt,
							endsAt = incoming.endsAt,
						}
						else {
							state = "Consumed",
							activatedAt = 0,
							endsAt = 0,
						}
					if type(old) ~= "table" then
						return {
							userId = record.userId,
							productId = record.productId,
							savedAt = record.savedAt,
							serverLuck = consumed,
						}
					end
					local luck = old.serverLuck
					if type(luck) == "table" then
						luck.state = "Consumed"
						old.serverLuck = luck
					else
						old.serverLuck = consumed
					end
					return old
				end)
			end)
			return ok and type(saved) == "table"
		end,
	}
end

type Lock = {
	held: boolean,
	queue: { BindableEvent },
}

type Flight = {
	decision: Decision?,
	event: BindableEvent,
}

local profiles: { [Player]: ProfileSession } = {}
local ready: { [Player]: boolean } = {}
local locks: { [Player]: Lock } = {}
local flights: { [Player]: { [string]: Flight } } = {}
local readyListeners: { (Player) -> () } = {}
local leaving: { (Player) -> () } = {}
local bucketHolds: { [Player]: BucketHold.Hold } = {}
local closing = false

local coinsPassOf: (Player) -> boolean = function(_player: Player): boolean
	return false
end

local DataService = {}

local function onSessionEnd(player: Player)
	profiles[player] = nil
	ready[player] = nil
	if closing then
		return
	end
	if player.Parent == Players then
		player:Kick("Session ended. Please rejoin.")
	end
end

local function kickDataFailure(player: Player)
	if player.Parent == Players then
		player:Kick("Data failed to load. Please rejoin.")
	end
end

local function onPlayerAdded(player: Player)
	local startedAt = os.clock()
	-- A Cancel callback disables ProfileStore's own load timeout, so the deadline lives here.
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players or os.clock() - startedAt >= LOAD_TIMEOUT
		end,
	})

	if profile == nil then
		kickDataFailure(player)
		return
	end

	profile:AddUserId(player.UserId)

	local incoming = profile.Data :: { [string]: unknown }
	local versionBefore = incoming.Version
	local migrated, reason = ProfileSchema.migrate(incoming)
	if migrated == nil or versionBefore ~= incoming.Version then
		profile:EndSession()
		warn(`Profile migration failed for {player.UserId}: {reason or "mutated"}`)
		kickDataFailure(player)
		return
	end

	ProfileSchema.stampFirstJoin(migrated, os.time())
	profile.Data = migrated
	profile:Reconcile()

	profile.OnSessionEnd:Connect(function()
		onSessionEnd(player)
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	ready[player] = true
	for _, listener in readyListeners do
		task.spawn(listener, player)
	end
end

local function runLeaving(player: Player)
	for _, hook in leaving do
		local ok, err = pcall(hook, player)
		if not ok then
			warn(`leave hook failed for {player.UserId}: {err}`)
		end
	end
end

local function onPlayerRemoving(player: Player)
	runLeaving(player)
	ready[player] = nil
	bucketHolds[player] = nil
	local lock = locks[player]
	if lock == nil or not lock.held then
		locks[player] = nil
	end
	flights[player] = nil
	local profile = profiles[player]
	if profile ~= nil and profile:IsActive() then
		profile:EndSession()
	end
end

local function acquire(player: Player)
	local lock = locks[player]
	if lock == nil then
		lock = { held = false, queue = {} }
		locks[player] = lock
	end
	if not lock.held then
		lock.held = true
		return
	end
	local event = Instance.new("BindableEvent")
	table.insert(lock.queue, event)
	event.Event:Wait()
	event:Destroy()
end

local function release(player: Player)
	local lock = locks[player]
	if lock == nil then
		return
	end
	local nextEvent = table.remove(lock.queue, 1)
	if nextEvent ~= nil then
		nextEvent:Fire()
	else
		lock.held = false
	end
end

-- One mutation at a time per player. A repeated key waits for the in-flight decision and does not grant again.
local function runLocked(player: Player, key: string, work: () -> Decision): Decision
	local per = flights[player]
	if per == nil then
		per = {}
		flights[player] = per
	end
	local existing = per[key]
	if existing ~= nil then
		if existing.decision ~= nil then
			return existing.decision
		end
		existing.event.Event:Wait()
		local decision = existing.decision
		if decision == nil then
			return "NotProcessedYet"
		end
		return decision
	end

	local event = Instance.new("BindableEvent")
	local flight: Flight = { decision = nil, event = event }
	per[key] = flight

	acquire(player)
	local decision: Decision = "NotProcessedYet"
	local ok, result = pcall(work)
	if ok then
		decision = result
	else
		warn(`Player {player.UserId} data op failed: {result}`)
	end
	flight.decision = decision
	release(player)
	event:Fire()
	per[key] = nil
	event:Destroy()
	return decision
end

local function awaitProof(profile: ProfileSession, contains: (data: PlayerProfile) -> boolean): PlayerProfile?
	if profile.LastSavedData ~= profile.Data and contains(profile.LastSavedData) then
		return profile.LastSavedData
	end

	local notified: PlayerProfile? = nil
	local ended = false
	local saveConn = profile.OnAfterSave:Connect(function(saved)
		notified = saved
	end)
	local endConn = profile.OnSessionEnd:Connect(function()
		ended = true
	end)

	local function cleanup()
		saveConn:Disconnect()
		endConn:Disconnect()
	end

	local function accepted(snapshot: PlayerProfile): boolean
		if not contains(snapshot) then
			return false
		end
		if snapshot ~= profile.Data then
			return true
		end
		return profile.LastSavedData == snapshot
	end

	local deadline = os.clock() + SAVE_TIMEOUT
	local requested = false
	local found: PlayerProfile? = nil
	local ok, err = pcall(function()
		while profile:IsActive() and not ended and os.clock() < deadline do
			if profile.LastSavedData ~= profile.Data and contains(profile.LastSavedData) then
				found = profile.LastSavedData
				return
			end
			if notified ~= nil then
				local snapshot = notified
				notified = nil
				if accepted(snapshot) then
					found = snapshot
					return
				end
				requested = false
			end
			if not requested then
				profile:Save()
				requested = true
			end
			task.wait(0.25)
		end
		if notified ~= nil and accepted(notified) then
			found = notified
		elseif profile.LastSavedData ~= profile.Data and contains(profile.LastSavedData) then
			found = profile.LastSavedData
		end
	end)
	cleanup()
	if not ok then
		warn(`Profile save wait failed: {err}`)
		return nil
	end
	return found
end

-- any: the mutation returns whatever the caller computed. Nil means the player was not ready or the op threw.
function DataService.mutate(player: Player, work: (PlayerProfile) -> any): any
	if closing or not DataService.isReady(player) then
		return nil
	end
	acquire(player)
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		release(player)
		return nil
	end
	-- any: Snapshot.apply restores the same profile table when the callback throws.
	EconomyService.pushPlayer(player)
	local ok, result = Snapshot.apply(profile.Data :: any, function(live)
		return work(live :: PlayerProfile)
	end)
	EconomyService.popPlayer()
	release(player)
	if not ok then
		warn(`Player {player.UserId} data op failed: {result}`)
		return nil
	end
	return result
end

function DataService.watchReferrals(player: Player, changed: (Player) -> ())
	local profile = profiles[player]
	if not profile then
		return
	end
	profile:MessageHandler(function(message, processed)
		if message.kind ~= "FriendPack" or type(message.invitee) ~= "number" then
			return
		end
		local granted = DataService.mutate(player, function(data)
			return Referral.receive(data, player.UserId, message.invitee)
		end)
		if granted == nil then
			return
		end
		-- ProfileStore saves the acknowledgement with the local grant and deduplication key.
		processed()
		if granted then
			changed(player)
		end
	end)
	local inviter = player:GetJoinData().ReferredByPlayerId or 0
	if inviter > 0 and inviter ~= player.UserId then
		if
			DataService.mutate(player, function(data)
				return Referral.qualify(data, player.UserId, inviter)
			end)
		then
			changed(player)
		end
	end
	while profiles[player] == profile and profile:IsActive() do
		local social = profile.Data.Social
		if social.Referrer == 0 or social.ReferralSent then
			return
		end
		if
			not social.ReferralDone
			and DataService.mutate(player, function(data)
				return Referral.qualify(data, player.UserId, 0)
			end)
		then
			changed(player)
		end
		if
			social.ReferralDone
			and awaitProof(profile, function(data)
				return data.Social.ReferralDone and data.Social.Referrer == social.Referrer
			end)
		then
			local ok, sent = pcall(function()
				return store:MessageAsync(
					"Player_" .. social.Referrer,
					{ kind = "FriendPack", invitee = player.UserId }
				)
			end)
			if ok and sent then
				DataService.mutate(player, function(data)
					data.Social.ReferralSent = true
				end)
				return
			end
		end
		task.wait(30)
	end
end

-- Locks two profiles in UserId order. Gift delivery writes both sides in one outcome.
function DataService.mutatePair(left: Player, right: Player, work: (PlayerProfile, PlayerProfile) -> any): any
	if left == right or not DataService.isReady(left) or not DataService.isReady(right) then
		return nil
	end
	local first = left
	local second = right
	if left.UserId > right.UserId then
		first = right
		second = left
	end
	return DataService.mutate(first, function(firstData)
		return DataService.mutate(second, function(secondData)
			if first == left then
				return work(firstData, secondData)
			end
			return work(secondData, firstData)
		end)
	end)
end

-- Live profile for server reads. Mutations go through mutate or the typed ops below.
function DataService.view(player: Player): PlayerProfile?
	if not DataService.isReady(player) then
		return nil
	end
	local profile = profiles[player]
	if profile == nil then
		return nil
	end
	return profile.Data
end

-- Runs while the profile is still active, before EndSession.
function DataService.beforeLeave(hook: (Player) -> ())
	table.insert(leaving, hook)
end

-- Live 2× Coins flag for receipt income. AquariumService installs the pass cache.
function DataService.setCoinsPassReader(reader: (Player) -> boolean)
	coinsPassOf = reader
end

-- Fires once the profile is ready, including players who were already ready.
function DataService.onReady(listener: (Player) -> ())
	table.insert(readyListeners, listener)
	for player, isReady in ready do
		if isReady and DataService.isReady(player) then
			task.spawn(listener, player)
		end
	end
end

type CreatureRecord = ProfileSchema.CreatureRecord
type PassFlags = Settings.Entitlements

-- Inserts a creature and updates the index. Returns the new uid.
function DataService.addCreature(player: Player, record: CreatureRecord): number?
	return DataService.mutate(player, function(data)
		return CatchToAquarium.insert(data, record)
	end)
end

-- Removes an unplaced creature. Placed and reserved records stay.
function DataService.removeCreature(player: Player, uid: number): boolean
	local removed = DataService.mutate(player, function(data)
		return CatchToAquarium.remove(data, uid) ~= nil
	end)
	return removed == true
end

function DataService.bucketCapacity(bigBucket: boolean): number
	return CatchToAquarium.capacity(bigBucket)
end

-- Reserves one bucket slot for `tokenId` until `expiresAt`. math.huge stays until that id is released.
function DataService.holdBucket(player: Player, tokenId: number, expiresAt: number)
	local hold = BucketHold.place(tokenId, expiresAt)
	if hold == nil then
		return
	end
	bucketHolds[player] = hold
end

-- Drops the reservation when `tokenId` is nil or still owns it. A newer token's hold stays.
function DataService.releaseBucket(player: Player, tokenId: number?)
	local hold = BucketHold.release(bucketHolds[player], tokenId)
	if hold == nil then
		bucketHolds[player] = nil
		return
	end
	bucketHolds[player] = hold
end

-- 1 while the live token's reservation has not expired.
function DataService.bucketReserved(player: Player, now: number): number
	local count, hold = BucketHold.count(bucketHolds[player], now)
	if hold == nil then
		bucketHolds[player] = nil
		return count
	end
	bucketHolds[player] = hold
	return count
end

function DataService.freeBucketSlots(player: Player, bigBucket: boolean): number?
	return DataService.mutate(player, function(data)
		local held = DataService.bucketReserved(player, workspace:GetServerTimeNow())
		return CatchToAquarium.freeSlots(data, bigBucket, held)
	end)
end

-- One auto-sell when the bucket is full. Returns true when a creature was sold.
function DataService.tryAutoSell(player: Player, bigBucket: boolean): boolean
	local sold = DataService.mutate(player, function(data)
		return CatchToAquarium.tryAutoSell(data, bigBucket) ~= nil
	end)
	return sold == true
end

function DataService.placeCreature(player: Player, uid: number, slot: number, bigBucket: boolean): boolean
	local first = false
	local placed = DataService.mutate(player, function(data)
		local ok, advanced = CatchToAquarium.place(data, uid, slot, bigBucket)
		first = advanced
		return ok
	end)
	if placed == true and first then
		require(script.Parent.Metrics).onboarding(player, 5)
		require(script.Parent.PlayerSync).snapshot(player)
	end
	return placed == true
end

function DataService.unplaceCreature(player: Player, slot: number, bigBucket: boolean): boolean
	local removed = DataService.mutate(player, function(data)
		local held = DataService.bucketReserved(player, workspace:GetServerTimeNow())
		return CatchToAquarium.unplace(data, slot, bigBucket, held)
	end)
	return removed == true
end

function DataService.sellCreatures(player: Player, uids: { number }, includeMythic: boolean): boolean
	local sold = DataService.mutate(player, function(data)
		local ok = CatchToAquarium.sell(data, uids, includeMythic)
		return ok
	end)
	return sold == true
end

function DataService.lockCreature(player: Player, uid: number, locked: boolean): boolean
	local changed = DataService.mutate(player, function(data)
		return CatchToAquarium.lock(data, uid, locked)
	end)
	return changed == true
end

-- Stores a setting the client is allowed to set. Auto Skip and Turbo stay off without the pass.
function DataService.setSetting(player: Player, key: string, value: number, entitlements: PassFlags): number?
	return DataService.mutate(player, function(data)
		local accepted = Settings.accept(key, value, entitlements)
		if accepted == nil then
			return nil
		end
		data.Settings[key] = accepted
		return accepted
	end)
end

function DataService.init() end

function DataService.start()
	ProfileStoreApi.OnCriticalToggle:Connect(function(isCritical: boolean)
		if isCritical then
			warn("ProfileStore entered a critical state; purchases stay pending until saves succeed")
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		for player in profiles do
			runLeaving(player)
		end
		closing = true
		for player, profile in profiles do
			ready[player] = nil
			if profile:IsActive() then
				profile:EndSession()
			end
		end
	end)
end

-- True when gameplay and receipts may mutate this player's profile.
function DataService.isReady(player: Player): boolean
	local profile = profiles[player]
	return ready[player] == true and profile ~= nil and profile:IsActive()
end

-- GDD §3.5. Current aquarium income includes eventIncomeMult. Coin Splash pays
-- minutes of that rate (§10.3). The one-time repeat floor uses the same multiplier (§14.6).
local function eventIncomeMult(): number
	local WorldService = require(script.Parent.WorldService)
	local value = WorldService.incomeMult()
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 1
	end
	return value
end

local function incomePerSec(data: PlayerProfile, player: Player, eventMult: number): number
	return TankRate.perSec(data, coinsPassOf(player), eventMult)
end

-- Grants coins through the audited purse. Lifetime rises with the grant.
function DataService.addCoins(player: Player, amount: number, source: string, sku: string): boolean
	local granted = DataService.mutate(player, function(data)
		return EconomyService.creditCoins(data, amount, source, sku)
	end)
	return granted == true
end

-- Spends coins through the audited purse. A short balance leaves the profile unchanged.
function DataService.spendCoins(player: Player, amount: number, sink: string, sku: string): boolean
	local spent = DataService.mutate(player, function(data)
		return EconomyService.debitCoins(data, amount, sink, sku)
	end)
	return spent == true
end

-- One away interval into Pending. Join goes through AquariumService so the tick cannot close the gap first.
function DataService.creditOffline(player: Player, now: number): number?
	local earned = DataService.mutate(player, function(data)
		return Offline.credit(data, now)
	end)
	if type(earned) ~= "number" then
		return nil
	end
	return earned
end

-- Claim button or the 30s auto-claim. The second call pays 0.
function DataService.claimOffline(player: Player, path: string): number?
	if path ~= "button" and path ~= "auto" then
		return nil
	end
	local claimPath: Offline.ClaimPath = if path == "auto" then "auto" else "button"
	local claimed = DataService.mutate(player, function(data)
		return Offline.claim(data, claimPath)
	end)
	if type(claimed) ~= "number" then
		return nil
	end
	return claimed
end

-- Grants a developer product once the purchase id is in a saved snapshot or the receipt archive.
function DataService.processReceipt(receiptInfo: ReceiptInfo, handlers: { [number]: ProductEntry }): Decision
	local playerId = receiptInfo.PlayerId
	if type(playerId) ~= "number" or playerId ~= playerId or playerId % 1 ~= 0 then
		return "NotProcessedYet"
	end
	local player = Players:GetPlayerByUserId(playerId)
	if player == nil then
		return "NotProcessedYet"
	end

	local deadline = os.clock() + READY_WAIT
	while not DataService.isReady(player) and player.Parent == Players and os.clock() < deadline do
		task.wait(0.2)
	end
	if not DataService.isReady(player) then
		return "NotProcessedYet"
	end

	local purchaseId = receiptInfo.PurchaseId
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return "NotProcessedYet"
	end

	return runLocked(player, "purchase:" .. purchaseId, function()
		if not DataService.isReady(player) then
			return "NotProcessedYet"
		end
		local profile = profiles[player]
		if profile == nil then
			return "NotProcessedYet"
		end
		EconomyService.pushPlayer(player)
		local eventMult = eventIncomeMult()
		local decision = ReceiptHandler.process(profile, {
			PurchaseId = purchaseId,
			ProductId = receiptInfo.ProductId,
			PlayerId = playerId,
		}, {
			products = handlers,
			ready = true,
			archive = receiptArchive,
			policy = function(_productId: number)
				return PolicyGate.lookup(player)
			end,
			incomePerSec = incomePerSec(profile.Data, player, eventMult),
			eventMult = eventMult,
			now = os.time,
			onIssue = function(message: string)
				warn(`ProcessReceipt user {player.UserId}: {message}`)
			end,
			waitForSave = function(_profile, id: string, _committed)
				local current = profiles[player]
				if current == nil then
					return nil
				end
				return awaitProof(current, function(data)
					return ReceiptHandler.hasPurchase(data, id)
				end)
			end,
		})
		EconomyService.popPlayer()
		if decision == "PurchaseGranted" then
			local Metrics = require(script.Parent.Metrics)
			Metrics.funnel(player, "Shop", 4, true)
		end
		return decision
	end)
end

-- Marks the receipt archive Consumed. Does not change the live profile; the caller drops the row in the same save.
function DataService.consumeServerLuck(
	player: Player,
	purchaseId: string,
	row: { state: string, activatedAt: number, endsAt: number }
): boolean
	local consume = receiptArchive.consume
	if consume == nil or purchaseId == "" then
		return false
	end
	return consume(receiptArchive, purchaseId, {
		userId = player.UserId,
		productId = 0,
		savedAt = os.time(),
		serverLuck = {
			state = "Consumed",
			activatedAt = row.activatedAt,
			endsAt = row.endsAt,
		},
	})
end

-- Asks ProfileStore to write. Gift steps call this after each mutation so a restart can resume.
function DataService.checkpoint(player: Player)
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return
	end
	local ok, err = pcall(function()
		profile:Save()
	end)
	if not ok then
		warn(`Player {player.UserId} checkpoint failed: {err}`)
	end
end

return DataService
