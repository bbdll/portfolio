--!strict
-- Üs dağıtımı: hangi oyuncu hangi üsse sahip. Saf modül.

local PlotAllocator = {}
PlotAllocator.__index = PlotAllocator

type Fields = {
	_count: number,
	_ownerByPlot: { [number]: number },
	_plotByOwner: { [number]: number },
}
export type PlotAllocator = typeof(setmetatable({} :: Fields, PlotAllocator))

function PlotAllocator.new(count: number): PlotAllocator
	assert(type(count) == "number" and count >= 1 and math.floor(count) == count, "count pozitif tam sayı olmalı")
	local self: Fields = { _count = count, _ownerByPlot = {}, _plotByOwner = {} }
	return setmetatable(self, PlotAllocator)
end

-- En küçük numaralı boş üssü verir. Oyuncunun zaten üssü varsa onu döner. Yer yoksa nil.
function PlotAllocator.claim(self: PlotAllocator, userId: number): number?
	local existing = self._plotByOwner[userId]
	if existing then
		return existing
	end
	for index = 1, self._count do
		if self._ownerByPlot[index] == nil then
			self._ownerByPlot[index] = userId
			self._plotByOwner[userId] = index
			return index
		end
	end
	return nil
end

-- Oyuncunun üssünü boşaltır ve boşalan numarayı döner.
function PlotAllocator.release(self: PlotAllocator, userId: number): number?
	local index = self._plotByOwner[userId]
	if index == nil then
		return nil
	end
	self._plotByOwner[userId] = nil
	self._ownerByPlot[index] = nil
	return index
end

function PlotAllocator.ownerOf(self: PlotAllocator, index: number): number?
	return self._ownerByPlot[index]
end

function PlotAllocator.plotOf(self: PlotAllocator, userId: number): number?
	return self._plotByOwner[userId]
end

function PlotAllocator.freeCount(self: PlotAllocator): number
	local used = 0
	for _ in self._plotByOwner do
		used += 1
	end
	return self._count - used
end

return PlotAllocator
