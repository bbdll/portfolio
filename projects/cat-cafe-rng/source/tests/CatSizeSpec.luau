local CatSize = require("../src/shared/CatSize")

local function makeRandom(seed)
	local state = seed
	return function()
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

return function(t)
	t.test("bant olasılıkları toplamı 1, Normal ~%71.6 (sıralı model)", function()
		local p = CatSize.chances()
		local sum = 0
		for _, v in p do
			sum += v
		end
		t.ok(math.abs(sum - 1) < 1e-12, "toplam")
		t.ok(p.Normal > 0.71 and p.Normal < 0.72, "Normal: " .. p.Normal)
		t.ok(math.abs(p.Giant - 1 / 500) < 1e-12, "Giant 1/500")
	end)

	t.test("boy her zaman 0.80–1.60 aralığında ve 2 ondalıklı; tavan aşılamaz", function()
		local random = makeRandom(99)
		for _ = 1, 20000 do
			local size = CatSize.roll(random)
			t.ok(size >= 0.8 and size <= 1.6, "aralık: " .. size)
			t.ok(math.abs(size * 100 - math.floor(size * 100 + 0.5)) < 1e-6, "2 ondalık: " .. size)
		end
		t.eq(CatSize.clamp(5), 1.6, "tavan")
		t.eq(CatSize.clamp(0.1), 0.8, "taban")
		t.eq(CatSize.clamp(0 / 0), 1, "NaN")
	end)

	t.test("çekilişte bant dağılımı gösterilen oranla uyumlu (200k örnek)", function()
		local random = makeRandom(7)
		local counts = {}
		local n = 200000
		for _ = 1, n do
			local band = CatSize.band(CatSize.roll(random))
			counts[band] = (counts[band] or 0) + 1
		end
		local p = CatSize.chances()
		for _, id in { "Normal", "Tiny", "Big", "Huge" } do
			local actual = (counts[id] or 0) / n
			t.ok(math.abs(actual - p[id]) / p[id] < 0.05, ("%s gerçek %.4f, gösterilen %.4f"):format(id, actual, p[id]))
		end
	end)

	t.test("bant etiketleri", function()
		t.eq(CatSize.band(0.85), "Tiny")
		t.eq(CatSize.band(0.89), "Tiny")
		t.eq(CatSize.band(0.9), "Normal")
		t.eq(CatSize.band(1.0), "Normal")
		t.eq(CatSize.band(1.11), "Big")
		t.eq(CatSize.band(1.2), "Big")
		t.eq(CatSize.band(1.4), "Huge")
		t.eq(CatSize.band(1.55), "Giant")
	end)

	t.test("gelir çarpanı doğrusal ve tavanlı; birleştirmede en büyük boy", function()
		t.eq(CatSize.incomeMultiplier(1.25), 1.25)
		t.eq(CatSize.incomeMultiplier(9), 1.6)
		t.eq(CatSize.merged({ 0.9, 1.34, 1.1 }), 1.34)
	end)
end
