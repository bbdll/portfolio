--!strict

-- Aquarium votes. A Shell is not a game like and not a favorite (GDD §4.6).
-- Counted votes need a 7-day-old account and 15 minutes of play. The tank counter still moves for the rest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social = require(ReplicatedStorage.Shared.Config.Social)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

export type ShellContext = {
	now: number,
	voterUserId: number,
	ownerUserId: number,
	distance: number,
	accountAgeDays: number,
	playtimeSec: number,
}

local ShellRules = {}

local function finiteId(id: number): boolean
	return id == id and id > 0 and id ~= math.huge and id % 1 == 0
end

local function roll(data: Profile, today: number, week: number)
	if data.Social.ShellDay ~= today then
		data.Social.ShellDay = today
		data.Social.ShellsToday = {}
		data.Social.CountedToday = 0
	end
	if data.Stats.ShellsWeekId ~= week then
		data.Stats.ShellsWeekId = week
		data.Stats.ShellsWeek = 0
	end
end

local function givenToday(map: { [string]: boolean }): number
	local count = 0
	for _, on in map do
		if on then
			count += 1
		end
	end
	return count
end

-- One Shell from voter to owner. "counted" updates the weekly board. "shown" only updates the tank counter.
function ShellRules.give(voter: Profile, owner: Profile, ctx: ShellContext): string
	if not finiteId(ctx.voterUserId) or not finiteId(ctx.ownerUserId) or ctx.voterUserId == ctx.ownerUserId then
		return "reject"
	end
	if ctx.now ~= ctx.now or ctx.now < 0 or ctx.now == math.huge then
		return "reject"
	end
	if ctx.distance ~= ctx.distance or ctx.distance < 0 or ctx.distance == math.huge then
		return "reject"
	end
	if ctx.distance > Social.shellDistanceStuds then
		return "reject"
	end
	local today = TimeUtil.dayId(ctx.now)
	local week = TimeUtil.weekId(ctx.now)
	roll(voter, today, week)
	roll(owner, today, week)
	local ownerKey = tostring(ctx.ownerUserId)
	if voter.Social.ShellsToday[ownerKey] == true then
		return "reject"
	end
	if givenToday(voter.Social.ShellsToday) >= Social.shellsGivenPerDay then
		return "reject"
	end
	voter.Social.ShellsToday[ownerKey] = true
	voter.Stats.ShellsGiven += 1
	owner.Stats.ShellsReceived += 1

	local ageOk = ctx.accountAgeDays == ctx.accountAgeDays
		and ctx.accountAgeDays ~= math.huge
		and ctx.accountAgeDays >= Social.shellMinAccountAgeDays
	local playOk = ctx.playtimeSec == ctx.playtimeSec
		and ctx.playtimeSec ~= math.huge
		and ctx.playtimeSec >= Social.shellMinPlaytimeSec
	if not ageOk or not playOk then
		return "shown"
	end
	if owner.Social.CountedToday >= Social.shellsCountedPerOwnerPerDay then
		return "shown"
	end
	owner.Social.CountedToday += 1
	owner.Stats.ShellsWeek += 1
	return "counted"
end

return ShellRules
