--!strict

-- GDD §4.6, §7.2, §7.3 and §7.8. Shells are aquarium votes. They are not game likes or favorites.

local gift = {
	senderAccountAgeDays = 30,
	receiverAccountAgeDays = 7,
	playtimeSec = 2 * 60 * 60,
	sendPerDay = 5,
	receivePerDay = 3,
	-- Days since FirstJoin in this experience. Not the Roblox account age.
	mythicInGameDays = 14,
	regiftSec = 7 * 24 * 60 * 60,
	holdSec = 3,
	expireSec = 60,
	outboxCap = 5,
	inboxCap = 50,
	sameServer = true,
	mustBeFriends = true,
}
local announce = {
	rareOneInX = 500,
	globalOneInX = 50000,
	publishIntervalSec = 15,
	showIntervalSec = 20,
	topic = "RareCatch",
	bannerSec = 3,
	secretTintSec = 2,
}
local referral = {
	playtimeSec = 30 * 60,
	placed = 6,
	maxRewards = 10,
	luckPotions = 2,
	trail = "Ripple",
}
local invite = {
	luckText = "Skip with friends: +10% luck each!",
}

table.freeze(gift)
table.freeze(announce)
table.freeze(referral)
table.freeze(invite)

local Social = {
	shellsPerOwnerPerDay = 1,
	shellsGivenPerDay = 10,
	shellDistanceStuds = 30,
	shellMinAccountAgeDays = 7,
	shellMinPlaytimeSec = 15 * 60,
	shellsCountedPerOwnerPerDay = 40,
	visitCooldownSec = 5,
	gift = gift,
	announce = announce,
	referral = referral,
	invite = invite,
	groupLuck = 0.05,
	-- 0 disables the perk. A real Roblox group id turns on IsInGroup (GDD §7.8).
	groupId = 0,
	friendLuckPerFriend = 0.10,
	friendLuckMax = 0.30,
}

table.freeze(Social)
return Social
