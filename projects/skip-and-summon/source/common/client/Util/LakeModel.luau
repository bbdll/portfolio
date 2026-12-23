--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local TextNum = require(script.Parent.TextNum)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)

type State = ClientStore.State
type Row = MenuRow.Row

local LakeModel = {}

local function caught(state: State, lakeId: number): (number, number)
	local have = 0
	local total = 0
	for _, def in Creatures.list do
		if def.lake == lakeId then
			total += 1
			if (state.index[def.id] or 0) > 0 then
				have += 1
			end
		end
	end
	return have, total
end

local function costText(def: Lakes.LakeDef): string
	if def.unlockCost ~= nil then
		return Format.short(def.unlockCost)
	end
	if def.unlockCostText ~= nil then
		return def.unlockCostText
	end
	return "0"
end

function LakeModel.rows(state: State): { Row }
	local rows: { Row } = {}
	local sources = { Lakes.list, Lakes.later }
	for _, list in sources do
		for _, def in list do
			local gateId = def.gateLakeId or 0
			local have, total = caught(state, gateId)
			local card = string.format(
				Strings.lakes.card,
				def.name,
				def.length,
				TextNum.mult(def.incomeMult),
				Format.short(def.luckCap)
			)
			local origin = Lakes.byId[gateId]
			local originName = if origin ~= nil then origin.name else def.name
			local gate = string.format(
				Strings.lakes.gate,
				costText(def),
				def.indexGate,
				math.max(total, def.indexGate),
				originName,
				have,
				math.max(total, def.indexGate)
			)
			local later = def.id > 3
			local action = Strings.lakes.later
			local id = `lake:{def.id}:soon`
			local enabled = false
			if later then
				action = string.format(Strings.lakes.later, def.name)
			elseif state.lake == def.id then
				action = Strings.lakes.here
				id = `lake:{def.id}:here`
			elseif state.unlocked[def.id] == true then
				action = Strings.lakes.travel
				id = `lake:{def.id}:travel`
				enabled = true
			else
				action = Strings.lakes.unlock
				id = `lake:{def.id}:unlock`
				enabled = true
			end
			table.insert(rows, MenuRow.make(id, card, `{gate} · {action}`, enabled, false, ""))
		end
	end
	return rows
end

return LakeModel
