--!strict

-- Signs a Details quote before a paid prompt. Odds for both qualities are sent first.
-- A stale fingerprint, a bad sum, or a policy other than eligible refuses the prompt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local ProductConfig = require(ReplicatedStorage.Shared.Config.Products)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local World = require(ReplicatedStorage.Shared.Config.World)
local Luck = require(ReplicatedStorage.Shared.Util.Luck)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local Notices = require(script.Parent.Parent.Config.Notices)
local LiveLuck = require(script.Parent.Parent.Pipeline.LiveLuck)
local PetRules = require(script.Parent.Parent.PetRules)
local FunRules = require(script.Parent.Parent.FunRules)
local QuoteBook = require(script.Parent.Parent.QuoteBook)
local QuoteOdds = require(script.Parent.Parent.QuoteOdds)
local WorldClock = require(script.Parent.Parent.WorldClock)
local BoostService = require(script.Parent.BoostService)
local DataService = require(script.Parent.DataService)
local PolicyGate = require(script.Parent.PolicyGate)
local RemoteIngress = require(script.Parent.RemoteIngress)

type Spec = QuoteBook.Spec
type OutcomeRow = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	probability: number,
}
type ChainOdds = QuoteOdds.ChainOdds

type Signed = {
	id: number,
	fingerprint: string,
	productIndex: number,
}

type LastThrow = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	zone: string,
}

type Built = {
	fingerprint: string,
	luckBefore: number,
	luckAfter: number,
	cosmetic: boolean,
	unchanged: boolean,
	reference: { OutcomeRow },
	last: { OutcomeRow }?,
	refSum: number,
	lastSum: number?,
}

local PAGE = 32
local ZONES = { Near = true, Mid = true, Far = true, Shore = true }

local quotes: { [Player]: Signed } = {}
local lastThrow: { [Player]: LastThrow } = {}
local nextId = 1

local QuoteService = {}

local function productAt(index: number): ProductConfig.ProductDef?
	if index ~= index or index % 1 ~= 0 or index < 1 or index > #ProductConfig.products then
		return nil
	end
	return ProductConfig.products[index]
end

local function boostSignature(
	data: { Boosts: { Earned: { [string]: number }, Paid: { [string]: number } } },
	sources: BoostService.Sources
): string
	local earned = data.Boosts.Earned
	local paid = data.Boosts.Paid
	local function on(value: number?): string
		return if (value or 0) > 0 then "1" else "0"
	end
	return table.concat({
		on(earned.LuckyBait),
		on(earned.LuckPotion),
		on(earned.SuperLuck),
		on(paid.LuckPotion),
		on(paid.SuperLuck),
		if sources.goldenTide then "1" else "0",
		if sources.serverLuck then "1" else "0",
		string.format("%.3f", sources.friendMult),
		string.format("%.3f", sources.groupMult),
		tostring(sources.eventId or 0),
	}, ",")
end

local function withProduct(input: Luck.BoostInput, key: string): Luck.BoostInput
	local copy = table.clone(input)
	if key == "LuckPotion" or key == "StarterPack" then
		copy.paidPotion = math.max(copy.paidPotion or 1, 2)
	elseif key == "SuperLuck" then
		copy.paidPotion = math.max(copy.paidPotion or 1, 3)
	elseif key == "ServerLuck" then
		copy.serverLuck = true
	end
	return copy
end

local function oneIn(luck: number, index: number): number
	local odds = Luck.tierOdds(luck)
	local probability = odds[index] or 0
	if probability <= 0 then
		return 0
	end
	local value = math.floor(1 / probability + 0.5)
	if value > 1000000 then
		return 1000000
	end
	return value
end

local function tierIndex(name: string): number
	if name == "Legendary" then
		return 5
	end
	if name == "Mythic" then
		return 6
	end
	return 7
end

local function variantOf(shiny: boolean, huge: boolean): number
	if shiny and huge then
		return 3
	end
	if shiny then
		return 1
	end
	if huge then
		return 2
	end
	return 0
end

