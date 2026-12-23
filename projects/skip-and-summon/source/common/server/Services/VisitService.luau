--!strict

-- Visits and Shells. A Shell is an aquarium vote, never a like or a favorite (GDD §4.6).
-- Plots are not assigned here. Without a tank CFrame or a server-written position, distance fails closed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local Notices = require(script.Parent.Parent.Config.Notices)
local ShellRules = require(script.Parent.Parent.ShellRules)
local ShellSpot = require(script.Parent.Parent.ShellSpot)
local DataService = require(script.Parent.DataService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local LoginService = require(script.Parent.LoginService)
local PlayerSync = require(script.Parent.PlayerSync)
local QuestService = require(script.Parent.QuestService)
local SkipService = require(script.Parent.SkipService)

local tanks: { [number]: CFrame } = {}
local lastVisit: { [Player]: number } = {}
local serverAt: { [Player]: Vector3 } = {}

local VisitService = {}

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

local function ownerOf(plot: number): Player?
	for _, player in Players:GetPlayers() do
		if SkipService.plotOf(player) == plot then
			return player
		end
	end
	return nil
end

-- Front of a tank, once the map build registers it. Distance stays closed until then.
function VisitService.setTank(plot: number, cf: CFrame)
	if plot ~= plot or plot < 1 or plot > 8 or plot % 1 ~= 0 then
		return
	end
	tanks[plot] = cf
end

-- Records a position this server wrote. Shell distance uses it, not a client-moved root.
function VisitService.note(player: Player, position: Vector3)
	if position.X ~= position.X or position.Y ~= position.Y or position.Z ~= position.Z then
		return
	end
	serverAt[player] = position
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function vec(position: Vector3): ShellSpot.Vec
	return { x = position.X, y = position.Y, z = position.Z }
end

-- Follows a root that stays inside the shell budget for this frame. A farther client move is ignored.
local function track(player: Player, dt: number)
	local authored = serverAt[player]
	local root = rootOf(player)
	if authored == nil or root == nil then
		return
	end
	local nextPos, adopted = ShellSpot.follow(vec(authored), vec(root.Position), dt)
	if adopted then
		serverAt[player] = Vector3.new(nextPos.x, nextPos.y, nextPos.z)
	end
end

local function distance(player: Player, plot: number): number
	local tank = tanks[plot]
	local authored = serverAt[player]
	local root = rootOf(player)
	if tank == nil or authored == nil or root == nil then
		return math.huge
	end
	return ShellSpot.shellDistance(vec(authored), vec(root.Position), vec(tank.Position))
end

-- Teleport to a registered tank. A missing pose or character is rejected and does not count.
function VisitService.visit(player: Player, plot: number)
	if plot ~= plot or plot < 1 or plot > 8 or plot % 1 ~= 0 then
		reject(player)
		return
	end
	local owner = ownerOf(plot)
	if owner == nil then
		reject(player)
		return
	end
	local cf = tanks[plot]
	local character = player.Character
	if cf == nil or character == nil then
		reject(player)
		return
	end
	local now = os.clock()
	local previous = lastVisit[player]
	if previous ~= nil and now - previous < Social.visitCooldownSec then
		reject(player)
		return
	end
	lastVisit[player] = now
	character:PivotTo(cf)
	VisitService.note(player, cf.Position)
	if owner ~= player then
		QuestService.visit(player, plot)
		local Metrics = require(script.Parent.Metrics)
		Metrics.funnel(player, "Visit", 2, true)
	end
end

-- One Shell per owner per voter per UTC day. Counted votes also move the weekly board.
function VisitService.giveShell(player: Player, plot: number)
	if plot ~= plot or plot < 1 or plot > 8 or plot % 1 ~= 0 then
		reject(player)
		return
	end
	local owner = ownerOf(plot)
	if owner == nil or owner == player then
		reject(player)
		return
	end
	local voterData = DataService.view(player)
	if voterData == nil or not DataService.isReady(owner) then
		reject(player)
		return
	end
	local play = voterData.PlaytimeSec + LoginService.sessionPlay(player)
	local away = distance(player, plot)
	local result = DataService.mutatePair(player, owner, function(voter, ownerProfile)
		return ShellRules.give(voter, ownerProfile, {
			now = os.time(),
			voterUserId = player.UserId,
			ownerUserId = owner.UserId,
			distance = away,
			accountAgeDays = player.AccountAge,
			playtimeSec = play,
		})
	end)
	if result ~= "shown" and result ~= "counted" then
		reject(player)
		return
	end
	QuestService.progress(player, "Give Shells", 1)
	QuestService.progress(player, "give 15 Shells", 1)
	local ownerData = DataService.view(owner)
	if ownerData ~= nil then
		local EconomyService = require(script.Parent.EconomyService)
		EconomyService.pushPlayer(owner)
		EconomyService.record("grant", "Shells", 1, ownerData.Stats.ShellsReceived, "Shell", "Give")
		EconomyService.popPlayer()
	end
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "Visit", 3, true)
	PlayerSync.push(owner)
	Net.StateDelta.Fire(player, { shellPlot = plot })
	LeaderboardService.submit(owner)
end

function VisitService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("Visit", function(player: Player, value: any)
		VisitService.visit(player, value.plot)
	end)
	RemoteIngress.bind("GiveShell", function(player: Player, value: any)
		VisitService.giveShell(player, value.plot)
	end)
end

function VisitService.start()
	Players.PlayerRemoving:Connect(function(player)
		lastVisit[player] = nil
		serverAt[player] = nil
	end)
	RunService.Heartbeat:Connect(function(dt)
		for _, player in Players:GetPlayers() do
			track(player, dt)
		end
	end)
end

return VisitService
