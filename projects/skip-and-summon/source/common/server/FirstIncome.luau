--!strict

-- Step 6 runs after the profile lock is released. A coin grant inside mutate must not call it.

local FirstIncome = {}

-- True when this aquarium tick added at least one whole coin.
function FirstIncome.due(amount: number): boolean
	return amount == amount and amount >= 1 and amount ~= math.huge
end

-- `locked` is true while the caller's mutate still holds the player lock.
function FirstIncome.afterUnlock(amount: number, locked: boolean, step: (number) -> boolean): boolean
	if locked or not FirstIncome.due(amount) then
		return false
	end
	return step(6)
end

return FirstIncome
