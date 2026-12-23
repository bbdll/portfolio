-- S4.6 Leaderboard: emek puanları, kutu puan vermez, saatlik tavan, UTC Pazartesi sıfırlama, GameActions.
local CafeSave = require("../src/shared/CafeSave")
local GameActions = require("../src/shared/GameActions")
local Leaderboard = require("../src/shared/Leaderboard")

local MONDAY = (20000 * 7 - 3) * 86400 -- bir haftanın Pazartesi 00:00 UTC'si

return function(t)
	t.test("hafta anahtarı Pazartesi 00:00 UTC; sıfırlamaya kalan süre", function()
		t.eq((math.floor(MONDAY / 86400) + 4) % 7, 1, "Pazartesi")
		t.eq(Leaderboard.weekKey(MONDAY), Leaderboard.weekKey(MONDAY - 1) + 1, "sınır")
		t.eq(Leaderboard.secondsToReset(MONDAY), 7 * 86400, "tam hafta")
		t.eq(Leaderboard.secondsToReset(MONDAY + 3600), 7 * 86400 - 3600)
	end)

	t.test("puanlar: emek olayları puan verir, kutu ve Cash vermez; saatlik tavan; hafta sıfırlanır", function()
		local s = Leaderboard.newState(MONDAY)
		local s2, added = Leaderboard.fromEvents(s, { { kind = "customer_served" }, { kind = "box_opened" }, { kind = "cash_changed" }, { kind = "quest_complete" } }, MONDAY + 10)
		t.eq(added, 25, "servis 5 + görev 20")
		local spam = {}
		for _ = 1, 2000 do
			table.insert(spam, { kind = "cat_petted" })
		end
		local s3, a3 = Leaderboard.fromEvents(s2, spam, MONDAY + 20)
		t.eq(a3, Leaderboard.HOURLY_CAP - 25, "saatlik tavan")
		local s4, a4 = Leaderboard.fromEvents(s3, spam, MONDAY + 3600)
		t.eq(a4, Leaderboard.HOURLY_CAP, "yeni saat")
		t.eq(s4.points, 2 * Leaderboard.HOURLY_CAP, "toplam")
		local s5 = Leaderboard.current(s4, MONDAY + 7 * 86400)
		t.eq(s5.points, 0, "yeni hafta")
		t.ok(Leaderboard.POINTS.box_opened == nil, "kutu puansız")
	end)

	t.test("GameActions: servis Café Points verir; reddedilen eylem vermez", function()
		local data = CafeSave.default(MONDAY, { startingCash = 0 } :: any)
		local ctx = { now = MONDAY, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.eq(data.weekly.points, 0, "kutu puansız")
		local _, _, events = GameActions.apply(data, { kind = "claimDaily" }, ctx)
		t.eq(data.weekly.points, 10, "günlük ödül")
		local found = false
		for _, e in events do
			if e.kind == "cafe_points" then
				found = e.total == 10
			end
		end
		t.ok(found, "olay")
		GameActions.apply(data, { kind = "claimDaily" }, ctx)
		t.eq(data.weekly.points, 10, "red puan vermez")
	end)
end
