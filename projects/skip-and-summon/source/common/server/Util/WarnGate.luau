--!strict

-- Collapses repeated remote warnings into one line per window.

export type Bucket = {
	count: number,
	windowStart: number,
}

export type Gate = { [string]: Bucket }

local WarnGate = {}

-- 1 warns this event. A number above 1 is the count just rolled out of the window. Nil stays quiet.
function WarnGate.note(gate: Gate, key: string, now: number, windowSec: number): number?
	local row = gate[key]
	if row == nil or now - row.windowStart >= windowSec then
		local repeated = if row ~= nil then row.count else 0
		gate[key] = { count = 1, windowStart = now }
		if repeated > 1 then
			return repeated
		end
		return 1
	end
	row.count += 1
	return nil
end

function WarnGate.clearPrefix(gate: Gate, prefix: string)
	for key in gate do
		if string.sub(key, 1, #prefix) == prefix then
			gate[key] = nil
		end
	end
end

return WarnGate
