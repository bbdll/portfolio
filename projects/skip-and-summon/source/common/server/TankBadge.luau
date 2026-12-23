--!strict

-- Neighbour income badges. A changed rate sends at once when the gap has
-- elapsed, and stays dirty so a change inside the gap still goes out later.

local TankBadge = {}

export type Memory = {
	rate: number?,
	at: number,
	dirty: boolean,
}

function TankBadge.fresh(): Memory
	return {
		rate = nil,
		at = -1,
		dirty = false,
	}
end

-- `gap` is seconds. `at < 0` means nothing has been sent yet.
function TankBadge.step(mem: Memory, rate: number, now: number, gap: number): (Memory, boolean)
	local previous = mem.rate
	local changed = previous == nil or math.abs((previous :: number) - rate) > 1e-4
	local dirty = mem.dirty or changed
	if not dirty then
		return mem, false
	end
	if mem.at >= 0 and now - mem.at < gap then
		return {
			rate = previous,
			at = mem.at,
			dirty = true,
		}, false
	end
	return {
		rate = rate,
		at = now,
		dirty = false,
	}, true
end

return TankBadge
