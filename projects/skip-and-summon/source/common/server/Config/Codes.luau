--!strict

-- Server-only. GDD §8.6 names SKIPSTART (Lucky Bait ×3) for the public launch. Do not replicate this module.

export type CodeReward = {
	read code: string,
	read luckyBait: number,
}

local skipStart: CodeReward = {
	code = "SKIPSTART",
	luckyBait = 3,
}
table.freeze(skipStart)

local Codes: { [string]: CodeReward } = {
	SKIPSTART = skipStart,
}

table.freeze(Codes)
return Codes
