--!strict

-- Mythic gifts use days since FirstJoin in this experience (GDD §7.2), not Roblox account age.

local Social = require(script.Parent.Parent.Config.Social)

local DAY_SEC = 24 * 60 * 60

local GiftGate = {}

function GiftGate.mythicEligible(firstJoin: number, now: number): boolean
	if type(firstJoin) ~= "number" or type(now) ~= "number" then
		return false
	end
	if firstJoin ~= firstJoin or now ~= now or firstJoin <= 0 or now < firstJoin then
		return false
	end
	local need = Social.gift.mythicInGameDays * DAY_SEC
	return now - firstJoin >= need
end

function GiftGate.bothMythicEligible(senderJoin: number, receiverJoin: number, now: number): boolean
	return GiftGate.mythicEligible(senderJoin, now) and GiftGate.mythicEligible(receiverJoin, now)
end

return GiftGate
