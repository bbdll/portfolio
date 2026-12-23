--!strict

-- Pure maps from game reasons to AnalyticsService fields (GDD §9.3).
-- Aquarium income folds for 60 seconds. Throw custom events keep 1 in 5.

local ONBOARDING = {
	"Spawned",
	"PowerLocked",
	"FirstThrow",
	"FirstCatch",
	"FirstPlace",
	"FirstIncome",
	"FirstRare",
	"FirstUpgrade",
	"FirstSlot",
	"DailyClaimed",
	"SocialPrompt",
	"FirstLegendary",
	"Lake2Unlocked",
}

local FUNNELS: { [string]: { string } } = {
	Shop = { "Opened", "ItemViewed", "PromptShown", "Purchased" },
	LakeUnlock = { "GateSeen", "Affordable", "Unlocked", "FirstThrowNewLake" },
	Gift = { "Opened", "Offered", "Accepted" },
	Visit = { "ListOpened", "Visited", "ShellGiven" },
	OfflineReturn = { "CardShown", "Claimed" },
	BloodMoon = { "PhaseSeen", "FirstThrowInPhase", "ShardsSpent" },
}

local QUALITY = {
	PP = true,
	PG = true,
	GG = true,
	GB = true,
	BB = true,
	Plunk = true,
	Over = true,
}

local LAKES = {
	[1] = "Pebble",
	[2] = "Mistwood",
	[3] = "Glacier",
}

local ZONES = {
	Near = true,
	Mid = true,
	Far = true,
	Shore = true,
}

local SETTINGS = {
	Shake = true,
	Music = true,
	SFX = true,
	UI = true,
	ClipCam = true,
	AutoPlace = true,
	Numbers = true,
	Flashes = true,
	Spooky = true,
}

export type EconomyEvent = {
	flow: string,
	currency: string,
	transaction: string,
	sku: string,
	aggregateSec: number?,
}

export type Purse = {
	amount: number,
	balance: number,
	at: number,
}

local MetricsMap = {}

function MetricsMap.onboardingName(step: number): string?
	if step ~= step or step % 1 ~= 0 then
		return nil
	end
	return ONBOARDING[step]
end

function MetricsMap.funnelStep(funnel: string, step: number): string?
	local names = FUNNELS[funnel]
	if names == nil or step ~= step or step % 1 ~= 0 then
		return nil
	end
	return names[step]
end

function MetricsMap.installBucket(days: number): string
	if days ~= days or days <= 0 then
		return "0"
	end
	if days < 2 then
		return "1"
	end
	if days <= 7 then
		return "2-7"
	end
	if days <= 28 then
		return "8-28"
	end
	return "29+"
end

function MetricsMap.takeThrow(index: number): boolean
	return index % 5 == 0
end

local function compact(name: string): string
	return string.gsub(name, "[^%w]", "")
end

-- Lake SKUs stay on the internal lake keys when display names change (17 Dec 2026 rename).
local LAKE_SKU_KEYS: { [string]: string } = {
	["Plinkwillow Lake"] = "Mistwood",
	["Blinkfrost Lake"] = "Glacier",
	["Mistwood Lake"] = "Mistwood",
	["Glacier Mirror"] = "Glacier",
}

local function lakeSku(name: string): string
	local key = LAKE_SKU_KEYS[name]
	if key ~= nil then
		return "Lake_" .. key
	end
	local short = string.gsub(name, " Lake", "")
	short = string.gsub(short, " Pond", "")
	short = string.gsub(short, " Mirror", "")
	return "Lake_" .. compact(short)
end

local function currencyOf(key: string): string
	if key == "Coins" then
		return "Coins"
	end
	if key == "Shards" then
		return "MoonShards"
	end
	if key == "Shells" then
		return "Shells"
	end
	if key == "LuckyBait" then
		return "LuckyBait"
	end
	if string.sub(key, 1, 10) == "LuckPotion" then
		return "LuckPotion"
	end
	if string.sub(key, 1, 9) == "SuperLuck" then
		return "SuperLuck"
	end
	return key
end

local function coinSku(reason: string, sku: string): (string, string, number?)
	if reason == "Aquarium" then
		return "Gameplay", "AquariumIncome", 60
	end
	if reason == "Sell" then
		return "Gameplay", "Sell", nil
	end
	if reason == "Offline" then
		return "TimedReward", "Offline", nil
	end
	if reason == "Login" then
		local day = string.match(sku, "(%d+)") or "1"
		return "TimedReward", "Login_D" .. day, nil
	end
	if reason == "Quest" then
		local weekly = string.find(string.lower(sku), "week", 1, true) ~= nil
		return "TimedReward", if weekly then "Quest_Weekly" else "Quest_Daily", nil
	end
	if reason == "WelcomeSplash" then
		return "Onboarding", "WelcomeSplash", nil
	end
	if reason == "Product" or reason == "IAP" then
		local size = string.match(sku, "^CoinSplash([SML])$")
		if size ~= nil then
			return "IAP", "CoinSplash_" .. size, nil
		end
		return "IAP", if sku ~= "" then sku else "IAP", nil
	end
	if reason == "Code" then
		return "TimedReward", "Code_" .. compact(sku), nil
	end
	if reason == "Stone" or reason == "Launcher" or reason == "Decor" then
		return "Shop", reason .. "_" .. compact(sku), nil
	end
	if reason == "Slot" or reason == "Filter" or reason == "NightLight" then
		return "Shop", reason .. "_" .. compact(sku), nil
	end
	if reason == "Lake" then
		return "Shop", lakeSku(sku), nil
	end
	if reason == "Use" then
		return "Gameplay", "Use", nil
	end
	if reason == "Shell" then
		return "Gameplay", "Shell", nil
	end
	if reason == "Event" then
		return "Shop", "EventShop_" .. compact(sku), nil
	end
	if reason == "Throw" then
		return "Gameplay", "Throw", nil
	end
	if reason == "Fend" then
		return "Gameplay", "RippleFend", nil
	end
	return "Gameplay", if sku ~= "" then compact(sku) else reason, nil
