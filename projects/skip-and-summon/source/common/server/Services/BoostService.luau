--!strict

-- Earned and paid boost timers, Golden Tide, and Server Luck (GDD §5.6, §7.6, §10.4).
-- The group perk stays off until a group id is configured. Likes and favorites are never read.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local Notices = require(script.Parent.Parent.Config.Notices)
local BoostMath = require(script.Parent.Parent.BoostMath)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local PolicyGate = require(script.Parent.PolicyGate)
local AnnouncementService = require(script.Parent.AnnouncementService)
local SkipService = require(script.Parent.SkipService)
local WorldClock = require(script.Parent.Parent.WorldClock)

local friendCount: { [Player]: number } = {}
local inGroup: { [Player]: boolean } = {}
local lastBoostTick: { [Player]: number } = {}
local tide: BoostMath.Tide = { points = 0, endsAt = 0 }
local adminLuck: () -> number? = function(): number?
	return nil
end

local function serverNow(): number
	local now = workspace:GetServerTimeNow()
	if now ~= now or now < 0 or now == math.huge then
		return os.time()
	end
	return now
end

export type Sources = {
	goldenTide: boolean,
	serverLuck: boolean,
	friendMult: number,
	groupMult: number,
	eventId: number?,
	adminServerLuck: number?,
	nightMult: number?,
}

local BoostService = {}

local function recount(player: Player)
	task.spawn(function()
		local total = 0
		for _, other in Players:GetPlayers() do
			if other ~= player and other.Parent == Players then
				local ok, friends = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				if ok and friends == true then
					total += 1
				end
			end
		end
		if player.Parent == Players then
			friendCount[player] = total
		end
	end)
end

-- Points and the server-clock end of the live Golden Tide, if the buff is up.
-- `now` is the same clock `tideActive` compares. Omit it to read GetServerTimeNow.
function BoostService.worldTide(now: number?): (number, number?)
	local stamp = now
	if stamp == nil or stamp ~= stamp or stamp < 0 or stamp == math.huge then
		stamp = serverNow()
	end
	return BoostMath.tideWire(tide, stamp)
end

-- Admin Golden Tide multiplier from WorldService.setAdmin. Nil when that window is closed.
function BoostService.setAdminLuck(fn: () -> number?)
	adminLuck = fn
end

-- Spends one item. The paid pool is refused when PolicyGate has not allowed paid luck.
function BoostService.useItem(player: Player, itemId: string, pool: string): boolean
	local ok = PlayerSync.tracked(player, "Boost", itemId, function()
		local used = DataService.mutate(player, function(data)
			return BoostMath.use(data, itemId, pool, PolicyGate.canReceivePaidLuck(player))
		end)
		return used == true
	end)
	if not ok then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return false
	end
	local minutes = if itemId == "LuckyBait" then 10 else 15
	local boost = if itemId == "LuckyBait"
		then "Bait"
		elseif itemId == "LuckPotion" then "Potion"
		elseif itemId == "SuperLuck" then "Super"
		else "Potion"
	local Metrics = require(script.Parent.Metrics)
	Metrics.boostUsed(player, minutes, boost, if pool == "Paid" then "Paid" else "Free")
	PlayerSync.snapshot(player)
	return true
end

