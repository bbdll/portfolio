--!strict

-- UTC day, week, and rotation slots. Week ids change on Saturday 15:00 UTC (GDD §8.6, §14.2).
-- Unix day 0 is Thursday 1970-01-01, so the first boundary is +2 days + 15 hours.

local DAY = 86400
local WEEK = 7 * DAY
local WEEK_OFFSET = 2 * DAY + 15 * 3600

local TimeUtil = {}

-- Whole UTC days since 1970-01-01. The id changes at 00:00 UTC.
function TimeUtil.dayId(unixSec: number): number
	return math.floor(unixSec / DAY)
end

-- Weeks since the first Saturday 15:00 UTC boundary. The id changes at that hour, not at midnight.
function TimeUtil.weekId(unixSec: number): number
	return math.floor((unixSec - WEEK_OFFSET) / WEEK)
end

-- Index of the rotation bucket that contains `unixSec`. Weather uses 1200, Surging uses 7200.
function TimeUtil.slot(unixSec: number, periodSec: number): number
	return math.floor(unixSec / periodSec)
end

return TimeUtil
