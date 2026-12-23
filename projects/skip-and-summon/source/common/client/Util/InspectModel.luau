--!strict

-- Read-only creature card. Own plot and other plots use the same surface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Income = require(ReplicatedStorage.Shared.Util.Income)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)

type Row = MenuRow.Row

export type Entry = {
	slot: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
}

export type Card = {
	title: string,
	body: string,
	accent: string,
	rows: { Row },
}

local InspectModel = {}

-- Never Aquarium or Index. Inspect does not sell, remove, or place.
function InspectModel.screen(_ownPlot: boolean): string
	return "Inspect"
end

function InspectModel.roster(state: ClientStore.State, plotId: number): { Entry }
	local list: { Entry } = {}
	for _, plot in state.plots do
		if plot.plot == plotId then
			for index, creature in plot.slots do
				if creature.creatureId > 0 then
					table.insert(list, {
						slot = index,
						creatureId = creature.creatureId,
						muts = creature.muts,
						shiny = creature.shiny,
						huge = creature.huge,
					})
				end
			end
			return list
		end
	end
	if plotId == state.plotId then
		for _, row in state.inventory do
			if row.slot > 0 then
				table.insert(list, {
					slot = row.slot,
					creatureId = row.creatureId,
					muts = row.muts,
					shiny = row.shiny,
					huge = row.huge,
				})
			end
		end
	end
	return list
end

function InspectModel.order(entries: { Entry }): { Entry }
	local copy = table.clone(entries)
	table.sort(copy, function(a: Entry, b: Entry): boolean
		if a.slot == b.slot then
			return a.creatureId < b.creatureId
		end
		return a.slot < b.slot
	end)
	return copy
end

function InspectModel.step(entries: { Entry }, slot: number, dir: number): Entry?
	local sorted = InspectModel.order(entries)
	local count = #sorted
	if count == 0 then
		return nil
	end
	local index = 1
	for i, item in sorted do
		if item.slot == slot then
			index = i
			break
		end
	end
	local nextIndex = ((index - 1 + dir) % count) + 1
	return sorted[nextIndex]
end

function InspectModel.lines(entry: Entry): (string, string, string)
	local def = Creatures.byId[entry.creatureId]
	local name = if def ~= nil then def.name else "Creature"
	local tier = if def ~= nil then def.tier else ""
	local rarity = if tier ~= "" then Rarities.byTier[tier] else nil
	local accent = if rarity ~= nil then rarity.color else ""
	local names: { string } = {}
	for _, mutationId in entry.muts do
		local mut = Mutations.byId[mutationId]
		if mut ~= nil then
			table.insert(names, mut.name)
		end
	end
	if entry.shiny then
		table.insert(names, Strings.reveal.shiny)
	end
	if entry.huge then
		table.insert(names, Strings.reveal.huge)
	end
	local muts = if #names == 0 then Strings.odds.none else table.concat(names, " · ")
	local rate = 0
	if def ~= nil then
		rate = Income.creatureIncome({
			id = entry.creatureId,
			m = entry.muts,
			s = entry.shiny,
			h = entry.huge,
			lake = def.lake,
		})
	end
	local body = `{tier} · {muts} · {string.format(Strings.hud.income, Format.short(rate))}`
	return name, body, accent
end

function InspectModel.card(state: ClientStore.State, plotId: number, slot: number, creatureId: number): Card
	local roster = InspectModel.roster(state, plotId)
	local picked: Entry? = nil
	for _, entry in roster do
		if entry.slot == slot then
			picked = entry
			break
		end
	end
	local entry = picked
	if entry == nil then
		entry = {
			slot = slot,
			creatureId = creatureId,
			muts = {},
			shiny = false,
			huge = false,
		}
	end
	local title, body, accent = InspectModel.lines(entry)
	local enabled = #roster > 0
	return {
		title = title,
		body = body,
		accent = accent,
		rows = {
			MenuRow.make("inspect:prev", Strings.aquarium.prev, "", enabled, false, ""),
			MenuRow.make("inspect:next", Strings.aquarium.next, "", enabled, false, ""),
		},
	}
end

return InspectModel
