--!strict

-- Daily and weekly quests. Claims pay earned rewards from the aquarium rate with boosts off (GDD §8.3).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local Players = game:GetService("Players")
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local ProfileSchema = require(script.Parent.Parent.ProfileSchema)
local QuestBoard = require(script.Parent.Parent.QuestBoard)
local TankRate = require(script.Parent.Parent.TankRate)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)

local QuestService = {}

local function rate(player: Player, data: ProfileSchema.ProfileData): number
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

local function push(player: Player)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local function rows(source: { { id: string, p: number, c: boolean, goal: number? } })
		local list = {}
		for _, entry in source do
			local progress = entry.p
			if progress > 65535 then
				progress = 65535
			end
			table.insert(list, {
				id = entry.id,
				progress = progress,
				claimed = entry.c,
				goal = entry.goal,
			})
		end
		return list
	end
	Net.StateDelta.Fire(player, {
		items = {
			luckyBait = capItem(data.Items.LuckyBait),
			luckPotionEarned = capItem(data.Items.LuckPotionEarned),
			luckPotionPaid = capItem(data.Items.LuckPotionPaid),
			superLuckEarned = capItem(data.Items.SuperLuckEarned),
			superLuckPaid = capItem(data.Items.SuperLuckPaid),
		},
		quests = {
			daily = rows(data.Quests.Daily),
			weekly = rows(data.Quests.Weekly),
		},
	})
end

-- One visit to someone else's tank. A missing pose never reaches here. The same plot counts once per UTC day.
function QuestService.visit(player: Player, plot: number)
	local wrote = DataService.mutate(player, function(data)
		return QuestBoard.visit(data, plot, os.time(), true)
	end)
	if wrote == true then
		push(player)
	end
end

-- Server-side progress. `key` is the quest id from Config/Quests.
function QuestService.progress(player: Player, key: string, amount: number)
	local wrote = DataService.mutate(player, function(data)
		QuestBoard.progress(data, key, amount, os.time())
		return true
	end)
	if wrote == true then
		push(player)
	end
end

-- Index is 1..3 daily or 1..5 weekly. A finished list also grants its all-clear reward.
function QuestService.claim(player: Player, index: number, weekly: boolean): boolean
	local ok = PlayerSync.tracked(player, "Quest", if weekly then "weekly" else "daily", function()
		local claimed = DataService.mutate(player, function(data)
			return QuestBoard.claim(data, index, weekly, os.time(), rate(player, data))
		end)
		return claimed == true
	end)
	if ok then
		push(player)
	else
		Net.Notice.Fire(player, { code = Notices.Rejected })
	end
	return ok
end

function QuestService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("ClaimQuest", function(player: Player, value: any)
		QuestService.claim(player, value.index, value.weekly)
	end)
end

local function refresh(player: Player)
	if DataService.mutate(player, function(data)
		QuestBoard.sync(data, os.time())
		return true
	end) then
		PlayerSync.snapshot(player)
	end
end

function QuestService.start()
	DataService.onReady(refresh)
	task.spawn(function()
		local last = os.time()
		while true do
			task.wait(1)
			local now = os.time()
			if TimeUtil.dayId(now) ~= TimeUtil.dayId(last) or TimeUtil.weekId(now) ~= TimeUtil.weekId(last) then
				for _, player in Players:GetPlayers() do
					refresh(player)
				end
			end
			last = now
		end
	end)
	SkipService.onThrow(function(player: Player, note: SkipService.ThrowNote)
		DataService.mutate(player, function(data)
			QuestBoard.onThrow(data, {
				chain = note.chain,
				zone = note.zone,
				tier = note.tier,
				perfect = note.perfect,
				mutated = note.mutated,
				shiny = note.shiny,
				huge = note.huge,
			}, os.time())
			return true
		end)
		push(player)
	end)
end

return QuestService
