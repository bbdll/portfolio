local Odds = require("../src/shared/Odds")
local CatCatalog = require("../src/shared/CatCatalog")

local LUCK_FROM = 3 -- Rare ve üstü

-- Deterministik sözde rastgele (xorshift), Lune ve Studio'da aynı sonuç
local function makeRandom(seed)
	local state = seed
	return function()
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296 -- bit32 işaretsiz 32 bit: [0, 1) aralığında eşit dağılım
	end
end

return function(t)
	t.test("olasılıklar toplamı 1", function()
		for _, luck in { 1, 2, 10 } do
			local sum = 0
			for _, p in Odds.tierChances(CatCatalog.TIERS, luck, LUCK_FROM) do
				sum += p
			end
			t.ok(math.abs(sum - 1) < 1e-12, "luck " .. luck)
		end
	end)

	t.test("luck x1: sıralı modelde analitik değerler", function()
		local p = Odds.tierChances(CatCatalog.TIERS, 1, LUCK_FROM)
		t.ok(math.abs(p.Unique - 1 / 5e9) < 1e-20, "Unique = 1/5e9 (en nadir ilk denenir)")
		t.ok(math.abs(p.Uncommon - 0.25 * (1 - 1 / 20) * (1 - 1 / 100) * (1 - 1 / 1250) * (1 - 1e-4) * (1 - 1e-5) * (1 - 1e-6) * (1 - 1e-7) * (1 - 1 / 5e9)) < 1e-12, "Uncommon")
		t.ok(p.Common > 0.7 and p.Common < 0.72, "Common ~%71: " .. p.Common)
	end)

	t.test("luck sadece Rare ve üstünü etkiler, x10 tavanında Rare 1/2", function()
		local p1 = Odds.tierChances(CatCatalog.TIERS, 1, LUCK_FROM)
		local p10 = Odds.tierChances(CatCatalog.TIERS, 10, LUCK_FROM)
		t.ok(p10.Legendary > p1.Legendary * 9, "Legendary ~10 kat")
		-- Uncommon'ın kendi N'si değişmez (4); oranı sadece üstteki basamaklar yüzünden düşer
		t.ok(p10.Uncommon < p1.Uncommon, "Uncommon üstteki basamaklardan pay kaybeder")
		t.ok(p10.Rare < 0.5 and p10.Rare > 0.4, "Rare yaklaşık 1/2 (üstteki basamakların payı düşülünce): " .. p10.Rare)
	end)

	t.test("çekiliş gerçek oranları gösterilenle ±%3 göreli içinde (1M örnek, luck x1/x2/x10)", function()
		for _, luck in { 1, 2, 10 } do
			local expected = Odds.tierChances(CatCatalog.TIERS, luck, LUCK_FROM)
			local counts = {}
			local random = makeRandom(12345 + luck)
			local n = 1000000
			for _ = 1, n do
				local tier = Odds.rollTier(CatCatalog.TIERS, luck, LUCK_FROM, random)
				counts[tier.id] = (counts[tier.id] or 0) + 1
			end
			for _, id in { "Common", "Uncommon", "Rare", "Epic" } do
				local actual = (counts[id] or 0) / n
				local relative = math.abs(actual - expected[id]) / expected[id]
				t.ok(relative < 0.03, ("luck %d %s: gerçek %.5f, gösterilen %.5f"):format(luck, id, actual, expected[id]))
			end
		end
	end)

	t.test("atlanan basamak (sahiplenilmiş tek kedi) hiç çıkmaz, olasılığı 0", function()
		local p = Odds.tierChances(CatCatalog.TIERS, 10, LUCK_FROM, { Unique = true })
		t.eq(p.Unique, 0)
		local always = function()
			return 0
		end
		t.eq(Odds.rollTier(CatCatalog.TIERS, 1, LUCK_FROM, always, { Unique = true }).id, "Celestial", "zar 0: bir sonraki en nadir")
		t.eq(Odds.rollTier(CatCatalog.TIERS, 1, LUCK_FROM, always).id, "Unique")
	end)

	t.test("1 in N metni", function()
		t.eq(Odds.oneInText(0.25), "1 in 4.0")
		t.eq(Odds.oneInText(0.001), "1 in 1,000")
		t.eq(Odds.oneInText(1e-9), "1 in 1,000,000,000")
		t.eq(Odds.oneInText(0), nil)
	end)
end
