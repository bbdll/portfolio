--!strict

-- GDD §10.2 and §10.3. Roblox product and gamepass ids stay 0 until they exist on the Creator Dashboard.
-- Trail and theme prices are the GDD ranges. A single price is set only where the GDD gives one.

export type PassDef = {
	key: string,
	name: string,
	price: number,
	gamepassId: number,
}

export type ProductDef = {
	key: string,
	name: string,
	price: number?,
	priceMin: number?,
	priceMax: number?,
	productId: number,
	paidRandom: boolean,
	once: boolean?,
	restrictedOnly: boolean?,
	item: string?,
	amount: number?,
	incomeMinutes: number?,
	minCoins: number?,
	trail: string?,
	durationSec: number?,
	mult: number?,
}

local function pass(key: string, name: string, price: number): PassDef
	return { key = key, name = name, price = price, gamepassId = 0 }
end

type ProductExtra = {
	priceMin: number?,
	priceMax: number?,
	once: boolean?,
	restrictedOnly: boolean?,
	item: string?,
	amount: number?,
	incomeMinutes: number?,
	minCoins: number?,
	trail: string?,
	durationSec: number?,
	mult: number?,
}

local EMPTY_EXTRA: ProductExtra = {}

local function product(key: string, name: string, price: number?, paidRandom: boolean, extra: ProductExtra?): ProductDef
	local fields: ProductExtra = if extra == nil then EMPTY_EXTRA else extra
	return {
		key = key,
		name = name,
		price = price,
		priceMin = fields.priceMin,
		priceMax = fields.priceMax,
		productId = 0,
		paidRandom = paidRandom,
		once = fields.once,
		restrictedOnly = fields.restrictedOnly,
		item = fields.item,
		amount = fields.amount,
		incomeMinutes = fields.incomeMinutes,
		minCoins = fields.minCoins,
		trail = fields.trail,
		durationSec = fields.durationSec,
		mult = fields.mult,
	}
end

local passes: { PassDef } = {
	pass("AutoSkip", "Auto Skip", 199),
	pass("TurboSkip", "Turbo Skip", 149),
	pass("ExtraSlots", "+6 Tank Slots", 149),
	pass("DoubleOffline", "Double Offline Cap", 99),
	pass("DoubleCoins", "2x Coins", 249),
	pass("BigBucket", "Big Bucket", 79),
}

local products: { ProductDef } = {
	product("StarterPack", "Starter Pack", 99, true, {
		once = true,
		item = "LuckPotionPaid",
		amount = 3,
		incomeMinutes = 20,
		minCoins = 5000,
		trail = "Starter Ripple",
	}),
	product("RestrictedStarter", "Restricted Starter", 79, false, {
		once = true,
		restrictedOnly = true,
		trail = "Starter Ripple",
	}),
	product(
		"LuckPotion",
		"Luck Potion",
		39,
		true,
		{ item = "LuckPotionPaid", amount = 1, durationSec = 15 * 60, mult = 2 }
	),
	product(
		"SuperLuck",
		"Super Luck",
		99,
		true,
		{ item = "SuperLuckPaid", amount = 1, durationSec = 15 * 60, mult = 3 }
	),
	product("ServerLuck", "Server Luck", 199, true, { durationSec = 10 * 60, mult = 2 }),
	product("CoinSplashS", "Coin Splash S", 49, true, { incomeMinutes = 20, minCoins = 2000 }),
	product("CoinSplashM", "Coin Splash M", 199, true, { incomeMinutes = 120, minCoins = 15000 }),
	product("CoinSplashL", "Coin Splash L", 599, true, { incomeMinutes = 480, minCoins = 60000 }),
	product("TrailRipple", "Ripple", nil, false, { priceMin = 49, priceMax = 149 }),
	product("TrailComet", "Comet", nil, false, { priceMin = 49, priceMax = 149 }),
	product("TrailBubble", "Bubble", nil, false, { priceMin = 49, priceMax = 149 }),
	product("TrailEmber", "Ember", nil, false, { priceMin = 49, priceMax = 149 }),
	product("SplashStarburst", "Starburst", 99, false, nil),
	product("SplashPetal", "Petal", 99, false, nil),
	product("SplashInk", "Ink", 99, false, nil),
	product("ThemeSunsetLagoon", "Sunset Lagoon", nil, false, { priceMin = 99, priceMax = 199 }),
	product("ThemeMidnightNeon", "Midnight Neon", nil, false, { priceMin = 99, priceMax = 199 }),
	product("ThemeCozyCabin", "Cozy Cabin", nil, false, { priceMin = 99, priceMax = 199 }),
}

for _, def in passes do
	table.freeze(def)
end
for _, def in products do
	table.freeze(def)
end
table.freeze(passes)
table.freeze(products)

-- Keys whose Roblox id is still 0. Order is passes, then developer products.
local function missingKeys(): { string }
	local keys: { string } = {}
	for _, def in passes do
		if def.gamepassId < 1 then
			table.insert(keys, def.key)
		end
	end
	for _, def in products do
		if def.productId < 1 then
			table.insert(keys, def.key)
		end
	end
	return keys
end

local function missingWarning(side: string): string?
	local keys = missingKeys()
	if #keys == 0 then
		return nil
	end
	return `{side}: Roblox ids are 0, shop shows Coming soon: {table.concat(keys, ", ")}`
end

local warned = false

local Products = {
	passes = passes,
	products = products,
	privateServerPrice = 50,
	oneTimeKeys = { StarterPack = "StarterPack", RestrictedStarter = "RestrictedStarter" },
	-- GDD §14.6. One compensation per account, times the live event income multiplier.
	-- Not the pack's full coin line. Same number as the Starter Pack minimum.
	oneTimeRepeatFloor = 5000,
	missingKeys = missingKeys,
	missingWarning = missingWarning,
	-- One warn per VM. `already` is the previous flag so tests can prove it fires once.
	takeWarning = function(side: string, already: boolean): (string?, boolean)
		if already then
			return nil, true
		end
		return missingWarning(side), true
	end,
	-- Warns once per VM. Returns the message so startup can prove which keys are still 0.
	warnMissing = function(side: string): string?
		if warned then
			return nil
		end
		warned = true
		local message = missingWarning(side)
		if message ~= nil then
			warn(message)
		end
		return message
	end,
}

table.freeze(Products.oneTimeKeys)
table.freeze(Products)
return Products
