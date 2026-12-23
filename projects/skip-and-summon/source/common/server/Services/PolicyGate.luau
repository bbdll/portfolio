--!strict

-- PolicyService cache. One refresh per player, fail closed while pending or failed (GDD §10.4).

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")

local PolicyCache = require(script.Parent.Parent.PolicyCache)
local PolicyDecision = require(script.Parent.Parent.PolicyDecision)

type Status = PolicyDecision.Status
type Cache = PolicyCache.Cache

local caches: { [Player]: Cache } = {}
local running: { [Player]: boolean } = {}
local waiters: { [Player]: { BindableEvent } } = {}

local PolicyGate = {}

function PolicyGate.init() end

local function cacheFor(player: Player): Cache
	local cache = caches[player]
	if cache == nil then
		cache = PolicyCache.new()
		caches[player] = cache
	end
	return cache
end

local function acquire(player: Player): boolean
	if running[player] ~= true then
		running[player] = true
		return true
	end
	local event = Instance.new("BindableEvent")
	local queue = waiters[player]
	if queue == nil then
		queue = {}
		waiters[player] = queue
	end
	table.insert(queue, event)
	event.Event:Wait()
	event:Destroy()
	return running[player] == true
end

local function release(player: Player)
	if running[player] ~= true then
		return
	end
	local queue = waiters[player]
	local nextEvent = if queue ~= nil then table.remove(queue, 1) else nil
	if nextEvent ~= nil then
		nextEvent:Fire()
		return
	end
	running[player] = false
	waiters[player] = nil
end

local function readPolicy(player: Player): (Status, Status)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok or type(info) ~= "table" then
		return "failed", "failed"
	end
	local record = info :: { [string]: unknown }
	local restricted = record.ArePaidRandomItemsRestricted
	local paid = if type(restricted) == "boolean"
		then PolicyDecision.fromRestricted(restricted)
		else PolicyDecision.fromRestricted(nil)
	local allowed = record.IsPaidItemTradingAllowed
	local trade = if type(allowed) == "boolean"
		then PolicyDecision.fromRestricted(not allowed)
		else PolicyDecision.fromRestricted(nil)
	return paid, trade
end

-- Rechecks PolicyService. Overlapping calls run one at a time and a stale success cannot replace a newer result.
function PolicyGate.lookup(player: Player): (Status, Status)
	if not acquire(player) then
		return "failed", "failed"
	end
	local cache = cacheFor(player)
	local ticket = PolicyCache.begin(cache)
	local paid, trade = readPolicy(player)
	if running[player] ~= true or caches[player] ~= cache or player.Parent == nil then
		PolicyCache.finish(cache, ticket, "failed", "failed")
		if running[player] == true then
			release(player)
		end
		return "failed", "failed"
	end
	PolicyCache.finish(cache, ticket, paid, trade)
	release(player)
	return paid, trade
end

function PolicyGate.recheck(player: Player): Status
	local paid, _trade = PolicyGate.lookup(player)
	return paid
end

-- False until a finished lookup says the player is eligible. Pending stays closed.
function PolicyGate.canBuyPaidRandom(player: Player): boolean
	local cache = caches[player]
	if cache == nil then
		return false
	end
	return PolicyCache.canReceivePaidLuck(cache)
end

-- Same paid-random flag, read per thrower. Nil, pending, and restricted all drop paid luck.
function PolicyGate.canReceivePaidLuck(player: Player): boolean
	return PolicyGate.canBuyPaidRandom(player)
end

-- IsPaidItemTradingAllowed. Missing, pending, or false refuses the gift.
function PolicyGate.canTradePaid(player: Player): boolean
	local cache = caches[player]
	if cache == nil then
		return false
	end
	return PolicyCache.canTrade(cache)
end

-- Nil when this player is not in the running table. False means a lookup finished and the key remains.
function PolicyGate.isRunning(player: Player): boolean?
	return running[player]
end

-- Fails the cache, wakes every waiter, and drops the running flag so a finished lookup cannot resume.
function PolicyGate.clear(player: Player)
	local cache = caches[player]
	if cache ~= nil then
		PolicyCache.fail(cache)
	end
	caches[player] = nil
	local queue = waiters[player]
	waiters[player] = nil
	running[player] = nil
	if queue ~= nil then
		for _, event in queue do
			event:Fire()
		end
	end
end

function PolicyGate.start()
	local function warm(player: Player)
		task.spawn(PolicyGate.lookup, player)
	end

	Players.PlayerAdded:Connect(warm)
	Players.PlayerRemoving:Connect(function(player)
		PolicyGate.clear(player)
	end)
	for _, player in Players:GetPlayers() do
		warm(player)
	end
end

return PolicyGate
