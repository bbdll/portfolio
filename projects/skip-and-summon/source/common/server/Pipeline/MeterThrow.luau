--!strict

-- Token timing to a ThrowState. Auto Skip is Good/Good and never Perfect (GDD §2.2, §10.2).

local Meter = require(game:GetService("ReplicatedStorage").Shared.Util.Meter)
local Pipeline = require(game:GetService("ReplicatedStorage").Shared.Config.Pipeline)

local params = Pipeline.Skip.params

-- Reference Good/Good row: P = 0.60 and a Good angle (GDD §2.5 case A, §2.7 quote).
local AUTO_POWER = 60
local AUTO_ANGLE = 12

export type Context = {
	seed: number,
	powerPeriodSec: number,
	anglePeriodSec: number,
	issuedAt: number,
	goodGood: boolean,
}

export type Intent = {
	powerAt: number,
	angleAt: number,
	powerAuto: boolean,
	angleAuto: boolean,
}

export type ThrowState = {
	power: number,
	angle: number,
	pQ: number,
	aQ: number,
}

local MeterThrow = {}

local function demote(quality: number, auto: boolean): number
	if auto and quality >= params.qualityPerfect then
		return params.qualityGood
	end
	return quality
end

-- Nil when a period is not a positive finite number.
function MeterThrow.resolve(ctx: Context, intent: Intent): ThrowState?
	if ctx.goodGood then
		return {
			power = AUTO_POWER,
			angle = AUTO_ANGLE,
			pQ = params.qualityGood,
			aQ = params.qualityGood,
		}
	end
	if ctx.powerPeriodSec ~= ctx.powerPeriodSec or ctx.powerPeriodSec <= 0 or ctx.powerPeriodSec == math.huge then
		return nil
	end
	if ctx.anglePeriodSec ~= ctx.anglePeriodSec or ctx.anglePeriodSec <= 0 or ctx.anglePeriodSec == math.huge then
		return nil
	end
	local powerMs = math.max(0, (intent.powerAt - ctx.issuedAt) * 1000)
	local angleMs = math.max(0, (intent.angleAt - ctx.issuedAt) * 1000)
	local power = Meter.power(ctx.seed, ctx.powerPeriodSec, powerMs)
	local angle = Meter.angle(ctx.seed, ctx.anglePeriodSec, angleMs)
	local pQ, aQ = Meter.qualities(power, angle, false)
	return {
		power = power,
		angle = angle,
		pQ = demote(pQ, intent.powerAuto),
		aQ = demote(aQ, intent.angleAuto),
	}
end

return MeterThrow
