local Economy = require("../src/shared/Economy")

return function(t)
	t.test("geçerli miktarlar", function()
		t.ok(Economy.isValidAmount(1), "1")
		t.ok(Economy.isValidAmount(Economy.MAX_MONEY), "MAX")
	end)

	t.test("geçersiz miktarlar reddedilir", function()
		for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, -math.huge, Economy.MAX_MONEY * 2, "10", nil, {} } do
			t.ok(not Economy.isValidAmount(bad), "reddedilmeli: " .. tostring(bad))
		end
	end)

	t.test("ekleme", function()
		t.eq(Economy.add(100, 250), 350)
		t.eq(Economy.add(100, -5), nil, "negatif")
		t.eq(Economy.add(100, 0 / 0), nil, "NaN")
		t.eq(Economy.add(Economy.MAX_MONEY, 1e299), Economy.MAX_MONEY, "üst sınırda kesilir")
	end)

	t.test("bozuk bakiye yayılmaz", function()
		t.eq(Economy.add(0 / 0, 5), nil, "add(NaN)")
		t.eq(Economy.spend(0 / 0, 5), nil, "spend(NaN)")
		t.eq(Economy.add(-10, 5), nil, "add(negatif)")
		t.eq(Economy.spend(-10, 5), nil, "spend(negatif)")
		t.eq(Economy.add(10.5, 5), nil, "add(kesirli)")
		t.eq(Economy.add(math.huge, 5), nil, "add(inf)")
		t.eq(Economy.add(0, 5), 5, "sıfır bakiye geçerli")
		t.ok(Economy.isValidBalance(0), "0 geçerli bakiye")
		t.ok(not Economy.isValidBalance(Economy.MAX_MONEY * 2), "MAX üstü")
	end)

	t.test("harcama", function()
		t.eq(Economy.spend(100, 40), 60)
		t.eq(Economy.spend(100, 100), 0, "tam bakiye")
		t.eq(Economy.spend(100, 101), nil, "yetmeyen")
		t.eq(Economy.spend(100, -40), nil, "negatif maliyetle para basılamaz")
		t.eq(Economy.spend(100, 0.5), nil, "kesirli")
	end)

	t.test("biçimlendirme", function()
		t.eq(Economy.format(0), "0")
		t.eq(Economy.format(999), "999")
		t.eq(Economy.format(1000), "1K")
		t.eq(Economy.format(1234), "1.2K")
		t.eq(Economy.format(999999), "999.9K", "aşağı yuvarlar")
		t.eq(Economy.format(5000000), "5M")
		t.eq(Economy.format(2500000000), "2.5B")
		t.eq(Economy.format(-1500), "-1.5K")
		t.eq(Economy.format(0 / 0), "0")
		t.eq(Economy.format(math.huge), "∞")
	end)

	-- B1 büyük sayı politikası (denetim S2.1)
	t.test("B1: 2^53 üstü double kabul, altı tam sayı", function()
		t.ok(Economy.MAX_MONEY == 1e300, "tavan 1e300")
		t.ok(Economy.isValidAmount(2 ^ 53), "2^53")
		t.ok(Economy.isValidAmount(1.5e19), "1.5e19")
		t.ok(Economy.isValidAmount(1.234567e100), "kesirli görünümlü büyük sayı")
		t.ok(not Economy.isValidAmount(2 ^ 50 + 0.5), "2^53 altı kesirli")
		t.ok(Economy.isValidBalance(1e300), "tavan bakiye")
	end)

	t.test("B1: add ve spend 1e20 ve 1e100'de", function()
		for _, big in { 1e20, 1e100 } do
			t.eq(Economy.add(big, big), 2 * big, "add " .. big)
			t.eq(Economy.add(0, big), big, "add 0 " .. big)
			local left = Economy.spend(3 * big, big) :: number
			t.ok(math.abs(left - 2 * big) <= big * 1e-12, "spend " .. big) -- double: göreli hassasiyet
			t.eq(Economy.spend(big, big), 0, "tam harcama " .. big)
			t.eq(Economy.spend(big, 2 * big), nil, "yetmeyen " .. big)
			t.ok(Economy.add(big, 1) ~= nil, "küçük ekleme reddedilmez " .. big)
		end
	end)

	t.test("B1: R10 ve R20 bedelleri temsil edilir ve ödenir", function()
		-- Progression.rebirthCost(n) = 5.5e8 × 15^n (n = mevcut rebirth sayısı); require yok, formül burada.
		for _, n in { 9, 19 } do
			local cost = 5.5e8 * 15 ^ n
			t.ok(Economy.isValidAmount(cost), "bedel geçerli R" .. (n + 1))
			local balance = Economy.add(0, cost * 1.5) :: number
			t.ok(balance ~= nil and balance > cost, "bakiye birikir")
			local left = Economy.spend(balance, cost)
			t.ok(left ~= nil and math.abs((left :: number) - cost * 0.5) <= cost * 1e-12, "ödenir R" .. (n + 1))
		end
	end)

	t.test("B1: biçimlendirme son ekleri ve bilimsel gösterim", function()
		t.eq(#Economy.SUFFIXES, 22, "K … Vg")
		t.eq(Economy.format(1e15), "1Qa")
		t.eq(Economy.format(1.5e19), "15Qi")
		t.eq(Economy.format(2.5e21), "2.5Sx")
		t.eq(Economy.format(1e24), "1Sp")
		t.eq(Economy.format(1e33), "1Dc")
		t.eq(Economy.format(1e48), "1Qid")
		t.eq(Economy.format(1e63), "1Vg")
		t.eq(Economy.format(999.9e63), "999.9Vg")
		t.eq(Economy.format(1e66), "1e66")
		t.eq(Economy.format(1.234e66), "1.23e66")
		t.eq(Economy.format(9.999e99), "9.99e99")
		t.eq(Economy.format(1e300), "1e300")
		t.eq(Economy.format(-2.5e70), "-2.5e70")
	end)
end
