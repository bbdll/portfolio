--!strict

-- Which banner a catch or a chain record uses (GDD §7.3). Kinds match the Announce remote.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social = require(ReplicatedStorage.Shared.Config.Social)

local AnnounceRules = {}

-- Secret wins over the global threshold. Mythic and 1-in-50,000 are global. Legendary and 1-in-500 stay on the server.
function AnnounceRules.kind(tier: string, oneInX: number): string?
	if oneInX ~= oneInX or oneInX < 0 or oneInX == math.huge then
		oneInX = 0
	end
	if tier == "Secret" then
		return "Secret"
	end
	if tier == "Mythic" or oneInX >= Social.announce.globalOneInX then
		return "Global"
	end
	if tier == "Legendary" or oneInX >= Social.announce.rareOneInX then
		return "Rare"
	end
	return nil
end

-- log10(oneInX) × 1000, the same integer CatchToAquarium stores.
function AnnounceRules.kindFromLog(tier: string, oneInXLog: number): string?
	if oneInXLog ~= oneInXLog or oneInXLog <= 0 or oneInXLog == math.huge then
		return AnnounceRules.kind(tier, 0)
	end
	local one = 10 ^ (oneInXLog / 1000)
	return AnnounceRules.kind(tier, one)
end

function AnnounceRules.publishesGlobal(kind: string): boolean
	return kind == "Global" or kind == "Secret"
end

-- A longer chain than the server mark, including the first one (previous 0).
function AnnounceRules.chainRecord(previous: number, chain: number): boolean
	if previous ~= previous or chain ~= chain or previous == math.huge or chain == math.huge then
		return false
	end
	if chain <= 0 then
		return false
	end
	return chain > previous
end

-- True when `interval` seconds have passed since `last`. `last` 0 means nothing has been sent yet.
function AnnounceRules.allow(now: number, last: number, interval: number): boolean
	if last <= 0 then
		return true
	end
	return now - last >= interval
end

return AnnounceRules