-- One throw on the shared meter. A friend in the server adds 2.
function BoostService.addTidePoint(player: Player)
	local friends = (friendCount[player] or 0) > 0
	local now = serverNow()
	local before = tide.endsAt
	tide = BoostMath.addPoint(tide, now, friends)
	if tide.endsAt > before and BoostMath.tideActive(tide, now) and before <= now then
		local Metrics = require(script.Parent.Metrics)
		local OnboardingService = require(script.Parent.OnboardingService)
		Metrics.goldenTide(player, #Players:GetPlayers())
		for _, other in Players:GetPlayers() do
			OnboardingService.notePrompt(other)
		end
	end
end

-- The boost row the next throw and the Details quote both read.
function BoostService.sourcesFor(player: Player): Sources
	local data = DataService.view(player)
	local tideNow = serverNow()
	local luckNow = os.time()
	local canPaid = PolicyGate.canReceivePaidLuck(player)
	local serverLuck = false
	if data ~= nil then
		serverLuck = BoostMath.serverActive(data, luckNow, canPaid)
	end
	return {
		goldenTide = BoostMath.tideActive(tide, tideNow),
		serverLuck = serverLuck,
		friendMult = BoostMath.friendMult(friendCount[player] or 0),
		groupMult = BoostMath.groupPerk(Social.groupId, inGroup[player] == true),
		eventId = nil,
		adminServerLuck = adminLuck(),
		nightMult = WorldClock.nightLuck(tideNow),
	}
end

function BoostService.friendsPresent(player: Player): boolean
	return (friendCount[player] or 0) > 0
end

local function finite(value: number?): number
	if value == nil or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return value
end

-- Boost timers for the owner snapshot.
function BoostService.wire(player: Player): {
	earnedBaitSec: number,
	earnedPotionSec: number,
	earnedSuperSec: number,
	paidPotionSec: number,
	paidSuperSec: number,
	friendMult: number,
	groupMult: number,
	tideMult: number,
	serverLuckMult: number,
	eventMult: number,
	tidePoints: number,
	serverLuckEndsAt: number,
}
	local data = DataService.view(player)
	local sources = BoostService.sourcesFor(player)
	local earned = if data ~= nil then data.Boosts.Earned else {}
	local paid = if data ~= nil then data.Boosts.Paid else {}
	local points = tide.points
	if points < 0 then
		points = 0
	elseif points > 65535 then
		points = 65535
	end
	local luckNow = os.time()
	local canPaid = PolicyGate.canReceivePaidLuck(player)
	return {
		earnedBaitSec = finite(earned.LuckyBait),
		earnedPotionSec = finite(earned.LuckPotion),
		earnedSuperSec = finite(earned.SuperLuck),
		paidPotionSec = finite(paid.LuckPotion),
		paidSuperSec = finite(paid.SuperLuck),
		friendMult = sources.friendMult,
		groupMult = sources.groupMult,
		tideMult = if sources.goldenTide then Boosts.goldenTide.mult else 1,
		serverLuckMult = if sources.serverLuck then Boosts.serverLuck.mult else 1,
		eventMult = sources.nightMult or 1,
		tidePoints = math.floor(points),
		serverLuckEndsAt = if data == nil then 0 else BoostMath.serverEndsAt(data, luckNow, canPaid),
	}
end

-- Drops an expired Server Luck row after the archive is marked Consumed, then starts the oldest Pending id.
-- The banner runs only after that activation save. A second call does not move `endsAt` or banner again.
function BoostService.reconcile(player: Player): boolean
	if not DataService.isReady(player) then
		return false
	end
	local preview = DataService.view(player)
	local now = os.time()
	if preview == nil or not BoostMath.needsLuck(preview, now) then
		return false
	end
	for _, id in BoostMath.expiredIds(preview, now) do
		local row = preview.ServerLuck[id]
		if row == nil or not DataService.consumeServerLuck(player, id, row) then
			return false
		end
	end
	local step = DataService.mutate(player, function(data)
		return BoostMath.reconcile(data, now, data.Purchases.Ring)
	end)
	if type(step) ~= "table" then
		return false
	end
	local luck = step :: BoostMath.LuckStep
	local consumed = if type(luck.consumed) == "table" then #luck.consumed else 0
	if luck.started ~= nil or consumed > 0 then
		DataService.checkpoint(player)
	end
	if type(luck.started) == "string" then
		AnnouncementService.serverLuck(player, Boosts.serverLuck.durationSec)
		return true
	end
	return false
end

-- Saves the oldest Pending Server Luck row as Active when nothing else is still running.
function BoostService.activateServerLuck(player: Player, _purchaseId: string): boolean
	return BoostService.reconcile(player)
end

function BoostService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("UseItem", function(player: Player, value: any)
		BoostService.useItem(player, value.itemId, value.pool)
	end)
end

function BoostService.start()
	SkipService.setBoostSources(function(player: Player)
		local sources = BoostService.sourcesFor(player)
		return {
			goldenTide = sources.goldenTide,
			serverLuck = sources.serverLuck,
			friendMult = sources.friendMult,
			groupMult = sources.groupMult,
			adminServerLuck = sources.adminServerLuck,
			nightMult = sources.nightMult,
		}
	end)
	SkipService.onThrow(function(player: Player, _note: SkipService.ThrowNote)
		BoostService.addTidePoint(player)
	end)

	local function refreshGroup(player: Player)
		local groupId = Social.groupId
		if groupId <= 0 then
			inGroup[player] = false
			player:SetAttribute("GroupTag", false)
			return
		end
		task.spawn(function()
			local ok, member = pcall(function()
				return player:IsInGroup(groupId)
			end)
			if player.Parent ~= Players then
				return
			end
			local joined = ok and member == true
			inGroup[player] = joined
			player:SetAttribute("GroupTag", joined)
		end)
	end

	local function warm(player: Player)
		recount(player)
		refreshGroup(player)
	end
	Players.PlayerAdded:Connect(function(player)
		warm(player)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				recount(other)
			end
		end
	end)
	DataService.onReady(function(player)
		BoostService.reconcile(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		friendCount[player] = nil
		inGroup[player] = nil
		lastBoostTick[player] = nil
		for _, other in Players:GetPlayers() do
			recount(other)
		end
	end)
	for _, player in Players:GetPlayers() do
		warm(player)
	end

	task.spawn(function()
		while true do
			task.wait(1)
			local tickAt = os.clock()
			for _, player in Players:GetPlayers() do
				if DataService.isReady(player) then
					local elapsed = BoostMath.tickDelta(lastBoostTick[player], tickAt)
					lastBoostTick[player] = tickAt
					if elapsed ~= nil then
						local seconds = elapsed
						local canPaid = PolicyGate.canReceivePaidLuck(player)
						DataService.mutate(player, function(data)
							BoostMath.tick(data, seconds, canPaid)
							return true
						end)
					end
					BoostService.reconcile(player)
				end
			end
		end
	end)
end

return BoostService
