-- S2.3 CatCare: deterministik istek balonları, sıklık, kafe tavanı, dostluk seviyesi, GameActions.careCat,
-- gelir etkisi (Income.friendshipBonus).
local CafeSave = require("../src/shared/CafeSave")
local CatCare = require("../src/shared/CatCare")
local GameActions = require("../src/shared/GameActions")
local IncomeTick = require("../src/shared/IncomeTick")

local NOW = 1_790_000_000

return function(t)
	t.test("altın liste ve deterministik istek; sıklık ~%30, süre 60 sn, pencere başına en fazla bir", function()
		t.eq(CatCare.KINDS[1], "food")
		t.eq(CatCare.KINDS[2], "brush")
		t.eq(CatCare.KINDS[3], "toy")
		local a = CatCare.requestIn("c42", 1000)
		local b = CatCare.requestIn("c42", 1000)
		t.ok((a == nil) == (b == nil), "aynı sonuç")
		local hits, kinds = 0, {}
		for w = 1, 4000 do
			local r = CatCare.requestIn("c7", w)
			if r then
				hits += 1
				kinds[r.kind] = (kinds[r.kind] or 0) + 1
				t.ok(r.t1 - r.t0 == CatCare.DURATION, "süre")
				t.ok(r.t0 >= w * CatCare.WINDOW and r.t1 <= (w + 1) * CatCare.WINDOW, "pencere içinde")
			end
		end
		t.ok(math.abs(hits / 4000 - CatCare.CHANCE) < 0.03, "sıklık " .. hits / 4000)
		for _, kind in CatCare.KINDS do
			t.ok((kinds[kind] or 0) > hits * 0.25, "tür dağılımı " .. kind)
		end
	end)

	t.test("activeAt: kafede en fazla 3 balon, sıra deterministik", function()
		local uids = {}
		for i = 1, 24 do
			table.insert(uids, "c" .. i)
		end
		local worst = 0
		for step = 0, 3000 do
			local list = CatCare.activeAt(uids, NOW + step * 7)
			worst = math.max(worst, #list)
		end
		t.ok(worst <= CatCare.MAX_PER_CAFE, "tavan")
		t.eq(worst, 3, "24 kediyle tavana ulaşılır")
	end)

	t.test("dostluk seviyesi 0–10 ve ilerleme", function()
		t.eq(CatCare.level(0), 0)
		t.eq(CatCare.level(9), 0)
		t.eq(CatCare.level(10), 1)
		t.eq(CatCare.level(550), 10)
		t.eq(CatCare.level(1e9), 10)
		t.eq(CatCare.level(0 / 0), 0, "NaN")
		t.eq(CatCare.progress(20), 0.5, "1→2 yarı")
		t.eq(CatCare.progress(600), 1, "tavan")
	end)

	t.test("GameActions.careCat: açık istek → XP; yanlış tür, istek yok, ikinci kez reddedilir; gelir artar", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local ctx = { now = NOW, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		-- c1 için açık istek bul
		local request
		local t0 = NOW
		while not request do
			request = CatCare.requestAt("c1", t0)
			if not request then
				t0 += 20
			end
		end
		ctx.now = t0
		local wrong = if request.kind == "food" then "toy" else "food"
		local _, r1 = GameActions.apply(data, { kind = "careCat", uid = "c1", care = wrong }, ctx)
		t.eq(r1, "no_request", "yanlış tür")
		local _, r2 = GameActions.apply(data, { kind = "careCat", uid = "c9", care = request.kind }, ctx)
		t.eq(r2, "not_found", "kafede değil")
		local before = IncomeTick.rate(data, ctx)
		local ok, _, events = GameActions.apply(data, { kind = "careCat", uid = "c1", care = request.kind }, ctx)
		t.ok(ok, "bakım")
		t.eq(data.cats[1].friendshipXp, CatCare.XP_PER_CARE, "XP")
		t.eq(events[1].level, 1, "seviye 1")
		t.ok(events[1].levelUp, "seviye atladı")
		t.ok(math.abs(IncomeTick.rate(data, ctx) - before * 1.02) < 1e-9, "gelir +%2")
		local _, r3 = GameActions.apply(data, { kind = "careCat", uid = "c1", care = request.kind }, ctx)
		t.eq(r3, "already_done", "aynı istek bir kez")
		ctx.now = request.t1 + 1
		local _, r4 = GameActions.apply(data, { kind = "careCat", uid = "c1", care = request.kind }, ctx)
		t.eq(r4, "no_request", "balon kayboldu (ceza yok)")
	end)
end
