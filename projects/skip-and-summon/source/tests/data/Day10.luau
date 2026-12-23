--!strict

-- any: runner harness
return function(t: any)
	local BoostMath = t.load("common/server/BoostMath.luau")
	local Products = t.load("common/server/Products.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local QuoteBook = t.load("common/server/QuoteBook.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local TokenRules = t.load("common/server/Pipeline/TokenRules.luau")

	local function profile()
		local data = ProfileSchema.template()
		return {
			Data = data,
			LastSavedData = ProfileSchema.migrate(data),
			active = true,
			IsActive = function(self)
				return self.active
			end,
			Save = function(self)
				self.LastSavedData = ProfileSchema.migrate(self.Data)
			end,
		}
	end

	local function coins(calls: { number }, amount: number)
		return function(draft)
			calls[1] += 1
			draft.Coins += amount
		end
	end

	local archive = ReceiptHandler.memoryArchive()
	local calls = { 0 }
	local options = {
		products = { [9] = coins(calls, 10) },
		archive = archive,
		maxHistory = 3,
		now = function()
			return 80
		end,
	}
	local first = profile()
	local once = ReceiptHandler.process(first, { PurchaseId = "same", ProductId = 9, PlayerId = 4 }, options)
	local twice = ReceiptHandler.process(first, { PurchaseId = "same", ProductId = 9, PlayerId = 4 }, options)
	t.assertEq(once, "PurchaseGranted", "duplicate receipt grants the first time")
	t.assertEq(twice, "PurchaseGranted", "duplicate receipt is granted without paying again")
	t.assertEq(calls[1], 1, "duplicate receipt runs the grant once")
	t.assertEq(first.Data.Coins, 10, "duplicate receipt leaves the balance")

	local ring = profile()
	local ringCalls = { 0 }
	local ringOptions = {
		products = { [9] = coins(ringCalls, 1) },
		archive = ReceiptHandler.memoryArchive(),
		maxHistory = 3,
		now = function()
			return 90
		end,
	}
	for index = 1, 3 do
		local decision = ReceiptHandler.process(ring, {
			PurchaseId = "r" .. tostring(index),
			ProductId = 9,
			PlayerId = 4,
		}, ringOptions)
		t.assertEq(decision, "PurchaseGranted", "ring fill " .. tostring(index))
	end
	local overflow = ReceiptHandler.process(ring, { PurchaseId = "r4", ProductId = 9, PlayerId = 4 }, ringOptions)
	t.assertEq(overflow, "PurchaseGranted", "ring wrap grants the newest id")
	t.assertEq(table.find(ring.Data.Purchases.Ring, "r1"), nil, "ring wrap evicts the oldest id")
	local before = ring.Data.Coins
	local replay = ReceiptHandler.process(ring, { PurchaseId = "r1", ProductId = 9, PlayerId = 4 }, ringOptions)
	t.assertEq(replay, "PurchaseGranted", "ring wrap replay is already saved")
	t.assertEq(ring.Data.Coins, before, "ring wrap replay does not grant again")

	local luck = Products.compile({
		{
			key = "ServerLuck",
			name = "Server Luck",
			price = 149,
			productId = 77,
			paidRandom = true,
			durationSec = 600,
			mult = 2,
		},
	})
	local crash = profile()
	local crashDecision = ReceiptHandler.process(crash, { PurchaseId = "luck-1", ProductId = 77, PlayerId = 4 }, {
		products = luck,
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "eligible"
		end,
	})
	t.assertEq(crashDecision, "PurchaseGranted", "Server Luck receipt saves")
	t.assertEq(crash.Data.ServerLuck["luck-1"].state, "Pending", "crash before activation leaves Pending")
	t.assertEq(crash.Data.ServerLuck["luck-1"].endsAt, 0, "pending Server Luck has no end time")
	t.assertEq(BoostMath.activate(crash.Data, "luck-1", 1000), true, "join activates a pending Server Luck once")
	t.assertEq(crash.Data.ServerLuck["luck-1"].state, "Active", "activation marks Server Luck active")
	t.assertEq(crash.Data.ServerLuck["luck-1"].endsAt, 1600, "activation lasts 600 seconds")
	local endsAt = crash.Data.ServerLuck["luck-1"].endsAt
	t.assertEq(BoostMath.activate(crash.Data, "luck-1", 1100), true, "second activation is a no-op")
	t.assertEq(crash.Data.ServerLuck["luck-1"].endsAt, endsAt, "second activation does not extend the timer")

	local blocked = profile()
	local blockedDecision = ReceiptHandler.process(blocked, { PurchaseId = "luck-2", ProductId = 77, PlayerId = 4 }, {
		products = luck,
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "restricted"
		end,
	})
	t.assertEq(blockedDecision, "NotProcessedYet", "restricted Server Luck is not processed")
	t.assertEq(blocked.Data.ServerLuck["luck-2"], nil, "restricted Server Luck does not create a row")

	local base = {
		lakeId = 1,
		weatherId = 0,
		surgingId = 0,
		eventId = 0,
		luckCap = 50,
		stoneId = 1,
		launcherId = 1,
		boost = "0,0,0,0,0,0,0,1.000,1.000,0",
		productKey = "LuckPotion",
	}
	local moved = table.clone(base)
	moved.lakeId = 2
	t.assertEq(
		QuoteBook.decide(QuoteBook.fingerprint(base), QuoteBook.fingerprint(moved), 1),
		"stale",
		"stale quote is refused"
	)
	t.assertEq(
		QuoteBook.decide(QuoteBook.fingerprint(base), QuoteBook.fingerprint(base), 0.95),
		"sum",
		"quote sum must be 1"
	)
	t.assertEq(
		QuoteBook.decide(QuoteBook.fingerprint(base), QuoteBook.fingerprint(base), 1),
		"ok",
		"fresh quote is allowed"
	)
	local line = QuoteBook.tierLine(20, 40)
	t.assertEq(string.find(line, "Legendary: 1 in ", 1, true) ~= nil, true, "quote names Legendary odds")
	t.assertEq(string.find(line, "Mythic: 1 in ", 1, true) ~= nil, true, "quote names Mythic odds")
	t.assertEq(string.find(line, "Secret: 1 in ", 1, true) ~= nil, true, "quote names Secret odds")
	t.assertEq(QuoteBook.heading(false, false), "If your next throw matches this quality", "quote heading")
	t.assertEq(
		QuoteBook.heading(false, true),
		"If your next throw matches this quality. The trail does not change odds",
		"restricted starter heading"
	)
	t.assertEq(
		QuoteBook.heading(true, false),
		"If your next throw matches this quality. No change: luck is already at the cap",
		"capped luck heading"
	)
	t.assertEq(TokenRules.cheatReason("Gap"), "impossible meter timing", "meter gap is a cadence flag")
end
