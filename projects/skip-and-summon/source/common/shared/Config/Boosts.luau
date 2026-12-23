--!strict

-- GDD §5.6. boostMult is capped at ×10. Paid and earned potion timers are separate.

local luckyBait = { mult = 1.5, durationSec = 10 * 60, cap = 99 }
local luckPotion = { mult = 2, durationSec = 15 * 60, price = 39, cap = 99 }
local superLuck = { mult = 3, durationSec = 15 * 60, price = 99, cap = 99 }
local goldenTide = { mult = 2, durationSec = 3 * 60, points = 300, friendPoints = 2 }
local serverLuck = { mult = 2, durationSec = 10 * 60, price = 199 }
local friend = { perFriend = 0.10, maxBonus = 0.30 }
local group = { bonus = 0.05 }

table.freeze(luckyBait)
table.freeze(luckPotion)
table.freeze(superLuck)
table.freeze(goldenTide)
table.freeze(serverLuck)
table.freeze(friend)
table.freeze(group)

local Boosts = {
	cap = 10,
	luckyBait = luckyBait,
	luckPotion = luckPotion,
	superLuck = superLuck,
	goldenTide = goldenTide,
	serverLuck = serverLuck,
	friend = friend,
	group = group,
	eventMult = 1.5,
	-- Within one pool the highest eligible potion applies and the lower timer pauses.
	potionsWithinPool = "highest",
	paidPausesWhenIneligible = true,
	tideAndServer = "higher",
}

table.freeze(Boosts)
return Boosts
