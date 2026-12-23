--!strict

-- One policy refresh per player. Pending and failed stay closed (GDD §10.4).

local PolicyDecision = require(script.Parent.PolicyDecision)

export type Status = PolicyDecision.Status

export type Cache = {
	paid: Status,
	trade: Status,
	pending: number,
	generation: number,
}

local PolicyCache = {}

function PolicyCache.new(): Cache
	return {
		paid = "failed",
		trade = "failed",
		pending = 0,
		generation = 0,
	}
end

-- Opens a refresh. Paid luck and trading stay closed until this ticket finishes.
function PolicyCache.begin(cache: Cache): number
	cache.generation += 1
	cache.pending += 1
	return cache.generation
end

-- Closes the cache so an in-flight refresh cannot publish for a player who left.
function PolicyCache.fail(cache: Cache)
	cache.generation += 1
	cache.pending = 0
	cache.paid = "failed"
	cache.trade = "failed"
end

-- Writes only the newest ticket. Every begin has one finish, including a stale one.
function PolicyCache.finish(cache: Cache, ticket: number, paid: Status, trade: Status): boolean
	if cache.pending > 0 then
		cache.pending -= 1
	end
	if ticket ~= cache.generation then
		return false
	end
	cache.paid = paid
	cache.trade = trade
	return true
end

function PolicyCache.canReceivePaidLuck(cache: Cache): boolean
	if cache.pending > 0 then
		return false
	end
	return cache.paid == "eligible"
end

function PolicyCache.canTrade(cache: Cache): boolean
	if cache.pending > 0 then
		return false
	end
	return cache.trade == "eligible"
end

return PolicyCache
