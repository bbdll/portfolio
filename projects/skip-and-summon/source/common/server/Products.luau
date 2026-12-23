--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyService = require(script.Parent.Services.EconomyService)
local ReceiptHandler = require(script.Parent.ReceiptHandler)
local Formulas = require(ReplicatedStorage.Shared.Util.Formulas)
local ProductConfig = require(ReplicatedStorage.Shared.Config.Products)

type ProductGrant = ReceiptHandler.ProductGrant
type GrantDraft = ReceiptHandler.GrantDraft
type ProductDef = ProductConfig.ProductDef

export type ProductHandler = {
	key: string,
	grant: ProductGrant,
	paidRandom: boolean,
}

local ITEM_CAP = 99

local function applyItems(draft: GrantDraft, key: string, amount: number)
	local items = draft.Items :: { [string]: number }
	local current = items[key]
	if current == nil then
		current = 0
	end
	local wallet = { n = current }
	if not EconomyService:grant(wallet, "n", amount) then
		error(`rejected item grant {key}`)
	end
	if wallet.n > ITEM_CAP then
		error(`item cap {key}`)
	end
	items[key] = wallet.n
	EconomyService.record("grant", key, amount, wallet.n, "IAP", "Potion_IAP")
end

local function creditCoins(draft: GrantDraft, amount: number, sku: string)
	local wallet = { Coins = draft.Coins }
	if not EconomyService.credit(wallet, "Coins", amount, "Product", sku) then
		error("rejected coin grant")
	end
	draft.Coins = wallet.Coins
end

local function applyIncome(draft: GrantDraft, minutes: number, floorAmount: number, sku: string)
	creditCoins(draft, Formulas.incomeMinutes(draft.IncomePerSec, minutes, floorAmount), sku)
end

-- GDD §14.6. The published floor times the live event multiplier, not the pack coin line.
local function repeatAmount(draft: GrantDraft): number
	local mult = draft.EventMult
	if type(mult) ~= "number" or mult ~= mult or mult <= 0 or mult == math.huge then
		mult = 1
	end
	return math.floor(ProductConfig.oneTimeRepeatFloor * mult + 1e-9)
end

local function applyTrail(draft: GrantDraft, trailName: string)
	draft.Cosmetics.Owned[trailName] = true
	draft.Cosmetics.Trail = trailName
end

local function onceOwned(draft: GrantDraft, key: string): boolean
	return draft.OneTime[key] == true
end

local function markOnce(draft: GrantDraft, key: string)
	draft.OneTime[key] = true
end

-- GDD §14.6. One payout per account across every one-time pack.
-- Any true flag counts, so saves keyed by pack stay valid. Later receipts pay nothing.
local function alreadyCompensated(flags: { [string]: boolean }): boolean
	for _, paid in flags do
		if paid == true then
			return true
		end
	end
	return false
end

local function compensate(draft: GrantDraft, def: ProductDef)
	if alreadyCompensated(draft.OneTimeComp) then
		return
	end
	creditCoins(draft, repeatAmount(draft), def.key)
	draft.OneTimeComp[def.key] = true
end

local function paidPotion(itemKey: string): (ProductDef) -> ProductGrant
	return function(def: ProductDef): ProductGrant
		local amount = def.amount or 1
		return function(draft: GrantDraft)
			applyItems(draft, itemKey, amount)
		end
	end
end

local function incomeProduct(def: ProductDef): ProductGrant
	local minutes = def.incomeMinutes or 0
	local floorAmount = def.minCoins or 0
	local sku = def.key
	return function(draft: GrantDraft)
		applyIncome(draft, minutes, floorAmount, sku)
	end
end

local function cosmetic(slot: string): (ProductDef) -> ProductGrant
	return function(def: ProductDef): ProductGrant
		return function(draft: GrantDraft)
			draft.Cosmetics.Owned[def.key] = true
			if slot == "Trail" then
				draft.Cosmetics.Trail = def.name
			elseif slot == "Splash" then
				draft.Cosmetics.Splash = def.name
			else
				draft.Cosmetics.Theme = def.name
			end
		end
	end
end

local builders: { [string]: (ProductDef) -> ProductGrant } = {
	StarterPack = function(def: ProductDef): ProductGrant
		local amount = def.amount or 3
		local itemKey = def.item or "LuckPotionPaid"
		local trailName = def.trail
		local minutes = def.incomeMinutes or 0
		local floorAmount = def.minCoins or 0
		return function(draft: GrantDraft)
			if onceOwned(draft, def.key) then
				compensate(draft, def)
				return
			end
			applyItems(draft, itemKey, amount)
			if trailName ~= nil then
				applyTrail(draft, trailName)
			end
			applyIncome(draft, minutes, floorAmount, def.key)
			markOnce(draft, def.key)
		end
	end,
	RestrictedStarter = function(def: ProductDef): ProductGrant
		local trailName = def.trail
		return function(draft: GrantDraft)
			if onceOwned(draft, def.key) then
				compensate(draft, def)
				return
			end
			if trailName ~= nil then
				applyTrail(draft, trailName)
			end
			markOnce(draft, def.key)
		end
	end,
	LuckPotion = paidPotion("LuckPotionPaid"),
	SuperLuck = paidPotion("SuperLuckPaid"),
	ServerLuck = function(_def: ProductDef): ProductGrant
		return function(draft: GrantDraft)
			local id = draft.PurchaseId
			if draft.ServerLuck[id] == nil then
				draft.ServerLuck[id] = {
					state = "Pending",
					activatedAt = 0,
					endsAt = 0,
				}
			end
		end
	end,
	CoinSplashS = incomeProduct,
	CoinSplashM = incomeProduct,
	CoinSplashL = incomeProduct,
	TrailRipple = cosmetic("Trail"),
	TrailComet = cosmetic("Trail"),
	TrailBubble = cosmetic("Trail"),
	TrailEmber = cosmetic("Trail"),
	SplashStarburst = cosmetic("Splash"),
	SplashPetal = cosmetic("Splash"),
	SplashInk = cosmetic("Splash"),
	ThemeSunsetLagoon = cosmetic("Theme"),
	ThemeMidnightNeon = cosmetic("Theme"),
	ThemeCozyCabin = cosmetic("Theme"),
}

local Products = {}

local function validId(productId: number): boolean
	return productId == productId and productId % 1 == 0 and productId >= 0
end

-- Every config row has a grant. Only a positive Creator Dashboard id is callable. 0 stays unpublished.
function Products.compile(rows: { ProductDef }): { [number]: ProductHandler }
	local byId: { [number]: ProductHandler } = {}
	for _, def in rows do
		local build = builders[def.key]
		if build == nil then
			error(`no grant registered for product {def.key}`)
		end
		local productId = def.productId
		if not validId(productId) then
			error(`invalid developer product id for {def.key}`)
		end
		if productId == 0 then
			continue
		end
		if byId[productId] ~= nil then
			error(`duplicate developer product id {productId}`)
		end
		byId[productId] = {
			key = def.key,
			grant = build(def),
			paidRandom = def.paidRandom == true,
		}
	end
	return byId
end

function Products.handlers(): { [number]: ProductHandler }
	return Products.compile(ProductConfig.products)
end

function Products.definedCount(): number
	return #ProductConfig.products
end

return Products
