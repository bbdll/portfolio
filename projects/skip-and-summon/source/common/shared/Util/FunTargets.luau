--!strict

-- Lake target motion and hit tests, shared by the server (authority) and the client (drawing).
-- A target sits on the thrower's lane at a distance from the dock (studs) and drifts back and forth
-- between its kind's reach band at driftStudsPerSec. Position is a pure function of time.

local FunTargets = {}

export type Live = {
	id: number,
	kind: string,
	frac: number,
	dir: number,
	spawnAt: number,
	endsAt: number,
}

export type KindView = {
	radiusStuds: number,
	minReachFrac: number,
	maxReachFrac: number,
	driftStudsPerSec: number,
}

local function finite(n: number, fallback: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

-- Distance from the dock (studs) at time now.
function FunTargets.distance(target: Live, def: KindView, laneLength: number, now: number): number
	local length = math.max(0, finite(laneLength, 0))
	local lo = def.minReachFrac * length
	local hi = def.maxReachFrac * length
	local start = math.clamp(finite(target.frac, 0), def.minReachFrac, def.maxReachFrac) * length
	local span = hi - lo
	local speed = math.max(0, finite(def.driftStudsPerSec, 0))
	if span <= 0 or speed <= 0 then
		return start
	end
	local travel = speed * math.max(0, finite(now - target.spawnAt, 0))
	local dir = if target.dir < 0 then -1 else 1
	local m = ((start - lo) + dir * travel) % (2 * span)
	if m > span then
		m = 2 * span - m
	end
	return lo + m
end

-- First bounce (1-based) that lands inside the target's radius at time now, or nil.
function FunTargets.hitBy(target: Live, def: KindView, laneLength: number, bounces: { number }, now: number): number?
	if now >= target.endsAt or now < target.spawnAt then
		return nil
	end
	local centre = FunTargets.distance(target, def, laneLength, now)
	for index, dist in bounces do
		local d = finite(dist, -1e9)
		if math.abs(d - centre) <= def.radiusStuds then
			return index
		end
	end
	return nil
end

-- The stone clock includes fast play, slow motion and skipping the slow tail.
function FunTargets.bounced(delay: number, simMs: number): boolean
	return simMs >= math.round(delay * 1000)
end

-- Weighted pick from rows with a weight field. roll is in [0, 1).
function FunTargets.pick<T>(rows: { T }, weightOf: (T) -> number, roll: number): T?
	local total = 0
	for _, row in rows do
		total += math.max(0, weightOf(row))
	end
	if total <= 0 then
		return nil
	end
	local at = math.clamp(finite(roll, 0), 0, 0.999999) * total
	for _, row in rows do
		at -= math.max(0, weightOf(row))
		if at < 0 then
			return row
		end
	end
	return rows[#rows]
end

return FunTargets
