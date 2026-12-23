--!strict

-- Funnel steps and the assist row for a lifetime throw (GDD §2.9, §9.3).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local DataService = require(script.Parent.DataService)
local Assist = require(script.Parent.Parent.Pipeline.Assist)

local due: { [Player]: boolean } = {}

local OnboardingService = {}

function OnboardingService.init() end

-- Assist for this throw. `throwIndex` nil uses ThrowsDone + 1.
function OnboardingService.assist(player: Player, throwIndex: number?): Assist.AssistThrow?
	local index = throwIndex
	if index == nil then
		local data = DataService.view(player)
		if data == nil then
			return nil
		end
		index = data.Onboarding.ThrowsDone + 1
	end
	return Assist.forIndex(index)
end

-- Records the next funnel step only. Out-of-order calls do not skip ahead.
function OnboardingService.step(player: Player, n: number): boolean
	if n ~= n or n % 1 ~= 0 then
		return false
	end
	local advanced = false
	DataService.mutate(player, function(data)
		local before = data.Onboarding.Step
		local after = Assist.advance(before, n)
		data.Onboarding.Step = after
		advanced = after == n and before ~= n
	end)
	if advanced then
		local Metrics = require(script.Parent.Metrics)
		Metrics.onboarding(player, n)
		local PlayerSync = require(script.Parent.PlayerSync)
		PlayerSync.snapshot(player)
		if n == 11 then
			due[player] = nil
			Net.Notice.Fire(player, { code = Notices.SocialPrompt })
		end
	end
	return advanced
end

-- Step 11 waits until DailyClaimed when the first Epic arrives earlier.
function OnboardingService.notePrompt(player: Player)
	due[player] = true
	OnboardingService.step(player, 11)
end

function OnboardingService.flushPrompt(player: Player)
	if due[player] == true then
		OnboardingService.step(player, 11)
	end
end

function OnboardingService.start()
	Players.PlayerRemoving:Connect(function(player)
		due[player] = nil
	end)
end

return OnboardingService
