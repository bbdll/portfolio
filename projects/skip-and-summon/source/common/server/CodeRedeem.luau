--!strict

-- One redemption per account. Rewards are bait only. Likes and favorites are never read.

local EconomyService = require(script.Parent.Services.EconomyService)

local ITEM_CAP = 99

export type Reward = {
	code: string,
	luckyBait: number,
}

export type Profile = {
	Coins: number,
	Items: {
		LuckyBait: number,
	},
	Codes: { [string]: boolean },
}

local CodeRedeem = {}

-- Grants the catalog reward once. Unknown, reused, and empty codes do nothing.
function CodeRedeem.apply(data: Profile, code: string, catalog: { [string]: Reward }): boolean
	if type(code) ~= "string" or string.match(code, "^[A-Z0-9]+$") == nil or #code > 20 then
		return false
	end
	if data.Codes[code] == true then
		return false
	end
	local reward = catalog[code]
	if reward == nil or reward.luckyBait <= 0 then
		return false
	end
	local have = data.Items.LuckyBait
	if have ~= have or have < 0 then
		have = 0
	end
	local room = ITEM_CAP - have
	if room < reward.luckyBait then
		return false
	end
	local wallet = { LuckyBait = have }
	if not EconomyService.credit(wallet, "LuckyBait", reward.luckyBait, "Code", code) then
		return false
	end
	data.Items.LuckyBait = wallet.LuckyBait
	data.Codes[code] = true
	return true
end

return CodeRedeem
