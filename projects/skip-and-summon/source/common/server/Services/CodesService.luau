--!strict

-- Redeems a server-only code once per account. Nothing in here checks likes or favorites.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local Codes = require(script.Parent.Parent.Config.Codes)
local CodeRedeem = require(script.Parent.Parent.CodeRedeem)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local RemoteIngress = require(script.Parent.RemoteIngress)

local CodesService = {}

-- Applies SKIPSTART-style rewards. A second redeem of the same code is refused.
function CodesService.redeem(player: Player, code: string): boolean
	local ok = DataService.mutate(player, function(data)
		return CodeRedeem.apply(data, string.upper(code), Codes)
	end)
	if ok ~= true then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return false
	end
	Net.Notice.Fire(player, { code = Notices.CodeRedeemed })
	PlayerSync.push(player)
	return true
end

function CodesService.init()
	RemoteIngress.bind("RedeemCode", function(player: Player, value: { code: string })
		CodesService.redeem(player, value.code)
	end)
end

function CodesService.start() end

return CodesService
