--!strict

-- Boost inputs for one throw. Server Luck is gated per thrower; the other multipliers are not (GDD §5.6, §10.4).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Luck = require(ReplicatedStorage.Shared.Util.Luck)

export type BoostProfile = {
	Boosts: {
		Earned: { [string]: number },
		Paid: { [string]: number },
	},
}

export type Sources = {
	goldenTide: boolean?,
	serverLuck: boolean?,
	friendMult: number?,
	groupMult: number?,
	eventId: number?,
	adminServerLuck: number?,
	nightMult: number?,
}

local LiveLuck = {}

local function potionFactor(pool: { [string]: number }): number
	local best = 1
	if (pool.LuckPotion or 0) > 0 then
		best = Boosts.luckPotion.mult
	end
	if (pool.SuperLuck or 0) > 0 then
		best = math.max(best, Boosts.superLuck.mult)
	end
	return best
end

-- Blood Moon stays on the event row. Admin Golden Tide is ×3 server luck, not a second multiplier.
local function eventMultiplier(eventId: number?): number
	if eventId == Events.byId[1].id then
		return Events.byId[1].luckMult
	end
	return 1
end

-- Admin Golden Tide is passed in from setAdmin. Event id 2 is not read off the Blood Moon byte.
local function adminFrom(value: number?): number?
	if type(value) ~= "number" or value ~= value or value < 1 or value == math.huge then
		return nil
	end
	return value
end

-- `canPaid` is this throw's policy decision. Nil sources are the idle defaults.
function LiveLuck.boostInput(data: BoostProfile, canPaid: boolean, sources: Sources?): Luck.BoostInput
	local src: Sources = if sources ~= nil then sources else {}
	local friendMult = src.friendMult
	local groupMult = src.groupMult
	return {
		earnedPotion = potionFactor(data.Boosts.Earned),
		paidPotion = potionFactor(data.Boosts.Paid),
		canReceivePaidLuck = canPaid,
		paidEligible = canPaid,
		luckyBait = (data.Boosts.Earned.LuckyBait or 0) > 0,
		goldenTide = src.goldenTide == true,
		serverLuck = src.serverLuck == true,
		adminServerLuck = adminFrom(src.adminServerLuck),
		friendMult = if friendMult ~= nil then friendMult else 1,
		groupMult = if groupMult ~= nil then groupMult else 1,
		eventMult = eventMultiplier(src.eventId),
		nightMult = src.nightMult,
	}
end

return LiveLuck
