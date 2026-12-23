local Progression = require("../src/shared/Progression")
local Onboarding = require("../src/shared/Onboarding")
local Boxes = require("../src/shared/Boxes")
local Income = require("../src/shared/Income")
local CatSize = require("../src/shared/CatSize")

local ALL_SKILLS = {
	"lucky_paws_1", "lucky_paws_2", "lucky_paws_3", "mutation_nose_1", "mutation_nose_2", "lucky_tenth", "four_leaf_whisker",
	"purr_profits_1", "purr_profits_2", "purr_profits_3", "cozy_nap_1", "cozy_nap_2", "index_scholar", "golden_bowl",
	"quick_lure_1", "quick_lure_2", "quick_lure_3", "extra_box_spot", "speedy_paws", "auto_tuner", "zoomies",
	"growth_treats_1", "growth_treats_2", "cozy_storage_1", "cozy_storage_2", "fuse_master", "cozy_corner", "chonky_love",
}

local function allNodes()
	local nodes = {}
	for _, id in ALL_SKILLS do
		nodes[id] = true
	end
	return nodes
end

return function(t)
	t.test("altın listeler: 28 düğüm, yükseltmeler, rebirth açılımları", function()
		for i, id in ALL_SKILLS do
			t.eq(Progression.SKILLS[i].id, id, "düğüm " .. i)
		end
		t.eq(#Progression.SKILLS, 28, "28 düğüm")
		for i, id in { "lure_speed", "cat_slots", "box_spots", "storage" } do
			t.eq(Progression.UPGRADES[i].id, id, "yükseltme " .. i)
		end
		for i, id in { "cosmic_box", "auto_box", "cart_special_stock", "cafe_theme" } do
			t.eq(Progression.REBIRTH_UNLOCKS[i].id, id, "açılım " .. i)
		end
		t.eq(Progression.spent(allNodes()), 40, "ağacın tamamı 40 puan")
	end)

	t.test("seviye eğrisi sıçramasız: ardışık adım oranı ≤ 1.6; levelFor tutarlı; 40'tan sonra Star Treat", function()
		local last = 0
		for n = 1, 80 do
			local xp = Progression.xpForLevel(n)
			t.ok(xp > last, "artan " .. n)
			t.eq(Progression.levelFor(xp), n, "levelFor eşik " .. n)
			t.eq(Progression.levelFor(xp - 1e-6), n - 1, "levelFor eşik altı " .. n)
			if n >= 2 then
				local ratio = (xp - last) / (last - Progression.xpForLevel(n - 2))
				t.ok(ratio <= Progression.MAX_STEP_RATIO + 1e-9 and ratio >= 1 - 1e-9, ("adım oranı %d: %.3f"):format(n, ratio))
			end
			last = xp
		end
		t.eq(Progression.skillPoints(55), 40, "puan 40'ta durur")
		t.eq(Progression.levelUpStarTreats(38, 42), 500, "41 ve 42: 2 × 250")
		t.eq(Progression.levelFor(0 / 0), 0, "NaN")
	end)

	t.test("ağaç: sıra kuralı, kapstone şartı, puan yetersizliği, sıfırlama bedeli", function()
		local nodes = {}
		t.ok(not Progression.canLearn(nodes, "lucky_paws_2", 30, 30), "önce 1")
		t.ok(not Progression.canLearn(nodes, "lucky_paws_1", 14, 14), "seviye kapısı L15")
		nodes = Progression.learn(nodes, "lucky_paws_1", 15, 15) :: any
		t.ok(nodes.lucky_paws_1, "öğrenildi")
		t.eq(Progression.learn(nodes, "lucky_paws_2", 1, 30), nil, "puan yetmez")
		t.eq(Progression.learn(nodes, "lucky_paws_2", 30, 19), nil, "L20 kapısı")
		for _, id in { "lucky_paws_2", "lucky_paws_3", "mutation_nose_1", "mutation_nose_2" } do
			nodes = Progression.learn(nodes, id, 99, 99) :: any
		end
		t.ok(not Progression.canLearn(nodes, "four_leaf_whisker", 99), "kapstone için dalın 6 düğümü")
		t.ok(not Progression.canLearn(nodes, "lucky_tenth", 99, 29), "lucky_tenth L30")
		nodes = Progression.learn(nodes, "lucky_tenth", 99, 30) :: any
		for id, level in { lucky_paws_1 = 15, lucky_paws_2 = 20, lucky_paws_3 = 25, mutation_nose_1 = 18, mutation_nose_2 = 28, lucky_tenth = 30 } do
			local found
			for _, skill in Progression.SKILLS do
				if skill.id == id then
					found = skill
				end
			end
			t.eq(found.minLevel, level, "kapı " .. id)
		end
		t.ok(Progression.canLearn(nodes, "four_leaf_whisker", 10), "kapstone 4 puan")
		t.ok(not Progression.canLearn(nodes, "four_leaf_whisker", 9), "kapstone puan yetmez")
		t.eq(Progression.respecCost(1000, 0), 0, "ilk sıfırlama ücretsiz")
		t.eq(Progression.respecCost(1000, 1), 600000, "10 dk gelir")
	end)

	t.test("etkiler toplamı: luck/gelir skill +1.0, cezbetme ≤ 2.0 (zoomies 1.5), kutu yeri ≤ 3, yuva ≤ 24", function()
		local e = Progression.skillEffects(allNodes())
		t.ok(math.abs(e.luckSkill - 1.0) < 1e-9 and math.abs(e.incomeSkill - 1.0) < 1e-9, "skill toplamları")
		t.eq(e.luckyEvery, 8, "Lucky her 8.")
		t.eq(e.offlineHours, 4, "offline 4 sa")
		t.ok(math.abs(e.indexCap - 0.75) < 1e-9, "Index tavanı")
		t.eq(e.mutationSource, 2, "mutasyon kaynağı ×2 (Boxes tavanı 3)")
		t.eq(Boxes.lureTime(6, e.lureNodes, false), 2.0, "zoomies'siz en fazla 2.0")
		t.eq(Boxes.lureTime(6, e.lureNodes, e.zoomies), 1.5, "zoomies 1.5")
		t.eq(Boxes.spots(Progression.boxSpotLevel(1, e)), 3, "kutu yeri 3")
		t.eq(Boxes.spots(Progression.boxSpotLevel(9, e)), 3, "kutu yeri tavanı")
		t.eq(Progression.catSlots(3, e), 15, "yuva 8 + 3 + 4 = 15")
		t.eq(Progression.catSlots(99, e), 15, "yuva tavanı 15")
		t.eq(Progression.catSlots(7, Progression.skillEffects({})), 15, "yükseltmeyle 15")
		t.eq(Progression.catSlots(1, Progression.skillEffects({})), 9, "seviye başı +1")
		t.eq(Progression.storageSlots(10, e), 180, "depo 130 + 50")
		-- Luck ve gelir tavanları mevcut modüllerde uygulanır
		local luck = Boxes.effectiveLuck("cosmic", { skill = e.luckSkill, food = 2, event = 2, rebirth = 0.5 }, Boxes.newState())
		t.eq(luck, 25, "luck ×25")
		t.ok(Income.bonusSum({ skill = e.incomeSkill, index = Income.indexBonus(310, 310, e.indexCap), rebirth = 5, decor = 1, friends = 1 }) <= 3.0, "B ≤ 3")
		t.ok(math.abs(Income.indexBonus(310, 310, e.indexCap) - 0.75) < 1e-9, "Index %75")
		local boosted = CatSize.chances(e.sizeBoost)
		t.ok(boosted.Big > CatSize.chances().Big * 1.4, "boy zarı Big+ ×1.5")
		t.ok(math.abs(boosted.Big - CatSize.chances(9).Big) < 1e-12, "boy boost tavanı ×1.5")
	end)

	t.test("fuse_master: bir seviye fazla şansı, L5'i aşmaz", function()
		t.eq(Progression.fuseResultLevel(1, 0.05, 0.10), 3, "şanslı")
		t.eq(Progression.fuseResultLevel(1, 0.50, 0.10), 2, "normal")
		t.eq(Progression.fuseResultLevel(4, 0.00, 0.10), 5, "L5 tavanı")
	end)

	t.test("yükseltmeler: lure seviye tablosu (6), diğerleri taban × 1.15^seviye, üst sınırlar", function()
		local lure = Progression.UPGRADES[1]
		t.eq(Progression.upgradeCost("lure_speed", 0), 5000, "lure 1 (2026-09-30 pahalandı)")
		t.eq(lure.max, 6, "lure en üst seviye 6 (S1.7c)")
		local previous = 0
		for level = 0, 5 do
			local cost = Progression.upgradeCost("lure_speed", level) :: number
			t.eq(cost, lure.costs[level + 1], "tablo " .. level)
			t.ok(cost > previous, "artan " .. level)
			previous = cost
		end
		t.eq(Progression.upgradeCost("cat_slots", 2), math.floor(25000 * 3.3 ^ 2 + 0.5), "yuva ×3.3")
		t.eq(Progression.upgradeCost("cat_slots", 7), nil, "yuva 7 seviye")
		t.eq(Progression.upgradeCost("lure_speed", 6), nil, "üst sınır")
		t.eq(Progression.upgradeCost("box_spots", 1), nil, "box_spots 0–1")
		-- ilk 2 yükseltmenin alındığı anda ≤ 30 sn gelir olduğu EconomySim (10 dk) testinde ölçülür
	end)

	t.test("sevme: cozy_corner ile ×1.25, tavan zincirinin içinde", function()
		local e = Progression.skillEffects({ cozy_corner = true })
		t.ok(math.abs(Income.catIncome({ base = 10, petted = true }, { petBonus = e.petBonus }) - 12.5) < 1e-9, "×1.25")
		t.ok(math.abs(Income.catIncome({ base = 10, petted = true }, { petBonus = 9 }) - 12.5) < 1e-9, "en fazla +0.05")
		t.ok(math.abs(Income.catIncome({ base = 10, petted = true }, {}) - 12) < 1e-9, "düğümsüz ×1.2")
		local maxed = { base = 7, fuseLevel = 5, mutation = "galaxy", size = 1.6, friendship = 10, petted = true }
		t.eq(Income.catIncome(maxed, { index = 1, skill = 1, rebirth = 1, decor = 1, friends = 1, petBonus = 0.05 }), 70000, "10 000 tavanı")
	end)

	t.test("rebirth: bedel dizisi, sıfırlama, ödüller, açılımlar", function()
		t.eq(Progression.rebirthCost(0), Progression.REBIRTH_FIRST_COST, "ilk")
		t.eq(Progression.rebirthCost(2), Progression.REBIRTH_BASE * Progression.REBIRTH_GROWTH ^ 2, "çarpan (R2+ eski eğri)")
		t.ok(Progression.rebirthCost(1) > Progression.rebirthCost(0), "artan")
		t.eq(Progression.rebirth({ cash = 1, rebirths = 0, upgrades = { lure_speed = 3 } }), nil, "para yetmez")
		local after = Progression.rebirth({ cash = Progression.REBIRTH_FIRST_COST, rebirths = 0, upgrades = { lure_speed = 3 } }) :: any
		t.ok(after.cash == 0 and after.rebirths == 1 and next(after.upgrades) == nil, "Cash ve yükseltmeler sıfır")
		local b = Progression.rebirthBonuses(3)
		t.ok(math.abs(b.income - 0.3) < 1e-9 and math.abs(b.luck - 0.15) < 1e-9, "ödüller")
		t.ok(math.abs(Progression.rebirthBonuses(20).luck - 1.0) < 1e-9, "luck ham toplam (Boxes tavanı +0.5)")
		t.eq(Boxes.effectiveLuck("basic", { rebirth = Progression.rebirthBonuses(20).luck }, Boxes.newState()), 1.5, "rebirth luck tavanı")
		local u = Progression.unlocks(3)
		t.ok(u.cosmic_box and u.auto_box and u.cart_special_stock and not u.cafe_theme, "açılımlar")
	end)
end
