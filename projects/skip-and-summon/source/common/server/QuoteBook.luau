--!strict

-- Signed Details quotes. A prompt needs the same fingerprint and a distribution that sums to 1.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Luck = require(ReplicatedStorage.Shared.Util.Luck)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local SUM_EPSILON = 1e-4

export type Spec = {
	lakeId: number,
	weatherId: number,
	surgingId: number,
	eventId: number,
	luckCap: number,
	stoneId: number,
	launcherId: number,
	boost: string,
	productKey: string,
	-- Night phase and running happening (WorldClock.nightSignature). Nil reads as day.
	night: string?,
}

local LUCK_PRODUCT = {
	LuckPotion = true,
	SuperLuck = true,
	ServerLuck = true,
	StarterPack = true,
}

local QuoteBook = {}

-- Paid luck products. Coin Splash and trails do not move L.
function QuoteBook.changesLuck(key: string): boolean
	return LUCK_PRODUCT[key] == true
end

-- Cap sentence only when a luck product leaves post-cap L unchanged.
function QuoteBook.capNote(changesLuck: boolean, before: number, after: number): boolean
	if not changesLuck then
		return false
	end
	if before ~= before or after ~= after or before == math.huge or after == math.huge then
		return false
	end
	return math.abs(after - before) <= 1e-6
end

-- "ok" may prompt. "owned" and "unpublished" and "closed" must not.
-- Id 0 is unpublished. An owned one-time pack is refused before the prompt.
function QuoteBook.promptGate(productId: number, once: boolean, owned: boolean, dataReady: boolean): string
	if productId ~= productId or productId % 1 ~= 0 or productId < 1 then
		return "unpublished"
	end
	if once then
		if not dataReady then
			return "closed"
		end
		if owned then
			return "owned"
		end
	end
	return "ok"
end

-- Paid-random prompts need a fresh eligible policy. A failed lookup never prompts.
function QuoteBook.allowPrompt(status: string, paidRandom: boolean, restrictedOnly: boolean): boolean
	if status == "failed" then
		return false
	end
	if paidRandom then
		return status == "eligible"
	end
	if restrictedOnly then
		return status == "restricted"
	end
	return status == "eligible"
end

function QuoteBook.fingerprint(spec: Spec): string
	return `{spec.productKey}|{spec.lakeId}|{spec.weatherId}|{spec.surgingId}|{spec.eventId}|{spec.luckCap}|{spec.stoneId}|{spec.launcherId}|{spec.boost}|{spec.night or "d:0"}`
end

function QuoteBook.sumsToOne(sum: number): boolean
	if sum ~= sum or sum == math.huge or sum < 0 then
		return false
	end
	return math.abs(sum - 1) <= SUM_EPSILON
end

function QuoteBook.stale(saved: string, current: string): boolean
	return saved ~= current
end

-- "ok" allows the prompt. "stale" and "sum" both refuse it.
function QuoteBook.decide(saved: string, current: string, sum: number): string
	if QuoteBook.stale(saved, current) then
		return "stale"
	end
	if not QuoteBook.sumsToOne(sum) then
		return "sum"
	end
	return "ok"
end

local function oneIn(probability: number): number
	if probability ~= probability or probability <= 0 then
		return 0
	end
	local value = 1 / probability
	if value >= 1e9 then
		return 1000000000
	end
	return math.floor(value + 0.5)
end

local function tierP(luck: number, index: number): number
	local odds = Luck.tierOdds(luck)
	return odds[index] or 0
end

-- Tier line from §3.2. The full outcome list is checked separately and must sum to 100%.
function QuoteBook.tierLine(before: number, after: number): string
	local parts = {}
	for _, rarity in Rarities.list do
		if rarity.tier == "Legendary" or rarity.tier == "Mythic" or rarity.tier == "Secret" then
			local left = oneIn(tierP(before, rarity.index))
			local right = oneIn(tierP(after, rarity.index))
			table.insert(parts, `{rarity.tier}: 1 in {left} → 1 in {right}`)
		end
	end
	return table.concat(parts, " · ")
end

-- GDD §2.7 heading. Unchanged post-cap luck adds the cap sentence. A trail adds the cosmetic sentence.
function QuoteBook.heading(unchanged: boolean, cosmetic: boolean): string
	local text = "If your next throw matches this quality"
	if cosmetic then
		text ..= ". The trail does not change odds"
	elseif unchanged then
		text ..= ". No change: luck is already at the cap"
	end
	return text
end

return QuoteBook
