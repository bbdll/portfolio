--!strict

-- Id pool for splash rings and echo stones. Callers keep the parts and reuse ids.

export type Pool = {
	cap: number,
	free: { number },
	live: { number },
	next: number,
}

local PartPool = {}

function PartPool.new(cap: number): Pool
	return {
		cap = cap,
		free = {},
		live = {},
		next = 0,
	}
end

-- Next free id, or nil when `cap` ids are already live.
function PartPool.acquire(pool: Pool): number?
	local freeCount = #pool.free
	if freeCount > 0 then
		local id = pool.free[freeCount]
		pool.free[freeCount] = nil
		table.insert(pool.live, id)
		return id
	end
	if #pool.live >= pool.cap then
		return nil
	end
	pool.next += 1
	table.insert(pool.live, pool.next)
	return pool.next
end

-- Returns `id` to the free list. Unknown ids are ignored.
function PartPool.release(pool: Pool, id: number)
	local live = pool.live
	for index, liveId in live do
		if liveId == id then
			table.remove(live, index)
			table.insert(pool.free, id)
			return
		end
	end
end

-- Drops the oldest live id when the pool is full, then acquires one.
function PartPool.recycleOldest(pool: Pool): number
	if #pool.live >= pool.cap and #pool.live > 0 then
		PartPool.release(pool, pool.live[1])
	end
	local id = PartPool.acquire(pool)
	if id == nil then
		error("pool recycle failed")
	end
	return id
end

return PartPool
