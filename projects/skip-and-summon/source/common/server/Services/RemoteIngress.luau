--!strict

-- Client intents. Every handler is types, then rate limit, then data ready, then the bound service (GDD §14.3).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AntiCheat = require(script.Parent.AntiCheat)
local DataService = require(script.Parent.DataService)
local PolicyDecision = require(script.Parent.Parent.PolicyDecision)
local PolicyGate = require(script.Parent.PolicyGate)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local PlotLayout = require(script.Parent.Parent.PlotLayout)
local Validation = require(script.Parent.Parent.Util.Validation)
local WarnGate = require(script.Parent.Parent.Util.WarnGate)
local Net = require(ReplicatedStorage.Shared.Net.Server)

local U32 = 4294967295
local U8 = 255

local GEAR = { "Stone", "Launcher" }
local UPGRADE = { "Slot", "Filter", "NightLight" }
local ITEMS = { "LuckyBait", "LuckPotion", "SuperLuck" }
local POOLS = { "Earned", "Paid" }
local PET_ACTIONS = { "Equip", "Unequip", "Release", "EquipBest" }
local FUN_ACTIONS = { "Wear", "Clear" }
local SETTINGS = {
	"Shake",
	"Music",
	"SFX",
	"UI",
	"ClipCam",
	"AutoPlace",
	"Numbers",
	"Flashes",
	"AutoSkip",
	"SkipSpeed",
	"AutoSell",
	"ShowStones",
	"Announcements",
	"Spooky",
}

-- any: Zap payloads differ per remote. Bindings narrow them.
type Handler = (Player, any) -> ()

local bound: { [string]: Handler } = {}
local warns: WarnGate.Gate = {}
local WARN_WINDOW_SEC = 5

local RemoteIngress = {}

local function note(player: Player, name: string, kind: string)
	local key = `{player.UserId}:{kind}:{name}`
	local count = WarnGate.note(warns, key, os.clock(), WARN_WINDOW_SEC)
	if count == nil then
		return
	end
	if count == 1 then
		warn(`remote {name} {kind} user {player.UserId}`)
	else
		warn(`remote {name} {kind} user {player.UserId} repeated {count}`)
	end
end

function RemoteIngress.init() end

function RemoteIngress.bind(name: string, handler: Handler)
	bound[name] = handler
end

local function reject(player: Player, name: string)
	note(player, name, "rejected")
end

local function open(player: Player, name: string): boolean
	if not RateLimiter.take(player, name) then
		note(player, name, "rate")
		AntiCheat.noteFlood(player)
		return false
	end
	if not DataService.isReady(player) then
		return false
	end
	return true
end

local function dispatch(name: string, player: Player, payload: any)
	local handler = bound[name]
	if handler ~= nil then
		handler(player, payload)
	end
end

local function tokenId(value: any): number?
	if type(value) ~= "table" then
		return nil
	end
	local id = (value :: { tokenId: unknown }).tokenId
	if type(id) ~= "number" or not Validation.int(id, 1, U32) then
		return nil
	end
	return id
end

local function uidOf(value: unknown): number?
	if type(value) ~= "number" or not Validation.int(value, 1, U32) then
		return nil
	end
	return value
end

local function field(value: any, key: string): unknown
	if type(value) ~= "table" then
		return nil
	end
	return (value :: { [string]: unknown })[key]
end

local function sellUids(value: unknown): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = #value
	if count < 1 or count > 50 then
		return false
	end
	local seen: { [number]: boolean } = {}
	for index = 1, count do
		local uid = uidOf((value :: { unknown })[index])
		if uid == nil or seen[uid] == true then
			return false
		end
		seen[uid] = true
	end
	return true
end

local function codeOk(value: unknown): boolean
	if type(value) ~= "string" or not Validation.boundedString(value, 20) then
		return false
	end
	if #value < 1 or #value > 20 then
		return false
	end
	return string.match(value, "^[A-Z0-9]+$") ~= nil
end

local function transferOk(value: unknown): boolean
	if type(value) ~= "string" or utf8.len(value) == nil then
		return false
	end
	return #value >= 16 and #value <= 64
end

