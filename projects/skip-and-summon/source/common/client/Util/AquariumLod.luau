--!strict

-- Display poses sit inside the 16-stud glass. Logical slot indices stay on the inventory.
-- Map v2: walls are 14 studs, the roof peak is 20, and the open centre is 8 studs wide.

local AquariumLod = {
	fullStuds = 80,
	slowStuds = 200,
	slowHz = 4,
	liveCap = 240,
	columns = 3,
	colSpacing = 4.45,
	rowStep = 2.55,
	frontZ = 3.8,
	backZ = -3.8,
	baseY = 0.85,
	dockYaw = 10,
	innerHalf = 6.6,
	innerLimit = 7.2,
	roofY = 20.6,
	roofPeak = 20,
	opening = 8,
	edgeClear = 0.3,
}

export type Band = "full" | "slow" | "hidden"

function AquariumLod.band(distance: number): Band
	if distance ~= distance or distance == math.huge then
		return "hidden"
	end
	if distance < AquariumLod.fullStuds then
		return "full"
	end
	if distance < AquariumLod.slowStuds then
		return "slow"
	end
	return "hidden"
end

-- Local x, y, z and yaw degrees. Rows alternate depth and step up. Yaw faces the dock (±10°).
function AquariumLod.display(slot: number): (number, number, number, number)
	local index = math.max(math.floor(slot), 1) - 1
	local col = index % AquariumLod.columns
	local row = math.floor(index / AquariumLod.columns)
	local x = (col - (AquariumLod.columns - 1) / 2) * AquariumLod.colSpacing
	local z = if row % 2 == 0 then AquariumLod.frontZ else AquariumLod.backZ
	local y = AquariumLod.baseY + math.floor(row / 2) * AquariumLod.rowStep
	local yaw = 180 + (if col % 2 == 0 then -AquariumLod.dockYaw else AquariumLod.dockYaw)
	return x, y, z, yaw
end

function AquariumLod.slotLocal(slot: number): (number, number, number)
	local x, y, z = AquariumLod.display(slot)
	return x, y, z
end

-- Half-width of the roof opening after the 0.3-stud edge clearance.
function AquariumLod.openingLimit(): number
	return AquariumLod.opening * 0.5 - AquariumLod.edgeClear
end

-- Local Y whose crest (pivot + torso length) clears the roof peak.
function AquariumLod.roofLocal(originY: number, lengthStuds: number): number
	local length = lengthStuds
	if length ~= length or length < 0 then
		length = 0
	end
	local origin = originY
	if origin ~= origin then
		origin = 0
	end
	local y = AquariumLod.roofY
	local crest = origin + y + length
	if crest <= AquariumLod.roofPeak then
		y += AquariumLod.roofPeak - crest + 0.2
	end
	return y
end

function AquariumLod.crest(originY: number, lengthStuds: number): number
	local length = if lengthStuds ~= lengthStuds or lengthStuds < 0 then 0 else lengthStuds
	local origin = if originY ~= originY then 0 else originY
	return origin + AquariumLod.roofLocal(origin, length) + length
end

export type HugeSlot = {
	slot: number,
	huge: boolean,
}

-- Lowest huge slot, unless `prefer` is one of the huge slots on this tank.
function AquariumLod.rising(entries: { HugeSlot }, prefer: number?): number?
	if prefer ~= nil then
		for _, entry in entries do
			if entry.huge and entry.slot == prefer then
				return prefer
			end
		end
	end
	local best: number? = nil
	for _, entry in entries do
		if entry.huge and (best == nil or entry.slot < best) then
			best = entry.slot
		end
	end
	return best
end

return AquariumLod
