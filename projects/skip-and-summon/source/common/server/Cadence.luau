--!strict

-- Throw cadence, meter gap, and remote-flood thresholds from Config/AntiCheat.

local Thresholds = require(script.Parent.Config.AntiCheat)

local Cadence = {}

function Cadence.flightSec(bounces: number, speed: number): number
	local count = bounces
	if count ~= count or count < 0 then
		count = 0
	end
	local pace = speed
	if pace ~= pace or pace <= 0 or pace == math.huge then
		pace = 1
	end
	return (Thresholds.minFlightBaseSec + Thresholds.minFlightPerBounceSec * count) / pace
end

-- True when a throw was accepted before the flight clock allows the next one.
function Cadence.tooFast(elapsed: number, bounces: number, speed: number): boolean
	if elapsed ~= elapsed or elapsed < 0 then
		return true
	end
	return elapsed + 1e-6 < Cadence.flightSec(bounces, speed)
end

-- True when the angle tap arrived inside the 120 ms meter gap.
function Cadence.impossibleGap(gapSec: number): boolean
	if gapSec ~= gapSec then
		return true
	end
	return gapSec < Thresholds.lockAngleMinGapSec
end

function Cadence.flooding(hits: number): boolean
	return hits >= Thresholds.floodKickAfter
end

return Cadence
