--!strict

-- Tank sheet: header, placed slots, bucket actions, sell confirms. Sell is never the default row.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Income = require(ReplicatedStorage.Shared.Util.Income)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)

type State = ClientStore.State
type Row = MenuRow.Row
type Creature = ClientStore.CreatureRow

local AquariumModel = {}

local function accent(creatureId: number): string
	local def = Creatures.byId[creatureId]
	if def == nil then
		return ""
	end
	local rarity = Rarities.byTier[def.tier]
	if rarity == nil then
		return ""
	end
	return rarity.color
end

local function nameOf(creatureId: number): string
	local def = Creatures.byId[creatureId]
	if def == nil then
		return ""
	end
	return def.name
end

function AquariumModel.header(state: State): string
	local placed = 0
	for _, row in state.inventory do
		if row.slot > 0 then
			placed += 1
		end
	end
	return string.format(Strings.aquarium.header, placed, state.slots, Format.short(state.incomePerSec))
end

function AquariumModel.sellCoins(row: Creature, lake: number): number
	local origin = if row.lake and row.lake > 0 then row.lake else lake
	return math.round(Income.sellValue({
		id = row.creatureId,
		m = row.muts,
		s = row.shiny,
		h = row.huge,
		lake = origin,
	}))
end

local function mythic(creatureId: number): boolean
	local def = Creatures.byId[creatureId]
	if def == nil then
		return false
	end
	local rarity = Rarities.byTier[def.tier]
	local gate = Rarities.byTier.Mythic
	if rarity == nil or gate == nil then
		return false
	end
	return rarity.index >= gate.index
end

-- TankUpdate carries six spot IDs including zeroes. Old saves can have gaps.
function AquariumModel.decorStatus(state: State): (number, number, number)
	local count, style, free = 0, 0, Aquarium.decorSpots + 1
	for _, plot in state.plots do
		if plot.plot == state.plotId then
			for spot = 1, Aquarium.decorSpots do
				local id = plot.decor[spot] or 0
				if id == 0 then
					free = math.min(free, spot)
				else
					count += 1
					for _, def in Aquarium.decor do
						if def.id == id then
							style += def.style
							break
						end
					end
				end
			end
			break
		end
	end
	return count, style, free
end

export type Batch = { uids: { number }, coins: number, eligible: number, includeMythic: boolean, inventory: string }

function AquariumModel.batch(state: State, includeMythic: boolean): Batch
	local uids: { number } = {}
	local coins, eligible = 0, 0
	local keys = {}
	for _, row in state.inventory do
		local price = AquariumModel.sellCoins(row, state.lake)
		local traits = `{row.creatureId}/{row.lake}/{row.shiny}/{row.huge}/{table.concat(row.muts, "-")}`
		table.insert(keys, `{row.uid}/{row.slot}/{row.locked}/{row.reserved}/{traits}/{price}`)
		if row.slot == 0 and not row.reserved and not row.locked and (includeMythic or not mythic(row.creatureId)) then
			eligible += 1
			if #uids < 50 then
				table.insert(uids, row.uid)
				coins += price
			end
		end
	end
	return {
		uids = uids,
		coins = coins,
		eligible = eligible,
		includeMythic = includeMythic,
		inventory = table.concat(keys, ","),
	}
end

function AquariumModel.matches(review: Batch?, current: Batch): boolean
	return review ~= nil and review.includeMythic == current.includeMythic and review.inventory == current.inventory
end

