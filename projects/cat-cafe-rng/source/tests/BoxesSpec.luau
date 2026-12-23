local Boxes = require("../src/shared/Boxes")
local Income = require("../src/shared/Income")
local CatCatalog = require("../src/shared/CatCatalog")

local TIERS = CatCatalog.TIERS

local function random(seed: number): () -> number
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

local function sequence(values: { number }): () -> number
	local i = 0
	return function(): number
		i += 1
		return values[math.min(i, #values)]
	end
end

local function state(extra: { [string]: any }?)
	local s = Boxes.newState()
	for k, v in extra or {} do
		(s :: any)[k] = v
	end
	return s
end

return function(t)
	t.test("altın liste: kutu kimlikleri; mutasyonlar Income ile aynı", function()
		for i, id in { "basic", "cozy", "fancy", "royal", "cosmic", "wish" } do
			t.eq(Boxes.BOXES[i].id, id, "kutu " .. i)
		end
		local known = {}
		for _, m in Income.MUTATIONS do
			known[m.id] = true
		end
		for _, m in Boxes.MUTATION_ODDS do
			t.ok(known[m.id], "mutasyon " .. m.id)
		end
		t.eq(Boxes.price("wish"), nil, "Wish satılmaz")
		local last = 0
		for _, id in { "basic", "cozy", "fancy", "royal", "cosmic" } do
			local price = Boxes.price(id) :: number
			t.ok(price > last, "fiyat artar: " .. id)
			last = price
		end
	end)

	t.test("luck: kategori tavanları, her 10. Lucky, ×25; Wish ×2 ve ×50", function()
		t.eq(Boxes.effectiveLuck("basic", {}, state()), 1, "sade")
		t.eq(Boxes.effectiveLuck("basic", { skill = 9, food = 9, event = 9, rebirth = 9 }, state()), 25, "×25 tavanı (2×3×3×1.5 = 27)")
		t.eq(Boxes.effectiveLuck("fancy", { skill = 0.5 }, state()), 3.75, "kutu × kategori")
		t.eq(Boxes.effectiveLuck("basic", {}, state({ opened = 9 })), 2, "10. kutu Lucky")
		t.eq(Boxes.effectiveLuck("basic", {}, state({ opened = 10 })), 1, "11. değil")
		t.eq(Boxes.effectiveLuck("wish", {}, state({ lastBox = "royal" })), 8, "Wish: son kutu × 2")
		t.eq(Boxes.effectiveLuck("wish", { skill = 1, food = 2, event = 2, rebirth = 0.5 }, state({ lastBox = "cosmic" })), 50, "Wish tavanı ×50")
		t.eq(Boxes.effectiveLuck("basic", { skill = 0 / 0, food = -3 }, state()), 1, "bozuk girdiler 0")
	end)

	t.test("chances toplamı 1; 200 bin açılışta gerçek oran gösterilenle ±%5 (soft pity dahil)", function()
		for _, s in { state(), state({ sinceEpic = 129 }), state({ sinceEpic = 5, sinceLegendary = 1300 }) } do
			local p = Boxes.chances("cozy", {}, s, TIERS)
			local sum = 0
			for _, v in p do
				sum += v
			end
			t.ok(math.abs(sum - 1) < 1e-12, "toplam")
			local rng = random(777)
			local counts, n = {}, 200000
			for _ = 1, n do
				local r = Boxes.open("cozy", {}, s, TIERS, rng)
				counts[r.tier] = (counts[r.tier] or 0) + 1
			end
			for _, id in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
				if p[id] * n > 200 then
					local actual = (counts[id] or 0) / n
					t.ok(math.abs(actual - p[id]) / p[id] < 0.05, ("%s gerçek %.4f gösterilen %.4f"):format(id, actual, p[id]))
				end
			end
		end
	end)

	t.test("pity: 150. kutuda Epic+, 1500. kutuda Legendary+ garanti; soft doğrusal; sayaçlar", function()
		local high = sequence({ 0.999999 }) -- normal zar hep Common
		local r = Boxes.open("basic", {}, state({ sinceEpic = 149 }), TIERS, high)
		t.eq(r.tier, "Epic", "Epic hard")
		r = Boxes.open("basic", {}, state({ sinceEpic = 10, sinceLegendary = 1499 }), TIERS, high)
		t.eq(r.tier, "Legendary", "Legendary hard")
		local base = Boxes.chances("basic", {}, state(), TIERS)
		local epicPlus = function(p)
			local sum = 0
			for _, id in { "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Unique" } do
				sum += p[id]
			end
			return sum
		end
		local p0 = epicPlus(base)
		local p = epicPlus(Boxes.chances("basic", {}, state({ sinceEpic = 129 }), TIERS))
		t.ok(math.abs(p - (p0 + (1 - p0) * 20 / 40)) < 1e-9, "soft: n=130'da yarı yol")
		t.ok(math.abs(epicPlus(Boxes.chances("basic", {}, state({ sinceEpic = 109 }), TIERS)) - p0) < 1e-12, "soft öncesi değişmez")
		local _, s = Boxes.open("basic", {}, state({ sinceEpic = 149, sinceLegendary = 700 }), TIERS, high)
		t.ok(s.sinceEpic == 0 and s.sinceLegendary == 701, "Epic: Epic sayacı sıfır")
		_, s = Boxes.open("basic", {}, state({ sinceEpic = 40, sinceLegendary = 1499 }), TIERS, high)
		t.ok(s.sinceEpic == 0 and s.sinceLegendary == 0, "Legendary: ikisi de sıfır")
		_, s = Boxes.open("basic", {}, state({ sinceEpic = 3, sinceLegendary = 3 }), TIERS, high)
		t.ok(s.sinceEpic == 4 and s.sinceLegendary == 4, "Common: ikisi de artar")
	end)

	t.test("Star Treat: puan sadece satın alınan kutulardan; Wish eşik + 5 dk bekleme", function()
		local s = state()
		local rng = random(5)
		for _, id in { "basic", "cozy", "fancy", "royal", "cosmic" } do
			_, s = Boxes.open(id, {}, s, TIERS, rng)
		end
		t.eq(s.starTreats, 1 + 2 + 4 + 8 + 16, "puanlar")
		t.eq(s.opened, 5, "sayaç")
		s.starTreats = Boxes.WISH_THRESHOLD
		t.ok(not pcall(Boxes.open, "wish", {}, s, TIERS, rng), "zamansız Wish açılmaz")
		t.ok(Boxes.canOpenWish(s, 1000), "eşikte açılır")
		local _, after = Boxes.open("wish", {}, s, TIERS, rng, nil, 1000)
		t.ok(after.starTreats == 0 and after.opened == 5 and after.lastWishAt == 1000, "Wish puan harcar, sayaç ilerlemez, puan vermez")
		-- Puan kasası 10 000 (en fazla 2 bekleyen Wish), fazlası yanar
		local full = state({ starTreats = Boxes.MAX_STAR_TREATS - 3 })
		_, full = Boxes.open("cosmic", {}, full, TIERS, rng)
		t.eq(full.starTreats, Boxes.MAX_STAR_TREATS, "kasa tavanı")
		_, full = Boxes.open("cosmic", {}, full, TIERS, rng)
		t.eq(full.starTreats, 10000, "fazlası yanar")
		t.eq(Boxes.MAX_STAR_TREATS, 2 * Boxes.WISH_THRESHOLD, "en fazla 2 bekleyen Wish")
		after.starTreats = 2 * Boxes.WISH_THRESHOLD
		t.ok(not Boxes.canOpenWish(after, 1000 + Boxes.WISH_COOLDOWN - 1), "bekleme süresi")
		t.ok(Boxes.canOpenWish(after, 1000 + Boxes.WISH_COOLDOWN), "bekleme sonrası")
	end)

	t.test("mutasyon oranları (kaynak ×1 ve ×3, tavan ×3) ±%5", function()
		for _, source in { 1, 3, 10 } do
			local m = math.min(source, 3)
			local rng, counts, n = random(99), {}, 400000
			for _ = 1, n do
				local id = Boxes.rollMutation(rng, source)
				counts[id] = (counts[id] or 0) + 1
			end
			local remaining, expected = 1, {}
			for _, mut in Boxes.MUTATION_ODDS do
				expected[mut.id] = remaining * m / mut.oneIn
				remaining *= 1 - m / mut.oneIn
			end
			for _, id in { "golden", "rainbow" } do
				local actual = (counts[id] or 0) / n
				t.ok(math.abs(actual - expected[id]) / expected[id] < 0.05, ("×%d %s %.5f / %.5f"):format(source, id, actual, expected[id]))
			end
		end
	end)

	t.test("Unique: luck'tan bağımsız ilk zar; needsClaim; talep başarısızsa Unique'siz", function()
		local u = 1 / 5e9
		t.eq(CatCatalog.tier("Unique").oneIn, 5e9, "H1: 1/5G")
		for _, input in { {}, { skill = 1, food = 2, event = 2, rebirth = 0.5 } } do
			for _, box in { "basic", "cosmic" } do
				local r = Boxes.open(box, input, state(), TIERS, sequence({ u * 0.99, 0.5 }))
				t.ok(r.tier == "Unique" and r.needsClaim, "zar < 1/5G → Unique (" .. box .. ")")
				r = Boxes.open(box, input, state(), TIERS, sequence({ u * 1.01, 0.999999 }))
				t.ok(r.tier ~= "Unique", "zar ≥ 1/5G → Unique değil (" .. box .. ")")
				local p = Boxes.chances(box, input, state(), TIERS)
				t.ok(math.abs(p.Unique - u) < 1e-24, "gösterilen Unique luck'tan bağımsız")
			end
		end
		local r = Boxes.rerollWithoutUnique("basic", {}, state(), TIERS, sequence({ 0 }))
		t.ok(r.tier ~= "Unique" and not r.needsClaim, "yeniden çekilişte Unique yok")
	end)

	t.test("open yan etkisiz ve deterministik; hız ve yer", function()
		local s = state({ sinceEpic = 7 })
		local a, sa = Boxes.open("fancy", {}, s, TIERS, random(42))
		local b, sb = Boxes.open("fancy", {}, s, TIERS, random(42))
		t.ok(a.tier == b.tier and a.mutation == b.mutation and sa.sinceEpic == sb.sinceEpic, "aynı zar aynı sonuç")
		t.eq(s.sinceEpic, 7, "girdi değişmedi")
		t.eq(s.opened, 0, "girdi değişmedi")
		t.eq(Boxes.lureTime(0), 4, "en yavaş")
		t.ok(math.abs(Boxes.lureTime(1) - 3.6) < 1e-9 and math.abs(Boxes.lureTime(2) - 3.3) < 1e-9, "ilk 2 yükseltme 3.6 / 3.3")
		t.ok(math.abs(Boxes.lureTime(6) - 2.0) < 1e-9, "en üst yükseltme 2.0 (S1.7c)")
		t.ok(math.abs(Boxes.lureTime(3, 3) - (4 - 1.0 - 0.5)) < 1e-9, "quick_lure en üst seviyeden önce yardım eder")
		t.eq(Boxes.lureTime(99, 3), 2.0, "yükseltme + hız dalı en fazla 2.0")
		t.eq(Boxes.lureTime(6, 3, true), 1.5, "zoomies: en üst yükseltme + 3 quick_lure")
		t.eq(Boxes.lureTime(5, 3, true), 2.0, "zoomies yalnızca en üst yükseltmede")
		t.eq(Boxes.lureTime(6, 2, true), 2.0, "zoomies yalnızca 3 quick_lure ile")
		t.eq(Boxes.spots(9), 3, "en fazla 3 yer")
		t.ok(math.abs(Boxes.spots(9) / Boxes.lureTime(99, 3, true) - 2) < 1e-9, "tavan 2 kutu/sn")
	end)
end
