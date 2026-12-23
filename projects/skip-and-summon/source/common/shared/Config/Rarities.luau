--!strict

-- GDD §3.1 and §2.6. Weights are percents and sum to 100. Exponents shift odds with luck.

export type RarityDef = {
	read tier: string,
	read index: number,
	read weight: number,
	read exponent: number,
	read oneInX: number,
	read color: string,
	read edgeColor: string?,
	read income: number,
	read revealSec: number,
	read slowMo: boolean,
	read shake: boolean,
	read cinematic: boolean,
	read announce: string,
}

local function rarity(
	tier: string,
	index: number,
	weight: number,
	exponent: number,
	oneInX: number,
	color: string,
	income: number,
	revealSec: number,
	announce: string,
	slowMo: boolean,
	shake: boolean,
	cinematic: boolean,
	edgeColor: string?
): RarityDef
	return {
		tier = tier,
		index = index,
		weight = weight,
		exponent = exponent,
		oneInX = oneInX,
		color = color,
		edgeColor = edgeColor,
		income = income,
		revealSec = revealSec,
		slowMo = slowMo,
		shake = shake,
		cinematic = cinematic,
		announce = announce,
	}
end

local list: { RarityDef } = {
	rarity("Common", 1, 60, 0, 1.67, "#B9AFC9", 1, 1.0, "none", false, false, false, nil),
	rarity("Uncommon", 2, 25, 0.5, 4, "#6EE07A", 2, 1.2, "none", false, false, false, nil),
	rarity("Rare", 3, 10, 0.8, 10, "#3E7BD6", 5, 1.8, "none", false, false, false, nil),
	rarity("Epic", 4, 4, 1, 25, "#A45DE0", 12, 2.2, "none", false, false, false, nil),
	rarity("Legendary", 5, 0.9, 1, 111, "#F2B33D", 40, 3.5, "server", true, false, false, nil),
	rarity("Mythic", 6, 0.09, 1, 1111, "#E23B4E", 150, 4.5, "global", true, true, false, nil),
	rarity("Secret", 7, 0.01, 1, 10000, "#1A1423", 750, 6, "global", true, false, true, "#4FD1C5"),
}

local byTier: { [string]: RarityDef } = {}
for _, def in list do
	table.freeze(def)
	byTier[def.tier] = def
end
table.freeze(list)
table.freeze(byTier)

local Rarities = {
	list = list,
	byTier = byTier,
}

table.freeze(Rarities)
return Rarities
