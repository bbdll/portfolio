--!strict

-- Placement, upgrades, the 1 Hz income tick, and offline claim (GDD §4, §14.7).
-- Join credits the logout snapshot once. The Claim button and the 30s auto-claim
-- are the two paths; both move Pending into Coins, and the second pays 0.
-- A pass bought while away is not written until the next leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)
local FirstIncome = require(script.Parent.Parent.FirstIncome)
local Offline = require(script.Parent.Parent.Offline)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local TankRate = require(script.Parent.Parent.TankRate)
local Assist = require(script.Parent.Parent.Pipeline.Assist)
local UpgradeRules = require(script.Parent.Parent.UpgradeRules)

type Profile = ProfileSchema.ProfileData

type Flags = {
	extraSlots: boolean,
	doubleOffline: boolean,
	doubleCoins: boolean,
	bigBucket: boolean,
}

local joined: { [Player]: boolean } = {}
local lastUnix: { [Player]: number } = {}
local remainder: { [Player]: number } = {}
local lastSync: { [Player]: number } = {}
local claimGen: { [Player]: number } = {}

local placedListeners: { (Player, number) -> () } = {}

local AquariumService = {}

-- Fires after a creature is in a tank slot. Gore uses this for the dock beat and the yawn.
function AquariumService.onPlaced(listener: (Player, number) -> ())
	table.insert(placedListeners, listener)
end

local function flags(player: Player, data: Profile): Flags
	if SkipService.hasEntitlements(player) then
		local passes = SkipService.passes(player)
		return {
			extraSlots = passes.extraSlots,
			doubleOffline = passes.doubleOffline,
			doubleCoins = passes.doubleCoins,
			bigBucket = passes.bigBucket,
		}
	end
	return {
		extraSlots = false,
		doubleOffline = data.Offline.DoubleOffline == true,
		doubleCoins = data.Offline.CoinsPass == true,
		bigBucket = false,
	}
end

local function ack(player: Player, action: string, code: number)
	Net.Notice.Fire(player, { code = code })
	Net.InventoryAck.Fire(player, { action = action, code = code })
end

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

local function armAutoClaim(player: Player)
	local gen = (claimGen[player] or 0) + 1
	claimGen[player] = gen
	task.delay(Aquarium.autoClaimSec, function()
		if claimGen[player] ~= gen or not DataService.isReady(player) then
			return
		end
		AquariumService.claimOffline(player, "auto")
	end)
end

-- Credits the away window once per join. A second call at the same watermark adds 0.
function AquariumService.computeOffline(player: Player): number?
	local amount = DataService.mutate(player, function(data)
		if joined[player] == true then
			return 0
		end
		local now = os.time()
		if flags(player, data).extraSlots then
			UpgradeRules.grantExtraSlots(data)
		end
		local earned = Offline.credit(data, now)
		joined[player] = true
		lastUnix[player] = now
		remainder[player] = 0
		return earned
	end)
	if type(amount) ~= "number" then
		return nil
	end
	if player.Parent == Players then
		PlayerSync.welcome(player, amount)
		if amount > 0 then
			armAutoClaim(player)
			local Metrics = require(script.Parent.Metrics)
			Metrics.funnel(player, "OfflineReturn", 1, true)
		end
		PlayerSync.push(player)
	end
	return amount
end

-- `button` is the Claim press. `auto` is the 30s timeout. Both clear Pending.
function AquariumService.claimOffline(player: Player, path: Offline.ClaimPath): boolean
	if path == "button" then
		claimGen[player] = (claimGen[player] or 0) + 1
	end
	local amount = DataService.claimOffline(player, path)
	if type(amount) ~= "number" or amount <= 0 then
		if path == "button" then
			reject(player)
		end
		return false
	end
	local data = DataService.view(player)
	local ending = if data == nil then amount else data.Coins
	PlayerSync.report(player, "grant", amount, ending, "Offline", path)
	PlayerSync.welcome(player, 0)
	PlayerSync.push(player)
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "OfflineReturn", 2, true)
	return true
end

-- Places an owned creature. A full bucket may auto-sell the displaced creature.
function AquariumService.place(player: Player, uid: number, slot: number): boolean
	local ok = PlayerSync.tracked(player, "Place", tostring(uid), function()
		local data = DataService.view(player)
		local big = if data == nil then false else flags(player, data).bigBucket
		return DataService.placeCreature(player, uid, slot, big) == true
	end)
	if not ok then
		ack(player, "Place", Notices.Rejected)
	else
		ack(player, "Place", Notices.Placed)
		for _, listener in placedListeners do
			listener(player, uid)
		end
	end
	return ok
end

-- Tank to bucket. Refuses when the bucket, including a live token hold, is full.
function AquariumService.remove(player: Player, slot: number): boolean
	local ok = PlayerSync.tracked(player, "Remove", tostring(slot), function()
		local data = DataService.view(player)
		local big = if data == nil then false else flags(player, data).bigBucket
		return DataService.unplaceCreature(player, slot, big) == true
	end)
	if not ok then
		ack(player, "Remove", Notices.Rejected)
	else
		ack(player, "Remove", Notices.Removed)
	end
	return ok
end

-- Sells unplaced, unlocked creatures. Mythic+ stays out unless includeMythic is set.
function AquariumService.sell(player: Player, uids: { number }, includeMythic: boolean): boolean
	local ok = PlayerSync.tracked(player, "Sell", "bulk", function()
		return DataService.sellCreatures(player, uids, includeMythic) == true
	end)
	if not ok then
		ack(player, "Sell", Notices.Rejected)
	else
		ack(player, "Sell", Notices.Sold)
	end
	return ok
end

