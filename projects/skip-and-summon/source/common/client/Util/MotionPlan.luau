--!strict

-- Open, close, number roll, and press squash. Reduced Flashes or Screen Shake 0 snaps instead of tweening.

local MotionPlan = {
	openSec = 0.16,
	closeSec = 0.12,
	rollSec = 0.5,
	pressSec = 0.18,
	pressScale = 0.94,
	openFrom = 0.98,
}

function MotionPlan.reduced(flashes: number, shake: number): boolean
	return flashes == 1 or shake == 0
end

function MotionPlan.seconds(base: number, reduced: boolean): number
	if reduced or base ~= base or base <= 0 then
		return 0
	end
	return base
end

-- Quad Out sample from `from` toward `to`. `alpha` is 0–1.
function MotionPlan.roll(from: number, to: number, alpha: number): number
	local t = alpha
	if t ~= t then
		t = 1
	end
	t = math.clamp(t, 0, 1)
	local eased = 1 - (1 - t) * (1 - t)
	return from + (to - from) * eased
end

function MotionPlan.scale(pressed: boolean, reduced: boolean): number
	if pressed and not reduced then
		return MotionPlan.pressScale
	end
	return 1
end

return MotionPlan
