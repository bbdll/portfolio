--!strict

-- Reveal card from the server catch. Odds are the wire log, never a client roll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Income = require(ReplicatedStorage.Shared.Util.Income)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)

local CreatureLook = require(script.Parent.CreatureLook)
local Presentation = require(script.Parent.Presentation)

export type Held = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	slot: number,
	lake: number,
}

export type Placement = {
	slot: number?,
	weakestSlot: number?,
	weakestRate: number?,
	bucketCount: number,
	tankFull: boolean,
	canSwap: boolean,
}

export type Card = {
	name: string,
	rarityLabel: string,
	borderHex: string,
	fillHex: string,
	mutLine: string,
	odds: string,
	incomeText: string,
	sellText: string,
	sellAsk: string,
	sellCoins: number,
	placeText: string,
	keepText: string,
	showReplay: boolean,
	revealSec: number,
	cardMs: number,
	actionsMs: number,
	shake: boolean,
	newIndex: string?,
	autoText: string?,
	canPlace: boolean,
	canSell: boolean,
	includeMythic: boolean,
	slot: number?,
	weakestSlot: number?,
	tankFull: boolean,
	tankText: string?,
	canSwap: boolean,
}

local RevealView = {}

local RARITY_LABEL = {
	Common = Strings.reveal.common,
	Uncommon = Strings.reveal.uncommon,
	Rare = Strings.reveal.rare,
	Epic = Strings.reveal.epic,
	Legendary = Strings.reveal.legendary,
	Mythic = Strings.reveal.mythic,
	Secret = Strings.reveal.secret,
}

-- #RRGGBB to 0–255 channels.
function RevealView.rgb(hex: string): (number, number, number)
	local body = string.gsub(hex, "^#", "")
	local r = tonumber(string.sub(body, 1, 2), 16) or 0
	local g = tonumber(string.sub(body, 3, 4), 16) or 0
	local b = tonumber(string.sub(body, 5, 6), 16) or 0
	return r, g, b
end

-- Inverse of the server log10 × 1000. This is the number the wire stored, not a new roll.
function RevealView.oneInFromLog(log: number): number
	if log ~= log or log <= 0 or log == math.huge then
		return 1
	end
	local value = 10 ^ (log / 1000)
	if value ~= value or value == math.huge then
		return 1
	end
	return math.floor(value + 0.5)
end

function RevealView.oddsText(log: number): string
	return string.format(Strings.reveal.odds, Format.short(RevealView.oneInFromLog(log)))
end

-- Card size as viewport scales. Portrait width is the GDD 80%.
function RevealView.cardScale(viewportX: number, viewportY: number): (number, number)
	if viewportY > viewportX then
		return Presentation.revealPortraitWidth, Presentation.revealHeight
	end
	return Presentation.revealLandscapeWidth, Presentation.revealHeight
end

function RevealView.stackButtons(viewportX: number, viewportY: number): boolean
	return viewportY > viewportX
end

-- Dimensions use the ScreenGui safe area. Only the reward body may scroll.
function RevealView.layout(x: number, y: number, page: string)
	local sx, sy = RevealView.cardScale(x, y)
	local stack = RevealView.stackButtons(x, y)
	local touch, gap = Presentation.minTouchPx, Presentation.gapPx
	local actions = if stack then 3 * touch + 2 * gap else touch
	local footer = if page == "actions" then actions else 120
	local width = math.min(x - 12, math.max(if stack then 300 else 420, math.floor(x * sx)))
	local height = math.min(y - 12, math.max(60 + 204 + 20 + math.max(actions, 120), math.floor(y * sy)))
	local top = height - footer - 12
	return {
		width = width,
		height = height,
		stack = stack,
		actions = actions,
		actionY = top,
		bodyY = 60,
		bodyH = math.max(0, top - 68),
		compact = width >= 400 and top - 68 < 204,
		buttonW = if stack then width - 24 else math.floor((width - 24 - gap * 2) / 3),
		buttonH = touch,
	}
end

local function ownRate(creatureId: number, muts: { number }, shiny: boolean, huge: boolean, lake: number): number?
	if Lakes.byId[lake] == nil or Creatures.byId[creatureId] == nil then
		return nil
	end
	for _, mutationId in muts do
		if Mutations.byId[mutationId] == nil then
			return nil
		end
	end
	return Income.creatureIncome({
		id = creatureId,
		m = muts,
		s = shiny,
		h = huge,
		lake = lake,
	})
end

-- Night-only species lead the line with their tag.
local function nightLine(line: string): string
	if line == "" then
		return Strings.reveal.night
	end
	return Strings.reveal.night .. " · " .. line
end

local function mutLine(muts: { number }, shiny: boolean, huge: boolean): string
	local parts: { string } = {}
	for _, mutationId in muts do
		local def = Mutations.byId[mutationId]
		if def ~= nil then
			table.insert(parts, def.name)
		end
	end
	if shiny then
		table.insert(parts, Strings.reveal.shiny)
	end
	if huge then
		table.insert(parts, Strings.reveal.huge)
	end
	return table.concat(parts, " · ")
end

-- Day roster or night-only roster of one lake (night species keep their own Index count).
local function rosterSize(lakeId: number, night: boolean): number
	local count = 0
	for _, def in if night then Creatures.night else Creatures.list do
		if def.lake == lakeId then
			count += 1
		end
	end
	return count