function AquariumModel.rows(
	state: State,
	selected: number,
	confirmSell: boolean,
	includeMythic: boolean,
	review: Batch?
): ({ Row }, Batch)
	local rows: { Row } = {}
	local batch = AquariumModel.batch(state, includeMythic)
	local copy = Strings.aquarium
	local reviewing = AquariumModel.matches(review, batch)
	table.insert(rows, MenuRow.make("nav:Index", Strings.quests.index, "", true, false, ""))
	table.insert(rows, MenuRow.make("nav:Leaderboards", Strings.leaderboards.header, "", true, false, ""))
	table.insert(rows, MenuRow.make("nav:Pets", Strings.hud.pets, "", true, false, ""))
	table.insert(rows, MenuRow.make("nav:Jobs", Strings.hud.jobs, "", true, false, ""))
	table.insert(rows, MenuRow.make("nav:Invite", Strings.hud.invite, "", true, false, ""))
	local function creature(picked: Creature)
		local label = nameOf(picked.creatureId) .. ` #{picked.uid}` .. (if picked.locked then " 🔒" else "")
		local row = MenuRow.make(
			`creature:{picked.uid}`,
			label,
			string.format(
				Strings.reveal.income,
				Format.short(AquariumModel.sellCoins(picked, state.lake) / Aquarium.sellSeconds)
			),
			true,
			false,
			accent(picked.creatureId)
		)
		if reviewing and table.find(batch.uids, picked.uid) then
			row.detail = string.format(copy.inBatch, tostring(AquariumModel.sellCoins(picked, state.lake)))
		end
		row.highlight = picked.uid == selected
		table.insert(rows, row)
		if picked.reserved then
			row.detail = copy.pendingGift
			return
		end
		if not row.highlight then
			return
		end
		if confirmSell and picked.slot == 0 and not picked.locked then
			local coins = AquariumModel.sellCoins(picked, state.lake)
			table.insert(
				rows,
				MenuRow.make(
					"sell:cancel",
					string.format(Strings.aquarium.sellAsk, nameOf(picked.creatureId), tostring(coins)),
					Strings.reveal.cancel,
					true,
					false,
					""
				)
			)
			table.insert(rows, MenuRow.make(`sell:{picked.uid}`, Strings.aquarium.sell, "", true, true, ""))
		else
			if picked.slot == 0 then
				table.insert(rows, MenuRow.make(`place:{picked.uid}`, Strings.aquarium.place, "", true, false, ""))
			else
				table.insert(rows, MenuRow.make(`remove:{picked.slot}`, Strings.aquarium.remove, "", true, false, ""))
			end
			local lockText = if picked.locked then Strings.aquarium.unlock else Strings.aquarium.lock
			table.insert(rows, MenuRow.make(`lock:{picked.uid}`, lockText, "", true, false, ""))
			if picked.slot == 0 and not picked.locked then
				table.insert(rows, MenuRow.make(`gift:{picked.uid}`, Strings.aquarium.gift, "", true, false, ""))
				table.insert(rows, MenuRow.make(`sellask:{picked.uid}`, Strings.aquarium.sell, "", true, true, ""))
			end
		end
	end
	local placed: { [number]: Creature } = {}
	for _, row in state.inventory do
		if row.slot > 0 then
			placed[row.slot] = row
		end
	end
	for slot = 1, state.slots do
		local filled = placed[slot]
		if filled then
			creature(filled)
		else
			table.insert(rows, MenuRow.make(`slot:{slot}`, tostring(slot), "", false, false, ""))
		end
	end
	table.insert(
		rows,
		MenuRow.make(
			"bulk:mythic",
			copy.includeMythic,
			if includeMythic then Strings.settings.on else Strings.settings.off,
			true,
			false,
			""
		)
	)
	if #batch.uids > 0 then
		local detail = string.format(copy.batch, #batch.uids, batch.eligible, tostring(batch.coins))
		if reviewing then
			table.insert(rows, MenuRow.make("bulk:cancel", Strings.reveal.cancel, detail, true, false, ""))
			table.insert(rows, MenuRow.make("bulk:confirm", copy.confirmBatch, detail, true, true, ""))
		else
			table.insert(rows, MenuRow.make("bulk:ask", copy.bulk, detail, true, false, ""))
		end
	end
	for _, row in state.inventory do
		if row.slot == 0 then
			creature(row)
		end
	end
	local decorCount, style = AquariumModel.decorStatus(state)
	table.insert(
		rows,
		MenuRow.make(
			"decor:open",
			string.format(Strings.aquarium.decor, decorCount, Aquarium.decorSpots, style),
			Strings.aquarium.placeDecor,
			decorCount < Aquarium.decorSpots,
			false,
			""
		)
	)
	return rows, batch
end

function AquariumModel.autoToast(creatureId: number, perSec: number): string
	return string.format(Strings.aquarium.autoPlaced, nameOf(creatureId), Format.short(perSec))
end

return AquariumModel