function RemoteIngress.start()
	Players.PlayerRemoving:Connect(function(player)
		RateLimiter.clear(player)
		WarnGate.clearPrefix(warns, `{player.UserId}:`)
	end)

	Net.RequestToken.SetCallback(function(player: Player, cycle: number)
		if not Validation.int(cycle, 0, 65535) then
			reject(player, "RequestToken")
			return
		end
		if not open(player, "RequestToken") then
			return
		end
		dispatch("RequestToken", player, cycle)
	end)

	Net.CancelAim.SetCallback(function(player: Player)
		if open(player, "CancelAim") then
			dispatch("CancelAim", player, nil)
		end
	end)

	Net.LockPower.SetCallback(function(player: Player, value)
		if tokenId(value) == nil then
			reject(player, "LockPower")
			return
		end
		if not open(player, "LockPower") then
			return
		end
		dispatch("LockPower", player, value)
	end)

	Net.LockAngle.SetCallback(function(player: Player, value)
		if tokenId(value) == nil then
			reject(player, "LockAngle")
			return
		end
		if not open(player, "LockAngle") then
			return
		end
		dispatch("LockAngle", player, value)
	end)

	Net.PlaceCreature.SetCallback(function(player: Player, value)
		local uid = uidOf(field(value, "uid"))
		local slot = field(value, "slot")
		if uid == nil or type(slot) ~= "number" or not Validation.int(slot, 1, 30) then
			reject(player, "PlaceCreature")
			return
		end
		if not open(player, "PlaceCreature") then
			return
		end
		dispatch("PlaceCreature", player, value)
	end)

	Net.RemoveCreature.SetCallback(function(player: Player, value)
		local slot = field(value, "slot")
		if type(slot) ~= "number" or not Validation.int(slot, 1, 30) then
			reject(player, "RemoveCreature")
			return
		end
		if not open(player, "RemoveCreature") then
			return
		end
		dispatch("RemoveCreature", player, value)
	end)

	Net.SellCreatures.SetCallback(function(player: Player, value)
		local includeMythic = field(value, "includeMythic")
		if typeof(includeMythic) ~= "boolean" or not sellUids(field(value, "uids")) then
			reject(player, "SellCreatures")
			return
		end
		if not open(player, "SellCreatures") then
			return
		end
		dispatch("SellCreatures", player, value)
	end)

	Net.LockCreature.SetCallback(function(player: Player, value)
		local locked = field(value, "locked")
		if uidOf(field(value, "uid")) == nil or typeof(locked) ~= "boolean" then
			reject(player, "LockCreature")
			return
		end
		if not open(player, "LockCreature") then
			return
		end
		dispatch("LockCreature", player, value)
	end)

	local function gear(player: Player, name: string, value: any)
		local kind = field(value, "kind")
		local id = field(value, "id")
		if type(kind) ~= "string" or not Validation.enum(kind, GEAR) then
			reject(player, name)
			return
		end
		if type(id) ~= "number" or not Validation.int(id, 0, U8) then
			reject(player, name)
			return
		end
		if not open(player, name) then
			return
		end
		dispatch(name, player, value)
	end

	Net.BuyGear.SetCallback(function(player: Player, value)
		gear(player, "BuyGear", value)
	end)
	Net.Equip.SetCallback(function(player: Player, value)
		gear(player, "Equip", value)
	end)

	Net.HatchEgg.SetCallback(function(player: Player, value)
		local egg = field(value, "egg")
		if type(egg) ~= "number" or not Validation.int(egg, 1, 8) then
			reject(player, "HatchEgg")
			return
		end
		if not open(player, "HatchEgg") then
			return
		end
		dispatch("HatchEgg", player, value)
	end)
	Net.PetAction.SetCallback(function(player: Player, value)
		local action = field(value, "action")
		if type(action) ~= "string" or not Validation.enum(action, PET_ACTIONS) then
			reject(player, "PetAction")
			return
		end
		if uidOf(field(value, "uid")) == nil then
			reject(player, "PetAction")
			return
		end
		if not open(player, "PetAction") then
			return
		end
		dispatch("PetAction", player, value)
	end)

	Net.FunAction.SetCallback(function(player: Player, value)
		local action = field(value, "action")
		local title = field(value, "title")
		if type(action) ~= "string" or not Validation.enum(action, FUN_ACTIONS) then
			reject(player, "FunAction")
			return
		end
		if type(title) ~= "number" or not Validation.int(title, 0, 64) then
			reject(player, "FunAction")
			return
		end
		if not open(player, "FunAction") then
			return
		end
		dispatch("FunAction", player, value)
	end)

	Net.BuyUpgrade.SetCallback(function(player: Player, value)
		local kind = field(value, "kind")
		if type(kind) ~= "string" or not Validation.enum(kind, UPGRADE) then
			reject(player, "BuyUpgrade")
			return
		end
		if not open(player, "BuyUpgrade") then
			return
		end
		dispatch("BuyUpgrade", player, value)
	end)

	Net.BuyDecor.SetCallback(function(player: Player, value)
		local decorId = field(value, "decorId")
		local spot = field(value, "spot")
		if type(decorId) ~= "number" or not Validation.int(decorId, 0, U8) then
			reject(player, "BuyDecor")
			return
		end
		if type(spot) ~= "number" or not Validation.int(spot, 1, 6) then
			reject(player, "BuyDecor")
			return
		end
		if not open(player, "BuyDecor") then
			return
		end
		dispatch("BuyDecor", player, value)
	end)

	local function lake(player: Player, name: string, value: any)
		local lakeId = field(value, "lakeId")
		if type(lakeId) ~= "number" or not Validation.int(lakeId, 0, U8) then
			reject(player, name)
			return
		end
		if not open(player, name) then
			return
		end
		dispatch(name, player, value)
	end

	Net.UnlockLake.SetCallback(function(player: Player, value)
		lake(player, "UnlockLake", value)
	end)
	Net.TravelLake.SetCallback(function(player: Player, value)
		lake(player, "TravelLake", value)
	end)

	Net.UseItem.SetCallback(function(player: Player, value)
		local itemId = field(value, "itemId")
		local pool = field(value, "pool")
		if type(itemId) ~= "string" or not Validation.enum(itemId, ITEMS) then
			reject(player, "UseItem")
			return
		end
		if type(pool) ~= "string" or not Validation.enum(pool, POOLS) then
			reject(player, "UseItem")
			return
		end
		if not open(player, "UseItem") then
			return
		end
		if pool == "Paid" then
			PolicyGate.recheck(player)
			if not PolicyGate.canReceivePaidLuck(player) then
				note(player, "UseItem", "paid-blocked")
				return
			end
		end
		dispatch("UseItem", player, value)
	end)

	Net.BuyEventOffer.SetCallback(function(player: Player, value)
		local offerId = field(value, "offerId")
		if type(offerId) ~= "number" or not Validation.int(offerId, 0, U8) then
			reject(player, "BuyEventOffer")
			return
		end
		if not open(player, "BuyEventOffer") then
			return
		end
		dispatch("BuyEventOffer", player, value)
	end)

	Net.RequestLeaderboard.SetCallback(function(player: Player, value)
		local board = field(value, "board")
		local scope = field(value, "scope")
		local page = field(value, "page")
		if type(board) ~= "number" or not Validation.int(board, 0, U8) then
			reject(player, "RequestLeaderboard")
			return
		end
		if type(scope) ~= "number" or not Validation.int(scope, 0, U8) then
			reject(player, "RequestLeaderboard")
			return
		end
		if type(page) ~= "number" or not Validation.int(page, 0, 9) then
			reject(player, "RequestLeaderboard")
			return
		end
		if not open(player, "RequestLeaderboard") then
			return
		end
		dispatch("RequestLeaderboard", player, value)
	end)

	Net.ClaimOffline.SetCallback(function(player: Player)
		if open(player, "ClaimOffline") then
			dispatch("ClaimOffline", player, nil)
		end
	end)
	Net.ClaimLogin.SetCallback(function(player: Player)
		if open(player, "ClaimLogin") then
			dispatch("ClaimLogin", player, nil)
		end
	end)

	Net.ClaimQuest.SetCallback(function(player: Player, value)
		local index = field(value, "index")
		local weekly = field(value, "weekly")
		if type(index) ~= "number" or not Validation.int(index, 1, 5) or typeof(weekly) ~= "boolean" then
			reject(player, "ClaimQuest")
			return
		end
		if not open(player, "ClaimQuest") then
			return
		end
		dispatch("ClaimQuest", player, value)
	end)

	local function plot(player: Player, name: string, value: any)
		local plotId = field(value, "plot")
		if type(plotId) ~= "number" or not Validation.int(plotId, 1, PlotLayout.plots) then
			reject(player, name)
			return
		end
		if not open(player, name) then
			return
		end
		dispatch(name, player, value)
	end

	Net.Visit.SetCallback(function(player: Player, value)
		plot(player, "Visit", value)
	end)
	Net.GiveShell.SetCallback(function(player: Player, value)
		plot(player, "GiveShell", value)
	end)

	Net.GiftOffer.SetCallback(function(player: Player, value)
		local plotId = field(value, "plot")
		if
			type(plotId) ~= "number"
			or not Validation.int(plotId, 1, PlotLayout.plots)
			or uidOf(field(value, "uid")) == nil
		then
			reject(player, "GiftOffer")
			return
		end
		if not open(player, "GiftOffer") then
			return
		end
		dispatch("GiftOffer", player, value)
	end)

	Net.GiftRespond.SetCallback(function(player: Player, value)
		local accept = field(value, "accept")
		if typeof(accept) ~= "boolean" or not transferOk(field(value, "transferId")) then
			reject(player, "GiftRespond")
			return
		end
		if not open(player, "GiftRespond") then
			return
		end
		local trade: PolicyDecision.Status = "failed"
		if accept == true then
			local _paid, refreshed = PolicyGate.lookup(player)
			trade = refreshed
		end
		if not PolicyDecision.allowGift(accept == true, trade) then
			return
		end
		dispatch("GiftRespond", player, value)
	end)

	Net.RedeemCode.SetCallback(function(player: Player, value)
		if not codeOk(field(value, "code")) then
			reject(player, "RedeemCode")
			return
		end
		if not open(player, "RedeemCode") then
			return
		end
		dispatch("RedeemCode", player, value)
	end)

	Net.SetSetting.SetCallback(function(player: Player, value)
		local key = field(value, "key")
		local setting = field(value, "value")
		if type(key) ~= "string" or not Validation.enum(key, SETTINGS) then
			reject(player, "SetSetting")
			return
		end
		if type(setting) ~= "number" or not Validation.int(setting, 0, 100) then
			reject(player, "SetSetting")
			return
		end
		if not open(player, "SetSetting") then
			return
		end
		dispatch("SetSetting", player, value)
	end)

	Net.RequestSnapshot.SetCallback(function(player: Player)
		if open(player, "RequestSnapshot") then
			dispatch("RequestSnapshot", player, nil)
		end
	end)

	Net.RequestQuote.SetCallback(function(player: Player, value)
		local index = field(value, "productIndex")
		if type(index) ~= "number" or not Validation.int(index, 1, 32) then
			reject(player, "RequestQuote")
			return
		end
		if not open(player, "RequestQuote") then
			return
		end
		dispatch("RequestQuote", player, value)
	end)

	Net.ConfirmQuote.SetCallback(function(player: Player, value)
		local index = field(value, "productIndex")
		local quoteId = field(value, "quoteId")
		if type(index) ~= "number" or not Validation.int(index, 1, 32) then
			reject(player, "ConfirmQuote")
			return
		end
		if type(quoteId) ~= "number" or not Validation.int(quoteId, 1, U32) then
			reject(player, "ConfirmQuote")
			return
		end
		if not open(player, "ConfirmQuote") then
			return
		end
		dispatch("ConfirmQuote", player, value)
	end)

	Net.FunnelStep.SetCallback(function(player: Player, value)
		local funnel = field(value, "funnel")
		local step = field(value, "step")
		local names =
			{ Shop = true, LakeUnlock = true, Gift = true, Visit = true, OfflineReturn = true, BloodMoon = true }
		if type(funnel) ~= "string" or names[funnel] ~= true then
			reject(player, "FunnelStep")
			return
		end
		if type(step) ~= "number" or not Validation.int(step, 1, 4) then
			reject(player, "FunnelStep")
			return
		end
		if not open(player, "FunnelStep") then
			return
		end
		dispatch("FunnelStep", player, value)
	end)

	Net.SessionHello.SetCallback(function(player: Player, value)
		local platform = field(value, "platform")
		if platform ~= "Touch" and platform ~= "KBM" and platform ~= "Gamepad" then
			reject(player, "SessionHello")
			return
		end
		if not open(player, "SessionHello") then
			return
		end
		dispatch("SessionHello", player, value)
	end)

	Net.ClientMarker.SetCallback(function(player: Player, value)
		local lakeId = field(value, "lake")
		if type(lakeId) ~= "number" or not Validation.int(lakeId, 1, 3) then
			reject(player, "ClientMarker")
			return
		end
		if not open(player, "ClientMarker") then
			return
		end
		dispatch("ClientMarker", player, value)
	end)

	Net.FendTap.SetCallback(function(player: Player, value)
		local nonce = field(value, "nonce")
		if
			type(nonce) ~= "number"
			or nonce ~= nonce
			or math.abs(nonce) == math.huge
			or nonce % 1 ~= 0
			or nonce < 0
			or nonce > U32
		then
			reject(player, "FendTap")
			return
		end
		if not open(player, "FendTap") then
			return
		end
		dispatch("FendTap", player, nonce)
	end)

	Net.GoreHookDone.SetCallback(function(player: Player)
		if not open(player, "GoreHookDone") then
			return
		end
		dispatch("GoreHookDone", player, nil)
	end)
end

return RemoteIngress
