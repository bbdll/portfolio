--!strict

-- Shop cards for Stones, Launchers, Tank, Boosts, and Robux. Paid random items stay hidden until policy says they are allowed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Formulas = require(ReplicatedStorage.Shared.Util.Formulas)
local IconDraw = require(ReplicatedStorage.Shared.Config.IconDraw)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local HudModel = require(script.Parent.HudModel)
local MenuRow = require(script.Parent.MenuRow)
local TextNum = require(script.Parent.TextNum)

type State = ClientStore.State
type Row = MenuRow.Row

local ShopModel = {}

local TABS = { "Stones", "Launchers", "Tank", "Boosts", "Robux" }

export type Flags = {
	pending: string,
	thanks: string,
}

function ShopModel.tabs(): { string }
	return TABS
end

function ShopModel.tabLabel(tab: string): string
	if tab == "Stones" then
		return Strings.shop.stones
	end
	if tab == "Launchers" then
		return Strings.shop.launchers
	end
	if tab == "Tank" then
		return Strings.shop.tank
	end
	if tab == "Boosts" then
		return Strings.shop.boosts
	end
	return Strings.shop.robux
end

local function lakeName(id: number?): string
	if id == nil then
		return ""
	end
	local lake = Lakes.byId[id]
	if lake == nil then
		return ""
	end
	return lake.name
end

local function gateOpen(state: State, gate: number?): boolean
	if gate == nil then
		return true
	end
	return state.unlocked[gate] == true
end

local function owns(list: { number }, id: number): boolean
	for _, owned in list do
		if owned == id then
			return true
		end
	end
	return false
end

local function gearRow(
	state: State,
	kind: string,
	id: number,
	name: string,
	cost: number,
	gate: number?,
	blurb: string,
	equipped: boolean,
	ownedItem: boolean
): Row
	local price = Format.short(cost)
	if not gateOpen(state, gate) then
		return MenuRow.make(
			`{kind}:{id}:locked`,
			name,
			`{blurb} · {string.format(Strings.shop.locked, lakeName(gate))}`,
			false,
			false,
			""
		)
	end
	if equipped then
		local row = MenuRow.make(
			`{kind}:{id}:equipped`,
			name,
			`{blurb} · {price} · {Strings.shop.equipped}`,
			false,
			false,
			""
		)
		row.focus = true
		return row
	end
	if ownedItem then
		return MenuRow.make(`{kind}:{id}:equip`, name, `{blurb} · {price}`, true, false, "")
	end
	if state.coins < cost then
		return MenuRow.make(
			`{kind}:{id}:poor`,
			name,
			`{blurb} · {string.format(Strings.shop.need, Format.short(cost - state.coins))}`,
			false,
			false,
			""
		)
	end
	return MenuRow.make(`{kind}:{id}:buy`, name, `{blurb} · {price} · {Strings.shop.buy}`, true, false, "")
end

-- Id prefix of the next-goal stone or launcher, or empty when the goal is a lake.
function ShopModel.goalKey(state: State): string
	local text = HudModel.goal(state).text
	if text == "" then
		return ""
	end
	for _, def in Stones.list do
		if string.find(text, def.name, 1, true) ~= nil then
			return `stone:{def.id}`
		end
	end
	for _, def in Launchers.list do
		if string.find(text, def.name, 1, true) ~= nil then
			return `launcher:{def.id}`
		end
	end
	return ""
end

