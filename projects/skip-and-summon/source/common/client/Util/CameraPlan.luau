--!strict

-- Which camera rig to use. The server `slowMo` flag is the big-moment signal.

local Presentation = require(script.Parent.Presentation)

export type Rig = "dock" | "side" | "front"

export type MeterCam = {
	meterOn: boolean,
	goreAmp: number,
	goreFovAmp: number,
	tiltPeak: number,
}

local CameraPlan = {}

-- 0 off, 1 big moments, 2 always. Anything else is big moments.
function CameraPlan.allow(serverSlow: boolean, clipMode: number): boolean
	if clipMode == 0 then
		return false
	end
	if clipMode == 2 then
		return true
	end
	return serverSlow
end

-- Dock until the slow-mo tail, then the side rig, then a low front angle after the splash.
function CameraPlan.rig(enabled: boolean, simMs: number, slowStartMs: number, skipped: boolean, done: boolean): Rig
	if done and enabled then
		return "front"
	end
	if enabled and not skipped and simMs >= slowStartMs then
		return "side"
	end
	return "dock"
end

function CameraPlan.letterbox(rig: Rig, replaying: boolean): boolean
	return replaying or rig == "side" or rig == "front"
end

function CameraPlan.fov(base: number, chain: number): number
	if chain >= Presentation.chainGold then
		return base - Presentation.chainFovDrop
	end
	return base
end

-- Slider 0 is still. 100 is the 0.30 stud Mythic ceiling.
function CameraPlan.shakeStuds(slider: number): number
	if slider ~= slider or slider <= 0 then
		return 0
	end
	local t = math.clamp(slider, 0, 100) / 100
	return Presentation.shakeMinStuds + (Presentation.shakeMaxStuds - Presentation.shakeMinStuds) * t
end

-- The rising edge of the meter drops a gore punch and the summon tilt that were already running.
function CameraPlan.onMeter(state: MeterCam, on: boolean): MeterCam
	if on and not state.meterOn then
		return {
			meterOn = true,
			goreAmp = 0,
			goreFovAmp = 0,
			tiltPeak = 0,
		}
	end
	return {
		meterOn = on,
		goreAmp = state.goreAmp,
		goreFovAmp = state.goreFovAmp,
		tiltPeak = state.tiltPeak,
	}
end

function CameraPlan.replayIndex(elapsed: number): number
	local slice = Presentation.replayPlaySec / Presentation.replayAngles
	if slice <= 0 then
		return 1
	end
	local index = math.floor(elapsed / slice) + 1
	if index < 1 then
		return 1
	end
	if index > Presentation.replayAngles then
		return Presentation.replayAngles
	end
	return index
end

-- Unit side vector (right of forward) on the XZ plane.
function CameraPlan.side(forwardX: number, forwardZ: number): (number, number)
	local rx = -forwardZ
	local rz = forwardX
	local len = math.sqrt(rx * rx + rz * rz)
	if len < 1e-6 then
		return 1, 0
	end
	return rx / len, rz / len
end

return CameraPlan
