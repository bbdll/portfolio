-- S4.3 DailyReward: UTC günü, günde bir, 7 günlük döngü, Grace Paw (bir gün tolerans), sıfırlama,
-- GameActions.claimDaily (hediye kutuları, süs, Star Treat).
local CafeSave = require("../src/shared/CafeSave")
local DailyReward = require("../src/shared/DailyReward")
local GameActions = require("../src/shared/GameActions")

local DAY = 86400
local D0 = 20000 * DAY + 3600 -- bir UTC gününün 01:00'i

return function(t)
	t.test("7 gün altın liste; günde bir; döngü başa döner", function()
		t.eq(#DailyReward.DAYS, 7)
		t.eq(DailyReward.DAYS[7].cosmetic, "daily_crown")
		local s = DailyReward.newState()
		for i = 1, 9 do
			local now = D0 + (i - 1) * DAY
			local nextState, reward = DailyReward.claim(s, now)
			t.ok(nextState ~= nil and reward ~= nil, "gün " .. i)
			t.eq(reward, DailyReward.DAYS[((i - 1) % 7) + 1], "ödül " .. i)
			local again = DailyReward.claim(nextState :: any, now + 3600)
			t.eq(again, nil, "aynı gün ikinci kez yok")
			s = nextState :: any
		end
		t.eq(s.streak, 9, "seri sürer")
		t.eq(DailyReward.status(s, D0 + 8 * DAY + 100).nextAt, (DailyReward.dayNumber(D0) + 9) * DAY, "sonraki UTC gün başı")
	end)

	t.test("Grace Paw: bir gün kaçırmak seriyi bozmaz (döngüde bir kez); iki gün ya da ikinci kaçırma sıfırlar", function()
		local s = DailyReward.newState()
		s = DailyReward.claim(s, D0) :: any
		s = DailyReward.claim(s, D0 + DAY) :: any
		local st = DailyReward.status(s, D0 + 3 * DAY)
		t.ok(st.grace and not st.reset and st.streak == 3, "bir gün kaçtı: Grace")
		s = DailyReward.claim(s, D0 + 3 * DAY) :: any
		t.ok(s.graceUsed, "hak kullanıldı")
		local st2 = DailyReward.status(s, D0 + 5 * DAY)
		t.ok(st2.reset and st2.streak == 1 and st2.day == 1, "ikinci kaçırma sıfırlar")
		local fresh = DailyReward.claim(DailyReward.newState(), D0) :: any
		local st3 = DailyReward.status(fresh, D0 + 3 * DAY)
		t.ok(st3.reset, "iki gün kaçırmak sıfırlar")
		-- saat geri alınırsa (sunucu zamanı dahi geriye) alınmaz
		t.eq(DailyReward.claim(fresh, D0 - DAY), nil, "geçmiş gün yok")
	end)

	t.test("Grace hakkı yeni 7 günlük döngüde yenilenir", function()
		local s = DailyReward.newState()
		local now = D0
		s = DailyReward.claim(s, now) :: any
		now += 2 * DAY -- grace
		s = DailyReward.claim(s, now) :: any
		for _ = 3, 7 do
			now += DAY
			s = DailyReward.claim(s, now) :: any
		end
		t.eq(s.streak, 7, "7. gün")
		now += DAY
		s = DailyReward.claim(s, now) :: any -- 8 = yeni döngü 1. gün
		t.ok(not s.graceUsed, "hak yenilendi")
		t.ok(DailyReward.status(s, now + 2 * DAY).grace, "yeniden kullanılabilir")
	end)

	t.test("GameActions.claimDaily: hediye kutusu, Star Treat, 7. gün süs; ikinci kez not_ready", function()
		local data = CafeSave.default(D0, { startingCash = 0 } :: any)
		local ctx = { now = D0, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		t.ok((GameActions.apply(data, { kind = "claimDaily" }, ctx)), "1. gün")
		t.eq(data.boxState.starTreats, 250, "Star Treat")
		t.eq(data.diamonds, 3, "elmas")
		local _, reason = GameActions.apply(data, { kind = "claimDaily" }, ctx)
		t.eq(reason, "not_ready", "aynı gün")
		for day = 2, 7 do
			ctx.now = D0 + (day - 1) * DAY
			t.ok((GameActions.apply(data, { kind = "claimDaily" }, ctx)), "gün " .. day)
		end
		t.eq(data.giftBoxes.cozy, 3, "1. ve 2. gün Cozy")
		t.eq(data.giftBoxes.fancy, 6, "3., 4. ve 7. gün Fancy")
		t.eq(data.giftBoxes.royal, 5, "5., 6. ve 7. gün Royal")
		t.eq(data.diamonds, 59, "haftalık elmas")
		t.eq(data.cosmetics[1], "daily_crown", "süs")
		t.eq(data.daily.streak, 7, "seri kayıtta")
	end)
end
