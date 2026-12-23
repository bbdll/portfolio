--!strict

-- Fills the hub SurfaceGui boards from the same pages LeaderboardService already sends.
-- One request at a time so the cap-2 leaderboard bucket can accept every board.

local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Leaderboards = require(ReplicatedStorage.Shared.Config.Leaderboards)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local BoardSchedule = require(script.Parent.Parent.Util.BoardSchedule)
local LeaderboardModel = require(script.Parent.Parent.Util.LeaderboardModel)

type PageRow = LeaderboardModel.PageRow
type Job = BoardSchedule.Job

local BOARDS = {
	{ id = 1, name = "Board_LongestChain" },
	{ id = 2, name = "Board_AquariumValue" },
	{ id = 3, name = "Board_RarestCatch" },
	{ id = 4, name = "Board_TopAquariums" },
}

local WorldBoardController = {}

local serverMode = false

local function paint(boardId: number, name: string, rows: { PageRow })
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		return
	end
	local host = map:FindFirstChild(name, true)
	if host == nil then
		return
	end
	local board = host:FindFirstChild("Board", true)
	if board == nil then
		return
	end
	local sign = board:FindFirstChild("Sign")
	if sign == nil then
		return
	end
	local lines = sign:FindFirstChild("Lines")
	if lines == nil then
		return
	end
	for index = 1, Leaderboards.pageSize do
		local label = lines:FindFirstChild(`Row{index}`)
		if label ~= nil and label:IsA("TextLabel") then
			local row = rows[index]
			if row == nil then
				label.Text = ""
			else
				local value = LeaderboardModel.valueText(boardId, row.value)
				label.Text = `{index}. {row.name}  {value}`
			end
		end
	end
end

function WorldBoardController.init() end

function WorldBoardController.start()
	Net.LeaderboardPage.On(function(page)
		if page.page ~= 0 or page.scope ~= BoardSchedule.scope(page.board, serverMode) then
			return
		end
		for _, board in BOARDS do
			if board.id == page.board then
				paint(board.id, board.name, page.rows)
			end
		end
	end)
	local queue: { Job } = {}
	local lastSent = -1
	local function fill()
		if #queue > 0 then
			return
		end
		for _, job in BoardSchedule.requests(serverMode) do
			table.insert(queue, job)
		end
	end
	fill()
	task.spawn(function()
		while true do
			if BoardSchedule.menuBusy() then
				lastSent = os.clock()
				task.wait(0.2)
			elseif #queue == 0 then
				task.wait(Leaderboards.refreshSec)
				fill()
			elseif BoardSchedule.ready(lastSent, os.clock(), false) then
				if BoardSchedule.menuBusy() then
					lastSent = os.clock()
					task.wait(0.2)
				else
					local job = table.remove(queue, 1)
					if job ~= nil then
						Net.RequestLeaderboard.Fire({
							board = job.board,
							scope = job.scope,
							page = job.page,
						})
						lastSent = os.clock()
					end
					task.wait(BoardSchedule.gap)
				end
			else
				task.wait(0.2)
			end
		end
	end)
end

return WorldBoardController
