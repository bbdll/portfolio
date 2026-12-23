--!strict

-- any: runner harness
return function(t: any)
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")

	local function cloneProfile(data)
		local copy = ProfileSchema.migrate(data)
		if copy == nil then
			t.fail("clone profile")
		end
		return copy
	end

	local function blankProfile()
		local data = ProfileSchema.template()
		local profile = {
			Data = data,
			LastSavedData = cloneProfile(data),
			active = true,
			save = "copy",
		}
		function profile:IsActive(): boolean
			return self.active
		end
		function profile:Save()
			if self.save == "copy" then
				self.LastSavedData = cloneProfile(self.Data)
			end
		end
		return profile
	end

	local function coinProduct(calls: { number }, amount: number)
		return function(draft)
			calls[1] += 1
			draft.Coins += amount
		end
	end

	local function memoryArchive()
		local records = {}
		local api = {
			failLookup = false,
			failWrite = false,
			records = records,
		}
		function api:lookup(id)
			if self.failLookup then
				return nil, "unproven"
			end
			local found = self.records[id]
			if found == nil then
				return nil, "miss"
			end
			return found, "hit"
		end
		function api:write(id, record)
			if self.failWrite then
				return false
			end
			if self.records[id] == nil then
				self.records[id] = record
			end
			return true
		end
		return api
	end

	local deliver = ReceiptHandler.process
	local function process(profile, receipt, options)
		if options.archive == nil then
			options.archive = memoryArchive()
		end
		return deliver(profile, receipt, options)
	end

	local missing = process(nil, { PurchaseId = "startup", ProductId = 1 }, {
		products = {
			[1] = function() end,
		},
	})
	t.assertEq(missing, "NotProcessedYet", "missing profile -> NotProcessedYet")

	local dedupeProfile = blankProfile()
	dedupeProfile.Data.Coins = 5
	dedupeProfile.Data.Purchases.Ring = { "dup" }
	dedupeProfile.Data.Purchases.Head = 1
	dedupeProfile.Data.Purchases.Set = { dup = true }
	dedupeProfile.LastSavedData = cloneProfile(dedupeProfile.Data)
	local dedupeCalls = { 0 }
	local dedupe = process(dedupeProfile, { PurchaseId = "dup", ProductId = 1 }, {
		products = { [1] = coinProduct(dedupeCalls, 100) },
	})
	t.assertEq(dedupe, "PurchaseGranted", "saved duplicate -> PurchaseGranted")
	t.assertEq(dedupeCalls[1], 0, "saved duplicate does not grant again")
	t.assertEq(dedupeProfile.Data.Coins, 5, "saved duplicate leaves the balance")

	local legacySaved = blankProfile()
	legacySaved.LastSavedData = cloneProfile(legacySaved.Data)
	legacySaved.LastSavedData.Purchases = { dup = true }
	local legacyCalls = { 0 }
	local legacyDecision = process(legacySaved, { PurchaseId = "dup", ProductId = 1 }, {
		products = { [1] = coinProduct(legacyCalls, 100) },
	})
	t.assertEq(legacyDecision, "PurchaseGranted", "legacy saved map dedupes")
	t.assertEq(legacyCalls[1], 0, "legacy saved map does not grant again")

	local grantProfile = blankProfile()
	local grantCalls = { 0 }
	local granted = process(grantProfile, { PurchaseId = "new-1", ProductId = 4 }, {
		products = { [4] = coinProduct(grantCalls, 25) },
	})
	t.assertEq(granted, "PurchaseGranted", "saved grant -> PurchaseGranted")
	t.assertEq(grantCalls[1], 1, "saved grant runs once")
	t.assertEq(grantProfile.Data.Coins, 25, "saved grant adds coins")
	local grantedAgain = process(grantProfile, { PurchaseId = "new-1", ProductId = 4 }, {
		products = { [4] = coinProduct(grantCalls, 25) },
	})
	t.assertEq(grantedAgain, "PurchaseGranted", "redelivery after save -> PurchaseGranted")
	t.assertEq(grantCalls[1], 1, "redelivery after save does not grant again")

	local pendingProfile = blankProfile()
	pendingProfile.save = "noop"
	local pendingCalls = { 0 }
	local pending = process(pendingProfile, { PurchaseId = "pending-1", ProductId = 4 }, {
		products = { [4] = coinProduct(pendingCalls, 25) },
	})
	t.assertEq(pending, "NotProcessedYet", "unsaved grant -> NotProcessedYet")
	t.assertEq(pendingCalls[1], 1, "unsaved grant still stages once")
	t.assertEq(pendingProfile.Data.Coins, 25, "unsaved grant stays on the live profile")
	local pendingAgain = process(pendingProfile, { PurchaseId = "pending-1", ProductId = 4 }, {
		products = { [4] = coinProduct(pendingCalls, 25) },
	})
	t.assertEq(pendingAgain, "NotProcessedYet", "unsaved redelivery -> NotProcessedYet")
	t.assertEq(pendingCalls[1], 1, "unsaved redelivery does not grant again")
	pendingProfile.save = "copy"
	local pendingSaved = process(pendingProfile, { PurchaseId = "pending-1", ProductId = 4 }, {
		products = { [4] = coinProduct(pendingCalls, 25) },
	})
	t.assertEq(pendingSaved, "PurchaseGranted", "later save of a live marker -> PurchaseGranted")
	t.assertEq(pendingCalls[1], 1, "later save does not grant again")

	local errorProfile = blankProfile()
	local errorCalls = { 0 }
	local failed = process(errorProfile, { PurchaseId = "bad", ProductId = 4 }, {
		products = {
			[4] = function(draft)
				errorCalls[1] += 1
				draft.Coins += 40
				error("grant failed")
			end,
		},
	})
	t.assertEq(failed, "NotProcessedYet", "grant error -> NotProcessedYet")
	t.assertEq(errorProfile.Data.Coins, 0, "grant error discards coins")
	t.assertEq(#errorProfile.Data.Purchases.Ring, 0, "grant error writes no purchase id")

	local yieldProfile = blankProfile()
	local yielded = process(yieldProfile, { PurchaseId = "yield", ProductId = 4 }, {
		products = {
			[4] = function()
				coroutine.yield()
			end,
		},
	})
	t.assertEq(yielded, "NotProcessedYet", "yielding grant -> NotProcessedYet")
	t.assertEq(#yieldProfile.Data.Purchases.Ring, 0, "yielding grant writes no purchase id")

	local inactive = blankProfile()
	inactive.active = false
	local inactiveCalls = { 0 }
	local inactiveDecision = process(inactive, { PurchaseId = "off", ProductId = 4 }, {
		products = { [4] = coinProduct(inactiveCalls, 1) },
	})
	t.assertEq(inactiveDecision, "NotProcessedYet", "inactive session -> NotProcessedYet")
	t.assertEq(inactiveCalls[1], 0, "inactive session does not grant")

	local loading = blankProfile()
	local loadingCalls = { 0 }
	local loadingDecision = process(loading, { PurchaseId = "early", ProductId = 4 }, {
		products = { [4] = coinProduct(loadingCalls, 1) },
		ready = false,
	})
	t.assertEq(loadingDecision, "NotProcessedYet", "profile not ready -> NotProcessedYet")
	t.assertEq(loadingCalls[1], 0, "profile not ready does not grant")

	local unknownProfile = blankProfile()
	local unknownCalls = { 0 }
	local unknown = process(unknownProfile, { PurchaseId = "unk", ProductId = 99 }, {
		products = { [4] = coinProduct(unknownCalls, 1) },
	})
	t.assertEq(unknown, "NotProcessedYet", "unknown product -> NotProcessedYet")
	t.assertEq(unknownCalls[1], 0, "unknown product does not grant")

	local lying = blankProfile()
	lying.save = "noop"
	local lyingCalls = { 0 }
	local lied = process(lying, { PurchaseId = "lie", ProductId = 4 }, {
		products = { [4] = coinProduct(lyingCalls, 9) },
		waitForSave = function()
			return { Purchases = { Ring = { "lie" }, Head = 1, Set = { lie = true } } }
		end,
	})
	t.assertEq(lied, "NotProcessedYet", "save notification that is not LastSavedData is not proof")
	t.assertEq(lying.Data.Coins, 9, "unproven grant remains pending on the live profile")
	local liedAgain = process(lying, { PurchaseId = "lie", ProductId = 4 }, {
		products = { [4] = coinProduct(lyingCalls, 9) },
		waitForSave = function()
			return { Purchases = { Ring = { "lie" }, Head = 1, Set = { lie = true } } }
		end,
	})
	t.assertEq(liedAgain, "NotProcessedYet", "unproven redelivery stays NotProcessedYet")
	t.assertEq(lyingCalls[1], 1, "unproven redelivery does not grant again")

	local limit = ReceiptHandler.MaxHistory
	local ring = blankProfile()
	local ringCalls = { 0 }
	local ringArchive = memoryArchive()
	local ringProduct = { [7] = coinProduct(ringCalls, 1) }
	local ringOptions = {
		products = ringProduct,
		archive = ringArchive,
		now = function()
			return 5000
		end,
	}
	for index = 1, limit do
		local decision = process(ring, {
			PurchaseId = string.format("id%03d", index),
			ProductId = 7,
			PlayerId = 42,
		}, ringOptions)
		if decision ~= "PurchaseGranted" then
			t.fail("ring fill " .. tostring(index) .. " returned " .. tostring(decision))
		end
	end
	local newest = "000-newest"
	local overflow = process(ring, { PurchaseId = newest, ProductId = 7, PlayerId = 42 }, ringOptions)
	t.assertEq(overflow, "PurchaseGranted", "301st saved purchase is granted")
	t.assertEq(table.find(ring.Data.Purchases.Ring, newest) ~= nil, true, "newest id is kept")
	t.assertEq(table.find(ring.Data.Purchases.Ring, "id001"), nil, "oldest saved id is evicted")
	t.assertEq(table.find(ring.Data.Purchases.Ring, "id002") ~= nil, true, "second id stays in the ring")
	t.assertEq(#ring.Data.Purchases.Ring, limit, "ring stays capped")
	t.assertEq(ringCalls[1], limit + 1, "each saved id grants once")
	local archived = ringArchive.records.id001
	t.assertEq(type(archived), "table", "evicted id is written to the receipt archive")
	t.assertEq(archived.userId, 42, "archive record stores the user id")
	t.assertEq(archived.savedAt, 5000, "archive record stores savedAt")
	local balanceAfterEvict = ring.Data.Coins
	local grantsAfterEvict = ringCalls[1]
	local replay = process(ring, { PurchaseId = "id001", ProductId = 7, PlayerId = 42 }, ringOptions)
	t.assertEq(replay, "PurchaseGranted", "evicted id replay -> PurchaseGranted")
	t.assertEq(ringCalls[1], grantsAfterEvict, "evicted id replay does not grant again")
	t.assertEq(ring.Data.Coins, balanceAfterEvict, "evicted id replay leaves the balance")

	local full = blankProfile()
	full.save = "noop"
	local fullCalls = { 0 }
	local fullProduct = { [7] = coinProduct(fullCalls, 1) }
	for index = 1, limit do
		local decision = process(full, { PurchaseId = string.format("p%03d", index), ProductId = 7 }, {
			products = fullProduct,
		})
		if decision ~= "NotProcessedYet" then
			t.fail("pending fill " .. tostring(index) .. " returned " .. tostring(decision))
		end
	end
	local blocked = process(full, { PurchaseId = "p-extra", ProductId = 7 }, { products = fullProduct })
	t.assertEq(blocked, "NotProcessedYet", "pending ring rejects another id")
	t.assertEq(fullCalls[1], limit, "pending ring does not run the extra grant")
	t.assertEq(full.Data.Purchases.Ring[1], "p001", "pending ring keeps the oldest id")
	t.assertEq(table.find(full.Data.Purchases.Ring, "p-extra"), nil, "pending ring does not store the extra id")
	t.assertEq(#full.Data.Purchases.Ring, limit, "pending ring length stays put")

	local blindProfile = blankProfile()
	local blindCalls = { 0 }
	local blindArchive = memoryArchive()
	blindArchive.failLookup = true
	local blind = process(blindProfile, { PurchaseId = "blind", ProductId = 7 }, {
		products = { [7] = coinProduct(blindCalls, 1) },
		archive = blindArchive,
	})
	t.assertEq(blind, "NotProcessedYet", "unproven archive lookup -> NotProcessedYet")
	t.assertEq(blindCalls[1], 0, "unproven archive lookup does not grant")
	t.assertEq(blindProfile.Data.Coins, 0, "unproven archive lookup leaves the balance")

	local writeProfile = blankProfile()
	writeProfile.Data.ServerLuck = {
		w1 = { state = "Pending", activatedAt = 1, endsAt = 2 },
	}
	local writeCalls = { 0 }
	local writeArchive = memoryArchive()
	local writeProduct = { [7] = coinProduct(writeCalls, 1) }
	for index = 1, 2 do
		local decision = process(writeProfile, {
			PurchaseId = "w" .. tostring(index),
			ProductId = 7,
			PlayerId = 9,
		}, {
			products = writeProduct,
			archive = writeArchive,
			maxHistory = 2,
			now = function()
				return 80
			end,
		})
		if decision ~= "PurchaseGranted" then
			t.fail("small ring " .. tostring(index) .. " returned " .. tostring(decision))
		end
	end
	writeArchive.failWrite = true
	local writeBlocked = process(writeProfile, { PurchaseId = "w3", ProductId = 7, PlayerId = 9 }, {
		products = writeProduct,
		archive = writeArchive,
		maxHistory = 2,
		now = function()
			return 80
		end,
	})
	t.assertEq(writeBlocked, "NotProcessedYet", "unproven archive write -> NotProcessedYet")
	t.assertEq(writeCalls[1], 2, "unproven archive write does not grant")
	t.assertEq(writeProfile.Data.Coins, 2, "unproven archive write leaves the balance")
	t.assertEq(writeProfile.Data.Purchases.Ring[1], "w1", "unproven archive write keeps the oldest id")
	writeArchive.failWrite = false
	local writeOk = process(writeProfile, { PurchaseId = "w3", ProductId = 7, PlayerId = 9 }, {
		products = writeProduct,
		archive = writeArchive,
		maxHistory = 2,
		now = function()
			return 80
		end,
	})
	t.assertEq(writeOk, "PurchaseGranted", "proven archive write then grants")
	t.assertEq(writeArchive.records.w1.serverLuck.state, "Pending", "evicted Server Luck record is archived")
	t.assertEq(writeArchive.records.w1.userId, 9, "evicted archive user id")
	t.assertEq(table.find(writeProfile.Data.Purchases.Ring, "w1"), nil, "oldest id leaves only after the archive write")
end
