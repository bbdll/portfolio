--!strict

-- One bucket reservation, stored under the token that owns it.

export type Hold = {
	tokenId: number,
	expiresAt: number,
}

local BucketHold = {}

-- `math.huge` stays until a matching release. A bad id or a NaN time stores nothing.
function BucketHold.place(tokenId: number, expiresAt: number): Hold?
	if tokenId ~= tokenId or tokenId < 1 or tokenId % 1 ~= 0 or tokenId >= math.huge then
		return nil
	end
	if expiresAt ~= expiresAt or expiresAt == -math.huge then
		return nil
	end
	return {
		tokenId = tokenId,
		expiresAt = expiresAt,
	}
end

-- Drops the hold only when `tokenId` is nil or still owns it. A newer id stays reserved.
function BucketHold.release(hold: Hold?, tokenId: number?): Hold?
	if hold == nil then
		return nil
	end
	if tokenId ~= nil and hold.tokenId ~= tokenId then
		return hold
	end
	return nil
end

-- 1 while the reservation has not reached `expiresAt`. An open-ended hold does not age out.
function BucketHold.count(hold: Hold?, now: number): (number, Hold?)
	if hold == nil then
		return 0, nil
	end
	if hold.expiresAt ~= math.huge and now > hold.expiresAt then
		return 0, nil
	end
	return 1, hold
end

return BucketHold
