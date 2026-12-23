--!strict

-- One non-Secret creature per lake per 2h UTC slot (GDD §8.4). The mix is pure so
-- every server shows the same Surging creature for the same lake and time.

local Creatures = require(script.Parent.Parent.Config.Creatures)
local World = require(script.Parent.Parent.Config.World)
local TimeUtil = require(script.Parent.TimeUtil)

local Surging = {}

local MOD = 2147483647

local function mix(slot: number, lakeId: number): number
	local x = (slot * 10007 + lakeId * 100003 + 17) % MOD
	if x < 0 then
		x += MOD
	end
	x = (x * 48271) % MOD
	if x < 0 then
		x += MOD
	end
	return x
end

local function candidates(lakeId: number): { number }
	local ids: { number } = {}
	for _, def in Creatures.list do
		if def.lake == lakeId and def.tier ~= "Secret" then
			table.insert(ids, def.id)
		end
	end
	return ids
end

-- Wire id of the Surging creature, or nil when that lake has no eligible roster.
function Surging.creatureId(lakeId: number, unixSec: number): number?
	if unixSec ~= unixSec or unixSec < 0 or unixSec == math.huge then
		unixSec = 0
	end
	local ids = candidates(lakeId)
	if #ids == 0 then
		return nil
	end
	local slot = TimeUtil.slot(unixSec, World.surgingPeriodSec)
	local index = (mix(slot, lakeId) % #ids) + 1
	return ids[index]
end

-- Unix time when the current 2h slot ends.
function Surging.endsAt(unixSec: number): number
	if unixSec ~= unixSec or unixSec < 0 or unixSec == math.huge then
		unixSec = 0
	end
	local slot = TimeUtil.slot(unixSec, World.surgingPeriodSec)
	return (slot + 1) * World.surgingPeriodSec
end

-- Three MVP lake ids, in lake order, for the World remote's surging array.
function Surging.roster(unixSec: number): { number }
	return {
		Surging.creatureId(1, unixSec) or 0,
		Surging.creatureId(2, unixSec) or 0,
		Surging.creatureId(3, unixSec) or 0,
	}
end

return Surging
