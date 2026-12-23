--!strict

-- Free odds panel and the paid Details compare line. Displayed percents in a section sum to 100.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local TextNum = require(script.Parent.TextNum)

export type Outcome = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	probability: number,
}

export type Line = {
	text: string,
	probability: number,
}

export type Section = {
	title: string,
	lines: { Line },
}

export type Quality = {
	luck: number,
	stone: number,
	launcherName: string,
	launcher: number,
	zone: string,
	skips: number,
	perfects: number,
	chain: number,
}

local OddsModel = {}

function OddsModel.percentLabels(weights: { number }): { string }
	local labels: { string } = {}
	local acc = 0
	local count = #weights
	for index, weight in weights do
		if index == count then
			local last = 100 - acc
			if last < 0 then
				last = 0
			end
			if last > 100 then
				last = 100
			end
			table.insert(labels, string.format("%.2f%%", last))
		else
			local pct = math.floor(weight * 10000 + 0.5) / 100
			acc += pct
			table.insert(labels, string.format("%.2f%%", pct))
		end
	end
	return labels
end

function OddsModel.labelSum(labels: { string }): number
	local total = 0
	for _, label in labels do
		local digits = string.gsub(label, "%%", "")
		total += tonumber(digits) or 0
	end
	return total
end

local function mutKey(muts: { number }): string
	if #muts == 0 then
		return Strings.odds.none
	end
	local names: { string } = {}
	for _, id in muts do
		local def = Mutations.byId[id]
		if def ~= nil then
			table.insert(names, def.name)
		end
	end
	return table.concat(names, " · ")
end

local function variantKey(shiny: boolean, huge: boolean): string
	if shiny and huge then
		return Strings.odds.both
	end
	if shiny then
		return Strings.reveal.shiny
	end
	if huge then
		return Strings.reveal.huge
	end
	return Strings.odds.variantNone
end

local function grouped(rows: { Outcome }, keyOf: (Outcome) -> string): { Line }
	local order: { string } = {}
	local sums: { [string]: number } = {}
	for _, row in rows do
		local key = keyOf(row)
		if sums[key] == nil then
			sums[key] = 0
			table.insert(order, key)
		end
		sums[key] += row.probability
	end
	local weights: { number } = {}
	for _, key in order do
		table.insert(weights, sums[key] or 0)
	end
	local labels = OddsModel.percentLabels(weights)
	local lines: { Line } = {}
	for index, key in order do
		table.insert(lines, {
			text = `{key} · {labels[index]}`,
			probability = sums[key] or 0,
		})
	end
	return lines
end

function OddsModel.sections(rows: { Outcome }, surgingId: number): { Section }
	local creatureLines = grouped(rows, function(row)
		local def = Creatures.byId[row.creatureId]
		local name = if def ~= nil then def.name else tostring(row.creatureId)
		if row.creatureId == surgingId then
			return `{name} · {Strings.odds.surging}`
		end
		return name
	end)
	return {
		{ title = Strings.odds.creatures, lines = creatureLines },
		{ title = Strings.odds.mutations, lines = grouped(rows, function(row)
			return mutKey(row.muts)
		end) },
		{
			title = Strings.odds.variants,
			lines = grouped(rows, function(row)
				return variantKey(row.shiny, row.huge)
			end),
		},
	}
end

function OddsModel.footer(quality: Quality): string
	local zoneMult = Pipeline.Skip.params.zoneMult[quality.zone]
	if zoneMult == nil then
		zoneMult = 1
	end
	return string.format(
		Strings.odds.footer,
		TextNum.mult(quality.luck),
		TextNum.mult(quality.stone),
		quality.launcherName,
		TextNum.mult(quality.launcher),
		quality.zone,
		TextNum.mult(zoneMult),
		quality.skips,
		quality.perfects,
		quality.chain
	)
end

function OddsModel.compare(
	legendaryBefore: number,
	legendaryAfter: number,
	mythicBefore: number,
	mythicAfter: number,
	secretBefore: number,
	secretAfter: number
): string
	return string.format(
		Strings.odds.compare,
		Format.short(legendaryBefore),
		Format.short(legendaryAfter),
		Format.short(mythicBefore),
		Format.short(mythicAfter),
		Format.short(secretBefore),
		Format.short(secretAfter)
	)
end

function OddsModel.fingerprint(lake: number, surging: number, weather: number): string
	return `{lake}:{surging}:{weather}`
end

function OddsModel.stale(openKey: string, lake: number, surging: number, weather: number): boolean
	return openKey ~= OddsModel.fingerprint(lake, surging, weather)
end

function OddsModel.probabilitySum(rows: { Outcome }): number
	local total = 0
	for _, row in rows do
		total += row.probability
	end
	return total
end

return OddsModel