end

-- First empty slot, and the weakest placed creature when the tank is full.
function RevealView.placement(slots: number, held: { Held }, bucketCap: number): Placement
	local used: { [number]: Held } = {}
	local bucketCount = 0
	local cap = math.max(0, math.floor(slots))
	for _, item in held do
		if item.slot >= 1 and item.slot <= cap then
			used[item.slot] = item
		else
			bucketCount += 1
		end
	end
	local free: number? = nil
	for slot = 1, cap do
		if used[slot] == nil then
			free = slot
			break
		end
	end
	local weakestSlot: number? = nil
	local weakestRate: number? = nil
	if free == nil and cap > 0 then
		for slot, item in used do
			local rate = ownRate(item.creatureId, item.muts, item.shiny, item.huge, item.lake) or 0
			if
				weakestRate == nil
				or rate < weakestRate
				or (rate == weakestRate and (weakestSlot == nil or slot < weakestSlot))
			then
				weakestRate = rate
				weakestSlot = slot
			end
		end
	end
	local tankFull = free == nil or cap <= 0
	return {
		slot = free,
		weakestSlot = weakestSlot,
		weakestRate = weakestRate,
		bucketCount = bucketCount,
		tankFull = tankFull,
		canSwap = tankFull and weakestSlot ~= nil and bucketCount < bucketCap,
	}
end

-- Card model. `indexIds` is the index from before this catch was merged.
function RevealView.card(
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	lakeId: number,
	bestChain: number,
	slots: number,
	held: { Held },
	indexIds: { number },
	bucketCap: number
): Card
	local def = Creatures.byId[creatureId]
	local name = if def ~= nil then def.name else ""
	local tierName = if def ~= nil then def.tier else "Common"
	local tier = Rarities.byTier[tierName]
	local label = RARITY_LABEL[tierName] or ""
	local border = tier.color
	if tier.edgeColor ~= nil then
		border = tier.edgeColor
	end
	border = CreatureLook.rim(muts, border)
	local row = Vfx.reveal(tierName)
	local cardMs = if row ~= nil then row.cardMs else 0
	local actionsMs = if row ~= nil then row.actionsMs else 0
	local lake = lakeId
	if def ~= nil and lake == 0 then
		lake = def.lake
	end
	local rate = if def ~= nil then ownRate(creatureId, muts, shiny, huge, lake) else nil
	local coins = if rate ~= nil
		then math.round(Income.sellValue({
			id = creatureId,
			m = muts,
			s = shiny,
			h = huge,
			lake = lake,
		}))
		else 0
	local incomeText = if rate ~= nil then string.format(Strings.reveal.income, Format.short(rate)) else ""
	local sellText = string.format(Strings.reveal.sell, Format.short(coins))
	local sellAsk = string.format(Strings.reveal.sellAsk, name, tostring(coins))
	local place = RevealView.placement(slots, held, bucketCap)
	local showReplay = bestChain >= Presentation.replayChain or tier.index >= Rarities.byTier.Legendary.index
	local includeMythic = tier.index >= Rarities.byTier.Mythic.index
	local newIndex: string? = nil
	if def ~= nil and def.lake == lakeId and def.lake ~= 0 then
		local total = rosterSize(def.lake, def.night)
		local have = 0
		local seen = false
		for _, id in indexIds do
			local indexed = Creatures.byId[id]
			if indexed ~= nil and indexed.lake == def.lake and indexed.night == def.night then
				have += 1
				if id == creatureId then
					seen = true
				end
			end
		end
		if not seen and total > 0 then
			newIndex = string.format(
				if def.night then Strings.reveal.newNightIndex else Strings.reveal.newIndex,
				have + 1,
				total
			)
		end
	end
	local autoText: string? = nil
	if autoPlaced and rate ~= nil and name ~= "" then
		autoText = string.format(Strings.reveal.autoPlaced, name, Format.short(rate))
	end
	local tankText: string? = nil
	if place.tankFull and place.weakestRate ~= nil then
		tankText = string.format(Strings.reveal.tankFull, Format.short(place.weakestRate))
	end
	return {
		name = name,
		rarityLabel = label,
		borderHex = border,
		fillHex = tier.color,
		mutLine = if def ~= nil and def.night
			then nightLine(mutLine(muts, shiny, huge))
			else mutLine(muts, shiny, huge),
		odds = RevealView.oddsText(oneInXLog),
		incomeText = incomeText,
		sellText = sellText,
		sellAsk = sellAsk,
		sellCoins = coins,
		placeText = Strings.reveal.place,
		keepText = Strings.reveal.keep,
		showReplay = showReplay,
		revealSec = tier.revealSec,
		cardMs = cardMs,
		actionsMs = actionsMs,
		shake = tier.shake,
		newIndex = newIndex,
		autoText = autoText,
		canPlace = not autoPlaced and place.slot ~= nil,
		canSell = not autoPlaced and rate ~= nil,
		includeMythic = includeMythic,
		slot = place.slot,
		weakestSlot = place.weakestSlot,
		tankFull = place.tankFull and not autoPlaced,
		tankText = tankText,
		canSwap = place.canSwap and not autoPlaced,
	}
end

return RevealView
