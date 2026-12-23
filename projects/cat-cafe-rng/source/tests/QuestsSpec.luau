local Quests = require("../src/shared/Quests")
local Strings = require("../src/shared/Strings")
local CatCatalog = require("../src/shared/CatCatalog")

local PROFILE_NEW = { star = 1, cozyUnlocked = false, catCount = 1, sawEpic = false }
local PROFILE_MID = { star = 5, cozyUnlocked = true, catCount = 8, sawEpic = true }

local function ids(set)
	local list = {}
	for _, q in set.quests do
		table.insert(list, q.id)
	end
	return table.concat(list, ",")
end

return function(t)
	t.test("altın listeler ve metinler", function()
		local golden = {
			events = { "box_opened", "tier_obtained", "new_species", "cat_fused", "customer_served", "tip_earned", "cat_petted", "decor_bought", "wish_opened", "regular_heart", "play_minute", "upgrade_bought" },
			templates = { "open_boxes", "open_cozy", "serve_customers", "pet_cats", "fuse_cats", "collect_tips", "get_rare", "get_epic", "earn_hearts", "play_minutes", "open_wish", "new_species" },
			starter = { "first_box", "first_serve", "first_fuse", "first_upgrade", "first_pet" },
			rewards = { "treat_snack", "luck_potion", "star_treats_50", "star_treats_100", "star_treats_250", "star_treats_1000", "decor_piece" },
			achievements = { "first_box", "boxes_100", "boxes_1000", "boxes_10000", "first_rare", "first_epic", "first_legendary", "first_mythic", "first_secret", "species_10", "species_50", "species_150", "species_310", "first_fuse", "fuse_level5", "customers_100", "customers_1000", "regular_5hearts", "first_wish", "star_5", "star_10" },
		}
		for i, id in golden.events do
			t.eq(Quests.EVENTS[i], id, "olay " .. i)
		end
		for i, id in golden.templates do
			t.eq(Quests.TEMPLATES[i].id, id, "şablon " .. i)
			t.ok(Strings.TEXT["quest_" .. id] ~= nil and string.find(Strings.TEXT["quest_" .. id], "{n}") ~= nil, "metin " .. id)
		end
		for i, id in golden.starter do
			t.eq(Quests.STARTER[i].id, id, "başlangıç " .. i)
			t.ok(Strings.TEXT["starter_" .. id] ~= nil, "metin " .. id)
		end
		for i, id in golden.rewards do
			t.eq(Quests.REWARDS[i].id, id, "ödül " .. i)
			t.ok(Strings.TEXT["reward_" .. id] ~= nil, "metin " .. id)
			t.ok(Quests.REWARDS[i].kind ~= "cash", "Cash ödülü yok")
		end
		for i, id in golden.achievements do
			t.eq(Quests.ACHIEVEMENTS[i].id, id, "başarım " .. i)
			t.ok(Strings.TEXT["achievement_" .. id] ~= nil, "metin " .. id)
		end
		for i, tier in CatCatalog.TIERS do
			t.eq(Quests.TIER_ORDER[i], tier.id, "basamak sırası " .. i)
		end
		local known = {}
		for _, e in Quests.EVENTS do
			known[e] = true
		end
		for _, template in Quests.TEMPLATES do
			t.ok(known[template.event], "şablon olayı " .. template.id)
		end
	end)

	t.test("gün UTC, hafta Pazartesi", function()
		t.eq(Quests.dayNumber(86399), 0, "gün sonu")
		t.eq(Quests.dayNumber(86400), 1, "gece yarısı")
		-- 2026-09-28 Pazartesi 00:00 UTC = 1790553600
		t.eq(Quests.weekNumber(1790553600) - Quests.weekNumber(1790553600 - 1), 1, "Pazartesi yeni hafta")
		t.eq(Quests.weekNumber(1790553600 + 6 * 86400 + 86399), Quests.weekNumber(1790553600), "Pazar aynı hafta")
	end)

	t.test("deterministik seçim, tekrarsız, sadece uygun şablonlar; boy yıldıza göre", function()
		local a = Quests.generateDaily(123, 20000, PROFILE_MID)
		local b = Quests.generateDaily(123, 20000, PROFILE_MID)
		t.eq(ids(a), ids(b), "aynı")
		local differs = 0
		for day = 20001, 20010 do
			if ids(Quests.generateDaily(123, day, PROFILE_MID)) ~= ids(a) then
				differs += 1
			end
		end
		t.ok(differs >= 8, "günler farklı")
		t.ok(ids(Quests.generateDaily(124, 20000, PROFILE_MID)) ~= ids(a) or ids(Quests.generateDaily(125, 20000, PROFILE_MID)) ~= ids(a), "kullanıcılar farklı")
		for day = 1, 300 do
			local set = Quests.generateDaily(7, day, PROFILE_NEW)
			t.eq(#set.quests, 3, "3 görev")
			local seen = {}
			for _, q in set.quests do
				t.ok(not seen[q.id], "tekrarsız")
				seen[q.id] = true
				t.ok(q.id ~= "open_cozy" and q.id ~= "get_epic" and q.id ~= "earn_hearts" and q.id ~= "fuse_cats", "uygun değil: " .. q.id)
				t.ok(q.id ~= "open_wish" and q.id ~= "new_species", "haftalık şablon günlükte yok")
			end
		end
		local byId = {}
		for _, x in Quests.TEMPLATES do
			byId[x.id] = x
		end
		for star, size in { [1] = 1, [3] = 1, [4] = 2, [7] = 2, [8] = 3, [10] = 3 } do
			for _, q in Quests.generateDaily(1, star, { star = star }).quests do
				t.eq(q.target, byId[q.id].targets[size], ("%d★ hedef %s"):format(star, q.id))
			end
		end
		local weekly = Quests.generateWeekly(1, 3, { star = 1 })
		for _, q in weekly.quests do
			local template
			for _, x in Quests.TEMPLATES do
				if x.id == q.id then
					template = x
				end
			end
			local expected = if template.weekly then template.targets[1] else template.targets[1] * 5
			t.eq(q.target, expected, "haftalık hedef " .. q.id)
		end
	end)

	t.test("dağılım: 10 000 kullanıcı-gününde her uygun şablon ≥ %5", function()
		local counts, total = {}, 0
		for user = 1, 1000 do
			for day = 1, 10 do
				for _, q in Quests.generateDaily(user, day, PROFILE_MID).quests do
					counts[q.id] = (counts[q.id] or 0) + 1
					total += 1
				end
			end
		end
		for _, template in Quests.TEMPLATES do
			if not template.weekly then
				t.ok((counts[template.id] or 0) / total >= 0.05, template.id .. " oranı")
			end
		end
	end)

	t.test("ilerleme: doğru olay ve filtre, hedefte durur, yan etkisiz", function()
		local set = Quests.generateDaily(1, 1, PROFILE_MID)
		set.quests = {
			{ id = "open_cozy", target = 3, progress = 0, claimed = false },
			{ id = "get_rare", target = 2, progress = 0, claimed = false },
			{ id = "open_boxes", target = 5, progress = 0, claimed = false },
		}
		local s2 = Quests.onEvent(set, "box_opened", 1, "basic")
		t.ok(s2.quests[1].progress == 0 and s2.quests[3].progress == 1, "basic cozy sayılmaz")
		s2 = Quests.onEvent(s2, "box_opened", 1, "fancy")
		t.eq(s2.quests[1].progress, 1, "fancy cozy+ sayılır")
		s2 = Quests.onEvent(s2, "tier_obtained", 1, "Uncommon")
		t.eq(s2.quests[2].progress, 0, "Uncommon Rare değil")
		s2 = Quests.onEvent(s2, "tier_obtained", 1, "Legendary")
		s2 = Quests.onEvent(s2, "box_opened", 99, "royal")
		t.eq(s2.quests[3].progress, 5, "hedefte durur")
		t.eq(set.quests[3].progress, 0, "girdi değişmedi")
		t.eq(Quests.onEvent(s2, "box_opened", 0 / 0, "basic"), s2, "NaN yok sayılır")
	end)

	t.test("ödül alma bir kez, bonus 3'ü alınınca bir kez; yenileme günde 1", function()
		local set = Quests.generateDaily(9, 9, PROFILE_MID)
		t.eq(Quests.claim(set, 1), nil, "tamamlanmadan alınmaz")
		for i, q in set.quests do
			set.quests[i].progress = q.target
		end
		local rewards
		set, rewards = Quests.claim(set, 1)
		t.eq(rewards[1], "mini_snack", "günlük ödül")
		t.eq(Quests.claim(set, 1), nil, "ikinci kez yok")
		t.eq(Quests.claimBonus(set), nil, "bonus erken")
		set = Quests.claim(set, 2)
		set = Quests.claim(set, 3)
		local bonus
		set, bonus = Quests.claimBonus(set)
		t.eq(table.concat(bonus, ","), "star_treats_250,lucky_sip", "günlük bonus")
		t.eq(Quests.claimBonus(set), nil, "bonus bir kez")

		local fresh = Quests.generateDaily(9, 10, PROFILE_MID)
		local rerolled = Quests.reroll(fresh, 2)
		t.ok(rerolled ~= nil and rerolled.quests[2].id ~= fresh.quests[2].id, "yenilendi")
		t.eq(rerolled.quests[2].id, fresh.pool[4], "sıradaki havuz şablonu")
		t.eq(Quests.reroll(rerolled, 1), nil, "günde 1")
		t.eq(Quests.reroll(Quests.reroll(Quests.generateDaily(9, 10, PROFILE_MID), 2) :: any, 2), nil, "ikinci yenileme yok")
		t.ok(Quests.reroll(Quests.generateDaily(9, 10, PROFILE_MID), 2).quests[2].id == rerolled.quests[2].id, "deterministik")
	end)

	t.test("başlangıç zinciri: 5 adım, sırayla alınır, erken olay boşa gitmez", function()
		local set = Quests.generateStarter()
		t.eq(#set.quests, 5, "5 adım")
		t.eq(Quests.starterCurrent(set), 1, "ilk adım")
		set = Quests.onEvent(set, "cat_fused", 1) -- 3. kutudaki ilk Fuse, servisten önce
		set = Quests.onEvent(set, "box_opened", 1, "basic")
		t.eq(Quests.claim(set, 3), nil, "sırası gelmeden alınmaz")
		local r
		set, r = Quests.claim(set, 1)
		t.eq(r[1], "star_treats_50", "adım 1 ödülü")
		set = Quests.onEvent(set, "customer_served", 1)
		set = Quests.claim(set, 2)
		set, r = Quests.claim(set, 3)
		t.eq(r[1], "star_treats_100", "erken Fuse sayıldı")
		set = Quests.onEvent(set, "upgrade_bought", 1)
		set = Quests.onEvent(set, "cat_petted", 1)
		set = Quests.claim(set, 4)
		set, r = Quests.claim(set, 5)
		t.eq(r[1], "lucky_sip", "son adım")
		t.eq(Quests.starterCurrent(set), nil, "zincir bitti")
	end)

	t.test("giriş zinciri: artan ödüller, kaçırılan gün sıfırlamaz, 7. gün büyük ödül", function()
		local streak, fresh = Quests.nextStreak(nil, 100, 0)
		t.ok(streak == 1 and fresh, "ilk giriş")
		streak, fresh = Quests.nextStreak(100, 100, streak)
		t.ok(streak == 1 and not fresh, "aynı gün ödül yok")
		streak = Quests.nextStreak(100, 101, streak)
		t.eq(streak, 2, "ertesi gün")
		streak = Quests.nextStreak(101, 109, streak)
		t.eq(streak, 3, "kaçırılan günler sıfırlamaz")
		t.eq(table.concat(Quests.loginReward(7), ","), "star_treats_1000,decor_piece", "7. gün")
		t.eq(table.concat(Quests.loginReward(8), ","), table.concat(Quests.loginReward(1), ","), "döngü")
		t.eq(table.concat(Quests.loginPreview(1), ","), table.concat(Quests.loginReward(2), ","), "önizleme")
		local function treats(day)
			local sum = 0
			for _, id in Quests.loginReward(day) do
				local reward = Quests.reward(id)
				sum += (reward and reward.amount or 0) + (reward and reward.luck or 0) * 100
			end
			return sum
		end
		t.ok(treats(7) > treats(6) and treats(6) > treats(1), "artan ödüller")
	end)

	t.test("mama etkisi: en yüksek geçerli, süreler eklenir, en fazla 60 dk", function()
		local buffs = Quests.applyBuff({}, "treat_snack", 0)
		t.eq(Quests.foodLuck(buffs, 599), 0.5, "10 dk")
		t.eq(Quests.foodLuck(buffs, 600), 0, "bitti")
		buffs = Quests.applyBuff(buffs, "luck_potion", 100)
		t.eq(Quests.foodLuck(buffs, 1300), 1.0, "en yüksek")
		t.eq(buffs.food.expiresAt, 100 + 500 + 900, "süre eklendi")
		for _ = 1, 10 do
			buffs = Quests.applyBuff(buffs, "luck_potion", 100)
		end
		t.eq(buffs.food.expiresAt, 100 + 3600, "60 dk tavanı")
		t.eq(Quests.applyBuff(buffs, "star_treats_50", 100), buffs, "mama olmayan ödül etkilemez")
	end)

	t.test("başarımlar eşikte açılır, tekrar açılmaz", function()
		local new = Quests.achievements({ boxesOpened = 100, bestTierRank = 4, species = 9 }, {})
		local set = {}
		for _, id in new do
			set[id] = true
		end
		t.ok(set.first_box and set.boxes_100 and set.first_rare and set.first_epic, "açılanlar")
		t.ok(not set.boxes_1000 and not set.first_legendary and not set.species_10, "açılmayanlar")
		t.eq(#Quests.achievements({ boxesOpened = 100, bestTierRank = 4 }, set), 0, "tekrar yok")
	end)
end
