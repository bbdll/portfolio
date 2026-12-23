--!strict

-- Gift confirm timing and the friend recheck (GDD §7.2). Reserve waits for the hold.
-- A failed friend check does not release the reservation and does not grant the creature.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social = require(ReplicatedStorage.Shared.Config.Social)
local GiftRules = require(script.Parent.GiftRules)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

local GiftHold = {}

-- True once `clock` is at least `holdSec` after the offer was armed. `clock` is `os.clock()`.
function GiftHold.ready(armedAt: number, clock: number): boolean
	if armedAt ~= armedAt or clock ~= clock or armedAt == math.huge or clock == math.huge then
		return false
	end
	return clock - armedAt >= Social.gift.holdSec
end

-- Reserves only after the hold. An early confirm leaves `reserve` unset.
function GiftHold.confirm(
	sender: Profile,
	transferId: string,
	uid: number,
	toUserId: number,
	armedAt: number,
	clock: number,
	reserveAt: number
): boolean
	if not GiftHold.ready(armedAt, clock) then
		return false
	end
	return GiftRules.reserve(sender, transferId, uid, toUserId, reserveAt)
end

-- Both players must still be friends. Either failure refuses the accept.
function GiftHold.mayAccept(senderFriends: boolean, receiverFriends: boolean): boolean
	return senderFriends == true and receiverFriends == true
end

-- Delivers only when both friend checks pass. A refusal does not release and does not grant.
function GiftHold.accept(
	sender: Profile,
	recipient: Profile,
	transferId: string,
	now: number,
	byName: string,
	bigBucket: boolean,
	senderFriends: boolean,
	receiverFriends: boolean
): number?
	if not GiftHold.mayAccept(senderFriends, receiverFriends) then
		return nil
	end
	return GiftRules.deliver(sender, recipient, transferId, now, byName, bigBucket)
end

return GiftHold
