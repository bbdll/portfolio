--!strict

-- World boards request one page at a time. Scope 0 is global, 1 is weekly, 2 is this server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Leaderboards = require(ReplicatedStorage.Shared.Config.Leaderboards)
local LeaderboardModel = require(script.Parent.LeaderboardModel)

export type Job = {
	board: number,
	scope: number,
	page: number,
}

local BoardSchedule = {}

-- Two seconds refills one token of the cap-2, 0.5/s leaderboard bucket.
BoardSchedule.gap = 2

local menuBusy = false

function BoardSchedule.setMenuBusy(on: boolean)
	menuBusy = on
end

function BoardSchedule.menuBusy(): boolean
	return menuBusy
end

-- Default is global, or weekly for Top Aquariums. `server` toggles to this server.
function BoardSchedule.scope(boardId: number, server: boolean): number
	local scopes = LeaderboardModel.scopes(boardId)
	if server then
		for _, id in scopes do
			if id == 2 then
				return 2
			end
		end
	end
	if boardId == 4 then
		for _, id in scopes do
			if id == 1 then
				return 1
			end
		end
	end
	for _, id in scopes do
		if id == 0 then
			return 0
		end
	end
	return scopes[1] or 0
end

function BoardSchedule.requests(server: boolean): { Job }
	local jobs: { Job } = {}
	for _, def in Leaderboards.list do
		table.insert(jobs, {
			board = def.id,
			scope = BoardSchedule.scope(def.id, server),
			page = 0,
		})
	end
	return jobs
end

-- False while a menu page is in flight, or until `gap` has passed since the last send.
function BoardSchedule.ready(lastSent: number, now: number, busy: boolean): boolean
	if busy then
		return false
	end
	if lastSent < 0 then
		return true
	end
	return now - lastSent >= BoardSchedule.gap
end

return BoardSchedule
