--!strict

-- Pushes coin and tank state after a committed mutation, and logs the coin delta.
-- The 1 Hz income tick uses `coins` only. Purchases and claims use `tracked`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LoginStreak = require(script.Parent.Parent.LoginStreak)
local ShopRules = require(script.Parent.Parent.ShopRules)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local DataService = require(script.Parent.DataService)
local SkipService = require(script.Parent.SkipService)
local OwnerSnapshot = require(script.Parent.Parent.OwnerSnapshot)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local Settings = require(script.Parent.Parent.Settings)
local TankBadge = require(script.Parent.Parent.TankBadge)
local TankRate = require(script.Parent.Parent.TankRate)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local Net = require(ReplicatedStorage.Shared.Net.Server)

local badgeMem: { [Player]: TankBadge.Memory } = {}

local PlayerSync = {}

local function coinPass(player: Player, data: { Offline: { CoinsPass: boolean } }): boolean
	if SkipService.hasEntitlements(player) then
		return SkipService.passes(player).doubleCoins
	end
	return data.Offline.CoinsPass == true
end

local function eventMult(): number
	local WorldService = require(script.Parent.WorldService)
	local value = WorldService.incomeMult()
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 1
	end
	return value
end

local function liveRate(player: Player, data: ProfileSchema.ProfileData): number
	return TankRate.perSec(data, coinPass(player, data), eventMult())
end

local function noteBadge(player: Player, rate: number, now: number)
	badgeMem[player] = {
		rate = rate,
		at = now,
		dirty = false,
	}
end

-- Neighbour tank row. Nil plot means there is nothing to publish.
local function publishTank(player: Player, data: ProfileSchema.ProfileData): boolean
	local plot = SkipService.plotOf(player)
	if plot == nil or plot < 1 or plot > 8 then
		return false
	end
	Net.TankUpdate.FireAll(TankRate.tank(data, plot, coinPass(player, data), eventMult()))
	return true
end

local function balance(player: Player): number
	local data = DataService.view(player)
	if data == nil then
		return 0
	end
	return data.Coins
end

-- Coin rows are logged by Metrics from the EconomyService ledger. This stays so older callers compile.
function PlayerSync.report(
	_player: Player,
	_op: string,
	_amount: number,
	_ending: number,
	_reason: string,
	_sku: string
)
end

-- Coins and income, every 5s, so the client can correct its prediction.
function PlayerSync.coins(player: Player)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local slots = data.Aquarium.Slots
	if slots ~= slots or slots < 0 then
		slots = 0
	end
	slots = math.floor(slots)
	if slots > 255 then
		slots = 255
	end
	Net.StateDelta.Fire(player, {
		coins = data.Coins,
		earnedCoins = data.Coins - data.PaidCoins,
		incomePerSec = liveRate(player, data),
		slots = slots,
	})
end

local function moon(data: ProfileSchema.ProfileData)
	local owned = {}
	for _, offer in Events.offers do
		if data.Cosmetics.Owned[offer.name] then
			table.insert(owned, offer.id)
		end
	end
	return { shards = data.Event.Shards, earned = ShopRules.moonProgress(data), owned = owned }
end

local function items(data: ProfileSchema.ProfileData)
	return {
		luckyBait = math.min(data.Items.LuckyBait, 99),
		luckPotionEarned = math.min(data.Items.LuckPotionEarned, 99),
		luckPotionPaid = math.min(data.Items.LuckPotionPaid, 99),
		superLuckEarned = math.min(data.Items.SuperLuckEarned, 99),
		superLuckPaid = math.min(data.Items.SuperLuckPaid, 99),
	}
end

