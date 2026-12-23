--!strict

-- Pure-Luau motion and tint math for Map v7.2 layered water and emergent day/night water props.
-- Shared by NightController and tests/sim/WaterProps.
-- Photosensitivity: shimmer and bob frequencies stay well under Night.maxFlickerHz (<= 0.35 Hz).
-- Reduced Flashes / Reduced Motion: holds steady transparency and zero bob; fades and sink/rise still run.

local WaterPlan = {}

export type PropState = {
	rise: number,
	yOffset: number,
	alphaFactor: number,
}

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Linearly blends a water surface part's DayColor and NightColor across night blend [0..1].
function WaterPlan.surfaceColor(dayColor: Color3, nightColor: Color3, blend: number): Color3
	return dayColor:Lerp(nightColor, math.clamp(blend, 0, 1))
end

-- Gentle shimmer on Sheen and Foam layers. Under and Main stay steady so water depth never flickers.
function WaterPlan.sheenTransparency(
	base: number,
	layer: string,
	blend: number,
	clock: number,
	seed: number,
	reduced: boolean
): number
	if reduced or (layer ~= "Sheen" and layer ~= "Foam") then
		return math.clamp(base, 0, 1)
	end
	local amp = if layer == "Sheen" then 0.095 else 0.035
	-- Slightly calmer shimmer at full night so bioluminescent props lead the eye.
	local scale = 1 - 0.25 * math.clamp(blend, 0, 1)
	local hz = 0.22 + (math.abs(seed) % 5) * 0.025
	local wave = math.sin(clock * hz * math.pi * 2 + seed)
	return math.clamp(base + amp * scale * wave, 0, 1)
end

function WaterPlan.spark(clock: number, seed: number, base: number, reduced: boolean): (number, number)
	if reduced then
		return 0, base
	end
	local wave = math.sin(clock * (1.66 + 0.09 * (seed % 5)) + seed)
	return 1.95 * math.sin(clock * 0.85 + seed), math.clamp(base + 0.37 * (1 - wave), 0, 1)
end

-- Emergent prop pose across night blend [0..1].
-- Day props sink across [0.10..0.55]; night props rise across [0.45..0.90] so they cross cleanly.
function WaterPlan.propState(
	isNightProp: boolean,
	blend: number,
	sinkDepth: number,
	clock: number,
	seed: number,
	reduced: boolean
): PropState
	local b = math.clamp(blend, 0, 1)
	local rise = if isNightProp then smoothstep(0.45, 0.9, b) else 1 - smoothstep(0.1, 0.55, b)
	local depth = math.max(0, sinkDepth)
	local bob = 0
	if not reduced and rise > 0.01 then
		-- Slow ~0.14 Hz water bob; gentle enough to read as buoyancy without distraction.
		bob = 0.18 * rise * math.sin(clock * 0.9 + seed)
	end
	return {
		rise = rise,
		yOffset = -depth * (1 - rise) + bob,
		alphaFactor = rise,
	}
end

-- Per-part transparency for emergent water props. Neon parts get a slow pulse unless reduced.
function WaterPlan.partTransparency(
	baseTarget: number,
	alphaFactor: number,
	isNeon: boolean,
	clock: number,
	seed: number,
	reduced: boolean
): number
	local factor = math.clamp(alphaFactor, 0, 1)
	if isNeon and factor > 0.05 and not reduced then
		local shimmer = 0.84 + 0.16 * math.sin(clock * 1.4 + seed)
		factor *= shimmer
	end
	return math.clamp(1 - factor * (1 - math.clamp(baseTarget, 0, 1)), 0, 1)
end

return WaterPlan
