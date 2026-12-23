--!strict

-- Fail closed. A missing flag is not "allowed".

local PolicyDecision = {}

export type Status = "eligible" | "restricted" | "failed"

function PolicyDecision.fromRestricted(restricted: boolean?): Status
	if restricted == nil then
		return "failed"
	end
	if restricted then
		return "restricted"
	end
	return "eligible"
end

-- A decline still releases the reservation when the trade lookup fails. Accept stays closed.
function PolicyDecision.allowGift(accept: boolean, trade: Status): boolean
	if not accept then
		return true
	end
	return trade == "eligible"
end

return PolicyDecision
