--!strict

local RNG = {}

function RNG.new(seed: number?): Random
	if seed ~= nil then
		return Random.new(seed)
	end
	return Random.new()
end

function RNG.uniform(rng: Random, a: number, b: number): number
	return rng:NextNumber(a, b)
end

-- Scenario ids 1..200 stay the labels. The Park-Miller generator's first draw of a small
-- seed sits near 0, so those ids are mixed before they become an RNG seed (GDD §5.9).
function RNG.scenarioSeed(id: number): number
	local x = math.floor(id) % 2147483647
	if x <= 0 then
		x += 2147483646
	end
	x = (x * 1664525 + 1013904223) % 2147483647
	x = (x * 22695477 + 1) % 2147483647
	if x <= 0 then
		x += 2147483646
	end
	return x
end

return RNG
