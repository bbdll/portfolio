--!strict

-- A stale quote stays closed for buying until the player asks to review it.

local QuoteLatch = {}

-- Power, Angle, and Boot can request or prompt. Flight, Await, and Reveal cannot.
function QuoteLatch.allows(phase: string): boolean
	return phase == "Power" or phase == "Angle" or phase == "Boot"
end

function QuoteLatch.request(phase: string): boolean
	return QuoteLatch.allows(phase)
end

-- Redraw cannot turn Buy back on while the latch is set.
function QuoteLatch.buyActive(stale: boolean, refReady: boolean, lastReady: boolean, submitted: boolean): boolean
	if stale or submitted then
		return false
	end
	return refReady and lastReady
end

-- A page that arrives after QuoteStale does not restore the old odds.
function QuoteLatch.present(stale: boolean, odds: string, compare: string): (string, string)
	if stale then
		return "", ""
	end
	return odds, compare
end

return QuoteLatch
