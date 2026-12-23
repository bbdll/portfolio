--!strict

-- Daily login streak. The reward is claimed, not granted on join (GDD §8.2).
-- Playtime accrues while the player is in this server and is flushed on a timer and on leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local LoginStreak = require(script.Parent.Parent.LoginStreak)
local PlaytimeClock = require(script.Parent.Parent.PlaytimeClock)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local TankRate = require(script.Parent.Parent.TankRate)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)

local FLUSH_SEC = 60

local clocks: { [Player]: PlaytimeClock.Clock } = {}

local LoginService = {}

-- Seconds in this session that are not in PlaytimeSec yet.
function LoginService.sessionPlay(player: Player): number
	local clock = clocks[player]
	if clock == nil then
		return 0
	end
	return PlaytimeClock.unsaved(clock, os.clock())
end

local function income(player: Player, data: ProfileSchema.ProfileData): number
	local pass = data.Offline.CoinsPass == true
	if SkipService.hasEntitlements(player) then
		pass = SkipService.passes(player).doubleCoins
	end
	return TankRate.perSec(data, pass)
end

local function capItem(value: number): number
	if value ~= value or value < 0 then
		return 0
	end
	local whole = math.floor(value)
	if whole > 99 then
		return 99
	end
	return whole
end

local function flush(player: Player)
	local clock = clocks[player]
	if clock == nil then
		return
	end
	local now = os.clock()
	local extra, previous = PlaytimeClock.claim(clock, now)
	if extra <= 0 then
		return
	end
	local claimedTo = clock.watermark
	local wrote = DataService.mutate(player, function(data)
		local nextPlay = data.PlaytimeSec + extra
		if nextPlay < data.PlaytimeSec then
			return false
		end
		data.PlaytimeSec = nextPlay
		return true
	end)
	if wrote ~= true then
		PlaytimeClock.release(clock, claimedTo, previous)
	end
end

-- Marks the session clock. The claim itself waits for ClaimLogin.
function LoginService.onJoin(player: Player)
	if clocks[player] == nil then
		clocks[player] = PlaytimeClock.start(os.clock())
	end
end

-- Claims the reward for the current UTC day. A second claim the same day is rejected.
function LoginService.claim(player: Player): boolean
	local ok = PlayerSync.tracked(player, "Login", "streak", function()
		local day = DataService.mutate(player, function(data)
			return LoginStreak.claim(data, os.time(), income(player, data))
		end)
		return day ~= nil
	end)
	if not ok then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return false
	end
	local OnboardingService = require(script.Parent.OnboardingService)
	OnboardingService.step(player, 10)
	OnboardingService.flushPrompt(player)
	local data = DataService.view(player)
	if data ~= nil then
		Net.StateDelta.Fire(player, {
			streak = 0,
			items = {
				luckyBait = capItem(data.Items.LuckyBait),
				luckPotionEarned = capItem(data.Items.LuckPotionEarned),
				luckPotionPaid = capItem(data.Items.LuckPotionPaid),
				superLuckEarned = capItem(data.Items.SuperLuckEarned),
				superLuckPaid = capItem(data.Items.SuperLuckPaid),
			},
		})
	end
	return true
end

function LoginService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("ClaimLogin", function(player: Player)
		LoginService.claim(player)
	end)
end

function LoginService.start()
	DataService.onReady(LoginService.onJoin)
	DataService.onReady(function(player)
		DataService.watchReferrals(player, PlayerSync.push)
	end)
	DataService.beforeLeave(function(player: Player)
		flush(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		clocks[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(FLUSH_SEC)
			for _, player in Players:GetPlayers() do
				flush(player)
			end
		end
	end)
end

return LoginService