local function decorate(row: Row, goalKey: string, flags: Flags?): Row
	row.kind = "card"
	local pending = if flags ~= nil then flags.pending else ""
	local thanks = if flags ~= nil then flags.thanks else ""
	local prefix = string.match(row.id, "^(%a+:%d+)") or row.id
	local busy = false
	if row.status == "owned" then
		if goalKey ~= "" and string.sub(row.id, 1, #goalKey) == goalKey then
			row.goal = true
		end
		return row
	end
	if pending ~= "" and prefix == pending then
		row.detail = Strings.shop.pending
		row.enabled = false
		row.status = "pending"
		busy = true
	elseif thanks ~= "" and prefix == thanks then
		row.detail = string.format(Strings.shop.thanks, row.text, 1)
		row.status = "thanks"
		busy = true
	end
	if goalKey ~= "" and string.sub(row.id, 1, #goalKey) == goalKey then
		row.goal = true
		if not busy then
			row.detail = `{Strings.shop.nextGoal} · {row.detail}`
		end
	end
	return row
end

local function productVisible(state: State, paidRandom: boolean, restrictedOnly: boolean?): boolean
	if state.restricted and paidRandom then
		return false
	end
	if not state.restricted and restrictedOnly == true then
		return false
	end
	return true
end

local function effectLine(def: Products.ProductDef): string
	local key = def.key
	if key == "StarterPack" then
		return Strings.shop.starter
	end
	if key == "RestrictedStarter" then
		return Strings.shop.restrictedStarter
	end
	if key == "ServerLuck" then
		return Strings.shop.serverLuck
	end
	if key == "CoinSplashS" then
		return Strings.shop.splashS
	end
	if key == "CoinSplashM" then
		return Strings.shop.splashM
	end
	if key == "CoinSplashL" then
		return Strings.shop.splashL
	end
	if string.sub(key, 1, 5) == "Trail" then
		return Strings.shop.trailLine
	end
	if string.sub(key, 1, 6) == "Splash" then
		return Strings.shop.splashLine
	end
	if string.sub(key, 1, 5) == "Theme" then
		return Strings.shop.themeLine
	end
	if def.mult ~= nil and def.durationSec ~= nil and def.durationSec > 0 then
		return string.format(Strings.shop.luckEffect, TextNum.mult(def.mult), math.floor(def.durationSec / 60))
	end
	return def.name
end

local function boughtOnce(state: State, key: string): boolean
	local owned = state.oneTime
	return owned ~= nil and owned[key] == true
end

local PASS_TEXT = {
	AutoSkip = Strings.shop.passAuto,
	TurboSkip = Strings.shop.passTurbo,
	ExtraSlots = Strings.shop.passSlots,
	DoubleOffline = Strings.shop.passOffline,
	DoubleCoins = Strings.shop.passCoins,
	BigBucket = Strings.shop.passBucket,
}

local function passOwned(state: State, key: string): boolean
	if key == "AutoSkip" then
		return state.autoSkipPass
	end
	if key == "TurboSkip" then
		return state.turboPass
	end
	if key == "ExtraSlots" then
		return state.extraSlotsPass
	end
	if key == "DoubleOffline" then
		return state.doubleOfflinePass
	end
	if key == "DoubleCoins" then
		return state.doubleCoinsPass
	end
	if key == "BigBucket" then
		return state.bigBucketPass
	end
	return false
end

function ShopModel.rows(state: State, tab: string, flags: Flags?): { Row }
	local rows: { Row } = {}
	local goalKey = ShopModel.goalKey(state)
	if tab == "Stones" then
		for _, def in Stones.list do
			local grip = math.floor(def.grip * 100 + 0.5)
			local blurb = string.format(Strings.shop.stoneCard, TextNum.mult(def.luck), grip)
			local row = gearRow(
				state,
				"stone",
				def.id,
				def.name,
				def.cost,
				def.gateLakeId,
				blurb,
				state.stone == def.id,
				owns(state.ownedStones, def.id)
			)
			local icon = IconDraw.forStone(def.id)
			if icon ~= "" then
				row.art = `icon:{icon}`
			end
			table.insert(rows, decorate(row, goalKey, flags))
		end
		return rows
	end
	if tab == "Launchers" then
		for _, def in Launchers.list do
			local blurb = string.format(Strings.skip.luck, TextNum.mult(def.luck))
			local row = gearRow(
				state,
				"launcher",
				def.id,
				def.name,
				def.cost,
				def.gateLakeId,
				blurb,
				state.launcher == def.id,
				owns(state.ownedLaunchers, def.id)
			)
			local icon = IconDraw.forLauncher(def.id)
			if icon ~= "" then
				row.art = `icon:{icon}`
			end
			table.insert(rows, decorate(row, goalKey, flags))
		end
		return rows
	end
	local function finish(list: { Row }): { Row }
		for _, row in list do
			if row.kind ~= "card" then
				decorate(row, goalKey, flags)
			end
		end
		return list
	end
	if tab == "Tank" then
		local slotCap = if state.extraSlotsPass then Aquarium.passSlotCap else Aquarium.coinSlotCap
		if state.slots >= slotCap then
			if not state.extraSlotsPass then
				local passPrice = 149
				for _, pass in Products.passes do
					if pass.key == "ExtraSlots" then
						passPrice = pass.price
					end
				end
				table.insert(
					rows,
					MenuRow.make(
						"upgrade:Slot:max",
						string.format(Strings.aquarium.slotsMax, Aquarium.coinSlotCap, passPrice),
						"",
						false,
						false,
						""
					)
				)
			end
		else
			local step = state.slots - Aquarium.startSlots + 1
			local cost = Formulas.stepCost(Aquarium.slot.base, Aquarium.slot.growth, math.max(step, 1))
			local poor = state.coins < cost
			table.insert(
				rows,
				MenuRow.make(
					if poor then "upgrade:Slot:poor" else "upgrade:Slot",
					string.format(Strings.aquarium.addSlot, Format.short(cost)),
					if poor
						then string.format(Strings.shop.need, Format.short(cost - state.coins))
						else Strings.shop.buy,
					not poor,
					false,
					""
				)
			)
		end
		if state.filter >= Aquarium.filter.maxLevel then
			table.insert(rows, MenuRow.make("upgrade:Filter:max", Strings.aquarium.filterMax, "", false, false, ""))
		else
			local cost = Formulas.stepCost(Aquarium.filter.base, Aquarium.filter.growth, state.filter + 1)
			local bonus = math.floor(Aquarium.filter.incomePerLevel * 100 + 0.5)
			local poor = state.coins < cost
			table.insert(
				rows,
				MenuRow.make(
					if poor then "upgrade:Filter:poor" else "upgrade:Filter",
					string.format(Strings.aquarium.filter, state.filter, state.filter + 1, bonus, Format.short(cost)),
					if poor
						then string.format(Strings.shop.need, Format.short(cost - state.coins))
						else Strings.shop.buy,
					not poor,
					false,
					""
				)
			)
		end
		if state.nightLight < Aquarium.nightLightMax then
			local cost = Aquarium.nightLightCosts[state.nightLight + 1]
			local poor = state.coins < cost
			table.insert(
				rows,
				MenuRow.make(
					if poor then "upgrade:NightLight:poor" else "upgrade:NightLight",
					string.format(
						Strings.aquarium.night,
						state.nightLight,
						state.nightLight + 1,
						Aquarium.nightLightMinutes,
						Format.short(cost)
					),
					if poor
						then string.format(Strings.shop.need, Format.short(cost - state.coins))
						else Strings.shop.buy,
					not poor,
					false,
					""
				)
			)
		end
		return finish(rows)
	end
	if tab == "Boosts" then
		local function consumable(
			id: string,
			name: string,
			count: number?,
			paid: boolean,
			spec: { read mult: number, read durationSec: number }
		)
			if count == nil or count == 0 or (paid and state.restricted) then
				return
			end
			local pool = if paid then "Paid" else "Earned"
			local title = string.format(Strings.shop.ownedItem, name, count)
			local note = string.format(Strings.shop.luckEffect, tostring(spec.mult), spec.durationSec / 60)
			if paid then
				note = Strings.shop.paid .. " · " .. note
			end
			table.insert(rows, MenuRow.make(`use:{id}:{pool}`, title, note, true, false, ""))
		end
		consumable("LuckyBait", Strings.shop.bait, state.items.luckyBait, false, Boosts.luckyBait)
		consumable("LuckPotion", Strings.shop.potion, state.items.luckPotionEarned, false, Boosts.luckPotion)
		consumable("SuperLuck", Strings.shop.super, state.items.superLuckEarned, false, Boosts.superLuck)
		consumable("LuckPotion", Strings.shop.potion, state.items.luckPotionPaid, true, Boosts.luckPotion)
		consumable("SuperLuck", Strings.shop.super, state.items.superLuckPaid, true, Boosts.superLuck)
	elseif tab == "Moon" then
		for _, offer in Events.offers do
			local owned = table.find(state.moon.owned, offer.id) ~= nil
			local price = string.format(Strings.shop.shards, offer.shards)
			table.insert(
				rows,
				MenuRow.make(
					`moon:{offer.id}`,
					offer.name,
					if owned then Strings.shop.owned else price,
					not owned and state.moon.shards >= offer.shards,
					false,
					""
				)
			)
		end
		return finish(rows)
	end
	for index, def in Products.products do
		local onBoosts = def.item ~= nil or def.key == "ServerLuck"
		local show = if tab == "Boosts" then onBoosts else not onBoosts
		if show and productVisible(state, def.paidRandom, def.restrictedOnly) then
			local quotable = def.paidRandom or def.restrictedOnly == true
			local priced = def.price ~= nil
			local once = boughtOnce(state, def.key)
			local published = def.productId >= 1
			local action = ""
			local enabled = false
			if once then
				action = Strings.shop.already
			elseif not published then
				action = Strings.shop.soon
			elseif quotable then
				action = Strings.shop.details
				enabled = true
			elseif priced then
				action = Strings.shop.buy
				enabled = true
			end
			local detail = effectLine(def)
			if priced and def.price ~= nil then
				detail = `{detail} · {string.format(Strings.shop.robuxPrice, def.price)}`
			end
			if action ~= "" then
				detail = `{detail} · {action}`
			end
			local id = if quotable or once then `product:{index}` else `cosmetic:{index}`
			local row = MenuRow.make(id, def.name, detail, enabled, false, "")
			if once then
				row.status = "owned"
			end
			local icon = IconDraw.forProduct(def.key)
			if icon ~= "" then
				row.art = `icon:{icon}`
			end
			table.insert(rows, row)
		end
	end
	if tab == "Robux" then
		for _, pass in Products.passes do
			local ownedPass = passOwned(state, pass.key)
			local effect = PASS_TEXT[pass.key] or pass.name
			local published = pass.gamepassId >= 1
			local action = if ownedPass
				then Strings.shop.owned
				elseif not published then Strings.shop.soon
				else Strings.shop.buy
			local price = string.format(Strings.shop.robuxPrice, pass.price)
			local row = MenuRow.make(
				`pass:{pass.key}`,
				pass.name,
				`{effect} · {price} · {action}`,
				not ownedPass and published,
				false,
				""
			)
			local icon = IconDraw.forPass(pass.key)
			if icon ~= "" then
				row.art = `icon:{icon}`
			end
			table.insert(rows, row)
		end
		local privatePrice = string.format(Strings.shop.robuxPrice, Products.privateServerPrice)
		local privateRow = MenuRow.make(
			"private:server",
			"Private server",
			`{Strings.shop.privateLine} · {privatePrice}`,
			false,
			false,
			""
		)
		privateRow.art = "icon:item_private"
		table.insert(rows, privateRow)
	end
	return finish(rows)
end

function ShopModel.footer(state: State, tab: string): string
	if tab == "Boosts" and state.restricted then
		return Strings.shop.restrictedFooter
	end
	return ""
end

return ShopModel
