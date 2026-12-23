--!strict

-- GDD §3.5. Shore and Fog stack on Huge. Sunshower applies to Shiny only.

local shiny = {
	oneIn = 200,
	incomeMult = 3,
	sunshowerMult = 2,
}
local huge = {
	oneIn = 500,
	incomeMult = 5,
	shoreMult = 2,
	fogMult = 2,
}

table.freeze(shiny)
table.freeze(huge)

local Variants = {
	shiny = shiny,
	huge = huge,
}

table.freeze(Variants)
return Variants
