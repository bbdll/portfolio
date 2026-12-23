local Income = require("../src/shared/Income")
local CatSize = require("../src/shared/CatSize")

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

return function(t)
	t.test("altın liste: mutasyon kimlikleri ve çarpanları sabit", function()
		local golden = { { "none", 1 }, { "golden", 2 }, { "rainbow", 5 }, { "galaxy", 10 } }
		for i, pair in golden do
			t.eq(Income.MUTATIONS[i].id, pair[1], "mutasyon " .. i)
			t.eq(Income.MUTATIONS[i].multiplier, pair[2], "çarpan " .. i)
		end
	end)

	t.test("her çarpan tek başına doğru; boy aralığı CatSize ile aynı", function()
		local none = {}
		t.eq(Income.catIncome({ base = 10 }, none), 10, "sade")
		for level, m in { 1, 3.5, 12.25, 42.875, 150.0625 } do
			t.ok(near(Income.catIncome({ base = 10, fuseLevel = level }, none), 10 * m), "birleştirme L" .. level)
		end
		t.ok(near(Income.fuseMultiplier(9), 3.5 ^ 4), "L5 tavanı")
		t.eq(Income.catIncome({ base = 10, mutation = "galaxy" }, none), 100, "galaxy")
		t.eq(Income.catIncome({ base = 10, mutation = "bilinmeyen" }, none), 10, "bilinmeyen mutasyon ×1")
		t.ok(near(Income.catIncome({ base = 10, size = 1.6 }, none), 16), "boy 1.6")
		t.ok(near(Income.catIncome({ base = 10, size = 5 }, none), 16), "boy tavanı")
		t.eq(Income.MIN_SIZE, CatSize.MIN, "MIN")
		t.eq(Income.MAX_SIZE, CatSize.MAX, "MAX")
		t.ok(near(Income.catIncome({ base = 10, petted = true }, none), 12), "sevme ×1.2")
	end)

	t.test("bonuslar: B tavanı 3.0; dekor, arkadaş, Index kendi tavanlarıyla; dostluk sadece o kediye", function()
		t.ok(near(Income.friendBonus(2), 0.2) and near(Income.friendBonus(7), 0.3), "arkadaş")
		t.ok(near(Income.indexBonus(155, 310), 0.25) and near(Income.indexBonus(999, 310), 0.5), "Index")
		t.ok(near(Income.rebirthBonus(3), 0.3), "rebirth")
		t.ok(near(Income.bonusSum({ decor = 2 }), 0.6), "dekor tavanı")
		t.ok(near(Income.bonusSum({ friends = 1 }), 0.3), "arkadaş tavanı")
		t.ok(near(Income.bonusSum({ index = 2, skill = 2, rebirth = 2 }), 3.0), "B tavanı")
		local shared = { skill = 0.5 }
		local friend = Income.catIncome({ base = 10, friendship = 10 }, shared)
		local stranger = Income.catIncome({ base = 10, friendship = 0 }, shared)
		t.ok(near(friend, 10 * 1.7) and near(stranger, 10 * 1.5), "dostluk +%2/seviye, sadece o kedi")
		t.ok(near(Income.catIncome({ base = 10, friendship = 99 }, {}), 12), "dostluk 10'da durur")
		t.ok(near(Income.bonusSum({ skill = 2.9 }, 10), 3.0), "dostluk da B tavanına tabi")
		t.ok(near(Income.passive({ { base = 10, friendship = 10 }, { base = 10 } }, shared), friend + stranger), "passive toplam")
	end)

	t.test("genel tavan taban × 10 000 (sevme dahil, en son)", function()
		local all = { index = 1, skill = 1, rebirth = 1, decor = 1, friends = 1 }
		local cat = { base = 7, fuseLevel = 5, mutation = "galaxy", size = 1.6, friendship = 10, petted = true }
		-- 150.06 × 10 × 1.6 × 4 × 1.2 ≈ 11 525 > 10 000
		t.eq(Income.catIncome(cat, all), 7 * 10000, "tavan")
		cat.petted = false
		t.ok(Income.catIncome(cat, all) < 7 * 10000, "sevmesiz tavan altında")
	end)

	t.test("bozuk girdiler 0 ya da güvenli varsayılan", function()
		t.eq(Income.catIncome({ base = 0 / 0 }, {}), 0, "NaN taban")
		t.eq(Income.catIncome({ base = -5 }, {}), 0, "negatif taban")
		t.eq(Income.catIncome({ base = math.huge }, {}), 0, "sonsuz taban")
		t.eq(Income.catIncome({ base = 10, size = 0 / 0 }, {}), 8, "NaN boy → en küçük")
		t.eq(Income.catIncome({ base = 10 }, { skill = 0 / 0, decor = -1 }), 10, "bozuk bonuslar 0")
		t.eq(Income.passive({}, {}), 0, "boş kafe")
	end)

	t.test("payout: 1 saatlik düzensiz adımlarda kayıp yok (±1)", function()
		local rate, carry, paid, elapsed = 13.37, 0, 0, 0
		local state = 12345
		while elapsed < 3600 do
			state = bit32.bxor(state, bit32.lshift(state, 13))
			state = bit32.bxor(state, bit32.rshift(state, 17))
			state = bit32.bxor(state, bit32.lshift(state, 5))
			local dt = math.min(0.01 + (state / 4294967296) * 0.05, 3600 - elapsed)
			elapsed += dt
			local amount
			amount, carry = Income.payout(rate, dt, carry)
			t.ok(amount >= 0 and math.floor(amount) == amount, "tam sayı")
			t.ok(carry >= 0 and carry < 1, "kesir [0,1)")
			paid += amount
		end
		t.ok(math.abs(paid - rate * 3600) <= 1, "toplam " .. paid)
		local amount, rest = Income.payout(0 / 0, 1, 0.5)
		t.ok(amount == 0 and rest == 0.5, "NaN gelir")
	end)

	t.test("B1 payout: 2^53 üstünde kesir taşınmaz, doğrudan ödenir", function()
		local amount, rest = Income.payout(1e18, 10, 0.7)
		t.eq(amount, 1e19, "büyük ödeme")
		t.eq(rest, 0, "kesir sıfırlanır")
		local small, carry = Income.payout(2.5, 1, 0.75)
		t.ok(small == 3 and math.abs(carry - 0.25) < 1e-9, "küçük ödemede taşıma sürer")
		local huge = Income.payout(1e200, 1e200)
		t.eq(huge, 1e300, "taşma Economy.MAX_MONEY'de kesilir")
	end)

	t.test("offline: %50, varsayılan 2 saat, yetenekle en fazla 4", function()
		t.eq(Income.offline(10, 3600), 18000, "1 saat")
		t.eq(Income.offline(10, 10 * 3600), 36000, "2 saat tavanı")
		t.eq(Income.offline(10, 10 * 3600, 4), 72000, "4 saat")
		t.eq(Income.offline(10, 10 * 3600, 9), 72000, "4 saatten fazla olmaz")
		t.eq(Income.offline(10, -5), 0, "negatif süre")
	end)
end
