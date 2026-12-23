local Onboarding = require("../src/shared/Onboarding")
local Boxes = require("../src/shared/Boxes")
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

local function high(): number
	return 0.999999 -- normal zar hep Common
end

-- Onboarding + Boxes ile bir kutu açar (kedi: zorunluysa o, değilse basamak adıyla sahte kimlik).
local function openWith(ob, box, forcedTier: string?)
	local options = Onboarding.boxOptions(ob)
	local r, s = Boxes.open("basic", {}, box, TIERS, high, nil, 0, if forcedTier then { exactTier = forcedTier } else options)
	local catId = options.forceCatId or ("cat_" .. r.tier .. "_" .. ob.boxes)
	return r, s, Onboarding.afterOpen(ob, r.tier, catId), options
end

return function(t)
	t.test("altın liste: garantiler ve kayda değer olaylar; basamak sırası", function()
		for i, id in { "first_uncommon", "second_same_cat", "third_same_cat", "fifth_rare", "epic_by_40", "legendary_by_10" } do
			t.eq(Onboarding.GUARANTEES[i].id, id, "garanti " .. i)
		end
		for i, id in { "new_species", "rarity_record", "first_fuse", "level_up", "quest_complete", "tip", "first_upgrade", "badge" } do
			t.eq(Onboarding.NOTABLE_EVENTS[i], id, "olay " .. i)
		end
		for i, tier in TIERS do
			t.eq(Onboarding.TIER_ORDER[i], tier.id, "basamak " .. i)
		end
	end)

	t.test("garantiler: 1 Uncommon, 2–3 aynı kedi, 5 ≥ Rare, 10 Legendary (40 ≥ Epic tüketilir); her biri bir kez", function()
		local ob, box = Onboarding.newState(), Boxes.newState()
		local tiers, cats = {}, {}
		for n = 1, 45 do
			local r, options
			r, box, ob, options = openWith(ob, box)
			tiers[n] = r.tier
			cats[n] = options.forceCatId or ob.firstCatId
		end
		t.eq(tiers[1], "Uncommon", "1. kutu")
		t.ok(tiers[2] == "Uncommon" and tiers[3] == "Uncommon", "2–3 aynı basamak")
		t.ok(cats[2] == ob.firstCatId and cats[3] == ob.firstCatId, "2–3 aynı kedi")
		t.eq(tiers[4], "Common", "4. kutu serbest")
		t.eq(tiers[5], "Rare", "5. kutu Rare")
		t.eq(tiers[10], "Legendary", "10. kutu Legendary (kullanıcı kararı)")
		t.eq(tiers[40], "Common", "Epic garantisi 10. kutudaki Legendary ile tüketildi")
		t.eq(Onboarding.nextGuarantee(ob), nil, "garanti kalmadı")
		t.eq(box.sinceEpic, 35, "Legendary pity sayacını sıfırladı (11–45)")
	end)

	t.test("doğal çıkış garantiyi tüketir; nextGuarantee gösterimi", function()
		local ob = Onboarding.newState()
		t.eq(Onboarding.nextGuarantee(ob).id, "first_uncommon", "ilk")
		ob = Onboarding.afterOpen(ob, "Uncommon", "tabby_orange")
		ob = Onboarding.afterOpen(ob, "Uncommon", "tabby_orange")
		ob = Onboarding.afterOpen(ob, "Uncommon", "tabby_orange")
		local nextG = Onboarding.nextGuarantee(ob)
		t.ok(nextG.id == "fifth_rare" and nextG.boxesLeft == 2, "2 kutu sonra Rare")
		ob = Onboarding.afterOpen(ob, "Epic", "toyger_orange") -- 4. kutuda doğal Epic
		t.ok(ob.consumed.fifth_rare and ob.consumed.epic_by_40, "ikisi de tüketildi")
		t.eq(Onboarding.boxOptions(ob).minTier, nil, "5. kutuda zorlama yok")
		t.eq(Onboarding.nextGuarantee(ob).id, "legendary_by_10", "kalan: erken Legendary")
	end)

	t.test("Boxes birleşmesi: minTier/exactTier ile gösterilen = gerçek (±%5)", function()
		for _, options in { { minTier = "Rare" }, { minTier = "Epic" } } do
			local p = Boxes.chances("basic", {}, Boxes.newState(), TIERS, nil, options)
			local sum = 0
			for id, v in p do
				sum += v
				if Onboarding.TIER_ORDER[1] == id or id == "Uncommon" then
					t.eq(v, 0, "alt basamak 0: " .. id)
				end
			end
			t.ok(math.abs(sum - 1) < 1e-12, "toplam 1")
			local rng, counts, n = random(31), {}, 100000
			for _ = 1, n do
				local r = Boxes.open("basic", {}, Boxes.newState(), TIERS, rng, nil, 0, options)
				counts[r.tier] = (counts[r.tier] or 0) + 1
			end
			for _, id in { "Rare", "Epic", "Legendary" } do
				if p[id] * n > 300 then
					local actual = (counts[id] or 0) / n
					t.ok(math.abs(actual - p[id]) / p[id] < 0.05, ("%s %s gerçek %.4f gösterilen %.4f"):format(options.minTier, id, actual, p[id]))
				end
			end
		end
		local exact = Boxes.chances("basic", {}, Boxes.newState(), TIERS, nil, { exactTier = "Uncommon" })
		t.ok(exact.Uncommon == 1 and exact.Common == 0 and exact.Unique == 0, "exactTier")
	end)

	t.test("Yeni Kedi Sever: ×2 → ×1 (30 dk); yalnızca Rare–Legendary; ×25 tavanı", function()
		t.eq(Onboarding.beginnerLuck(0), 2, "başta ×2")
		t.eq(Onboarding.beginnerLuck(900), 1.5, "15 dk")
		t.eq(Onboarding.beginnerLuck(1800), 1, "30 dk")
		t.eq(Onboarding.beginnerLuck(99999), 1, "sonra ×1")
		t.eq(Onboarding.beginnerRemaining(600), 1200, "kalan süre")
		local plain = Boxes.chances("basic", {}, Boxes.newState(), TIERS)
		local boosted = Boxes.chances("basic", { beginner = 2 }, Boxes.newState(), TIERS)
		for _, id in { "Mythic", "Secret", "Divine", "Celestial", "Unique" } do
			t.ok(math.abs(boosted[id] - plain[id]) <= plain[id] * 1e-9, "Mythic+ etkilenmez: " .. id)
		end
		t.ok(boosted.Legendary > plain.Legendary * 1.9 and boosted.Rare > plain.Rare * 1.8, "Rare–Legendary ~×2")
		local r = Boxes.open("basic", { skill = 1, food = 2, event = 2, rebirth = 0.5, beginner = 2 }, Boxes.newState(), TIERS, high)
		t.eq(r.luck, 25, "×25 tavanı içinde")
	end)

	t.test("kayda değer olaylar ve seviye eğrisi", function()
		t.ok(Onboarding.isNotable("tip", 3) and not Onboarding.isNotable("tip", 4), "ilk 3 bahşiş")
		t.ok(Onboarding.isNotable("first_fuse", 1) and not Onboarding.isNotable("first_fuse", 2), "ilk Fuse")
		t.ok(Onboarding.isNotable("new_species", 57), "yeni tür her zaman")
		t.ok(not Onboarding.isNotable("bilinmeyen", 1), "bilinmeyen olay")
		t.eq(Onboarding.levelFor(0), 0, "0 XP")
		t.eq(Onboarding.levelFor(9.99), 0, "eşik altı")
		t.eq(Onboarding.levelFor(10), 1, "seviye 1 = 10 XP")
		t.eq(Onboarding.levelFor(28), 1, "10 × 2^1.5 ≈ 28.28 altı")
		t.eq(Onboarding.levelFor(28.3), 2, "seviye 2")
		t.eq(Onboarding.levelFor(Onboarding.xpForLevel(10)), 10, "seviye 10 tam eşik")
	end)
end
