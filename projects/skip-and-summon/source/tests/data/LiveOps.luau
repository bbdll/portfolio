--!strict

-- Day 8–9 pure rules: quest and login clocks, gifts, Shells, Surging boundaries, paid boosts.

-- any: runner harness
return function(t: any)
	local Snapshot = t.load("common/server/Util/Snapshot.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local TimeUtil = t.load("common/shared/Util/TimeUtil.luau")
	local World = t.load("common/shared/Config/World.luau")
	local Events = t.load("common/shared/Config/Events.luau")
	local Social = t.load("common/shared/Config/Social.luau")
	local Boosts = t.load("common/shared/Config/Boosts.luau")
	local Leaderboards = t.load("common/shared/Config/Leaderboards.luau")
	local Luck = t.load("common/shared/Util/Luck.luau")
	local WorldClock = t.load("common/server/WorldClock.luau")
	local ShopRules = t.load("common/server/ShopRules.luau")
	local QuestBoard = t.load("common/server/QuestBoard.luau")
	local LoginStreak = t.load("common/server/LoginStreak.luau")
	local BoostMath = t.load("common/server/BoostMath.luau")
	local ShellRules = t.load("common/server/ShellRules.luau")
	local GiftRules = t.load("common/server/GiftRules.luau")
	local AnnounceRules = t.load("common/server/AnnounceRules.luau")
	local BoardScores = t.load("common/server/BoardScores.luau")

	local function daysFromCivil(year: number, month: number, day: number): number
		local y = year
		if month <= 2 then
			y -= 1
		end
		local era = if y >= 0 then math.floor(y / 400) else math.floor((y - 399) / 400)
		local yoe = y - era * 400
		local shifted = month + (if month > 2 then -3 else 9)
		local doy = math.floor((153 * shifted + 2) / 5) + day - 1
		local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
		return era * 146097 + doe - 719468
	end

	local function unix(year: number, month: number, day: number, hour: number): number
		return daysFromCivil(year, month, day) * 86400 + hour * 3600
	end

	local function pet(id: number, lake: number, ob: boolean)
		return {
			id = id,
			m = {},
			s = false,
			h = false,
			t = 10,
			lake = lake,
			ob = ob,
		}
	end

	local function profile()
		return ProfileSchema.template()
	end

	local friday = unix(2026, 12, 18, 12)
	local saturdayNoon = unix(2026, 12, 19, 12)
	local saturday1500 = unix(2026, 12, 19, 15)
	t.assertEq(
		TimeUtil.dayId(friday) ~= TimeUtil.dayId(saturdayNoon),
		true,
		"Friday and Saturday noon are different days"
	)
	t.assertEq(TimeUtil.weekId(friday), TimeUtil.weekId(saturdayNoon), "Saturday noon is still the previous week")
	t.assertEq(TimeUtil.weekId(saturday1500), TimeUtil.weekId(saturdayNoon) + 1, "week id changes at Saturday 15:00")

	local quests = profile()
	QuestBoard.sync(quests, friday)
	local firstDaily = quests.Quests.Daily[1].id
	quests.Quests.Daily[1].p = 7
	quests.Quests.Weekly[1].p = 11
	QuestBoard.sync(quests, friday + 30)
	t.assertEq(quests.Quests.Daily[1].p, 7, "the same UTC day keeps daily progress")
	t.assertEq(quests.Quests.Daily[1].id, firstDaily, "the same UTC day keeps the dealt quests")
	QuestBoard.sync(quests, saturdayNoon)
	t.assertEq(quests.Quests.Daily[1].p, 0, "the next UTC day clears daily progress")
	t.assertEq(quests.Quests.DayId, TimeUtil.dayId(saturdayNoon), "daily day id follows the clock")
	t.assertEq(quests.Quests.Weekly[1].p, 11, "a new day before Saturday 15:00 keeps weekly progress")
	QuestBoard.sync(quests, saturday1500)
	t.assertEq(quests.Quests.Weekly[1].p, 0, "Saturday 15:00 clears weekly progress")
	t.assertEq(quests.Quests.WeekId, TimeUtil.weekId(saturday1500), "weekly id follows the Saturday boundary")
	t.assertEq(#quests.Quests.Daily, 3, "a day deals 3 quests")
	t.assertEq(#quests.Quests.Weekly, 5, "a week deals 5 quests")

	t.assertEq(QuestBoard.target("Reach a chain", 1), 6, "Pebble chain quest is 6")
	t.assertEq(QuestBoard.target("Reach a chain", 2), 9, "Mistwood chain quest is 9")
	t.assertEq(QuestBoard.target("Reach a chain", 3), 12, "Glacier chain quest is 12")

	local claim = profile()
	QuestBoard.sync(claim, friday)
	for index = 1, 3 do
		claim.Quests.Daily[index].p = 100000
	end
	t.assertEq(QuestBoard.claim(claim, 1, false, friday, 10), true, "a finished daily claims")
	t.assertEq(claim.Items.LuckPotionEarned, 0, "one daily does not grant the all-clear potion")
	t.assertEq(QuestBoard.claim(claim, 1, false, friday, 10), false, "a daily cannot be claimed twice")
	t.assertEq(QuestBoard.claim(claim, 2, false, friday, 10), true, "the second daily claims")
	t.assertEq(QuestBoard.claim(claim, 3, false, friday, 10), true, "the third daily claims")
	t.assertEq(claim.Items.LuckPotionEarned, 1, "all 3 dailies grant one earned Luck Potion")
	for index = 1, 5 do
		claim.Quests.Weekly[index].p = 100000
	end
	for index = 1, 5 do
		t.assertEq(QuestBoard.claim(claim, index, true, friday, 10), true, `weekly {index} claims`)
	end
	t.assertEq(claim.Cosmetics.Owned["Weekly Ripple"], true, "all 5 weeklies grant the Weekly Ripple trail")

	local thrown = profile()
	QuestBoard.sync(thrown, friday)
	thrown.Quests.Daily = {
		{ id = "Skip stones", p = 0, c = false },
		{ id = "Reach a chain", p = 0, c = false },
		{ id = "Hit the Shore", p = 0, c = false },
	}
	QuestBoard.onThrow(thrown, {
		chain = 8,
		zone = "Shore",
		tier = "Legendary",
		perfect = true,
		mutated = true,
		shiny = true,
		huge = false,
	}, friday)
	t.assertEq(thrown.Quests.Daily[1].p, 1, "a throw counts for Skip stones")
	t.assertEq(thrown.Quests.Daily[2].p, 8, "Reach a chain stores the chain length")
	t.assertEq(thrown.Quests.Daily[3].p, 1, "Shore counts Hit the Shore")
	t.assertEq(thrown.Quests.Weekly[1].p, 1, "a throw counts toward 400 throws")

	local login = profile()
	local origin = 20000 * 86400 + 100
	t.assertEq(LoginStreak.claim(login, origin, 0), 1, "first claim is day 1")
	t.assertEq(login.Items.LuckyBait, 2, "day 1 grants Lucky Bait ×2")
	t.assertEq(LoginStreak.claim(login, origin + 10, 0), nil, "the same UTC day does not claim again")
	t.assertEq(login.Items.LuckyBait, 2, "a rejected claim does not grant again")
	t.assertEq(LoginStreak.claim(login, origin + 86400, 0), 2, "the next day is day 2")
	t.assertEq(login.Coins, 100, "zero income still pays the 100 coin floor")
	t.assertEq(LoginStreak.claim(login, origin + 3 * 86400, 10), 3, "one missed day keeps the streak")
	t.assertEq(login.Login.GraceUsedCycle, true, "the grace day is spent")
	t.assertEq(login.Login.Streak, 3, "grace advances the run")
	t.assertEq(LoginStreak.claim(login, origin + 5 * 86400, 10), 1, "a second miss in the cycle resets to day 1")
	t.assertEq(login.Login.Best, 3, "a broken streak keeps the best run")
	t.assertEq(login.Login.Streak, 1, "the reset claim is day 1")

	local long = profile()
	local start = 30000 * 86400
	for offset = 0, 6 do
		t.assertEq(LoginStreak.claim(long, start + offset * 86400, 0), offset + 1, `login day {offset + 1}`)
	end
	t.assertEq(long.Cosmetics.Owned["Streak Splash"], true, "the first day 7 grants Streak Splash")
	t.assertEq(LoginStreak.claim(long, start + 7 * 86400, 0), 1, "day 8 starts the next reward cycle")
	t.assertEq(long.Login.Streak, 8, "the run continues past 7")
	t.assertEq(long.Login.Best, 8, "best follows an unbroken run")
	t.assertEq(long.Login.GraceUsedCycle, false, "a new cycle restores grace")
	for offset = 8, 13 do
		LoginStreak.claim(long, start + offset * 86400, 0)
	end
	t.assertEq(long.Cosmetics.Owned["Shell-gold trail"], true, "the next day 7 grants the Shell-gold trail")
	t.assertEq(long.Cosmetics.Owned["Streak Splash"], true, "Streak Splash stays owned")

	local period = World.surgingPeriodSec
	t.assertEq(WorldClock.surgingEndsAt(period - 1), period, "Surging ends on the 2h boundary")
	t.assertEq(WorldClock.surgingEndsAt(period), period * 2, "the next Surging slot ends one period later")
	-- The 2h pick (Util/Surging) is stable per slot. WorldClock follows it except while a night
	-- happening with a surge tier (Ash Storm) runs; that override is checked in tests/sim/Night.luau.
	local SurgingPick = t.load("common/shared/Util/Surging.luau")
	local NightSchedule = t.load("common/shared/Util/NightSchedule.luau")
	local previous = SurgingPick.creatureId(1, 0)
	local changed = false
	local followed = true
	for slot = 0, 47 do
		local at = slot * period
		local id = SurgingPick.creatureId(1, at)
		t.assertEq(
			id,
			SurgingPick.creatureId(1, at + period - 1),
			"Surging lake 1 is stable in slot " .. tostring(slot)
		)
		for _, probe in { at, at + period - 1 } do
			if
				NightSchedule.surgeTier(probe) == nil
				and WorldClock.surging(1, probe) ~= SurgingPick.creatureId(1, probe)
			then
				followed = false
			end
		end
		if slot > 0 and id ~= previous then
			changed = true
		end
		previous = id
	end
	t.assertEq(followed, true, "WorldClock follows the 2h Surging pick outside a night surge")
	t.assertEq(changed, true, "Surging lake 1 changes on a slot boundary")
	t.assertEq(WorldClock.weatherFromRoll(0), 0, "roll 0 is Clear")
	t.assertEq(WorldClock.weatherFromRoll(39), 0, "roll 39 is still Clear")
	t.assertEq(WorldClock.weatherFromRoll(40), 1, "roll 40 is Rain")
	t.assertEq(WorldClock.weatherFromRoll(59), 1, "roll 59 is still Rain")
	t.assertEq(WorldClock.weatherFromRoll(60), 2, "roll 60 is Wind")
	t.assertEq(WorldClock.weatherFromRoll(79), 2, "roll 79 is still Wind")
	t.assertEq(WorldClock.weatherFromRoll(80), 3, "roll 80 is Fog")
	t.assertEq(WorldClock.weatherFromRoll(94), 3, "roll 94 is still Fog")
	t.assertEq(WorldClock.weatherFromRoll(95), 4, "roll 95 is Sunshower")
	t.assertEq(WorldClock.weatherFromRoll(99), 4, "roll 99 is still Sunshower")
	t.assertEq(
		WorldClock.weatherId(0),
		WorldClock.weatherId(World.weatherPeriodSec - 1),
		"weather holds for the 20 min slot"
	)
	t.assertEq(WorldClock.weatherEndsAt(World.weatherPeriodSec - 1), World.weatherPeriodSec, "weather ends at 20 min")
	local seen: { [number]: boolean } = {}
	for slot = 0, 1999 do
		seen[WorldClock.weatherId(slot * World.weatherPeriodSec)] = true
	end
	t.assertEq(
		seen[0] == true and seen[1] == true and seen[2] == true and seen[3] == true and seen[4] == true,
		true,
		"every weather appears"
	)

	local bloodStart = Events.byId[1].startsAt
	t.assertEq(WorldClock.eventActive(1, bloodStart), true, "Blood Moon is active at the window start")
	t.assertEq(WorldClock.eventActive(1, bloodStart - 1), false, "Blood Moon is inactive one second early")
	t.assertEq(
		ShopRules.bloodMoonActive(bloodStart),
		WorldClock.eventActive(1, bloodStart),
		"shop and world agree on Blood Moon"
	)
	local hourIndex = math.floor(bloodStart / 3600)
	if hourIndex % 2 ~= 0 then
		hourIndex += 1
	end
	local phaseAt = hourIndex * 3600
	if phaseAt < bloodStart then
		phaseAt += 2 * 3600
	end
	t.assertEq(WorldClock.bloodMoonPhase(phaseAt), true, "an even UTC hour inside the weekend is a phase")
	t.assertEq(WorldClock.bloodMoonPhase(phaseAt + Events.byId[1].phaseSec), false, "the phase ends at 20 min")
	t.assertEq(WorldClock.bloodMoonPhase(phaseAt + 3600), false, "the following odd hour is not a phase")
	t.assertEq(WorldClock.luckEventId(phaseAt), 1, "luck sees Blood Moon only during the phase")
	t.assertEq(WorldClock.luckEventId(phaseAt + 3600), 0, "luck drops Blood Moon outside the phase")

	local boost = profile()
	boost.Items.LuckPotionPaid = 2
	t.assertEq(BoostMath.use(boost, "LuckPotion", "Paid", false), false, "paid potion is refused when policy is closed")
	t.assertEq(boost.Items.LuckPotionPaid, 2, "a refused paid potion is not spent")
	t.assertEq(BoostMath.use(boost, "LuckyBait", "Paid", true), false, "Lucky Bait has no paid pool")
	t.assertEq(BoostMath.use(boost, "LuckPotion", "Paid", true), true, "an eligible player can use a paid potion")
	t.assertEq(boost.Items.LuckPotionPaid, 1, "the paid potion stack decreases by one")
	t.assertEq(boost.Boosts.Paid.LuckPotion, Boosts.luckPotion.durationSec, "the paid timer starts at 15 min")
	BoostMath.tick(boost, 10, false)
	t.assertEq(
		boost.Boosts.Paid.LuckPotion,
		Boosts.luckPotion.durationSec,
		"a paid timer pauses while the player is ineligible"
	)
	boost.Boosts.Earned.LuckyBait = 100
	boost.Boosts.Earned.SuperLuck = 50
	boost.Boosts.Earned.LuckPotion = 40
	BoostMath.tick(boost, 10, true)
	t.assertEq(boost.Boosts.Earned.SuperLuck, 40, "the higher earned potion is the one that ticks")
	t.assertEq(boost.Boosts.Earned.LuckPotion, 40, "the lower earned potion pauses")
	t.assertEq(boost.Boosts.Earned.LuckyBait, 90, "Lucky Bait ticks beside the potion")
	local tide = BoostMath.addPoint({ points = 299, endsAt = 0 }, 1000, false)
	t.assertEq(tide.points, 0, "299 + 1 fills Golden Tide and clears the meter")
	t.assertEq(tide.endsAt, 1000 + Boosts.goldenTide.durationSec, "Golden Tide lasts 3 min")
	local friendTide = BoostMath.addPoint({ points = 299, endsAt = 0 }, 1000, true)
	t.assertEq(friendTide.points, 0, "a friend point that crosses 300 does not leave a remainder")
	local short = BoostMath.addPoint({ points = 298, endsAt = 0 }, 1000, false)
	t.assertEq(short.points, 299, "298 + 1 stays under the tide")
	t.assertEq(short.endsAt, 0, "a short meter does not start the buff")
	t.assertEq(BoostMath.friendMult(4), 1.3, "friend luck caps at +30%")
	t.assertEq(BoostMath.groupMult(true), 1.05, "the group perk is +5% when the player is in the group")
	t.assertEq(BoostMath.groupMult(false), 1, "no group check means no group perk")
	local pending = profile()
	pending.ServerLuck.order = { state = "Pending", activatedAt = 0, endsAt = 0 }
	t.assertEq(BoostMath.serverActive(pending, 50, true), false, "Pending Server Luck does not apply")
	t.assertEq(BoostMath.activate(pending, "order", 50), true, "Pending Server Luck activates once")
	local endsAt = pending.ServerLuck.order.endsAt
	t.assertEq(endsAt, 50 + Boosts.serverLuck.durationSec, "Server Luck runs 10 min")
	t.assertEq(BoostMath.activate(pending, "order", 80), true, "a second activation does not extend the timer")
	t.assertEq(pending.ServerLuck.order.endsAt, endsAt, "the end time stays")
	t.assertEq(BoostMath.serverActive(pending, 80, false), false, "a restricted thrower drops Server Luck")
	local restricted = Luck.boostMult({
		paidPotion = 3,
		canReceivePaidLuck = false,
		paidEligible = false,
		goldenTide = true,
		serverLuck = true,
		luckyBait = true,
		friendMult = 1.2,
		groupMult = 1.05,
	})
	t.assertNear(restricted, 1.5 * 2 * 1.2 * 1.05, 1e-9, "restricted luck keeps Golden Tide, bait, friends, and group")
	local stacked = Luck.boostMult({
		goldenTide = true,
		serverLuck = true,
		canReceivePaidLuck = true,
		paidEligible = true,
	})
	t.assertEq(stacked, 2, "Golden Tide and Server Luck do not multiply")

	local function shell(
		voter,
		owner,
		now: number,
		distance: number,
		age: number,
		play: number,
		voterId: number,
		ownerId: number
	)
		return ShellRules.give(voter, owner, {
			now = now,
			voterUserId = voterId,
			ownerUserId = ownerId,
			distance = distance,
			accountAgeDays = age,
			playtimeSec = play,
		})
	end

	local voter = profile()
	local owner = profile()
	local shellNow = friday
	t.assertEq(shell(voter, owner, shellNow, 10, 10, 1000, 5, 5), "reject", "a player cannot Shell their own tank")
	t.assertEq(shell(voter, owner, shellNow, 31, 10, 1000, 5, 8), "reject", "a Shell past 30 studs is rejected")
	t.assertEq(
		shell(voter, owner, shellNow, 30, 6, 1000, 5, 8),
		"shown",
		"a young account updates the tank and not the board"
	)
	t.assertEq(owner.Stats.ShellsReceived, 1, "a shown Shell still raises the tank counter")
	t.assertEq(owner.Stats.ShellsWeek, 0, "a shown Shell does not raise the weekly board")
	t.assertEq(
		shell(voter, owner, shellNow, 30, 10, Social.shellMinPlaytimeSec, 5, 8),
		"reject",
		"one Shell per owner per day"
	)
	local board = profile()
	t.assertEq(
		shell(voter, board, shellNow, 0, 10, Social.shellMinPlaytimeSec, 5, 9),
		"counted",
		"an eligible Shell counts"
	)
	t.assertEq(board.Stats.ShellsWeek, 1, "a counted Shell raises the weekly board")
	t.assertEq(board.Stats.ShellsReceived, 1, "a counted Shell raises the tank counter")
	local capped = profile()
	capped.Social.ShellDay = TimeUtil.dayId(shellNow)
	capped.Social.CountedToday = Social.shellsCountedPerOwnerPerDay
	capped.Stats.ShellsWeekId = TimeUtil.weekId(shellNow)
	t.assertEq(
		shell(profile(), capped, shellNow, 0, 30, 9999, 6, 9),
		"shown",
		"the 41st counted Shell stays off the board"
	)
	t.assertEq(capped.Stats.ShellsWeek, 0, "the daily counted cap blocks the board")
	t.assertEq(capped.Stats.ShellsReceived, 1, "the daily counted cap still shows on the tank")
	local tenth = profile()
	for ownerId = 20, 29 do
		local result = shell(tenth, profile(), shellNow, 0, 30, 9999, 5, ownerId)
		t.assertEq(result, "counted", `shell {ownerId} counts`)
	end
	t.assertEq(shell(tenth, profile(), shellNow, 0, 30, 9999, 5, 40), "reject", "the 11th Shell in a day is rejected")
	t.assertEq(
		shell(tenth, profile(), shellNow + 86400, 0, 30, 9999, 5, 40),
		"counted",
		"the next UTC day allows Shells again"
	)

	local transfer = "0123456789abcdef"
	local function aged(data, now: number)
		data.FirstJoin = now - 20 * 86400
		data.PlaytimeSec = 3 * 3600
	end

	local sender = profile()
	local recipient = profile()
	local giftNow = friday + 10
	aged(sender, giftNow)
	aged(recipient, giftNow)
	sender.Creatures["4"] = pet(301, 3, false)
	sender.NextUid = 5
	t.assertEq(GiftRules.reserve(sender, transfer, 4, 99, giftNow), true, "reserve stamps the Glacier creature")
	local savedSender = Snapshot.clone(sender)
	sender = Snapshot.clone(savedSender)
	t.assertEq(sender.Creatures["4"].reserve, transfer, "a restart keeps the reserve")
	t.assertEq(
		GiftRules.reserve(sender, transfer, 4, 99, giftNow),
		true,
		"reserving the same id again does not add a row"
	)
	t.assertEq(#sender.Social.Outbox, 1, "the outbox still has one row")
	local before = 0
	for _ in recipient.Creatures do
		before += 1
	end
	t.assertEq(
		GiftRules.deliver(sender, recipient, transfer, giftNow, "Mika", false),
		nil,
		"a Pebble-only player rejects Icicle Smelt"
	)
	local afterIce = 0
	for _ in recipient.Creatures do
		afterIce += 1
	end
	t.assertEq(afterIce, before, "the rejected Icicle Smelt is not inserted")
	t.assertEq(recipient.Stats.RarestLog, 0, "a rejected gift does not touch Rarest Catch")
	sender.Creatures["8"] = pet(903, 3, false)
	local eclipse = "abcdef0123456789"
	t.assertEq(GiftRules.reserve(sender, eclipse, 8, 99, giftNow), true, "reserve a Glacier-origin Eclipse Serpent")
	t.assertEq(
		GiftRules.deliver(sender, recipient, eclipse, giftNow, "Mika", false),
		nil,
		"a Pebble-only player rejects a Glacier-origin Eclipse Serpent"
	)

	recipient.Lakes.Unlocked["3"] = true
	local savedMid = Snapshot.clone(sender)
	local savedRec = Snapshot.clone(recipient)
	sender = Snapshot.clone(savedMid)
	recipient = Snapshot.clone(savedRec)
	local uid = GiftRules.deliver(sender, recipient, transfer, giftNow, "Mika", false)
	t.assertEq(uid ~= nil and uid ~= 4, true, "the gift gets the recipient's next uid")
	local savedAfter = Snapshot.clone(recipient)
	recipient = Snapshot.clone(savedAfter)
	sender = Snapshot.clone(sender)
	t.assertEq(
		GiftRules.deliver(sender, recipient, transfer, giftNow, "Mika", false),
		uid,
		"a second delivery does not insert again"
	)
	local copies = 0
	for _ in recipient.Creatures do
		copies += 1
	end
	t.assertEq(copies, 1, "restart-after-delivery keeps a single creature")
	t.assertEq(recipient.Index["301"], nil, "a gift does not count as a catch in the index")
	t.assertEq(recipient.Stats.RarestLog, 0, "a gift does not count for Rarest Catch")
	t.assertEq(GiftRules.finalize(sender, transfer, giftNow), true, "finalize removes the sender's creature")
	local savedFinal = Snapshot.clone(sender)
	sender = Snapshot.clone(savedFinal)
	t.assertEq(GiftRules.finalize(sender, transfer, giftNow), true, "finalize is safe to repeat")
	t.assertEq(sender.Creatures["4"], nil, "the reserved creature is gone after finalize")
	t.assertEq(sender.Social.GiftsSent, 1, "one send is counted")

	local holder = profile()
	local giver = profile()
	aged(holder, giftNow)
	aged(giver, giftNow)
	holder.Creatures["4"] = pet(101, 1, false)
	holder.NextUid = 4
	giver.Creatures["4"] = pet(102, 1, false)
	giver.NextUid = 5
	local oldUid = "fedcba9876543210"
	t.assertEq(GiftRules.reserve(giver, oldUid, 4, 50, giftNow), true, "reserve for the uid collision")
	local gifted = GiftRules.deliver(giver, holder, oldUid, giftNow, "Mika", false)
	t.assertEq(gifted ~= nil and gifted ~= 4, true, "the gift does not reuse the sender uid")
	t.assertEq(holder.Creatures["4"].id, 101, "the creature that already used that uid stays")
	t.assertEq(holder.Creatures[tostring(gifted)].id, 102, "the gift is stored under the new uid")

	local inbox = profile()
	aged(inbox, giftNow)
	inbox.Lakes.Unlocked["1"] = true
	local donors = 0
	for index = 1, 4 do
		local donor = profile()
		aged(donor, giftNow)
		donor.Creatures["1"] = pet(101, 1, false)
		local id = string.format("%016x", index)
		GiftRules.reserve(donor, id, 1, 70, giftNow)
		local got = GiftRules.deliver(donor, inbox, id, giftNow, "Mika", false)
		if got ~= nil then
			donors += 1
		end
	end
	t.assertEq(donors, 3, "three donors stop at the daily receive cap")
	t.assertEq(inbox.Social.GiftsReceived, 3, "the receive counter stays at 3")

	local blocked = profile()
	blocked.Creatures["1"] = pet(101, 1, true)
	t.assertEq(GiftRules.reserve(blocked, transfer, 1, 3, giftNow), false, "an onboarding catch cannot be gifted")
	t.assertEq(blocked.Creatures["1"].reserve, nil, "a rejected reserve does not stamp the catch")

	t.assertEq(AnnounceRules.kind("Legendary", 111), "Rare", "a Legendary catch is a server banner")
	t.assertEq(AnnounceRules.kind("Mythic", 1111), "Global", "a Mythic catch is global")
	t.assertEq(AnnounceRules.kind("Secret", 10000), "Secret", "a Secret catch stays Secret")
	t.assertEq(AnnounceRules.kind("Epic", 50000), "Global", "1 in 50,000 is global")
	t.assertEq(AnnounceRules.kind("Rare", 500), "Rare", "1 in 500 is a server banner")
	t.assertEq(AnnounceRules.chainRecord(4, 8), true, "a longer chain is a server record")
	t.assertEq(AnnounceRules.chainRecord(0, 8), true, "the first chain record is a banner")
	t.assertEq(AnnounceRules.allow(100, 90, Social.announce.publishIntervalSec), false, "global publish waits 15s")
	t.assertEq(AnnounceRules.allow(105, 90, Social.announce.publishIntervalSec), true, "global publish opens after 15s")

	local tank = profile()
	tank.Creatures["1"] = pet(301, 3, false)
	tank.Aquarium.Placed[1] = 1
	t.assertEq(BoardScores.aquariumValue(tank), 144, "aquarium value is placed income without the 2× pass")
	t.assertEq(BoardScores.score(tank, 2, BoardScores.allTime, giftNow), 144, "Aquarium Value board reads that floor")
	t.assertEq(BoardScores.score(tank, 2, BoardScores.weekly, giftNow), nil, "Aquarium Value has no weekly store")
	tank.Stats.BestChain = 22
	tank.Stats.WeekBestChain = 9
	tank.Stats.WeekId = TimeUtil.weekId(giftNow) - 1
	t.assertEq(BoardScores.score(tank, 1, BoardScores.allTime, giftNow), 22, "all-time chain reads BestChain")
	t.assertEq(
		BoardScores.score(tank, 1, BoardScores.weekly, giftNow),
		0,
		"a stale week does not submit last week's chain"
	)
	local weekText = tostring(TimeUtil.weekId(giftNow))
	t.assertEq(BoardScores.storeName(1, BoardScores.allTime, giftNow), "LB_Chain", "chain store name")
	t.assertEq(
		BoardScores.storeName(1, BoardScores.weekly, giftNow),
		"LB_Chain_W" .. weekText,
		"weekly chain store appends the week id"
	)
	t.assertEq(BoardScores.storeName(3, BoardScores.weekly, giftNow), "LB_Rarest_W" .. weekText, "weekly rarest store")
	t.assertEq(BoardScores.storeName(4, BoardScores.weekly, giftNow), "LB_Shells_W" .. weekText, "weekly shells store")
	t.assertEq(Leaderboards.exactValue(5000000000), 5000000000, "a value above 2^32 still fits f64")
	t.assertEq(Leaderboards.exactValue(9007199254740992), nil, "2^53 is not an exact board value")
	t.assertEq(Leaderboards.exactValue(1.5), nil, "a fractional board value is rejected")
end
