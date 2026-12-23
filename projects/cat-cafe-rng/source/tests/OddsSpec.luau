local Odds = require("../src/shared/Odds")

local ENTRIES = {
	{ id = "A", weight = 600 },
	{ id = "B", weight = 300 },
	{ id = "C", weight = 0 },
	{ id = "D", weight = 100 },
}

return function(t)
	t.test("yüzdeler", function()
		local p = Odds.percentages(ENTRIES)
		t.eq(p.A, 60)
		t.eq(p.B, 30)
		t.eq(p.C, 0)
		t.eq(p.D, 10)
	end)

	t.test("sınır zarları", function()
		t.eq(Odds.pick(ENTRIES, 0).id, "A", "0")
		t.eq(Odds.pick(ENTRIES, 0.5999).id, "A", "0.5999")
		t.eq(Odds.pick(ENTRIES, 0.6).id, "B", "0.6")
		t.eq(Odds.pick(ENTRIES, 0.8999).id, "B", "0.8999")
		t.eq(Odds.pick(ENTRIES, 0.9).id, "D", "0.9 (C ağırlığı 0, atlanır)")
		t.eq(Odds.pick(ENTRIES, 0.999999).id, "D", "~1")
	end)

	t.test("bozuk zar güvenle sıkıştırılır", function()
		t.eq(Odds.pick(ENTRIES, -1).id, "A", "negatif")
		t.eq(Odds.pick(ENTRIES, 1).id, "D", "1")
		t.eq(Odds.pick(ENTRIES, 5).id, "D", "1'den büyük")
		t.eq(Odds.pick(ENTRIES, 0 / 0).id, "A", "NaN")
	end)

	t.test("eşit aralıklı zarlarla dağılım ağırlıklara birebir uyar", function()
		local counts = { A = 0, B = 0, C = 0, D = 0 }
		local n = 1000
		for i = 0, n - 1 do
			local entry = Odds.pick(ENTRIES, (i + 0.5) / n)
			counts[entry.id] += 1
		end
		t.eq(counts.A, 600)
		t.eq(counts.B, 300)
		t.eq(counts.C, 0, "ağırlığı 0 olan asla çıkmaz")
		t.eq(counts.D, 100)
	end)

	t.test("pickUniform", function()
		local list = { "x", "y", "z" }
		t.eq(Odds.pickUniform(list, 0), "x")
		t.eq(Odds.pickUniform(list, 0.34), "y")
		t.eq(Odds.pickUniform(list, 0.99), "z")
		t.eq(Odds.pickUniform(list, 1), "z", "1 sınırı")
		t.ok(not pcall(Odds.pickUniform, {}, 0.5), "boş liste hata verir")
	end)

	t.test("geçersiz ağırlıklar reddedilir", function()
		t.ok(not pcall(Odds.percentages, { { id = "A", weight = -1 } }), "negatif")
		t.ok(not pcall(Odds.pick, { { id = "A", weight = 0 } }, 0.5), "toplam 0")
	end)

	t.test("yüzde biçimi", function()
		t.eq(Odds.formatPercent(62), "62%")
		t.eq(Odds.formatPercent(62.5), "62.5%")
		t.eq(Odds.formatPercent(2.8), "2.8%")
		t.eq(Odds.formatPercent(0.2), "0.2%")
		t.eq(Odds.formatPercent(0.05), "0.05%")
		t.eq(Odds.formatPercent(33.3333), "33.3%")
	end)
end
