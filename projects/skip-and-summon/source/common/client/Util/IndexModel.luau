--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Night = require(ReplicatedStorage.Shared.Config.Night)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)

type Row = MenuRow.Row

local IndexModel = {}

local function milestone(caught: number, total: number): string
	if caught < Aquarium.indexBaitAt then
		return string.format(Strings.index.milestoneBait, Aquarium.indexBaitAt, total, Aquarium.indexBaitCount)
	end
	if caught < Aquarium.indexLuckAt then
		local pct = math.floor(Aquarium.indexLuckBonus * 100 + 0.5)
		return string.format(Strings.index.milestoneLuck, Aquarium.indexLuckAt, total, pct)
	end
	return Strings.index.milestoneDone
end

-- Creature id that just went from uncaught to caught. Nil when nothing new arrived.
function IndexModel.fresh(before: { [number]: number }, after: { [number]: number }): number?
	for id, count in after do
		if count > 0 and (before[id] or 0) <= 0 then
			return id
		end
	end
	return nil
end

-- Caught night card: tier tag plus the species' Index line.
local function nightDetail(id: number, tier: string): string
	local tag = string.format(Strings.index.nightTier, tier)
	local lore = Creatures.nightLore[id]
	if lore == nil then
		return tag
	end
	return tag .. " · " .. lore.blurb
end

-- Night-only species of this lake, under their own header. They don't count toward the lake milestones.
function IndexModel.nightRows(
	rows: { Row },
	state: ClientStore.State,
	lakeId: number,
	lakeName: string,
	highlightId: number?,
	openId: string?
)
	local cards: { Row } = {}
	local caught = 0
	for _, def in Creatures.night do
		if def.lake == lakeId then
			local count = state.index[def.id] or 0
			local pool = #Creatures.poolByLakeTier[lakeId][def.tier]
			local extra = #Creatures.nightPoolByLakeTier[lakeId][def.tier]
			local ratio = (pool / Night.daySpeciesWeight + extra) / (pool + extra)
			local rarity = Rarities.byTier[def.tier]
			local accent = if rarity ~= nil then rarity.color else ""
			local row: Row
			if count > 0 then
				caught += 1
				row = MenuRow.make(
					`index:{def.id}`,
					string.format(Strings.index.nightCaught, def.name, count),
					if openId == `index:{def.id}`
						then nightDetail(def.id, def.tier) .. " " .. Creatures.nightLore[def.id].hook
						else string.format(Strings.index.nightHint, lakeName, def.tier, ratio),
					true,
					false,
					accent
				)
				row.art = "icon"
				row.highlight = def.id == highlightId
				row.focus = row.highlight or openId == row.id
			else
				row = MenuRow.make(
					`index:{def.id}:hidden`,
					string.format(Strings.index.nightTier, def.tier),
					string.format(Strings.index.nightHint, lakeName, def.tier, ratio),
					true,
					false,
					accent
				)
				row.art = "silhouette"
				row.highlight = false
				row.focus = openId == row.id
			end
			row.kind = "card"
			if openId == row.id then
				row.status = "open"
			end
			table.insert(cards, row)
		end
	end
	if #cards == 0 then
		return
	end
	local header = MenuRow.make(
		"index:night",
		string.format(Strings.index.nightHeader, caught, #cards),
		Strings.index.nightSub,
		false,
		false,
		"#2FD6C3"
	)
	header.kind = "header"
	table.insert(rows, header)
	for _, row in cards do
		table.insert(rows, row)
	end
end

function IndexModel.rows(state: ClientStore.State, lakeId: number, highlightId: number?, openId: string?): { Row }
	local rows: { Row } = {}
	local caught = 0
	local total = 0
	local lake = Lakes.byId[lakeId]
	local lakeName = if lake ~= nil then lake.name else ""
	for _, def in Creatures.list do
		if def.lake == lakeId then
			total += 1
			local count = state.index[def.id] or 0
			local rarity = Rarities.byTier[def.tier]
			local accent = if rarity ~= nil then rarity.color else ""
			if count > 0 then
				caught += 1
				local row = MenuRow.make(
					`index:{def.id}`,
					string.format(Strings.index.caught, def.name, count),
					def.tier,
					true,
					false,
					accent
				)
				row.kind = "card"
				row.art = "icon"
				row.highlight = def.id == highlightId
				row.focus = row.highlight or openId == row.id
				if openId == row.id then
					row.status = "open"
				end
				table.insert(rows, row)
			else
				local hint = if def.tier == "Epic"
					then string.format(Strings.index.hintZone, lakeName, def.tier, Strings.index.epicZone)
					else string.format(Strings.index.hint, lakeName, def.tier)
				local row = MenuRow.make(`index:{def.id}:hidden`, def.tier, hint, true, false, accent)
				row.kind = "card"
				row.art = "silhouette"
				row.highlight = false
				row.focus = openId == row.id
				if openId == row.id then
					row.status = "open"
				end
				table.insert(rows, row)
			end
		end
	end
	local bar = MenuRow.make(
		"index:bar",
		string.format(Strings.index.count, caught, total),
		milestone(caught, total),
		false,
		false,
		""
	)
	bar.kind = "header"
	table.insert(rows, 1, bar)
	IndexModel.nightRows(rows, state, lakeId, lakeName, highlightId, openId)
	for _, def in Creatures.events do
		local count = state.index[def.id] or 0
		if count > 0 then
			local row = MenuRow.make(
				`index:{def.id}`,
				string.format(Strings.index.caught, def.name, count),
				Strings.shop.event .. " · " .. def.tier,
				true,
				false,
				Rarities.byTier[def.tier].color
			)
			row.kind = "card"
			row.art = "icon"
			table.insert(rows, row)
		end
	end
	return rows
end

return IndexModel