-- Next slot, filter level, or Night Light. Prices come from Config.
function AquariumService.buyUpgrade(player: Player, kind: UpgradeRules.UpgradeKind): boolean
	local ok = PlayerSync.tracked(player, kind, kind, function()
		local bought = DataService.mutate(player, function(data)
			local success = UpgradeRules.buy(data, kind)
			return success
		end)
		return bought == true
	end)
	if not ok then
		reject(player)
		return false
	end
	if kind == "Slot" then
		local data = DataService.view(player)
		local slots = if data == nil then 0 else data.Aquarium.Slots
		local slotStep = Assist.purchaseStep("Slot")
		if slots >= 7 and slotStep ~= nil then
			local OnboardingService = require(script.Parent.OnboardingService)
			local Metrics = require(script.Parent.Metrics)
			OnboardingService.step(player, slotStep)
			Metrics.progression(player, "Slots", slots, "complete")
		end
	end
	return ok
end

-- Cosmetic decor. No income change.
function AquariumService.buyDecor(player: Player, decorId: number, spot: number): boolean
	local ok = PlayerSync.tracked(player, "Decor", tostring(decorId), function()
		local bought = DataService.mutate(player, function(data)
			local success = UpgradeRules.buyDecor(data, decorId, spot)
			return success
		end)
		return bought == true
	end)
	if not ok then
		reject(player)
	end
	return ok
end

-- Tank wire view for the owner's plot. Nil until a plot is assigned.
function AquariumService.snapshot(owner: Player): TankRate.TankView?
	local data = DataService.view(owner)
	local plot = SkipService.plotOf(owner)
	if data == nil or plot == nil then
		return nil
	end
	local WorldService = require(script.Parent.WorldService)
	return TankRate.tank(data, plot, flags(owner, data).doubleCoins, WorldService.incomeMult())
end

local function onLeave(player: Player)
	claimGen[player] = (claimGen[player] or 0) + 1
	DataService.mutate(player, function(data)
		local now = os.time()
		if joined[player] ~= true then
			if flags(player, data).extraSlots then
				UpgradeRules.grantExtraSlots(data)
			end
			Offline.credit(data, now)
		end
		local live = flags(player, data)
		Offline.checkpoint(data, now, TankRate.logoutRate(data), live.doubleOffline, live.doubleCoins)
		joined[player] = nil
		lastUnix[player] = nil
		remainder[player] = nil
		lastSync[player] = nil
	end)
	PlayerSync.forget(player)
end

local function tickPlayer(player: Player)
	if not DataService.isReady(player) or joined[player] ~= true then
		return
	end
	PlayerSync.refreshBadge(player)
	local now = os.time()
	local prev = lastUnix[player]
	if prev == nil then
		return
	end
	local dt = now - prev
	if dt < 1 then
		return
	end
	if dt > 60 then
		dt = 60
	end
	local rem = remainder[player] or 0
	local gained = DataService.mutate(player, function(data)
		if joined[player] ~= true then
			return nil
		end
		local before = data.Coins
		local live = TankRate.perSec(data, flags(player, data).doubleCoins)
		local accrued, nextRem = Offline.accrueOnline(data, now, live, dt, rem)
		if not accrued then
			return nil
		end
		lastUnix[player] = now
		remainder[player] = nextRem
		local delta = data.Coins - before
		if delta ~= delta or delta < 0 or delta == math.huge then
			delta = 0
		end
		return delta
	end)
	if type(gained) ~= "number" then
		return
	end
	local OnboardingService = require(script.Parent.OnboardingService)
	FirstIncome.afterUnlock(gained, false, function(step)
		return OnboardingService.step(player, step)
	end)
	local synced = lastSync[player]
	if synced == nil or os.clock() - synced >= 5 then
		lastSync[player] = os.clock()
		PlayerSync.coins(player)
	end
end

local function upgradeKind(kind: string): UpgradeRules.UpgradeKind?
	if kind == "Slot" or kind == "Filter" or kind == "NightLight" then
		return kind
	end
	return nil
end

function AquariumService.init()
	DataService.beforeLeave(onLeave)

	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("PlaceCreature", function(player: Player, value: any)
		AquariumService.place(player, value.uid, value.slot)
	end)
	RemoteIngress.bind("RemoveCreature", function(player: Player, value: any)
		AquariumService.remove(player, value.slot)
	end)
	RemoteIngress.bind("SellCreatures", function(player: Player, value: any)
		AquariumService.sell(player, value.uids, value.includeMythic)
	end)
	RemoteIngress.bind("BuyUpgrade", function(player: Player, value: any)
		local kind = upgradeKind(value.kind)
		if kind == nil then
			return
		end
		AquariumService.buyUpgrade(player, kind)
	end)
	RemoteIngress.bind("BuyDecor", function(player: Player, value: any)
		AquariumService.buyDecor(player, value.decorId, value.spot)
	end)
	RemoteIngress.bind("ClaimOffline", function(player: Player)
		AquariumService.claimOffline(player, "button")
	end)
end

function AquariumService.start()
	DataService.setCoinsPassReader(function(player: Player): boolean
		local data = DataService.view(player)
		if data == nil then
			return false
		end
		return flags(player, data).doubleCoins
	end)

	SkipService.onEntitlements(function(player: Player)
		if not DataService.isReady(player) then
			return
		end
		DataService.mutate(player, function(data)
			if flags(player, data).extraSlots then
				UpgradeRules.grantExtraSlots(data)
			end
		end)
		PlayerSync.push(player)
	end)

	DataService.onReady(function(player: Player)
		AquariumService.computeOffline(player)
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				tickPlayer(player)
			end
		end
	end)
end

return AquariumService
