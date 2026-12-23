--!strict

-- Meter readout, lock intent, and flight speed. Positions come from Util/Meter.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Meter = require(ReplicatedStorage.Shared.Util.Meter)

local Presentation = require(script.Parent.Presentation)

local params = Pipeline.Skip.params

export type PlatformName = "Mobile" | "PC" | "Console"
export type PhaseName = "Boot" | "Power" | "Angle" | "Await" | "Flight" | "Reveal"
export type InputName = "SkipButton" | "Space" | "Click" | "Touch" | "ButtonA" | "ButtonR2" | "Place" | "Keep" | "Sell"

local MeterView = {}

-- Milliseconds along the token clock. Frozen AFK taps stop at the 12 s eval point.
function MeterView.meterMs(issuedAt: number, now: number, frozen: boolean): number
	local elapsed = now - issuedAt - Presentation.latencySec
	if frozen then
		local cap = params.afkAutoLockSec - Presentation.latencySec
		if elapsed > cap then
			elapsed = cap
		end
	end
	if elapsed ~= elapsed or elapsed < 0 then
		elapsed = 0
	end
	return elapsed * 1000
end

-- True once the server will auto-lock this meter. A sent tap is not frozen.
function MeterView.afkFrozen(issuedAt: number, now: number, sent: boolean): boolean
	if sent then
		return false
	end
	return now - issuedAt >= params.afkAutoLockSec
end

-- Power fill from the bottom, 0–1.
function MeterView.powerFill(power: number): number
	return math.clamp(power / 100, 0, 1)
end

-- Needle rotation for 0°–45° across a half-turn arc.
function MeterView.needleDegrees(angle: number): number
	return math.clamp(angle / params.angleRange, 0, 1) * 180 - 90
end

-- Inclusive perfect window as fractions of the bar or the arc.
function MeterView.perfectSpan(meter: string): (number, number)
	if meter == "angle" then
		local zone = params.angleZones.perfect
		return zone.min / params.angleRange, zone.max / params.angleRange
	end
	local zone = params.powerZones.perfect
	return zone.min / 100, zone.max / 100
end

-- Label for the zone the player is looking at. Auto-lock never reads PERFECT.
function MeterView.zoneLabel(meter: string, zone: string, autoLock: boolean): string
	local shown = zone
	if autoLock and shown == "Perfect" then
		shown = "Good"
	end
	if meter == "angle" then
		if shown == "Perfect" then
			return Strings.skip.anglePerfect
		end
		if shown == "Good" then
			return Strings.skip.angleGood
		end
		if shown == "Bad" then
			return Strings.skip.angleSteep
		end
		if shown == "Plunk" then
			return Strings.skip.anglePlunk
		end
		return ""
	end
	if shown == "Perfect" then
		return Strings.skip.powerPerfect
	end
	if shown == "Good" then
		return Strings.skip.powerGood
	end
	if shown == "Weak" then
		return Strings.skip.powerWeak
	end
	if shown == "Overcharge" then
		return Strings.skip.powerOvercharge
	end
	return ""
end

-- Hex for the live zone. Perfect stays green; auto-lock uses the Good color.
function MeterView.zoneHex(zone: string, autoLock: boolean): string
	local shown = zone
	if autoLock and shown == "Perfect" then
		shown = "Good"
	end
	if shown == "Perfect" then
		return Presentation.perfect
	end
	if shown == "Good" then
		return Presentation.good
	end
	if shown == "Overcharge" or shown == "Plunk" then
		return Presentation.overcharge
	end
	return Presentation.weak
end

-- Chain counter scale. Slow-mo pins it at 2×. From chain 5 it grows 10% a step.
function MeterView.chainScale(chain: number, slow: boolean): number
	if slow then
		return Presentation.slowMoChainScale
	end
	if chain < Presentation.chainScaleFrom then
		return 1
	end
	local scale = 1 + Presentation.chainScaleStep * (chain - (Presentation.chainScaleFrom - 1))
	if scale > Presentation.slowMoChainScale then
		return Presentation.slowMoChainScale
	end
	return scale