-- Full coin, gear, slot, and tank push after a player action.
function PlayerSync.push(player: Player)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	player:SetAttribute("StoneTrail", data.Cosmetics.Trail)
	local slots = math.floor(data.Aquarium.Slots)
	if slots < 0 then
		slots = 0
	elseif slots > 255 then
		slots = 255
	end
	local view = OwnerSnapshot.project(data)
	local lakeId = data.Lakes.Current
	if lakeId ~= lakeId or lakeId < 1 then
		lakeId = 1
	elseif lakeId > 6 then
		lakeId = 6
	else
		lakeId = math.floor(lakeId)
	end
	local throws = data.Onboarding.ThrowsDone
	if throws ~= throws or throws < 0 then
		throws = 0
	elseif throws > 65535 then
		throws = 65535
	else
		throws = math.floor(throws)
	end
	Net.StateDelta.Fire(player, {
		coins = data.Coins,
		earnedCoins = data.Coins - data.PaidCoins,
		incomePerSec = liveRate(player, data),
		slots = slots,
		moon = moon(data),
		items = items(data),
		filter = data.Aquarium.Filter,
		nightLight = data.Aquarium.NightLight,
		gear = {
			stone = data.Gear.Stone,
			launcher = data.Gear.Launcher,
		},
		lake = lakeId,
		unlockedLakes = view.unlockedLakes,
		throwsDone = throws,
		inventory = view.inventory,
		index = view.index,
	})
	local rate = liveRate(player, data)
	noteBadge(player, rate, os.clock())
	publishTank(player, data)
end

-- Resend the resolved tank rate when it changed (place, filter, pass, event), throttled.
function PlayerSync.refreshBadge(player: Player): boolean
	local data = DataService.view(player)
	if data == nil or player.Parent == nil then
		return false
	end
	local rate = liveRate(player, data)
	local mem = badgeMem[player]
	if mem == nil then
		mem = TankBadge.fresh()
	end
	local nextMem, send = TankBadge.step(mem, rate, os.clock(), Aquarium.incomeSyncSec)
	badgeMem[player] = nextMem
	if not send then
		return false
	end
	return publishTank(player, data)
end

function PlayerSync.forget(player: Player)
	badgeMem[player] = nil
end

-- Runs `work`. On success, logs the coin delta and pushes state.
function PlayerSync.tracked(player: Player, reason: string, sku: string, work: () -> boolean): boolean
	local before = balance(player)
	if not work() then
		return false
	end
	local data = DataService.view(player)
	if data ~= nil then
		local delta = data.Coins - before
		if delta > 0 then
			PlayerSync.report(player, "grant", delta, data.Coins, reason, sku)
		elseif delta < 0 then
			PlayerSync.report(player, "spend", -delta, data.Coins, reason, sku)
		end
	end
	PlayerSync.push(player)
	return true
end

