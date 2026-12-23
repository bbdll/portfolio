--!strict

-- Session playtime. The watermark is the `os.clock()` second already claimed.
-- A second flush recomputes unsaved time from that watermark, so the same gap is not added twice.

export type Clock = {
	joinedAt: number,
	watermark: number,
}

local PlaytimeClock = {}

-- Starts the session clock. The watermark begins at `now`, so unsaved time is 0.
function PlaytimeClock.start(now: number): Clock
	return {
		joinedAt = now,
		watermark = now,
	}
end

-- Whole seconds since join that this clock has not claimed yet.
function PlaytimeClock.unsaved(clock: Clock, now: number): number
	if now ~= now or now == math.huge or clock.joinedAt ~= clock.joinedAt or clock.watermark ~= clock.watermark then
		return 0
	end
	local elapsed = math.floor(now - clock.joinedAt)
	local committed = math.floor(clock.watermark - clock.joinedAt)
	if elapsed < 0 then
		elapsed = 0
	end
	if committed < 0 then
		committed = 0
	end
	if elapsed < committed then
		return 0
	end
	return elapsed - committed
end

-- Claims the watermark up to `now` and returns the seconds this flush may add, plus the previous watermark.
-- A second call at the same `now` returns 0 because the watermark already moved.
function PlaytimeClock.claim(clock: Clock, now: number): (number, number)
	local previous = clock.watermark
	local extra = PlaytimeClock.unsaved(clock, now)
	if extra <= 0 then
		return 0, previous
	end
	local elapsed = math.floor(now - clock.joinedAt)
	if elapsed < 0 then
		elapsed = 0
	end
	clock.watermark = clock.joinedAt + elapsed
	return extra, previous
end

-- Gives a failed write back, unless a later flush already moved the watermark forward.
function PlaytimeClock.release(clock: Clock, claimedTo: number, previous: number)
	if clock.watermark == claimedTo then
		clock.watermark = previous
	end
end

return PlaytimeClock
