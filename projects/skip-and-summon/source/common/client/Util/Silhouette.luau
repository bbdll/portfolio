--!strict

-- Dark silhouette of the creature block, or the body box when the mesh has no blocks yet.

local CreatureLook = require(script.Parent.CreatureLook)

local SIZE = 16

export type Mask = { { boolean } }

local Silhouette = {
	ink = "1A1423",
	field = "C9D9EA",
}

local function blank(): Mask
	local mask: Mask = table.create(SIZE)
	for y = 1, SIZE do
		local row: { boolean } = table.create(SIZE, false)
		mask[y] = row
	end
	return mask
end

type Box = {
	ox: number,
	oy: number,
	sx: number,
	sy: number,
}

function Silhouette.mask(creatureId: number): Mask
	local mask = blank()
	local look = CreatureLook.resolve(creatureId, false, false, nil)
	local boxes: { Box } = {}
	if look ~= nil then
		for _, block in look.blocks do
			table.insert(boxes, { ox = block.ox, oy = block.oy, sx = block.sx, sy = block.sy })
		end
	end
	if #boxes == 0 then
		table.insert(boxes, { ox = 0, oy = 0.6, sx = 2.4, sy = 1.2 })
	end
	local minX = math.huge
	local maxX = -math.huge
	local minY = math.huge
	local maxY = -math.huge
	for _, box in boxes do
		minX = math.min(minX, box.ox - box.sx / 2)
		maxX = math.max(maxX, box.ox + box.sx / 2)
		minY = math.min(minY, box.oy - box.sy / 2)
		maxY = math.max(maxY, box.oy + box.sy / 2)
	end
	local spanX = math.max(maxX - minX, 0.01)
	local spanY = math.max(maxY - minY, 0.01)
	for _, box in boxes do
		local x0 = math.floor((box.ox - box.sx / 2 - minX) / spanX * 12) + 3
		local x1 = math.ceil((box.ox + box.sx / 2 - minX) / spanX * 12) + 2
		local y0 = math.floor((maxY - (box.oy + box.sy / 2)) / spanY * 12) + 3
		local y1 = math.ceil((maxY - (box.oy - box.sy / 2)) / spanY * 12) + 2
		for y = y0, y1 do
			for x = x0, x1 do
				if x >= 2 and x <= 15 and y >= 2 and y <= 15 then
					mask[y][x] = true
				end
			end
		end
	end
	return mask
end

function Silhouette.opaque(mask: Mask): number
	local count = 0
	for y = 1, SIZE do
		for x = 1, SIZE do
			if mask[y][x] then
				count += 1
			end
		end
	end
	return count
end

return Silhouette