local function clamp(value: number, lo: number, hi: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return lo
	end
	local whole = math.floor(value)
	if whole < lo then
		return lo
	end
	if whole > hi then
		return hi
	end
	return whole
end

local function clipQuest(id: string): string
	if id == "" or utf8.len(id) == nil then
		return "quest"
	end
	local out = ""
	for _, code in utf8.codes(id) do
		local char = utf8.char(code)
		if #out + #char > 32 then
			break
		end
		out ..= char
	end
	if out == "" then
		return "quest"
	end
	return out
end

-- Full owner snapshot. Services that would cycle are required here, after startup.
function PlayerSync.snapshot(player: Player)
	local data = DataService.view(player)
	if data == nil or player.Parent == nil then
		return
	end
	player:SetAttribute("StoneTrail", data.Cosmetics.Trail)
	local view = OwnerSnapshot.project(data)
	local WorldService = require(script.Parent.WorldService)
	local BoostService = require(script.Parent.BoostService)
	local AquariumService = require(script.Parent.AquariumService)
	local passes = SkipService.passes(player)
	local plotId = SkipService.plotOf(player) or 0
	local settings = data.Settings
	local daily = {}
	for _, row in data.Quests.Daily do
		if #daily >= 3 then
			break
		end
		table.insert(daily, {
			id = clipQuest(row.id),
			progress = clamp(row.p, 0, 65535),
			claimed = row.c == true,
			goal = row.goal,
		})
	end
	local weekly = {}
	for _, row in data.Quests.Weekly do
		if #weekly >= 5 then
			break
		end
		table.insert(weekly, {
			id = clipQuest(row.id),
			progress = clamp(row.p, 0, 65535),
			claimed = row.c == true,
			goal = row.goal,
		})
	end
	local ownedStones = {}
	for _, def in Stones.list do
		if data.Gear.Stones[def.name] == true and #ownedStones < 8 then
			table.insert(ownedStones, def.id)
		end
	end
	local ownedLaunchers = {}
	for _, def in Launchers.list do
		if data.Gear.Launchers[def.name] == true and #ownedLaunchers < 5 then
			table.insert(ownedLaunchers, def.id)
		end
	end
	local plots = {}
	local Players = game:GetService("Players")
	for _, other in Players:GetPlayers() do
		local tank = AquariumService.snapshot(other)
		if tank ~= nil and #plots < Aquarium.plotsPerServer then
			table.insert(plots, tank)
		end
	end
	local pending = data.Offline.Pending
	if pending ~= pending or pending < 0 or pending == math.huge then
		pending = 0
	end
	Net.Snapshot.Fire(player, {
		coins = data.Coins,
		earnedCoins = data.Coins - data.PaidCoins,
		incomePerSec = liveRate(player, data),
		data = {
			slots = clamp(data.Aquarium.Slots, 6, 30),
			filter = clamp(data.Aquarium.Filter, 0, 50),
			nightLight = clamp(data.Aquarium.NightLight, 0, 4),
			stone = clamp(data.Gear.Stone, 0, 255),
			launcher = clamp(data.Gear.Launcher, 0, 255),
			lake = clamp(data.Lakes.Current, 1, 6),
			items = items(data),
			quests = {
				daily = daily,
				weekly = weekly,
			},
			streak = LoginStreak.available(data, os.time()),
			moon = moon(data),
			onboardingStep = clamp(data.Onboarding.Step, 0, 13),
			throwsDone = clamp(data.Onboarding.ThrowsDone, 0, 65535),
			autoSkip = clamp(view.autoSkip, 0, 1),
			skipSpeed = clamp(view.skipSpeed, 0, 2),
			autoSell = clamp(view.autoSell, 0, 2),
			showStones = clamp(view.showStones, 0, 1),
			announcements = clamp(view.announcements, 0, 1),
			pendingOffline = pending,
			ownedStones = ownedStones,
			ownedLaunchers = ownedLaunchers,
		},
		inventory = view.inventory,
		index = view.index,
		unlockedLakes = view.unlockedLakes,
		plots = plots,
		world = WorldService.payload(os.time()),
		boosts = BoostService.wire(player),
		clipCam = clamp(Settings.read(settings, "ClipCam"), 0, 2),
		flashes = clamp(Settings.read(settings, "Flashes"), 0, 1),
		shake = clamp(Settings.read(settings, "Shake"), 0, 100),
		numbers = clamp(Settings.read(settings, "Numbers"), 0, 1),
		music = clamp(Settings.read(settings, "Music"), 0, 100),
		sfx = clamp(Settings.read(settings, "SFX"), 0, 100),
		ui = clamp(Settings.read(settings, "UI"), 0, 100),
		autoPlace = clamp(Settings.read(settings, "AutoPlace"), 0, 1),
		autoSkipPass = passes.autoSkip,
		turboPass = passes.turbo,
		extraSlotsPass = passes.extraSlots,
		doubleOfflinePass = passes.doubleOffline,
		doubleCoinsPass = passes.doubleCoins,
		bigBucketPass = passes.bigBucket,
		plotId = clamp(plotId, 0, 8),
		bucketCap = DataService.bucketCapacity(passes.bigBucket),
		oneTimeStarter = data.OneTime.StarterPack == true,
		oneTimeRestricted = data.OneTime.RestrictedStarter == true,
		spooky = clamp(Settings.read(settings, "Spooky"), 0, 1),
	})
end

-- The offline amount credited on this join. Zero is still sent so the card can stay hidden.
function PlayerSync.welcome(player: Player, amount: number)
	local data = DataService.view(player)
	if data == nil or amount ~= amount or amount < 0 or amount == math.huge then
		return
	end
	Net.StateDelta.Fire(player, {
		welcomeOffline = amount,
		coins = data.Coins,
		earnedCoins = data.Coins - data.PaidCoins,
		incomePerSec = liveRate(player, data),
	})
end

return PlayerSync
