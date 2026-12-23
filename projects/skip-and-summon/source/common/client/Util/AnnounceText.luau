--!strict

-- Server and global banner copy from GDD §7.3. `oneInXLog` is log10(oneInX) × 1000.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local DivineVfx = require(ReplicatedStorage.Shared.Config.DivineVfx)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local TextNum = require(script.Parent.TextNum)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)

local AnnounceText = {}

function AnnounceText.oneIn(logThousand: number): string
	if logThousand ~= logThousand or logThousand <= 0 then
		return Format.oneInX(0)
	end
	local value = 10 ^ (logThousand / 1000)
	return Format.oneInX(value)
end

local function creatureLine(creatureId: number, muts: { number }): string
	local names: { string } = {}
	for _, id in muts do
		local def = Mutations.byId[id]
		if def ~= nil then
			table.insert(names, def.name)
		end
	end
	local creature = Creatures.byId[creatureId]
	if creature ~= nil then
		table.insert(names, creature.name)
	end
	return table.concat(names, " ")
end

local function tierWord(creatureId: number): string
	local creature = Creatures.byId[creatureId]
	if creature == nil then
		return ""
	end
	local rarity = Rarities.byTier[creature.tier]
	if rarity == nil then
		return creature.tier
	end
	if rarity.tier == "Legendary" then
		return Strings.reveal.legendary
	end
	if rarity.tier == "Mythic" then
		return Strings.reveal.mythic
	end
	if rarity.tier == "Secret" then
		return Strings.reveal.secret
	end
	return rarity.tier
end

function AnnounceText.banner(
	kind: string,
	name: string,
	creatureId: number,
	muts: { number },
	oneInXLog: number,
	value: number
): string
	if kind == "Chain" then
		return string.format(Strings.hud.bannerChain, name, value)
	end
	if kind == "Divine" then
		local pet = Pets.byId[creatureId]
		return DivineVfx.bannerText(name, if pet ~= nil then pet.name else "pet", value == 1)
	end
	if kind == "ServerLuck" then
		return string.format(Strings.hud.bannerServer, name, TextNum.mult(Boosts.serverLuck.mult), Format.clock(value))
	end
	local caught = creatureLine(creatureId, muts)
	local odds = AnnounceText.oneIn(oneInXLog)
	if kind == "Secret" then
		return string.format(Strings.hud.bannerSecret, name, caught, odds)
	end
	if kind == "Global" then
		return string.format(Strings.hud.bannerMythic, tierWord(creatureId), name, caught, odds)
	end
	return string.format(Strings.hud.bannerRare, name, tierWord(creatureId), caught, odds)
end

return AnnounceText
