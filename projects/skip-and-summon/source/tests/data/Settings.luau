--!strict

-- any: runner harness
return function(t: any)
	local Settings = t.load("common/server/Settings.luau")
	local OwnerSnapshot = t.load("common/server/OwnerSnapshot.luau")
	local ProfileSchema = t.load("common/server/ProfileSchema.luau")
	local GiftGate = t.load("common/shared/Util/GiftGate.luau")
	local Social = t.load("common/shared/Config/Social.luau")
	local Leaderboards = t.load("common/shared/Config/Leaderboards.luau")

	local closed = { turbo = false, autoSkip = false }
	local passes = { turbo = true, autoSkip = true }

	t.assertEq(Settings.accept("AutoSell", 0, closed), 0, "auto-sell Off")
	t.assertEq(Settings.accept("AutoSell", 1, closed), 1, "auto-sell Commons")
	t.assertEq(Settings.accept("AutoSell", 2, closed), 2, "auto-sell Commons + Uncommons")
	t.assertEq(Settings.accept("AutoSell", 3, closed), nil, "auto-sell rejects an unknown choice")
	t.assertEq(Settings.accept("ShowStones", 0, closed), 0, "other players' stones off")
	t.assertEq(Settings.accept("ShowStones", 1, closed), 1, "other players' stones on")
	t.assertEq(Settings.accept("Announcements", 1, closed), 1, "global announcements on")
	t.assertEq(Settings.accept("Announcements", 2, closed), nil, "announcements is a toggle")
	t.assertEq(Settings.accept("Spooky", 0, closed), 0, "spooky effects full")
	t.assertEq(Settings.accept("Spooky", 1, closed), 1, "spooky effects mild")
	t.assertEq(Settings.accept("Spooky", 2, closed), nil, "spooky effects is a toggle")
	t.assertEq(Settings.accept("SkipSpeed", 0, closed), 0, "skip speed 1x")
	t.assertEq(Settings.accept("SkipSpeed", 1, closed), 1, "skip speed 1.5x")
	t.assertEq(Settings.accept("SkipSpeed", 2, closed), nil, "turbo speed requires the pass")
	t.assertEq(Settings.accept("SkipSpeed", 2, passes), 2, "turbo speed with the pass")
	t.assertEq(Settings.accept("AutoSkip", 1, closed), nil, "auto skip requires the pass")
	t.assertEq(Settings.accept("AutoSkip", 1, passes), 1, "auto skip with the pass")
	t.assertEq(Settings.accept("Music", 60, closed), 60, "music slider")
	t.assertEq(Settings.accept("NotASetting", 1, passes), nil, "unknown setting key is rejected")

	local data = ProfileSchema.template()
	data.Settings.SkipSpeed = 1
	data.Settings.AutoSell = 2
	data.Settings.ShowStones = 0
	data.Settings.Announcements = 1
	data.Creatures["1"] = {
		id = 101,
		m = {},
		s = false,
		h = false,
		t = 10,
		lake = 1,
		ob = false,
		l = true,
	}
	data.Creatures["2"] = {
		id = 101,
		m = { 2 },
		s = true,
		h = false,
		t = 11,
		lake = 1,
		ob = false,
		l = false,
	}
	data.Aquarium.Placed[1] = 2
	data.Index["101"] = 2
	data.Lakes.Unlocked["2"] = true

	local snap = OwnerSnapshot.project(data)
	t.assertEq(#snap.inventory, 2, "owner snapshot keeps both copies")
	t.assertEq(snap.inventory[1].uid, 1, "first copy uid")
	t.assertEq(snap.inventory[2].uid, 2, "second copy uid")
	t.assertEq(snap.inventory[1].creatureId, 101, "locked copy species")
	t.assertEq(snap.inventory[2].creatureId, 101, "placed copy species")
	t.assertEq(snap.inventory[1].locked, true, "bucket copy is locked")
	t.assertEq(snap.inventory[1].slot, 0, "locked copy is not placed")
	t.assertEq(snap.inventory[2].locked, false, "placed copy is unlocked")
	t.assertEq(snap.inventory[2].slot, 1, "placed copy keeps its slot")
	t.assertEq(snap.inventory[2].muts[1], 2, "placed copy keeps its mutation")
	t.assertEq(#snap.index, 1, "caught index is on the owner snapshot")
	t.assertEq(snap.index[1].creatureId, 101, "index species")
	t.assertEq(snap.index[1].count, 2, "index count")
	t.assertEq(snap.unlockedLakes[1], 1, "starting lake stays unlocked")
	t.assertEq(snap.unlockedLakes[2], 2, "unlocked lake is on the owner snapshot")
	t.assertEq(snap.skipSpeed, 1, "snapshot includes skip speed")
	t.assertEq(snap.autoSell, 2, "snapshot includes auto-sell")
	t.assertEq(snap.showStones, 0, "snapshot includes other players' stones")
	t.assertEq(snap.announcements, 1, "snapshot includes global announcements")

	local day = 86400
	local joined = 1_700_000_000
	local ready = joined + Social.gift.mythicInGameDays * day
	t.assertEq(GiftGate.mythicEligible(joined, ready - 1), false, "13 days in game is not enough")
	t.assertEq(GiftGate.mythicEligible(joined, ready), true, "14 days since FirstJoin allows a mythic gift")
	t.assertEq(GiftGate.mythicEligible(0, ready), false, "unset FirstJoin fails closed")
	t.assertEq(GiftGate.bothMythicEligible(joined, ready, ready), false, "both players need 14 days in game")
	t.assertEq(GiftGate.bothMythicEligible(joined, joined, ready), true, "both players at 14 days")

	local below = 4294967295
	local above = 4294967296
	t.assertEq(Leaderboards.exactValue(below), below, "leaderboard value below 2^32")
	t.assertEq(Leaderboards.exactValue(above), above, "leaderboard value above 2^32")
	t.assertEq(Leaderboards.exactValue(9007199254740991), 9007199254740991, "largest exact leaderboard integer")
	t.assertEq(Leaderboards.exactValue(9007199254740992), nil, "2^53 is not an exact leaderboard integer")
	t.assertEq(Leaderboards.exactValue(-1), nil, "negative leaderboard value is rejected")
	t.assertEq(Leaderboards.exactValue(1.5), nil, "fractional leaderboard value is rejected")
end
