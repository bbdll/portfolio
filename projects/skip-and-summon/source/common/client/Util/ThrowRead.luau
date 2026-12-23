--!strict

-- Counts skips, perfects, and the longest perfect chain on a throw result.

export type Bounce = {
	perfect: boolean,
}

local ZONES = { "Near", "Mid", "Far", "Shore" }

local ThrowRead = {}

function ThrowRead.zoneName(zoneId: number): string
	local name = ZONES[zoneId]
	if name == nil then
		return "Near"
	end
	return name
end

function ThrowRead.tally(events: { Bounce }): (number, number, number)
	local skips = #events
	local perfects = 0
	local best = 0
	local run = 0
	for _, event in events do
		if event.perfect then
			perfects += 1
			run += 1
			if run > best then
				best = run
			end
		else
			run = 0
		end
	end
	return skips, perfects, best
end

return ThrowRead
