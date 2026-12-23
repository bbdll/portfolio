--!strict

-- Stones, launchers, and Blood Moon shard offers (GDD §5.2, §5.3, §6.3, §14.3).
-- Gear is the next tier only, and only when that item's lake is unlocked.
-- A purchase equips unless a throw is still in the air.

local Events = require(game:GetService("ReplicatedStorage").Shared.Config.Events)
local Launchers = require(game:GetService("ReplicatedStorage").Shared.Config.Launchers)
local Stones = require(game:GetService("ReplicatedStorage").Shared.Config.Stones)
local EconomyService = require(script.Parent.Services.EconomyService)
local Loadout = require(script.Parent.Pipeline.Loadout)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData
type StoneDef = Stones.StoneDef
type LauncherDef = Launchers.LauncherDef

local ITEM_CAP = 99

local ShopRules = {}

local function inList<T>(list: { T }, idOf: (T) -> number, id: number): T?
	for _, def in list do
		if idOf(def) == id then
			return def
		end
	end
	return nil
end

local function lakeOpen(data: Profile, gateLakeId: number?): boolean
	if gateLakeId == nil then
		return true
	end
	return data.Lakes.Unlocked[tostring(gateLakeId)] == true
end

local function previousOwned(owned: { [string]: boolean }, previous: { name: string }?): boolean
	if previous == nil then
		return true
	end
	return owned[previous.name] == true
end

-- Buys one unowned MVP stone or launcher. `flying` keeps the current equip.
function ShopRules.buy(data: Profile, kind: string, id: number, flying: boolean): (boolean, number, string)
	if kind == "Stone" then
		local def = inList(Stones.list, function(row: StoneDef)
			return row.id
		end, id)
		if def == nil or data.Gear.Stones[def.name] == true then
			return false, 0, ""
		end
		local previous = if def.id > 1 then Stones.byId[def.id - 1] else nil
		if not previousOwned(data.Gear.Stones, previous) or not lakeOpen(data, def.gateLakeId) then
			return false, 0, ""
		end
		if not EconomyService.debitCoins(data, def.cost, "Stone", def.name) then
			return false, 0, ""
		end
		data.Gear.Stones[def.name] = true
		if not flying then
			data.Gear.Stone = def.id
		end
		return true, def.cost, def.name
	end
	if kind == "Launcher" then
		local def = inList(Launchers.list, function(row: LauncherDef)
			return row.id
		end, id)
		if def == nil or data.Gear.Launchers[def.name] == true then
			return false, 0, ""
		end
		local previous = if def.id > 1 then Launchers.byId[def.id - 1] else nil
		if not previousOwned(data.Gear.Launchers, previous) or not lakeOpen(data, def.gateLakeId) then
			return false, 0, ""
		end
		if not EconomyService.debitCoins(data, def.cost, "Launcher", def.name) then
			return false, 0, ""
		end
		data.Gear.Launchers[def.name] = true
		if not flying then
			data.Gear.Launcher = def.id
		end
		return true, def.cost, def.name
	end
	return false, 0, ""
end

-- Owned gear only. Refuses while a throw is in the air.
function ShopRules.equip(data: Profile, kind: string, id: number, flying: boolean): boolean
	return Loadout.equip(data, kind, id, flying)
end

local bloodMoon = Events.byId[1]

-- True during the Blood Moon weekend window. Offers have no other event.
function ShopRules.bloodMoonActive(now: number): boolean
	if now ~= now or now < bloodMoon.startsAt or now == math.huge then
		return false
	end
	local elapsed = now - bloodMoon.startsAt
	return elapsed % bloodMoon.periodSec < bloodMoon.windowSec
end

local function offerById(offerId: number): Events.EventOffer?
	for _, offer in Events.offers do
		if offer.id == offerId then
			return offer
		end
	end
	return nil
end

