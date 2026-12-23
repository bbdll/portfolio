--!strict

-- Notice wire codes. The client maps these to the strings in GDD §11.3.

-- Place, sell, and remove acks use these codes. The client maps them; the words are not invented here.
local Notices = {
	BucketFull = 1,
	Rejected = 2,
	Placed = 3,
	Removed = 4,
	Sold = 5,
	CodeRedeemed = 6,
	QuoteStale = 7,
	PurchaseAllowed = 8,
	SocialPrompt = 9,
	AlreadyOwned = 10,
	Unpublished = 11,
}

table.freeze(Notices)
return Notices
