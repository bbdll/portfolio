--!strict
-- Kova (token bucket) oran sınırlayıcı: en fazla `capacity` ani istek, sonra saniyede `refillPerSecond` yeni hak.
-- Zaman dışarıdan verilir (os.clock), böylece birim testte kontrol edilebilir. Saf modül.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, updated: number }
type Fields = {
	_capacity: number,
	_refill: number,
	_buckets: { [any]: Bucket },
}
export type RateLimiter = typeof(setmetatable({} :: Fields, RateLimiter))

function RateLimiter.new(capacity: number, refillPerSecond: number): RateLimiter
	assert(capacity >= 1, "capacity en az 1 olmalı")
	assert(refillPerSecond > 0, "refillPerSecond pozitif olmalı")
	local self: Fields = { _capacity = capacity, _refill = refillPerSecond, _buckets = {} }
	return setmetatable(self, RateLimiter)
end

-- İstek geçebiliyorsa hakkı düşer ve true döner.
function RateLimiter.allow(self: RateLimiter, key: any, now: number): boolean
	if now ~= now then
		return false -- NaN zaman kovayı kalıcı bozmasın
	end
	local bucket = self._buckets[key]
	if bucket == nil then
		bucket = { tokens = self._capacity, updated = now }
		self._buckets[key] = bucket
	else
		local elapsed = math.max(0, now - bucket.updated)
		bucket.tokens = math.min(self._capacity, bucket.tokens + elapsed * self._refill)
		bucket.updated = math.max(bucket.updated, now) -- geri giden saat aynı süreyi iki kez saydırmasın
	end
	if bucket.tokens >= 1 - 1e-9 then -- kayan nokta payı: tam 3 saniye sonra 0.99999... reddedilmesin
		bucket.tokens -= 1
		return true
	end
	return false
end

-- Oyuncu çıkınca belleği temizle.
function RateLimiter.forget(self: RateLimiter, key: any)
	self._buckets[key] = nil
end

return RateLimiter