local function grantOffer(data: Profile, offer: Events.EventOffer): boolean
	if offer.name == "Lucky Bait" then
		local nextCount = data.Items.LuckyBait + 1
		if nextCount > ITEM_CAP then
			return false
		end
		local wallet = { n = data.Items.LuckyBait }
		if not EconomyService:grant(wallet, "n", 1) then
			return false
		end
		data.Items.LuckyBait = wallet.n
		return true
	end
	if data.Cosmetics.Owned[offer.name] == true then
		return false
	end
	data.Cosmetics.Owned[offer.name] = true
	if offer.name == "Ichor Trail" then
		data.Cosmetics.Trail = offer.name
	elseif offer.name == "Crimson Tank" then
		data.Cosmetics.Theme = offer.name
	elseif offer.name == "Eclipse Splash" then
		data.Cosmetics.Splash = offer.name
	end
	return true
end

-- Event.Id identifies the weekend and cumulative progress, independent of spending.
function ShopRules.moonProgress(data: Profile): number
	return tonumber(string.match(data.Event.Id, ":(%d+)$") or "") or 0
end

function ShopRules.syncMoon(data: Profile, now: number)
	local event = data.Event
	local start = tonumber(string.match(event.Id, "^(%d+):") or "")
	if start and now >= start + bloodMoon.windowSec + bloodMoon.expireDays * 86400 then
		data.Items.LuckyBait =
			math.min(ITEM_CAP, data.Items.LuckyBait + math.floor(event.Shards / bloodMoon.shardsPerBait))
		event.Shards = 0
		event.Id = ""
		table.clear(event.Claimed)
	end
end

function ShopRules.earnMoon(data: Profile, now: number, bounces: number, muts: { number })
	ShopRules.syncMoon(data, now)
	if not ShopRules.bloodMoonActive(now) then
		return
	end
	local event = data.Event
	local amount = bloodMoon.shardPerThrow + math.floor(bounces / bloodMoon.bouncesPerShard)
	if table.find(muts, bloodMoon.mutationId) then
		amount += bloodMoon.shardPerBlood
	end
	local wallet = { Shards = event.Shards }
	if EconomyService.credit(wallet, "Shards", amount, "Event", "Throw") then
		event.Shards = wallet.Shards
		local start = now - (now - bloodMoon.startsAt) % bloodMoon.periodSec
		local earned = ShopRules.moonProgress(data) + amount
		event.Id = `{start}:{earned}`
		for _, mark in bloodMoon.milestones do
			if earned >= mark then
				event.Claimed[tostring(mark)] = true
			end
		end
	end
end

-- Spends Moon Shards at the server price. The event must be active.
function ShopRules.buyOffer(data: Profile, offerId: number, now: number): (boolean, number)
	if not ShopRules.bloodMoonActive(now) then
		return false, 0
	end
	local offer = offerById(offerId)
	if offer == nil then
		return false, 0
	end
	ShopRules.syncMoon(data, now)
	local shards = data.Event.Shards
	if type(shards) ~= "number" or not EconomyService:trySpend({ n = shards }, "n", offer.shards) then
		return false, 0
	end
	-- Spend and grant together: a rejected grant leaves the shard balance.
	local draftShards = shards - offer.shards
	local snapshotBait = data.Items.LuckyBait
	local snapshotOwned = data.Cosmetics.Owned[offer.name]
	local snapshotTrail = data.Cosmetics.Trail
	local snapshotTheme = data.Cosmetics.Theme
	local snapshotSplash = data.Cosmetics.Splash
	data.Event.Shards = draftShards
	if not grantOffer(data, offer) then
		data.Event.Shards = shards
		data.Items.LuckyBait = snapshotBait
		if snapshotOwned == true then
			data.Cosmetics.Owned[offer.name] = true
		else
			data.Cosmetics.Owned[offer.name] = nil
		end
		data.Cosmetics.Trail = snapshotTrail
		data.Cosmetics.Theme = snapshotTheme
		data.Cosmetics.Splash = snapshotSplash
		return false, 0
	end
	local wallet = { Shards = shards }
	EconomyService.debit(wallet, "Shards", offer.shards, "Event", offer.name)
	return true, offer.shards
end

return ShopRules
