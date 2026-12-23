--!strict

-- Four boards from Config. Global pages are cached; this-server pages are live (GDD §7.4, §14.8).
-- Writes are coalesced. The throw path only marks a player dirty.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Leaderboards = require(ReplicatedStorage.Shared.Config.Leaderboards)
local BoardScores = require(script.Parent.Parent.BoardScores)
local DataService = require(script.Parent.DataService)
local SkipService = require(script.Parent.SkipService)

type WireRow = { name: string, value: number }

local SCAN_SEC = 30

local cache: { [string]: { WireRow } } = {}
local dirty: { [Player]: boolean } = {}
local written: { [Player]: { [string]: number } } = {}
local wroteAt: { [Player]: { [string]: number } } = {}
local stores: { [string]: OrderedDataStore } = {}

local LeaderboardService = {}

local function clipName(name: string): string
	if utf8.len(name) == nil or name == "" then
		return "Player"
	end
	if #name <= 20 then
		return name
	end
	local out = ""
	for _, codepoint in utf8.codes(name) do
		local piece = utf8.char(codepoint)
		if #out + #piece > 20 then
			break
		end
		out ..= piece
	end
	if out == "" then
		return "Player"
	end
	return out
end

local function ordered(name: string): OrderedDataStore
	local found = stores[name]
	if found == nil then
		found = DataStoreService:GetOrderedDataStore(name)
		stores[name] = found
	end
	return found
end

local function changed(previous: number?, value: number, fractional: boolean): boolean
	if previous == nil then
		return value > 0
	end
	if value == previous then
		return false
	end
	if fractional and previous > 0 then
		return math.abs(value - previous) / previous > Leaderboards.valueChangeFrac
	end
	return true
end

-- True when a store still needs a later try.
local function flush(player: Player, force: boolean): boolean
	local data = DataService.view(player)
	if data == nil then
		return false
	end
	local now = os.time()
	local waiting = false
	local saved = written[player]
	if saved == nil then
		saved = {}
		written[player] = saved
	end
	local times = wroteAt[player]
	if times == nil then
		times = {}
		wroteAt[player] = times
	end
	for boardId = 1, #Leaderboards.list do
		for _, scope in { BoardScores.allTime, BoardScores.weekly } do
			local storeName = BoardScores.storeName(boardId, scope, now)
			local value = BoardScores.score(data, boardId, scope, now)
			if storeName ~= nil and value ~= nil then
				local fractional = boardId == 2 and not force
				if changed(saved[storeName], value, fractional) then
					local at = times[storeName]
					if not force and at ~= nil and os.clock() - at < Leaderboards.flushSec then
						waiting = true
					else
						local key = tostring(player.UserId)
						local ok = pcall(function()
							ordered(storeName):SetAsync(key, value)
						end)
						if ok then
							saved[storeName] = value
							times[storeName] = os.clock()
						else
							waiting = true
						end
					end
				end
			end
		end
	end
	return waiting
end

-- Marks the player. The flush loop and leave hook perform the ordered writes.
function LeaderboardService.submit(player: Player)
	dirty[player] = true
end

local function liveRows(boardId: number): { WireRow }
	local now = os.time()
	local ranked: { BoardScores.RankRow } = {}
	local def = BoardScores.board(boardId)
	local shells = def ~= nil and def.value == "ShellsWeek"
	for _, player in Players:GetPlayers() do
		local data = DataService.view(player)
		if data ~= nil then
			local value = BoardScores.score(data, boardId, BoardScores.server, now)
			if value ~= nil and value > 0 then
				local style = 0
				if shells then
					style = BoardScores.style(data)
				end
				table.insert(ranked, {
					name = clipName(player.DisplayName),
					value = value,
					style = style,
				})
			end
		end
	end
	table.sort(ranked, BoardScores.ahead)
	local rows: { WireRow } = {}
	for _, row in ranked do
		table.insert(rows, {
			name = row.name,
			value = row.value,
		})
	end
	return rows
end

-- Cached global page, or a live this-server page. Does not yield.
function LeaderboardService.page(player: Player, board: number, scope: number, pageIndex: number)
	local rows: { WireRow } = {}
	if scope == BoardScores.server then
		rows = liveRows(board)
	else
		local storeName = BoardScores.storeName(board, scope, os.time())
		if storeName ~= nil then
			rows = cache[storeName] or {}
		end
	end
	local slice: { WireRow } = {}
	local first = pageIndex * Leaderboards.pageSize
	for offset = 1, Leaderboards.pageSize do
		local row = rows[first + offset]
		if row == nil then
			break
		end
		table.insert(slice, row)
	end
	Net.LeaderboardPage.Fire(player, {
		board = board,
		scope = scope,
		page = pageIndex,
		rows = slice,
	})
end

local function refresh()
	local now = os.time()
	local names: { [string]: boolean } = {}
	for boardId = 1, #Leaderboards.list do
		for _, scope in { BoardScores.allTime, BoardScores.weekly } do
			local storeName = BoardScores.storeName(boardId, scope, now)
			if storeName ~= nil then
				names[storeName] = true
			end
		end
	end
	for storeName in names do
		local ok, pages = pcall(function()
			return ordered(storeName):GetSortedAsync(false, Leaderboards.sortedPage)
		end)
		if ok then
			-- pcall's failure type is wider than DataStorePages. Success is a sorted page.
			local sorted = pages :: DataStorePages
			local page = sorted:GetCurrentPage() :: { { key: string, value: number } }
			local ids: { number } = {}
			local scored: { { userId: number, value: number } } = {}
			for _, entry in page do
				local userId = tonumber(entry.key)
				local value = Leaderboards.exactValue(entry.value)
				if userId ~= nil and value ~= nil and value > 0 then
					table.insert(ids, userId)
					table.insert(scored, { userId = userId, value = value })
				end
			end
			local namesById: { [number]: string } = {}
			if #ids > 0 then
				-- any: UserService returns Id, DisplayName, and Username. A failed lookup keeps "Player".
				local userService = game:GetService("UserService") :: any
				local listed, infos = pcall(function()
					return userService:GetUserInfosByUserIdsAsync(ids)
				end)
				if listed and type(infos) == "table" then
					local list = infos :: { { Id: unknown, DisplayName: unknown, Username: unknown } }
					for _, info in list do
						local id = info.Id
						local display = info.DisplayName
						local username = info.Username
						if type(id) == "number" then
							local label = if type(display) == "string" and display ~= ""
								then display
								elseif type(username) == "string" then username
								else "Player"
							namesById[id] = clipName(label)
						end
					end
				end
			end
			local rows: { WireRow } = {}
			for _, row in scored do
				table.insert(rows, {
					name = namesById[row.userId] or "Player",
					value = row.value,
				})
			end
			cache[storeName] = rows
		end
	end
end

function LeaderboardService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("RequestLeaderboard", function(player: Player, value: any)
		LeaderboardService.page(player, value.board, value.scope, value.page)
	end)
end

function LeaderboardService.start()
	SkipService.onThrow(function(player: Player, _note: SkipService.ThrowNote)
		LeaderboardService.submit(player)
	end)
	DataService.beforeLeave(function(player: Player)
		flush(player, true)
		dirty[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
		written[player] = nil
		wroteAt[player] = nil
	end)
	task.spawn(function()
		while true do
			local pending: { Player } = {}
			for player in dirty do
				table.insert(pending, player)
			end
			for _, player in pending do
				if player.Parent ~= Players or not flush(player, false) then
					dirty[player] = nil
				end
			end
			task.wait(SCAN_SEC)
		end
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(Leaderboards.refreshSec)
		end
	end)
end

return LeaderboardService
