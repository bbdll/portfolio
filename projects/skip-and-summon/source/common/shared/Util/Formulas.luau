--!strict

-- Geometric coin costs. Charged coins round half to even after the multiply (GDD §5.4).

local Formulas = {}

local function roundHalfEven(n: number): number
	local floor = math.floor(n + 1e-8)
	local frac = n - floor
	if frac < 1e-8 then
		return floor
	end
	if frac > 0.5 + 1e-8 then
		return floor + 1
	elseif frac < 0.5 - 1e-8 then
		return floor
	end
	if floor % 2 == 0 then
		return floor
	end
	return floor + 1
end

-- Cost of step `level` (1-based) on base × growth^(level − 1).
function Formulas.stepCost(base: number, growth: number, level: number): number
	return roundHalfEven(base * growth ^ (level - 1))
end

-- Sum of steps 1 through `levels`.
function Formulas.totalCost(base: number, growth: number, levels: number): number
	local total = 0
	for level = 1, levels do
		total += Formulas.stepCost(base, growth, level)
	end
	return total
end

-- Minutes of aquarium income, not below `floorAmount`. GDD §8.2.
function Formulas.incomeMinutes(incomePerSec: number, minutes: number, floorAmount: number): number
	local earned = math.floor(incomePerSec * 60 * minutes)
	if earned < floorAmount then
		return floorAmount
	end
	return earned
end

return Formulas
