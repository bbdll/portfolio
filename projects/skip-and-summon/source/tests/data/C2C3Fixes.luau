--!strict

-- Regressions for review-c2c3: Server Luck queue, gift expiry, login grace, visits,
-- Blood Moon beside admin Golden Tide, the first chain banner, and real boost elapsed.

-- any: runner harness
return function(t: any)
	local AnnounceRules = t.load("common/server/AnnounceRules.luau")
	local BoostMath = t.load("common/server/BoostMath.luau")
	local GiftRules = t.load("common/server/GiftRules.luau")
	local LiveLuck = t.load("common/server/Pipeline/LiveLuck.luau")
	local LoginStreak = t.load("common/server/LoginStreak.luau")
	local Products = t.load("common/server/Products.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local QuestBoard = t.load("common/server/QuestBoard.luau")
	local ReceiptHandler = t.load("common/server/ReceiptHandler.luau")
	local Boosts = t.load("common/shared/Config/Boosts.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local Social = t.load("common/shared/Config/Social.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local TimeUtil = t.load("common/shared/Util/TimeUtil.luau")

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

	local function throwMult(data, at: number): number
		return Luck.boostMult({
			serverLuck = BoostMath.serverActive(data, at, true),
			canReceivePaidLuck = true,
			paidEligible = true,
		})
	end

	local luck = Products.compile({
		{
			key = "ServerLuck",
			name = "Server Luck",
			price = 199,
			productId = 77,
			paidRandom = true,
			durationSec = 600,
			mult = 2,
		},
	})
	local buyer = profile()
	local now = 1000
	local before = throwMult(buyer.Data, now)
	local grantedA = ReceiptHandler.process(buyer, { PurchaseId = "A", ProductId = 77, PlayerId = 4 }, {
		products = luck,
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "eligible"
		end,
	})
	t.assertEq(grantedA, "PurchaseGranted", "Server Luck receipt A saves")
	t.assertEq(buyer.Data.ServerLuck.A.state, "Pending", "receipt A is Pending until activation")
	t.assertEq(throwMult(buyer.Data, now), before, "a throw before activation leaves the multiplier unchanged")
	local started = BoostMath.reconcile(buyer.Data, now, buyer.Data.Purchases.Ring)
	t.assertEq(started.started, "A", "activation starts purchase A")
	local endsAt = buyer.Data.ServerLuck.A.endsAt
	t.assertEq(endsAt, now + 600, "endsAt is now + 600")
	t.assertEq(throwMult(buyer.Data, now), Boosts.serverLuck.mult, "activation turns Server Luck on")
	local again = BoostMath.reconcile(buyer.Data, now + 100, buyer.Data.Purchases.Ring)
	t.assertEq(again.started, nil, "a second activation does not start another row")
	t.assertEq(buyer.Data.ServerLuck.A.endsAt, endsAt, "a second call does not move endsAt")

	local grantedB = ReceiptHandler.process(buyer, { PurchaseId = "B", ProductId = 77, PlayerId = 4 }, {
		products = luck,
		archive = ReceiptHandler.memoryArchive(),
		policy = function()
			return "eligible"
		end,
	})
	t.assertEq(grantedB, "PurchaseGranted", "Server Luck receipt B saves while A is active")
	local queued = BoostMath.reconcile(buyer.Data, now + 100, buyer.Data.Purchases.Ring)
	t.assertEq(queued.started, nil, "B does not start while A is inside endsAt")
	t.assertEq(buyer.Data.ServerLuck.B.state, "Pending", "B stays Pending")
	t.assertEq(buyer.Data.ServerLuck.A.endsAt, endsAt, "queuing B does not move A's endsAt")
	local rolled = BoostMath.reconcile(buyer.Data, endsAt, buyer.Data.Purchases.Ring)
	t.assertEq(rolled.started, "B", "B starts when A's endsAt passes")
	t.assertEq(rolled.consumed[1], "A", "the expired row is the one marked for Consumed")
	t.assertEq(buyer.Data.ServerLuck.A, nil, "A is dropped when it ends")
	t.assertEq(buyer.Data.ServerLuck.B.state, "Active", "B is Active")
	local active = 0
	for _, row in buyer.Data.ServerLuck do
		if row.state == "Active" then
			active += 1
		end
	end
	t.assertEq(active, 1, "B is the only Active row")

	local archive = ReceiptHandler.memoryArchive()
	t.assertEq(
		archive:write("A", {
			userId = 4,
			productId = 77,
			savedAt = now,
			serverLuck = { state = "Active", activatedAt = now, endsAt = endsAt },
		}),
		true,
		"the archive keeps the active Server Luck row"
	)
	t.assertEq(
		archive:consume("A", {
			userId = 4,
			productId = 0,
			savedAt = endsAt,
			serverLuck = { state = "Consumed", activatedAt = now, endsAt = endsAt },
		}),
		true,
		"ending Server Luck updates the archive"
	)
	local found, status = archive:lookup("A")
	t.assertEq(status, "hit", "the consumed id stays in the archive")
	t.assertEq(found.serverLuck.state, "Consumed", "the archive record is Consumed")
	t.assertEq(found.productId, 77, "consume keeps the saved product id")

	local sender = ProfileSchema.template()
	sender.Creatures["4"] = {
		id = 101,
		m = {},
		s = false,
		h = false,
		t = 10,
		lake = 1,
		ob = false,
	}
	sender.NextUid = 5
	local giftAt = 1700000000
	local transfer = "0123456789abcdef"
	t.assertEq(GiftRules.reserve(sender, transfer, 4, 99, giftAt), true, "reserve stamps the creature")
	t.assertEq(sender.Social.Outbox[1].expiresAt, giftAt + Social.gift.expireSec, "reserve writes expiresAt")
	t.assertEq(
		GiftRules.expire(sender, transfer, giftAt + Social.gift.expireSec - 1, false),
		false,
		"the reserve stays until the window ends"
	)
	t.assertEq(sender.Creatures["4"].reserve, transfer, "an early expire leaves the reserve")
	t.assertEq(GiftRules.expire(sender, transfer, giftAt + 60, false), true, "60s with the recipient offline releases")
	t.assertEq(sender.Creatures["4"].reserve, nil, "reserve is nil")
	t.assertEq(sender.Social.Outbox[1].state, "Released", "the outbox state is Released")

	local origin = 40000 * 86400
	local finished = ProfileSchema.template()
	finished.Login.Streak = 7
	finished.Login.Best = 7
	finished.Login.LastDay = TimeUtil.dayId(origin)
	finished.Login.GraceUsedCycle = true
	t.assertEq(LoginStreak.claim(finished, origin + 2 * 86400, 0), 1, "the miss after day 7 is reward day 1")
	t.assertEq(finished.Login.Streak, 8, "streak is 8")
	t.assertEq(finished.Login.GraceUsedCycle, true, "grace is true")
	local mid = ProfileSchema.template()
	mid.Login.Streak = 6
	mid.Login.Best = 6
	mid.Login.LastDay = TimeUtil.dayId(origin)
	mid.Login.GraceUsedCycle = true
	t.assertEq(LoginStreak.claim(mid, origin + 2 * 86400, 0), 1, "day 6 with grace used still claims")
	t.assertEq(mid.Login.Streak, 1, "streak 6 with grace used and gap 2 resets to 1")

	local visitor = ProfileSchema.template()
	local visitAt = 20000 * 86400 + 100
	visitor.Quests.DayId = TimeUtil.dayId(visitAt)
	visitor.Quests.Daily = {
		{ id = "Visit aquariums", p = 0, c = false },
	}
	t.assertEq(QuestBoard.visit(visitor, 2, visitAt, false), false, "a missing pose is not a visit")
	t.assertEq(visitor.Quests.Daily[1].p, 0, "visit with no registered pose leaves the Visit row at 0")
	t.assertEq(QuestBoard.visit(visitor, 2, visitAt, true), true, "a posed visit counts")
	t.assertEq(QuestBoard.visit(visitor, 2, visitAt, true), false, "the same plot does not count twice")
	t.assertEq(
		visitor.Quests.Daily[1].p,
		1,
		"a second visit to the same plot on the same day does not add another point"
	)

	local both = LiveLuck.boostInput(ProfileSchema.template(), true, {
		goldenTide = true,
		serverLuck = true,
		eventId = Events.byId[1].id,
		adminServerLuck = Events.byId[2].luckMult,
	})
	t.assertEq(both.eventMult, 1.5, "Blood Moon phase keeps eventMult 1.5")
	t.assertEq(both.adminServerLuck, 3, "admin id 2 yields adminServerLuck 3")
	local slot = math.max(3, Boosts.goldenTide.mult, Boosts.serverLuck.mult)
	t.assertEq(Luck.boostMult(both), slot * 1.5, "boostMult uses math.max once, then the event row")

	local tideNow = 1000
	local tide = BoostMath.addPoint({ points = Boosts.goldenTide.points - 1, endsAt = 0 }, tideNow, false)
	local _, wireEnds = BoostMath.tideWire(tide, tideNow)
	t.assertEq(wireEnds, tide.endsAt, "the endsAt on the World payload equals the value tideActive compares against")
	t.assertEq(BoostMath.tideActive(tide, tideNow), true, "tideActive is true against that same endsAt")

	local running = ProfileSchema.template()
	running.Boosts.Earned.LuckPotion = 100
	running.Boosts.Paid.LuckPotion = 80
	local gap = BoostMath.tickDelta(10, 15)
	t.assertEq(gap, 5, "a 5 s gap is 5 seconds")
	t.assertEq(BoostMath.tickDelta(10, 10), nil, "a zero delta skips the mutate")
	if type(gap) == "number" then
		BoostMath.tick(running, gap, false)
	end
	t.assertEq(running.Boosts.Earned.LuckPotion, 95, "a 5 s gap subtracts 5 from the running timer")
	t.assertEq(running.Boosts.Paid.LuckPotion, 80, "a 5 s gap does not subtract from a paused paid timer")

	t.assertEq(AnnounceRules.chainRecord(0, 4), true, "previous 0 and chain 4 returns true")
	t.assertEq(AnnounceRules.chainRecord(4, 4), false, "previous 4 and chain 4 returns false")
end
