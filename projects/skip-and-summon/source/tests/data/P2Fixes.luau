--!strict

-- Regressions for the open c2c3 P2s: gift hold, chain target per lake,
-- playtime flush watermark, and Shell distance plus the Style tie-break.

-- any: runner harness
return function(t: any)
	local BoardScores = t.load("common/server/BoardScores.luau")
	local GiftHold = t.load("common/server/GiftHold.luau")
	local PlaytimeClock = t.load("common/server/PlaytimeClock.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local QuestBoard = t.load("common/server/QuestBoard.luau")
	local ShellRules = t.load("common/server/ShellRules.luau")
	local ShellSpot = t.load("common/server/ShellSpot.luau")
	local Social = t.load("common/shared/Config/Social.luau")
	local TimeUtil = t.load("common/shared/Util/TimeUtil.luau")

	local giftAt = 1700000000
	local transfer = "0123456789abcdef"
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
	t.assertEq(GiftHold.ready(0, 2.9), false, "the gift hold is not done at 2.9 s")
	t.assertEq(GiftHold.confirm(sender, transfer, 4, 99, 0, 2.9, giftAt), false, "confirm at 2.9 s does not reserve")
	t.assertEq(sender.Creatures["4"].reserve, nil, "confirm at 2.9 s does not set reserve")
	t.assertEq(GiftHold.confirm(sender, transfer, 4, 99, 0, 3, giftAt), true, "confirm at 3 s reserves")
	t.assertEq(sender.Creatures["4"].reserve, transfer, "confirm at 3 s sets reserve")

	local recipient = ProfileSchema.template()
	t.assertEq(GiftHold.mayAccept(false, true), false, "a sender who is no longer a friend cannot accept")
	t.assertEq(GiftHold.mayAccept(true, false), false, "a recipient who is no longer a friend cannot accept")
	t.assertEq(
		GiftHold.accept(sender, recipient, transfer, giftAt, "Mika", false, false, true),
		nil,
		"unfriending before accept grants nothing"
	)
	t.assertEq(sender.Creatures["4"].reserve, transfer, "unfriending before accept releases nothing")
	t.assertEq(sender.Social.Outbox[1].state, "Reserved", "the outbox stays reserved")
	t.assertEq(recipient.NextUid, 1, "unfriending does not take a recipient uid")
	t.assertEq(recipient.Social.GiftsReceived, 0, "unfriending does not count a gift")

	local now = 1700000000
	local chain = ProfileSchema.template()
	chain.Lakes.Current = 3
	chain.Quests.DayId = TimeUtil.dayId(now)
	chain.Quests.WeekId = TimeUtil.weekId(now)
	chain.Quests.Daily = {
		{ id = "Reach a chain", p = 0, c = false },
	}
	QuestBoard.progress(chain, "Reach a chain", 6, now)
	t.assertEq(chain.Quests.Daily[1].p, 6, "the chain progress is 6")
	t.assertEq(chain.Quests.Daily[1].goal, 12, "the stored target is Glacier's 12")
	chain.Lakes.Current = 1
	t.assertEq(
		QuestBoard.claim(chain, 1, false, now, 10),
		false,
		"travel to Pebble does not complete a Glacier chain of 6"
	)
	t.assertEq(chain.Items.LuckyBait, 0, "the refused claim grants nothing")

	local clock = PlaytimeClock.start(0)
	local play = 0
	local first = PlaytimeClock.claim(clock, 50)
	local second = PlaytimeClock.claim(clock, 50)
	play += first
	play += second
	t.assertEq(first, 50, "the first flush claims 50 seconds")
	t.assertEq(second, 0, "the second flush recomputes unsaved time from the watermark")
	t.assertEq(play, 50, "overlapping flushes with 50 unsaved seconds leave PlaytimeSec 50 higher, not 100")
	local failed = PlaytimeClock.start(0)
	local extra, previous = PlaytimeClock.claim(failed, 50)
	PlaytimeClock.release(failed, failed.watermark, previous)
	t.assertEq(extra, 50, "the failed flush had claimed 50")
	t.assertEq(PlaytimeClock.claim(failed, 50), 50, "a failed flush can commit those seconds once")

	local serverPos = { x = 0, y = 0, z = 0 }
	local clientPos = { x = 40, y = 0, z = 0 }
	local tankPos = { x = 40, y = 0, z = 0 }
	local kept, adopted = ShellSpot.follow(serverPos, clientPos)
	t.assertEq(adopted, false, "a client teleport does not become the server position")
	t.assertEq(kept.x, 0, "the server position stays where it was written")
	local _, jumped = ShellSpot.follow({ x = 0, y = 0, z = 0 }, { x = 10, y = 0, z = 0 }, 1 / 60)
	t.assertEq(jumped, false, "a 10 stud jump in one frame is not the server position")
	local _, walked = ShellSpot.follow({ x = 0, y = 0, z = 0 }, { x = 0.2, y = 0, z = 0 }, 1 / 60)
	t.assertEq(walked, true, "a short step inside the frame budget is kept")
	local away = ShellSpot.shellDistance(kept, clientPos, tankPos)
	t.assertEq(away > Social.shellDistanceStuds, true, "the spoofed root is farther than 30 studs")
	local voter = ProfileSchema.template()
	local owner = ProfileSchema.template()
	t.assertEq(
		ShellRules.give(voter, owner, {
			now = giftAt,
			voterUserId = 5,
			ownerUserId = 8,
			distance = away,
			accountAgeDays = 10,
			playtimeSec = 9999,
		}),
		"reject",
		"a root moved only on the client, farther than 30 studs from the server position, gets reject"
	)
	local here = ShellSpot.shellDistance({ x = 0, y = 0, z = 0 }, { x = 1, y = 0, z = 0 }, { x = 0, y = 0, z = 0 })
	t.assertEq(
		here <= Social.shellDistanceStuds,
		true,
		"a root next to the server position stays inside the shell limit"
	)

	local rich = ProfileSchema.template()
	local plain = ProfileSchema.template()
	local week = TimeUtil.weekId(now)
	rich.Stats.ShellsWeek = 4
	rich.Stats.ShellsWeekId = week
	rich.Aquarium.Decor[1] = 12
	plain.Stats.ShellsWeek = 4
	plain.Stats.ShellsWeekId = week
	plain.Aquarium.Decor[1] = 1
	t.assertEq(
		BoardScores.score(rich, 4, BoardScores.server, now),
		BoardScores.score(plain, 4, BoardScores.server, now),
		"both tanks have the same ShellsWeek"
	)
	local high = { name = "Zoe", value = 4, style = BoardScores.style(rich) }
	local low = { name = "Amy", value = 4, style = BoardScores.style(plain) }
	t.assertEq(high.style > low.style, true, "the decor Style scores differ")
	t.assertEq(BoardScores.ahead(high, low), true, "higher Style ranks first")
	t.assertEq(BoardScores.ahead(low, high), false, "same ShellsWeek and different Style do not tie")
end
