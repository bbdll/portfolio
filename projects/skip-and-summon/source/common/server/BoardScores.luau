--!strict

-- The four boards in Config/Leaderboards. Weekly stores append the Saturday 15:00 week id (GDD §7.4, §14.8).
-- Values are exact integers below 2^53 so the f64 wire value round-trips. Gifted catches are not scored here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Leaderboards = require(ReplicatedStorage.Shared.Config.Leaderboards)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local ProfileSchema = require(script.Parent.ProfileSchema)
local TankRate = require(script.Parent.TankRate)

type Profile = ProfileSchema.ProfileData

local SCOPE_ALL = 0
local SCOPE_WEEK = 1
local SCOPE_SERVER = 2

local byId: { [number]: Leaderboards.BoardDef } = {}
for _, def in Leaderboards.list do
	byId[def.id] = def
end

local BoardScores = {}

BoardScores.allTime = SCOPE_ALL
BoardScores.weekly = SCOPE_WEEK
BoardScores.server = SCOPE_SERVER

function BoardScores.board(id: number): Leaderboards.BoardDef?
	return byId[id]
end

-- Ordered-store name for a global scope. This-server pages are not written to ODS.
function BoardScores.storeName(boardId: number, scope: number, now: number): string?
	local def = byId[boardId]
	if def == nil or now ~= now or now < 0 or now == math.huge then
		return nil
	end
	local week = tostring(TimeUtil.weekId(now))
	if scope == SCOPE_WEEK then
		if def.weeklyStore == nil then
			return nil
		end
		return def.weeklyStore .. week
	end
	if scope == SCOPE_ALL then
		return def.store
	end
	return nil
end

local function weekChain(data: Profile, now: number): number
	if data.Stats.WeekId ~= TimeUtil.weekId(now) then
		return 0
	end
	return data.Stats.WeekBestChain
end

local function weekRarest(data: Profile, now: number): number
	if data.Stats.WeekId ~= TimeUtil.weekId(now) then
		return 0
	end
	return data.Stats.WeekRarestLog
end

local function weekShells(data: Profile, now: number): number
	if data.Stats.ShellsWeekId ~= TimeUtil.weekId(now) then
		return 0
	end
	return data.Stats.ShellsWeek
end

-- Floor of placed income × filter. The 2× Coins pass and temporary boosts stay out.
function BoardScores.aquariumValue(data: Profile): number
	local rate = TankRate.logoutRate(data)
	if rate ~= rate or rate < 0 or rate == math.huge then
		return 0
	end
	return math.floor(rate)
end

-- Nil when that board does not have this scope. Otherwise an exact integer, or nil if it cannot ride f64.
function BoardScores.score(data: Profile, boardId: number, scope: number, now: number): number?
	local def = byId[boardId]
	if def == nil or now ~= now or now < 0 or now == math.huge then
		return nil
	end
	local value: number? = nil
	if def.value == "BestChain" then
		if scope == SCOPE_WEEK then
			value = weekChain(data, now)
		elseif scope == SCOPE_ALL or scope == SCOPE_SERVER then
			value = data.Stats.BestChain
		end
	elseif def.value == "RarestLog" then
		if scope == SCOPE_WEEK then
			value = weekRarest(data, now)
		elseif scope == SCOPE_ALL or scope == SCOPE_SERVER then
			value = data.Stats.RarestLog
		end
	elseif def.value == "AquariumValue" then
		if scope == SCOPE_ALL or scope == SCOPE_SERVER then
			value = BoardScores.aquariumValue(data)
		end
	elseif def.value == "ShellsWeek" then
		if scope == SCOPE_WEEK or scope == SCOPE_SERVER then
			value = weekShells(data, now)
		end
	end
	if value == nil then
		return nil
	end
	return Leaderboards.exactValue(value)
end

-- Style is the sum of placed decor. It breaks ties on the weekly Shells board (GDD §7.4).
function BoardScores.style(data: Profile): number
	local total = 0
	for _, id in data.Aquarium.Decor do
		if type(id) == "number" and id == id and id > 0 and id % 1 == 0 then
			for _, def in Aquarium.decor do
				if def.id == id then
					total += def.style
					break
				end
			end
		end
	end
	return total
end

export type RankRow = {
	name: string,
	value: number,
	style: number,
}

-- Higher score, then higher Style, then display name. Equal Shells with different Style do not tie.
function BoardScores.ahead(a: RankRow, b: RankRow): boolean
	if a.value ~= b.value then
		return a.value > b.value
	end
	if a.style ~= b.style then
		return a.style > b.style
	end
	return a.name < b.name
end

return BoardScores
