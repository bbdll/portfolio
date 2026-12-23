--!strict

-- Token buckets for the remotes in GDD §14.3. `cap` is the burst; `rate` refills per second.

export type Bucket = {
	tokens: number,
	lastRefill: number,
}

type Limit = {
	cap: number,
	rate: number,
}

local LIMITS: { [string]: Limit } = {
	CancelAim = { cap = 5, rate = 3 },
	RequestToken = { cap = 2, rate = 1 },
	LockPower = { cap = 2, rate = 1 },
	LockAngle = { cap = 2, rate = 1 },
	PlaceCreature = { cap = 6, rate = 3 },
	RemoveCreature = { cap = 6, rate = 3 },
	SellCreatures = { cap = 2, rate = 0.5 },
	LockCreature = { cap = 6, rate = 3 },
	BuyGear = { cap = 3, rate = 1 },
	Equip = { cap = 4, rate = 2 },
	BuyUpgrade = { cap = 4, rate = 2 },
	BuyDecor = { cap = 3, rate = 1 },
	HatchEgg = { cap = 3, rate = 1.5 },
	PetAction = { cap = 6, rate = 3 },
	FunAction = { cap = 4, rate = 2 },
	UnlockLake = { cap = 2, rate = 0.5 },
	TravelLake = { cap = 2, rate = 0.5 },
	UseItem = { cap = 2, rate = 1 },
	BuyEventOffer = { cap = 2, rate = 1 },
	RequestLeaderboard = { cap = 2, rate = 0.5 },
	ClaimOffline = { cap = 2, rate = 0.2 },
	ClaimLogin = { cap = 2, rate = 0.2 },
	ClaimQuest = { cap = 4, rate = 1 },
	Visit = { cap = 1, rate = 0.2 },
	GiveShell = { cap = 1, rate = 0.5 },
	GiftOffer = { cap = 1, rate = 0.1 },
	GiftRespond = { cap = 2, rate = 0.5 },
	RedeemCode = { cap = 3, rate = 0.2 },
	SetSetting = { cap = 10, rate = 5 },
	RequestSnapshot = { cap = 2, rate = 0.2 },
	RequestQuote = { cap = 2, rate = 0.5 },
	ConfirmQuote = { cap = 2, rate = 0.5 },
	FunnelStep = { cap = 4, rate = 1 },
	SessionHello = { cap = 2, rate = 0.2 },
	ClientMarker = { cap = 2, rate = 0.5 },
	FendTap = { cap = 6, rate = 6 },
	GoreHookDone = { cap = 2, rate = 0.5 },
}

local buckets: { [Player]: { [string]: Bucket } } = {}

local RateLimiter = {}

function RateLimiter.create(_ratePerSecond: number, burst: number): Bucket
	return {
		tokens = burst,
		lastRefill = os.clock(),
	}
end

function RateLimiter.tryConsume(bucket: Bucket, ratePerSecond: number, burst: number, now: number?): boolean
	local t = now or os.clock()
	local elapsed = t - bucket.lastRefill
	if elapsed > 0 then
		bucket.tokens = math.min(burst, bucket.tokens + elapsed * ratePerSecond)
		bucket.lastRefill = t
	end
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RateLimiter.take(player: Player, name: string, now: number?): boolean
	local lim = LIMITS[name]
	if lim == nil then
		return false
	end
	local per = buckets[player]
	if per == nil then
		per = {}
		buckets[player] = per
	end
	local bucket = per[name]
	if bucket == nil then
		bucket = { tokens = lim.cap, lastRefill = now or os.clock() }
		per[name] = bucket
	end
	return RateLimiter.tryConsume(bucket, lim.rate, lim.cap, now)
end

function RateLimiter.clear(player: Player)
	buckets[player] = nil
end

return RateLimiter
