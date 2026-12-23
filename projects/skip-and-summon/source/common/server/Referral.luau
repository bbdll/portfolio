--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local rules = require(ReplicatedStorage.Shared.Config.Social).referral
local ProfileSchema = require(script.Parent.ProfileSchema)
type Profile = ProfileSchema.ProfileData
local Referral = {}

local function reward(data: Profile)
	data.Items.LuckPotionEarned = math.min(99, data.Items.LuckPotionEarned + rules.luckPotions)
	data.Cosmetics.Owned[rules.trail] = true
	if data.Cosmetics.Trail == "" then
		data.Cosmetics.Trail = rules.trail
	end
end

-- The first valid referral survives a short session. Save the grant before contacting the inviter.
function Referral.qualify(data: Profile, userId: number, inviter: number): boolean
	local social = data.Social
	if social.ReferralDone then
		return false
	end
	if social.Referrer == 0 and inviter > 0 and inviter < 2 ^ 53 and inviter % 1 == 0 and inviter ~= userId then
		social.Referrer = inviter
	end
	if social.Referrer == 0 or social.Referrer == userId or data.PlaytimeSec < rules.playtimeSec then
		return false
	end
	local count = 0
	for _, uid in data.Aquarium.Placed do
		if uid > 0 then
			count += 1
		end
	end
	if count < rules.placed then
		return false
	end
	social.ReferralDone = true
	reward(data)
	return true
end

function Referral.receive(data: Profile, userId: number, invitee: number): boolean
	local social = data.Social
	local key = tostring(invitee)
	if
		invitee <= 0
		or invitee % 1 ~= 0
		or invitee == userId
		or social.ReferralsRewarded >= rules.maxRewards
		or social.ReferredPlayers[key]
	then
		return false
	end
	social.ReferredPlayers[key] = true
	social.ReferralsRewarded += 1
	reward(data)
	return true
end
return Referral
