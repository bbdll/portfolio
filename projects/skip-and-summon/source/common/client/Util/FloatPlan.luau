--!strict

-- Income float schedule. At most 12 on screen. A low-end device shows fewer.

local FloatPlan = {
	cap = 12,
	lowCap = 4,
	interval = 1,
	life = 0.8,
}

function FloatPlan.limit(low: boolean): number
	if low then
		return FloatPlan.lowCap
	end
	return FloatPlan.cap
end

-- Slot stagger so a full tank does not pop every float on the same frame.
function FloatPlan.stagger(slot: number): number
	local index = math.max(math.floor(slot), 1) - 1
	return (index % FloatPlan.cap) * (FloatPlan.interval / FloatPlan.cap)
end

function FloatPlan.ready(now: number, nextAt: number): boolean
	if now ~= now or nextAt ~= nextAt then
		return false
	end
	return now >= nextAt
end

function FloatPlan.admit(active: number, low: boolean): boolean
	if active ~= active or active < 0 then
		return false
	end
	return active < FloatPlan.limit(low)
end

return FloatPlan