end

-- One economy row. `op` is grant or spend. Aquarium income asks for a 60s fold.
function MetricsMap.economy(op: string, key: string, reason: string, sku: string): EconomyEvent
	local transaction, itemSku, window = coinSku(reason, sku)
	local flow = if op == "spend" then "Sink" else "Source"
	if key == "Shards" and op == "grant" then
		transaction = "Gameplay"
		itemSku = "Throw"
		window = nil
	end
	return {
		flow = flow,
		currency = currencyOf(key),
		transaction = transaction,
		sku = itemSku,
		aggregateSec = window,
	}
end

-- Adds into a 60s purse. A finished window is returned and the purse restarts.
function MetricsMap.fold(purse: Purse?, now: number, amount: number, balance: number, window: number?): (Purse?, Purse?)
	if window == nil or window <= 0 then
		return nil, { amount = amount, balance = balance, at = now }
	end
	if purse == nil then
		return { amount = amount, balance = balance, at = now }, nil
	end
	if now - purse.at >= window then
		local flushed = purse
		return { amount = amount, balance = balance, at = now }, flushed
	end
	purse.amount += amount
	purse.balance = balance
	return purse, nil
end

function MetricsMap.throwQuality(powerZone: string, angleZone: string): string?
	if powerZone == "Overcharge" then
		return "Over"
	end
	if angleZone == "Plunk" then
		return "Plunk"
	end
	local power = if powerZone == "Perfect" then "P" elseif powerZone == "Good" then "G" else "B"
	local angle = if angleZone == "Perfect" then "P" elseif angleZone == "Good" then "G" else "B"
	local code = power .. angle
	if code == "PB" or code == "BG" then
		code = "GB"
	elseif code == "GP" then
		code = "PG"
	elseif code == "BP" then
		code = "BB"
	end
	if QUALITY[code] ~= true then
		return nil
	end
	return code
end

function MetricsMap.lakeName(lakeId: number): string?
	return LAKES[lakeId]
end

function MetricsMap.zoneName(zone: string): string?
	if ZONES[zone] ~= true then
		return nil
	end
	return zone
end

function MetricsMap.variantName(shiny: boolean, huge: boolean): string
	if shiny and huge then
		return "Both"
	end
	if shiny then
		return "Shiny"
	end
	if huge then
		return "Huge"
	end
	return "None"
end

function MetricsMap.settingName(key: string): string?
	if SETTINGS[key] ~= true then
		return nil
	end
	return key
end

function MetricsMap.progression(path: string, level: number, phase: string): boolean
	if level ~= level or level % 1 ~= 0 then
		return false
	end
	if phase ~= "start" and phase ~= "complete" then
		return false
	end
	if path == "Lake" then
		if phase == "start" then
			return level >= 1 and level <= 3
		end
		return level >= 1 and level <= 3
	end
	if path == "Stone" then
		return phase == "complete" and level >= 1 and level <= 8
	end
	if path == "Launcher" then
		return phase == "complete" and level >= 1 and level <= 5
	end
	if path == "Chain" then
		return phase == "complete" and (level == 5 or level == 10 or level == 15 or level == 20 or level == 30)
	end
	if path == "Slots" then
		return phase == "complete" and level >= 7 and level <= 30
	end
	return false
end

local CHAIN_LEVELS = { 5, 10, 15, 20, 30 }

-- UI-open steps the server cannot see. Client steps 2–4 are ignored.
function MetricsMap.clientOpen(funnel: string, step: number): boolean
	if step ~= 1 then
		return false
	end
	return funnel == "Shop" or funnel == "LakeUnlock" or funnel == "Gift" or funnel == "Visit"
end

-- Server calls pass force and may skip a missing prefix. Client calls stay on step 1.
function MetricsMap.recordFunnel(previous: number, funnel: string, step: number, force: boolean): (number?, string?)
	local name = MetricsMap.funnelStep(funnel, step)
	if name == nil then
		return nil, nil
	end
	if force then
		if step <= previous then
			return nil, nil
		end
		return step, name
	end
	if not MetricsMap.clientOpen(funnel, step) or step ~= previous + 1 then
		return nil, nil
	end
	return step, name
end

-- Catch is logged on every validated throw. Throw, and every other custom name, keeps the 1s gate.
function MetricsMap.passCustom(name: string, now: number, previous: number?, gap: number?): boolean
	if name == "Catch" then
		return true
	end
	local window = if gap == nil or gap ~= gap or gap < 0 then 1 else gap
	if previous ~= nil and now - previous < window then
		return false
	end
	return true
end

function MetricsMap.chainCrossed(previous: number, current: number): { number }
	local hit = {}
	for _, level in CHAIN_LEVELS do
		if previous < level and current >= level then
			table.insert(hit, level)
		end
	end
	return hit
end

return MetricsMap