end

-- `CHAIN n` once a perfect streak is showing. Empty when the chain is 0.
function MeterView.chainText(chain: number): string
	if chain <= 0 then
		return ""
	end
	return string.format(Strings.skip.chain, chain)
end

function MeterView.skipsText(skips: number): string
	return string.format(Strings.skip.skips, skips)
end

-- Two-decimal luck from the server float, trailing zeros trimmed.
function MeterView.luckText(luck: number): string
	local shown = luck
	if shown ~= shown or shown == math.huge or shown == -math.huge then
		shown = 0
	end
	local scaled = math.floor(shown * 100 + 0.5) / 100
	local text = string.format("%.2f", scaled)
	text = string.gsub(text, "(%..-)0+$", "%1")
	text = string.gsub(text, "%.$", "")
	return string.format(Strings.skip.luck, text)
end

-- Skip-speed selection stored on the snapshot. 2 is Turbo, which the server only saves with the pass.
function MeterView.flightSpeed(throwsCompleted: number, selection: number): number
	if selection == 2 then
		return params.turboSpeed
	end
	if selection >= 1 and throwsCompleted >= params.freeSpeedAfterThrow then
		return params.freeSpeed
	end
	return 1
end

-- Second tap is sent only after the server's 120 ms gap.
function MeterView.angleReady(powerSentAt: number, now: number): boolean
	return now - powerSentAt >= Presentation.angleGapSec
end

local function locksMeter(platform: PlatformName, input: InputName): boolean
	if input == "SkipButton" then
		return true
	end
	if platform == "Mobile" then
		return false
	end
	if platform == "PC" then
		return input == "Space" or input == "Click"
	end
	return input == "ButtonA" or input == "ButtonR2"
end

local function tapsAnywhere(platform: PlatformName, input: InputName): boolean
	if platform == "Mobile" then
		return input == "Touch" or input == "SkipButton"
	end
	if platform == "PC" then
		return input == "Space" or input == "Click" or input == "SkipButton"
	end
	return input == "ButtonA" or input == "SkipButton"
end

-- Gore camera stays off from the live token through flight. The result card turns it back on.
function MeterView.goreBlocked(phase: PhaseName): boolean
	return phase == "Power" or phase == "Angle" or phase == "Await" or phase == "Flight"
end

-- One intent for a press. Mobile locks only from the SKIP button.
function MeterView.intent(
	platform: PlatformName,
	phase: PhaseName,
	input: InputName,
	introPlaying: boolean,
	slowActive: boolean
): string?
	if input == "Place" or input == "Keep" or input == "Sell" then
		if phase == "Reveal" then
			return input
		end
		return nil
	end
	if phase == "Power" or phase == "Angle" then
		if locksMeter(platform, input) then
			return "Lock"
		end
		return nil
	end
	if phase == "Flight" and slowActive and tapsAnywhere(platform, input) then
		return "SkipSlow"
	end
	if phase == "Reveal" and introPlaying and tapsAnywhere(platform, input) then
		return "SkipIntro"
	end
	return nil
end

-- Power and angle at the compensated server clock, for the live bars.
function MeterView.read(
	seed: number,
	powerPeriodSec: number,
	anglePeriodSec: number,
	issuedAt: number,
	now: number,
	powerFrozen: boolean,
	angleFrozen: boolean
): (number, number, string, string)
	local powerMs = MeterView.meterMs(issuedAt, now, powerFrozen)
	local angleMs = MeterView.meterMs(issuedAt, now, angleFrozen)
	local power = Meter.power(seed, powerPeriodSec, powerMs)
	local angle = Meter.angle(seed, anglePeriodSec, angleMs)
	return power, angle, Meter.powerZone(power), Meter.angleZone(angle)
end

return MeterView
