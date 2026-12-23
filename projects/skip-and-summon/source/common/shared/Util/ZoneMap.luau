--!strict

-- Map zone query. Pure: no Lighting writes and no lake id.
-- Map v4 (16 Dec 2026): the Mistwood and Glacier banks are removed; the walled lake + hub is the map.
-- Throws still use the selected lake. This only describes where a character is standing.

export type ZoneId = "Hub" | "PebblePond"

export type Rect = {
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

export type Weights = {
	Hub: number,
	PebblePond: number,
}

export type ZoneSample = {
	zone: ZoneId,
	weights: Weights,
}

local BLEND = 64

local RECTS: { [ZoneId]: Rect } = {
	-- Both rectangles stay inside the perimeter wall (Config/Perimeter inner faces).
	Hub = { minX = -200, maxX = 200, minZ = -176, maxZ = -20 },
	-- Far shore (Z 700..800) stays Pebble Pond so the landmark is not an unzoned void.
	PebblePond = { minX = -200, maxX = 200, minZ = 0, maxZ = 800 },
}

local IDS: { ZoneId } = { "Hub", "PebblePond" }

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function outside(x: number, z: number, rect: Rect): (number, number, number)
	local dx = 0
	if x < rect.minX then
		dx = rect.minX - x
	elseif x > rect.maxX then
		dx = x - rect.maxX
	end
	local dz = 0
	if z < rect.minZ then
		dz = rect.minZ - z
	elseif z > rect.maxZ then
		dz = z - rect.maxZ
	end
	if dx == 0 and dz == 0 then
		return 0, dx, dz
	end
	return math.sqrt(dx * dx + dz * dz), dx, dz
end

local function influence(x: number, z: number, rect: Rect): number
	local dist = outside(x, z, rect)
	if dist == 0 then
		local inset = math.min(x - rect.minX, rect.maxX - x, z - rect.minZ, rect.maxZ - z)
		return 0.65 + 0.35 * smooth(inset / BLEND)
	end
	if dist >= BLEND then
		return 0
	end
	return smooth(1 - dist / BLEND) * 0.65
end

local function winner(weights: Weights): ZoneId
	local best: ZoneId = "Hub"
	local bestW = -1
	for _, id in IDS do
		local w = weights[id]
		if w > bestW then
			bestW = w
			best = id
		end
	end
	return best
end

local function nearest(x: number, z: number): ZoneId
	local best: ZoneId = "Hub"
	local bestD = math.huge
	for _, id in IDS do
		local dist = outside(x, z, RECTS[id])
		if dist < bestD then
			bestD = dist
			best = id
		end
	end
	return best
end

local ZoneMap = {
	blendStuds = BLEND,
	ids = IDS,
	bounds = RECTS,
}

-- Fills `weights` in place. Returns the winning zone. Weights are >= 0 and sum to 1.
function ZoneMap.writeAt(x: number, z: number, weights: Weights): ZoneId
	if x ~= x or z ~= z or x == math.huge or z == math.huge or x == -math.huge or z == -math.huge then
		weights.Hub = 1
		weights.PebblePond = 0
		return "Hub"
	end
	local sum = 0
	for _, id in IDS do
		local w = influence(x, z, RECTS[id])
		weights[id] = w
		sum += w
	end
	if sum <= 0 then
		local id = nearest(x, z)
		for _, other in IDS do
			weights[other] = if other == id then 1 else 0
		end
		return id
	end
	for _, id in IDS do
		weights[id] /= sum
	end
	return winner(weights)
end

-- Zone id plus blend weights for lighting. Allocates; clients should call writeAt.
function ZoneMap.zoneAt(x: number, z: number): ZoneSample
	local weights: Weights = {
		Hub = 0,
		PebblePond = 0,
	}
	local zone = ZoneMap.writeAt(x, z, weights)
	return {
		zone = zone,
		weights = weights,
	}
end

return ZoneMap
