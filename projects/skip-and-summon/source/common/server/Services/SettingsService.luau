--!strict

-- Validated settings. Auto Skip and Turbo stay off unless that pass is owned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local DataService = require(script.Parent.DataService)
local Metrics = require(script.Parent.Metrics)
local RemoteIngress = require(script.Parent.RemoteIngress)
local SkipService = require(script.Parent.SkipService)

local SettingsService = {}

-- Stores one setting. Returns the accepted value, or nil when the pass or the range refuses it.
function SettingsService.set(player: Player, key: string, value: number): number?
	local passes = SkipService.passes(player)
	local accepted = DataService.setSetting(player, key, value, {
		turbo = passes.turbo,
		autoSkip = passes.autoSkip,
	})
	if accepted == nil then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return nil
	end
	if key == "AutoSkip" or key == "SkipSpeed" then
		SkipService.scheduleAuto(player)
	end
	Metrics.setting(player, key, accepted)
	return accepted
end

function SettingsService.init()
	RemoteIngress.bind("SetSetting", function(player: Player, value: { key: string, value: number })
		SettingsService.set(player, value.key, value.value)
	end)
end

function SettingsService.start() end

return SettingsService
