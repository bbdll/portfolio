--!strict

-- Stone position from server bounce rows and a server-clock elapsed time.
-- ThrowEcho is plot, bounces, reach, and tier. echoDist places the other players' stones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local TextNum = require(script.Parent.TextNum)

local Presentation = require(script.Parent.Presentation)

local params = Pipeline.Skip.params

export type WireBounce = {
	tMs: number,
	distStuds: number,
	perfect: number | boolean,
}

export type Bounce = {
	tMs: number,
	distStuds: number,
	perfect: boolean,
}

export type Sample = {
	dist: number,
	segmentU: number,
	skips: number,
	chain: number,
	bestChain: number,
	done: boolean,
	simMs: number,
}

export type Playback = {
	speed: number,
	slowStartMs: number,
	useSlow: boolean,
	skippedAtWall: number?,
}

local StonePath = {}

local function pace(speed: number): number
	if speed ~= speed or speed <= 0 or speed == math.huge then
		return 1
	end
	return speed
end

-- Drops the fixed 60-row pad. A real bounce time is never 0.
function StonePath.trim(events: { WireBounce }): { Bounce }
	local out: { Bounce } = {}
	for _, event in events do
		if event.tMs <= 0 then
			break
		end
		local perfect = event.perfect == true or event.perfect == 1
		table.insert(out, {
			tMs = event.tMs,
			distStuds = event.distStuds,
			perfect = perfect,
		})
	end
	return out
end

-- Sim-time when the last three bounces begin. Short flights start at 0.
function StonePath.slowStartMs(events: { Bounce }): number
	local count = #events
	if count <= Presentation.slowMoTail then
		return 0
	end
	return events[count - Presentation.slowMoTail].tMs
end

local function slowed(wallSec: number, playback: Playback): number
	local speed = pace(playback.speed)
	local startMs = playback.slowStartMs
	if startMs < 0 then
		startMs = 0
	end
	local wallToStart = (startMs / 1000) / speed
	if wallSec <= wallToStart then
		return wallSec * speed * 1000
	end
	local into = wallSec - wallToStart
	local slowWall = math.min(into, Presentation.slowMoMaxSec)
	local sim = startMs + slowWall * speed * Presentation.slowMoScale * 1000
	local extra = into - slowWall
	if extra > 0 then
		sim += extra * speed * 1000
	end
	return sim
end

-- 1× event time at this wall-clock second. Slow-mo is 0.35× on top of skip speed.
function StonePath.simMs(wallSec: number, playback: Playback): number
	local wall = wallSec
	if wall < 0 or wall ~= wall then
		wall = 0
	end
	if not playback.useSlow then
		return wall * pace(playback.speed) * 1000
	end
	local skipped = playback.skippedAtWall
	if skipped == nil or wall <= skipped then
		return slowed(wall, playback)
	end
	local base = slowed(skipped, playback)
	return base + (wall - skipped) * pace(playback.speed) * 1000
end

-- Distance and chain at `simMs`. After the last bounce, distance is the credited landing.
function StonePath.sample(events: { Bounce }, simMs: number, landingStuds: number): Sample
	local skips = 0
	local chain = 0
	local best = 0
	local prevT = 0
	local prevD = 0
	local dist = 0
	local segmentU = 0
	local endMs = 0
	local count = #events
	if count > 0 then
		endMs = events[count].tMs
	end
	local done = count == 0 or simMs >= endMs

	for _, event in events do
		if not done and simMs < event.tMs then
			local span = event.tMs - prevT
			segmentU = if span <= 0 then 1 else (simMs - prevT) / span
			dist = prevD + (event.distStuds - prevD) * segmentU
			break
		end
		skips += 1
		if event.perfect then
			chain += 1
			if chain > best then
				best = chain
			end
		else
			chain = 0
		end
		prevT = event.tMs
		prevD = event.distStuds
		dist = event.distStuds
		segmentU = 1
	end

	if done then
		dist = landingStuds
		segmentU = 1
	end

	return {
		dist = dist,
		segmentU = segmentU,
		skips = skips,
		chain = chain,
		bestChain = best,
		done = done,
		simMs = simMs,
	}
end

-- Hop height inside the current segment. Peaks halfway between bounces.
function StonePath.hopHeight(segmentU: number): number
	local u = math.clamp(segmentU, 0, 1)
	return math.sin(math.pi * u) * Presentation.hopStuds
end

-- World offset along a unit forward. Y is the hop, not a physics result.
function StonePath.offset(
	dist: number,
	hop: number,
	originX: number,
	originY: number,
	originZ: number,
	forwardX: number,
	forwardY: number,
	forwardZ: number
): (number, number, number)
	return originX + forwardX * dist, originY + forwardY * dist + hop, originZ + forwardZ * dist
end

-- Hub water edge. Dock i sits on X = (i - center) * dockPitch, throwing toward +Z.
function StonePath.hubWaterEdge(plot: number): (number, number, number)
	local x = (plot - Presentation.dockCenterIndex) * Presentation.dockPitch
	return x, Presentation.waterY, 0
end

-- Nearest hub dock in the XZ plane. Used until a DockSpawn part exists.
function StonePath.nearestHubPlot(x: number, z: number): number
	local best = 1
	local bestD = math.huge
	for plot = 1, Presentation.plotCount do
		local dockX, _dockY, dockZ = StonePath.hubWaterEdge(plot)
		local dx = x - dockX
		local dz = z - dockZ
		local dist = dx * dx + dz * dz
		if dist < bestD then
			bestD = dist
			best = plot
		end
	end
	return best
end

-- Straight echo. `reachPct` and bounce count are the only positions on ThrowEcho.
function StonePath.echoDist(
	reachPct: number,
	lakeLength: number,
	bounces: number,
	wallSec: number,
	speed: number
): (number, boolean)
	local pct = reachPct
	if pct ~= pct then
		pct = 0
	end
	pct = math.clamp(pct, 0, 100)
	local length = lakeLength
	if length ~= length or length < 0 then
		length = 0
	end
	local target = pct / 100 * length
	local flight = (params.flightBaseSec + params.flightPerBounceSec * math.max(0, bounces)) / pace(speed)
	if flight <= 0 then
		return target, true
	end
	local wall = wallSec
	if wall < 0 or wall ~= wall then
		wall = 0
	end
	local u = math.clamp(wall / flight, 0, 1)
	return target * u, u >= 1
end

-- Zone id 1–4 to a banner key. Near has no banner.
function StonePath.zoneKey(zoneId: number): string?
	if zoneId == 2 then
		return "zoneMid"
	end
	if zoneId == 3 then
		return "zoneFar"
	end
	if zoneId == 4 then
		return "zoneShore"
	end
	return nil
end

function StonePath.zoneBanner(zoneId: number): string
	local key = StonePath.zoneKey(zoneId)
	if key == "zoneMid" then
		return Strings.skip.zoneMid
	end
	if key == "zoneFar" then
		return Strings.skip.zoneFar
	end
	if key == "zoneShore" then
		return string.format(Strings.skip.zoneShore, TextNum.mult(params.zoneMult.Shore))
	end
	return ""
end

return StonePath
