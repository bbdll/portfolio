--!strict

-- Stones, launchers, decor, and the Blood Moon shard shop (GDD §5.2, §5.3, §14.2).
-- Prices are read from Config. A short balance never spends and never grants.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)
local Assist = require(script.Parent.Parent.Pipeline.Assist)
local ShopRules = require(script.Parent.Parent.ShopRules)

local ShopService = {}

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

-- Next stone or launcher whose lake is unlocked. Equips unless a throw is in the air.
function ShopService.buyGear(player: Player, kind: string, id: number): boolean
	local ok = PlayerSync.tracked(player, kind, tostring(id), function()
		local bought = DataService.mutate(player, function(data)
			local success = ShopRules.buy(data, kind, id, SkipService.isFlying(player))
			return success
		end)
		return bought == true
	end)
	if not ok then
		reject(player)
		return false
	end
	PlayerSync.snapshot(player)
	local OnboardingService = require(script.Parent.OnboardingService)
	local Metrics = require(script.Parent.Metrics)
	local gearStep = Assist.purchaseStep(kind)
	if gearStep ~= nil then
		OnboardingService.step(player, gearStep)
	end
	if kind == "Stone" or kind == "Launcher" then
		Metrics.progression(player, kind, id, "complete")
	end
	return ok
end

-- Owned gear only, and not while the stone is still in the air.
function ShopService.equip(player: Player, kind: string, id: number): boolean
	local ok = PlayerSync.tracked(player, "Equip", tostring(id), function()
		local equipped = DataService.mutate(player, function(data)
			return ShopRules.equip(data, kind, id, SkipService.isFlying(player))
		end)
		return equipped == true
	end)
	if not ok then
		reject(player)
	end
	return ok
end

-- Decor is priced with the aquarium catalog. ShopService.buyDecor is the §14.2 entry.
function ShopService.buyDecor(player: Player, decorId: number, spot: number): boolean
	return AquariumService.buyDecor(player, decorId, spot)
end

-- Server shard price. Inactive events and a short balance do not grant.
function ShopService.buyEventOffer(player: Player, offerId: number): boolean
	local ok = PlayerSync.tracked(player, "Event", tostring(offerId), function()
		local bought = DataService.mutate(player, function(data)
			local success = ShopRules.buyOffer(data, offerId, os.time())
			return success
		end)
		return bought == true
	end)
	if not ok then
		reject(player)
		return false
	end
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "BloodMoon", 3, true)
	return ok
end

function ShopService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("BuyGear", function(player: Player, value: any)
		ShopService.buyGear(player, value.kind, value.id)
	end)
	RemoteIngress.bind("Equip", function(player: Player, value: any)
		ShopService.equip(player, value.kind, value.id)
	end)
	RemoteIngress.bind("BuyEventOffer", function(player: Player, value: any)
		ShopService.buyEventOffer(player, value.offerId)
	end)
end

function ShopService.start()
	DataService.onReady(function(player)
		DataService.mutate(player, function(data)
			ShopRules.syncMoon(data, os.time())
		end)
	end)
end

return ShopService