local function pageCount(count: number): number
	if count <= 0 then
		return 0
	end
	return math.ceil(count / PAGE)
end

local function sendPages(player: Player, quoteId: number, quality: number, rows: { OutcomeRow })
	local pages = pageCount(#rows)
	for page = 1, pages do
		local slice = {}
		local first = (page - 1) * PAGE + 1
		local lastIndex = math.min(page * PAGE, #rows)
		for index = first, lastIndex do
			local row = rows[index]
			local mut0 = row.muts[1] or 0
			local mut1 = row.muts[2] or 0
			if mut0 < 0 or mut0 > 255 then
				mut0 = 0
			end
			if mut1 < 0 or mut1 > 255 then
				mut1 = 0
			end
			local probability = row.probability
			if probability ~= probability or probability < 0 or probability == math.huge then
				probability = 0
			end
			table.insert(slice, {
				creatureId = row.creatureId,
				mut0 = mut0,
				mut1 = mut1,
				variant = variantOf(row.shiny, row.huge),
				probability = probability,
			})
		end
		Net.QuoteRows.Fire(player, {
			quoteId = quoteId,
			quality = quality,
			page = page,
			pages = pages,
			rows = slice,
		})
	end
end

local function rememberThrow(player: Player, steps: number, perfectSteps: number, bestChain: number, zone: string)
	if steps ~= steps or perfectSteps ~= perfectSteps or bestChain ~= bestChain then
		return
	end
	if steps < 0 or perfectSteps < 0 or bestChain < 0 or ZONES[zone] ~= true then
		return
	end
	lastThrow[player] = {
		steps = steps,
		perfectSteps = perfectSteps,
		bestChain = bestChain,
		zone = zone,
	}
end

-- Builds both qualities. Nil when the player may not see this product.
function QuoteService.build(player: Player, productIndex: number): Built?
	local def = productAt(productIndex)
	local data = DataService.view(player)
	if def == nil or data == nil then
		return nil
	end
	local canPaid = PolicyGate.canBuyPaidRandom(player)
	if def.paidRandom and not canPaid then
		return nil
	end
	if def.restrictedOnly == true and canPaid then
		return nil
	end
	local lake = Lakes.byId[data.Lakes.Current]
	local stone = Stones.byId[data.Gear.Stone]
	local launcher = Launchers.byId[data.Gear.Launcher]
	if lake == nil or stone == nil or launcher == nil then
		return nil
	end
	local now = os.time()
	local weatherId = WorldClock.weatherId(now)
	local weatherDef = World.weathers[weatherId + 1]
	local surgingId = WorldClock.surging(lake.id, now) or 0
	local eventId = WorldClock.luckEventId(now) or 0
	-- Night event multipliers, so the quoted odds match the throw.
	local nightMods = WorldClock.nightMods(now)
	local pity = nightMods.night and player:GetAttribute(Night.pityAttribute) == true
	local sources = BoostService.sourcesFor(player)
	local before = LiveLuck.boostInput(data, canPaid, sources)
	local after = withProduct(before, def.key)
	local wind = if weatherDef ~= nil then weatherDef.windMult else nil
	if nightMods.windMult ~= 1 then
		wind = (wind or 1) * nightMods.windMult
	end
	local stoneLuck = stone.luck * PetRules.luckMult(data, nightMods.night) * FunRules.luckMult(data)
	local power = launcher.power * PetRules.powerMult(data)
	local reference = QuoteOdds.referenceChain({
		retention = stone.retention,
		luck = stoneLuck,
		grip = stone.grip,
	}, {
		power = power,
		luck = launcher.luck,
	}, {
		length = lake.length,
	}, wind)
	local throwLuck = Luck.throwLuck(reference, { luck = stoneLuck }, { luck = launcher.luck })
	local luckBefore = math.min(lake.luckCap, throwLuck * Luck.boostMult(before))
	local luckAfter = math.min(lake.luckCap, throwLuck * Luck.boostMult(after))
	local rain = weatherDef ~= nil and (weatherDef.mutationMult or 1) > 1
	local shinyMult = (if weatherDef ~= nil then weatherDef.shinyMult or 1 else 1) * nightMods.shinyMult
	local hugeMult = (if weatherDef ~= nil then weatherDef.hugeMult or 1 else 1) * nightMods.hugeMult
	local surging = if surgingId > 0 then surgingId else nil
	local event = if eventId > 0 then eventId else nil
	local referenceRows = QuoteOdds.rows(
		reference,
		luckAfter,
		lake.id,
		rain,
		surging,
		event,
		shinyMult,
		hugeMult,
		nightMods.mutationMult,
		nightMods.nightMutationChance,
		nightMods.night,
		pity
	)
	local stored = lastThrow[player]
	local lastRows: { OutcomeRow }? = nil
	local lastSum: number? = nil
	if stored ~= nil then
		local lastChain: ChainOdds = {
			steps = stored.steps,
			perfectSteps = stored.perfectSteps,
			bestChain = stored.bestChain,
			zone = stored.zone,
		}
		local lastLuck = Luck.throwLuck(lastChain, { luck = stoneLuck }, { luck = launcher.luck })
		local lastAfter = math.min(lake.luckCap, lastLuck * Luck.boostMult(after))
		lastRows = QuoteOdds.rows(
			lastChain,
			lastAfter,
			lake.id,
			rain,
			surging,
			event,
			shinyMult,
			hugeMult,
			nightMods.mutationMult,
			nightMods.nightMutationChance,
			nightMods.night,
			pity
		)
		lastSum = QuoteOdds.sum(lastRows)
	end
	local spec: Spec = {
		lakeId = lake.id,
		weatherId = weatherId,
		surgingId = surgingId,
		eventId = eventId,
		luckCap = lake.luckCap,
		stoneId = stone.id,
		launcherId = launcher.id,
		boost = boostSignature(data, sources) .. `:{stoneLuck}:{power}`,
		productKey = def.key,
		night = WorldClock.nightSignature(now) .. (if pity then ":pity" else ""),
	}
	local cosmetic = def.restrictedOnly == true
	local unchanged = QuoteBook.capNote(QuoteBook.changesLuck(def.key), luckBefore, luckAfter)
	return {
		fingerprint = QuoteBook.fingerprint(spec),
		luckBefore = luckBefore,
		luckAfter = luckAfter,
		cosmetic = cosmetic,
		unchanged = unchanged,
		reference = referenceRows,
		last = lastRows,
		refSum = QuoteOdds.sum(referenceRows),
		lastSum = lastSum,
	}
end

local function sumsOk(built: Built): boolean
	if not QuoteBook.sumsToOne(built.refSum) then
		return false
	end
	if built.lastSum ~= nil and not QuoteBook.sumsToOne(built.lastSum) then
		return false
	end
	if pageCount(#built.reference) > 255 then
		return false
	end
	if built.last ~= nil and pageCount(#built.last) > 255 then
		return false
	end
	return true
end

-- Owned one-time packs and unpublished ids never reach a prompt. The client shows the notice.
local function denyPrompt(player: Player, productIndex: number): boolean
	local def = productAt(productIndex)
	if def == nil then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return true
	end
	local data = DataService.view(player)
	local owned = data ~= nil and data.OneTime[def.key] == true
	local gate = QuoteBook.promptGate(def.productId, def.once == true, owned, data ~= nil)
	if gate == "ok" then
		return false
	end
	local code = Notices.Rejected
	if gate == "owned" then
		code = Notices.AlreadyOwned
	elseif gate == "unpublished" then
		code = Notices.Unpublished
	end
	Net.Notice.Fire(player, { code = code })
	return true
end

-- Builds the quote for this product. Nil when the player may not see it.
function QuoteService.issue(player: Player, productIndex: number): boolean
	if denyPrompt(player, productIndex) then
		return false
	end
	local built = QuoteService.build(player, productIndex)
	if built == nil or not sumsOk(built) then
		Net.Notice.Fire(player, { code = if built == nil then Notices.Rejected else Notices.QuoteStale })
		return false
	end
	local id = nextId
	nextId += 1
	if nextId > 4294967295 then
		nextId = 1
	end
	quotes[player] = {
		id = id,
		fingerprint = built.fingerprint,
		productIndex = productIndex,
	}
	local def = productAt(productIndex)
	local productId = if def == nil then 0 else def.productId
	if productId < 0 then
		productId = 0
	end
	local lastPages = if built.last == nil then 0 else pageCount(#built.last)
	Net.Quote.Fire(player, {
		productIndex = productIndex,
		quoteId = id,
		productId = productId,
		heading = QuoteBook.heading(built.unchanged, built.cosmetic),
		detail = QuoteBook.tierLine(built.luckBefore, built.luckAfter),
		legendaryBefore = oneIn(built.luckBefore, tierIndex("Legendary")),
		legendaryAfter = oneIn(built.luckAfter, tierIndex("Legendary")),
		mythicBefore = oneIn(built.luckBefore, tierIndex("Mythic")),
		mythicAfter = oneIn(built.luckAfter, tierIndex("Mythic")),
		secretBefore = oneIn(built.luckBefore, tierIndex("Secret")),
		secretAfter = oneIn(built.luckAfter, tierIndex("Secret")),
		referencePages = pageCount(#built.reference),
		lastPages = lastPages,
	})
	sendPages(player, id, 0, built.reference)
	if built.last ~= nil then
		sendPages(player, id, 1, built.last)
	end
	return true
end

-- The prompt is allowed only for the quote the server just signed.
function QuoteService.confirm(player: Player, productIndex: number, quoteId: number): boolean
	if denyPrompt(player, productIndex) then
		return false
	end
	local signed = quotes[player]
	local def = productAt(productIndex)
	if signed == nil or def == nil or signed.id ~= quoteId or signed.productIndex ~= productIndex then
		Net.Notice.Fire(player, { code = Notices.QuoteStale })
		return false
	end
	local status = PolicyGate.recheck(player)
	if not QuoteBook.allowPrompt(status, def.paidRandom == true, def.restrictedOnly == true) then
		Net.Notice.Fire(player, { code = Notices.QuoteStale })
		return false
	end
	local built = QuoteService.build(player, productIndex)
	local shown = 0
	if built ~= nil and sumsOk(built) then
		shown = 1
	end
	local fingerprint = if built == nil then "" else built.fingerprint
	local decision = QuoteBook.decide(signed.fingerprint, fingerprint, shown)
	if decision ~= "ok" then
		Net.Notice.Fire(player, { code = Notices.QuoteStale })
		return false
	end
	if def.productId < 1 then
		Net.Notice.Fire(player, { code = Notices.Unpublished })
		return false
	end
	Net.PurchasePrompt.Fire(player, {
		productIndex = productIndex,
		quoteId = quoteId,
		productId = def.productId,
	})
	local Metrics = require(script.Parent.Metrics)
	Metrics.funnel(player, "Shop", 3, true)
	return true
end

function QuoteService.noteThrow(player: Player, steps: number, perfectSteps: number, bestChain: number, zone: string)
	rememberThrow(player, steps, perfectSteps, bestChain, zone)
end

function QuoteService.init()
	RemoteIngress.bind("RequestQuote", function(player: Player, value: { productIndex: number })
		QuoteService.issue(player, value.productIndex)
	end)
	RemoteIngress.bind("ConfirmQuote", function(player: Player, value: { productIndex: number, quoteId: number })
		QuoteService.confirm(player, value.productIndex, value.quoteId)
	end)
end

function QuoteService.start()
	local SkipService = require(script.Parent.SkipService)
	SkipService.onThrow(function(player, note)
		QuoteService.noteThrow(player, note.steps, note.perfectSteps, note.chain, note.zone)
	end)
	Players.PlayerRemoving:Connect(function(player)
		quotes[player] = nil
		lastThrow[player] = nil
	end)
end

return QuoteService
