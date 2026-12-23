--!strict

-- Leaderboard page view. Boards and scopes follow GDD §7.4. The server owns the scores.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Leaderboards = require(ReplicatedStorage.Shared.Config.Leaderboards)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local MenuRow = require(script.Parent.MenuRow)

type Row = MenuRow.Row

export type PageRow = {
	name: string,
	value: number,
}

local LeaderboardModel = {}

local SCOPES: { [number]: { number } } = {
	[1] = { 0, 1, 2 },
	[2] = { 0, 2 },
	[3] = { 0, 1, 2 },
	[4] = { 1, 2 },
}

function LeaderboardModel.boards(): { { id: number, name: string } }
	local out: { { id: number, name: string } } = {}
	for _, def in Leaderboards.list do
		table.insert(out, { id = def.id, name = def.name })
	end
	return out
end

-- All-time is 0, weekly is 1, this server is 2. A board only lists the scopes it stores.
function LeaderboardModel.scopes(boardId: number): { number }
	local list = SCOPES[boardId]
	if list == nil then
		return { 0, 2 }
	end
	return list
end

function LeaderboardModel.scopeLabel(scope: number): string
	if scope == 2 then
		return Strings.leaderboards.server
	end
	if scope == 1 then
		return Strings.leaderboards.weekly
	end
	return Strings.leaderboards.global
end

-- Loading until the page arrives. Three seconds with no page is an error.
function LeaderboardModel.status(
	requestedAt: number,
	now: number,
	arrived: boolean,
	count: number,
	failed: boolean
): string
	if failed then
		return "error"
	end
	if not arrived then
		if now ~= now or requestedAt ~= requestedAt or now - requestedAt >= 3 then
			return "error"
		end
		return "loading"
	end
	if count <= 0 then
		return "empty"
	end
	return "ready"
end

-- Aquarium Value uses the coin suffix. Other boards show the stored integer.
function LeaderboardModel.valueText(boardId: number, value: number): string
	if value ~= value or value < 0 or value == math.huge then
		return ""
	end
	if boardId == 2 then
		return Format.short(value)
	end
	return tostring(math.floor(value))
end

function LeaderboardModel.rows(boardId: number, scope: number, status: string, page: { PageRow }): { Row }
	local rows: { Row } = {}
	for _, id in LeaderboardModel.scopes(boardId) do
		local label = LeaderboardModel.scopeLabel(id)
		local mark = if id == scope then `{label} ✓` else label
		table.insert(rows, MenuRow.make(`scope:{id}`, mark, "", true, false, ""))
	end
	if status == "loading" then
		table.insert(rows, MenuRow.make("lb:loading", Strings.leaderboards.loading, "", false, false, ""))
		return rows
	end
	if status == "error" then
		table.insert(rows, MenuRow.make("lb:error", Strings.leaderboards.error, "", false, false, ""))
		table.insert(rows, MenuRow.make("lb:retry", Strings.leaderboards.retry, "", true, false, ""))
		return rows
	end
	if status == "empty" or #page == 0 then
		table.insert(rows, MenuRow.make("lb:empty", Strings.leaderboards.empty, "", false, false, ""))
		return rows
	end
	for index, row in page do
		local value = LeaderboardModel.valueText(boardId, row.value)
		table.insert(rows, MenuRow.make(`lb:{index}`, `{index}. {row.name}`, value, false, false, ""))
	end
	return rows
end

return LeaderboardModel
