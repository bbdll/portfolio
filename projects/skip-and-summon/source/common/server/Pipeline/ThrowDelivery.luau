--!strict

-- Owner-facing throw result. The slow-mo flag is part of that result (GDD §2.9, §7.5).

local LuckRoll = require(script.Parent.LuckRoll)
local Wire = require(script.Parent.Wire)

export type OwnerThrow = {
	wire: Wire.WireThrow,
	slowMo: boolean,
	tier: string,
	perfectPower: boolean,
	perfectAngle: boolean,
}

local ThrowDelivery = {}

-- Copies the roll's slow-mo bit onto the result the owner is given.
function ThrowDelivery.owner(
	tokenId: number,
	chain: Wire.ChainView,
	luck: number,
	catchInfo: Wire.WireCatch,
	roll: LuckRoll.RollResult,
	perfectPower: boolean,
	perfectAngle: boolean,
	flightStart: number?
): OwnerThrow
	return {
		wire = Wire.throwResult(tokenId, chain, luck, catchInfo, roll.slowMo, flightStart),
		slowMo = roll.slowMo,
		tier = roll.tier,
		perfectPower = perfectPower,
		perfectAngle = perfectAngle,
	}
end

return ThrowDelivery
