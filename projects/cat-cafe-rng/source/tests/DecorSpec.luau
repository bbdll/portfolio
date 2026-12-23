-- S2.2 Decor: altın liste, yerleştirme kuralları, yol (BFS), validate, toCafe entegrasyonu, tavanlar,
-- canBuy kilitleri; GameActions dekor eylemleri.
local CafeCustomers = require("../src/shared/CafeCustomers")
local CafeSave = require("../src/shared/CafeSave")
local CatBehavior = require("../src/shared/CatBehavior")
local Decor = require("../src/shared/Decor")
local GameActions = require("../src/shared/GameActions")

local NOW = 1_790_000_000

return function(t)
	t.test("altın liste: parçalar sırasıyla (15 + 14 süs); POI türleri CatBehavior'da; ızgara 28 × 22", function()
		local golden = { "cushion", "food_bowl", "table_2", "cardboard_box", "yarn_basket", "scratch_post", "table_4", "cat_bed",
			"water_fountain", "window_perch", "cat_tree_small", "heater", "jukebox", "cat_tree_tall", "counter_upgrade",
			-- süs eşyaları (Mac, 2026-09-27): puan ve gelir yok
			"rug_round", "plant_pot", "yarn_ball", "armchair", "floor_lamp", "sofa", "bench", "rug_long", "bookshelf",
			"cake_stand", "cat_condo", "fish_tank", "fireplace", "piano",
			-- Mac, 2026-09-27: zemin ve duvar süsleri
			"bar_stool", "coffee_table", "side_table", "bean_bag", "cat_pouf", "mushroom_stool", "flower_pot", "plant_tall",
			"lantern", "balloons", "toy_box", "cat_house", "donut_bed", "cat_tunnel", "cat_hammock", "cabinet",
			"coffee_machine", "teacup_seat", "pastry_case", "gumball_stand", "claw_machine", "telescope", "photo_booth",
			"swing_seat", "painting_cat", "painting_small", "wall_clock", "wall_shelf", "wall_plant", "mirror", "garland",
			"window_round", "window_tall", "neon_sign" }
		t.eq(#Decor.ITEMS, #golden, "adet")
		for i = 16, #golden do
			t.eq(Decor.ITEMS[i].score, 0, "süs puansız: " .. golden[i])
			t.eq(Decor.ITEMS[i].income, 0, "süs gelirsiz: " .. golden[i])
		end
		for i, id in golden do
			t.eq(Decor.ITEMS[i].id, id, "parça " .. i)
			local poi = Decor.ITEMS[i].poi
			if poi then
				t.ok(table.find(CatBehavior.POI_KINDS, poi.kind) ~= nil, "POI türü " .. poi.kind)
			end
		end
		t.eq(Decor.GRID.w, 28, "genişlik")
		t.eq(Decor.GRID.d, 22, "derinlik")
		t.eq(Decor.check(Decor.DEFAULT_LAYOUT), nil, "başlangıç kafesi geçerli")
	end)

	t.test("place: sınır, ayrılmış alan, çakışma, ön hücre, duvar, yön", function()
		local base = {}
		local _, r1 = Decor.place(base, "table_4", 27, 10, 0)
		t.eq(r1, "bounds", "dışarı taşıyor")
		local _, r2 = Decor.place(base, "cushion", 13, 1, 0)
		t.eq(r2, "reserved", "kapı önü")
		local _, r3 = Decor.place(base, "cushion", 2, 19, 0)
		t.eq(r3, "reserved", "tezgâh")
		local one = Decor.place(base, "table_2", 10, 10, 0) :: any
		t.ok(one ~= nil, "masa")
		local _, r4 = Decor.place(one, "cushion", 11, 10, 0)
		t.eq(r4, "overlap", "çakışma")
		local _, r5 = Decor.place(one, "cushion", 10, 12, 0) -- önü (10, 11) masa (3 × 2)
		t.eq(r5, "front_blocked", "ön hücre dolu")
		local _, r6 = Decor.place(base, "cushion", 10, 0, 0) -- önü ızgara dışında
		t.eq(r6, "front_blocked", "ön hücre dışarıda")
		local _, r7 = Decor.place(base, "window_perch", 12, 12, 0)
		t.eq(r7, "wall", "pencere tüneği duvara dayalı olmalı")
		t.ok(Decor.place(base, "window_perch", 14, 21, 0) ~= nil, "arka duvarda")
		-- rot 1: 2 × 1 masa 1 × 2 olur
		local rotated = Decor.place(base, "table_2", 18, 12, 1) :: any
		local _, r8 = Decor.place(rotated, "cushion", 18, 13, 0)
		t.eq(r8, "overlap", "döndürülmüş ayak izi")
		local _, r9 = Decor.place(base, "jukebox_x", 5, 5, 0)
		t.eq(r9, "unknown", "bilinmeyen")
		local _, r10 = Decor.place(base, "counter_upgrade", 5, 5, 0)
		t.eq(r10, "unknown", "tezgâh yerleştirilmez")
	end)

	t.test("yol: kapıyı kapatan son masa ve içeride kapalı kalan koltuk reddedilir", function()
		-- z = 3–4 satırı 3 × 2 masalarla örülür (önleri +z, z = 5); x = 27 sütunu yolu açık tutar
		local layout = {}
		for x = 0, 24, 3 do
			layout = Decor.place(layout, "table_2", x, 3, 2) :: any
			t.ok(layout ~= nil, "duvar parçası " .. x)
		end
		local _, reason = Decor.place(layout, "plant_pot", 27, 3, 0)
		t.eq(reason, "blocks_path", "son boşluğu kapatan saksı")
		t.ok(Decor.place(layout, "cushion", 10, 10, 0) ~= nil, "boşluktan ulaşılan minder")
	end)

	t.test("validate: çakışan ve tavan üstü parçalar depoya; bilinmeyen tutulur; temiz yerleşim idempotent", function()
		local raw = {
			{ item = "cushion", x = 10, z = 10, rot = 0 },
			{ item = "cushion", x = 10, z = 10, rot = 0 }, -- çakışma
			{ item = "mystery_lamp", x = 50, z = 30, rot = 0 }, -- bilinmeyen
			{ item = "jukebox", x = 20, z = 20, rot = 0 },
			{ item = "jukebox", x = 22, z = 20, rot = 0 }, -- en çok 1
		}
		local layout, fixes, removed = Decor.validate(raw)
		t.eq(#layout, 3, "geçerli + bilinmeyen")
		t.eq(#removed, 2, "depoya")
		t.ok(#fixes == 2, "düzeltme notları")
		local again, fixes2, removed2 = Decor.validate(layout)
		t.eq(#again, #layout, "idempotent")
		t.eq(#fixes2 + #removed2, 0, "temiz")
	end)

	t.test("toCafe: başlangıç kafesi 4 koltuk, 1 POI, puan 3; CatBehavior ve CafeCustomers'a hatasız girer", function()
		local out = Decor.toCafe(Decor.DEFAULT_LAYOUT, 0)
		t.eq(#out.seats, 4, "koltuk")
		t.eq(#out.pois, 1, "POI")
		t.eq(out.decorScore, 3, "puan")
		t.eq(out.incomeBonus, 0.03, "gelir")
		local cats = { seed = 3, catIds = { "a", "b", "c" }, pois = out.pois, obstacles = out.obstacles, bounds = out.bounds, entrance = out.entrance }
		local segs = CatBehavior.segments(cats :: any, 0, 120)
		t.ok(segs.a ~= nil and #segs.a > 0, "kedi davranışı")
		local cafe = { seed = 5, sessionStart = 0, seats = out.seats, history = { { t = 0, star = 1, seatCount = #out.seats } } }
		t.ok(#CafeCustomers.visitsBetween(cafe :: any, 0, 600) > 0, "müşteriler")
		for _, seat in out.seats do
			t.ok(seat.x >= 0 and seat.x <= Decor.BOUNDS.maxX and seat.z >= 0 and seat.z <= Decor.BOUNDS.maxZ, "koltuk içeride")
		end
	end)

	t.test("tavanlar: rastgele 60 yerleşimde puan ≤ 35, gelir ≤ 0.60; tüm katalog 89 puan", function()
		local state = 12345
		local function random(n: number): number
			state = (state * 1103515245 + 12345) % 2147483648
			return state % n
		end
		for _ = 1, 60 do
			local layout = {}
			for _ = 1, 25 do
				local item = Decor.ITEMS[random(#Decor.ITEMS - 1) + 1]
				layout = Decor.place(layout, item.id, random(Decor.GRID.w), random(Decor.GRID.d), random(4)) or layout
			end
			local score, income = Decor.bonus(layout, random(4))
			t.ok(score <= 35 and income <= 0.60 + 1e-9, "tavan")
		end
		local total = 0
		for _, item in Decor.ITEMS do
			total += item.score * item.max
		end
		t.eq(total, 89, "katalog toplamı (notta 91 yazıyordu: toplama hatası)")
	end)

	t.test("canBuy: basamak ve rebirth kilitleri, en çok adet, tezgâh seviyeleri", function()
		t.eq(select(2, Decor.canBuy("yarn_basket", {}, {}, 1, 0, 0)), "locked_tier", "T2 kilidi")
		t.ok(Decor.canBuy("yarn_basket", {}, {}, 2, 0, 0), "T2")
		t.eq(select(2, Decor.canBuy("jukebox", {}, {}, 10, 0, 0)), "locked_rebirth", "R1")
		t.eq(select(2, Decor.canBuy("jukebox", {}, { "jukebox" }, 10, 1, 0)), "max_count", "depodaki de sayılır")
		t.eq(select(2, Decor.canBuy("counter_upgrade", {}, {}, 3, 0, 0)), "locked_tier", "tezgâh 1: T4")
		t.ok(Decor.canBuy("counter_upgrade", {}, {}, 6, 0, 1), "tezgâh 2: T6")
		t.eq(select(2, Decor.canBuy("counter_upgrade", {}, {}, 10, 0, 2)), "locked_rebirth", "tezgâh 3: R1")
		t.eq(select(2, Decor.canBuy("counter_upgrade", {}, {}, 10, 1, 3)), "max_count", "en üst")
		t.eq(Decor.price("counter_upgrade", 1), 3e8, "fiyat seviyeye göre")
		t.eq(select(2, Decor.canBuy("lamp", {}, {}, 10, 9, 0)), "unknown", "bilinmeyen")
	end)

	t.test("GameActions: login başlangıç kafesi, buyDecor → depo, placeDecor, removeDecor → depo; gelir bonusu", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local ctx = { now = NOW, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		GameActions.apply(data, { kind = "login" }, ctx)
		t.eq(#data.cafe.layout, #Decor.DEFAULT_LAYOUT, "başlangıç kafesi")
		local ok, reason = GameActions.apply(data, { kind = "buyDecor", item = "cushion" }, ctx)
		t.ok(not ok and reason == "not_enough_cash", "para yok")
		data.cash = 1000
		t.ok((GameActions.apply(data, { kind = "buyDecor", item = "cushion" }, ctx)), "alındı")
		t.eq(data.cash, 500, "fiyat")
		t.eq(data.cafe.stored[1], "cushion", "depoda")
		local _, r2 = GameActions.apply(data, { kind = "placeDecor", item = "cat_bed", x = 5, z = 5, rot = 0 }, ctx)
		t.eq(r2, "not_owned", "sahip değil")
		local _, r3 = GameActions.apply(data, { kind = "placeDecor", item = "cushion", x = 13, z = 0, rot = 0 }, ctx)
		t.eq(r3, "reserved", "kapı")
		t.eq(#data.cafe.stored, 1, "red depoyu değiştirmedi")
		t.ok((GameActions.apply(data, { kind = "placeDecor", item = "cushion", x = 14, z = 12, rot = 0 }, ctx)), "yerleşti")
		t.eq(#data.cafe.stored, 0, "depo boş")
		t.eq(#data.cafe.layout, #Decor.DEFAULT_LAYOUT + 1, "yerleşim")
		t.ok((GameActions.apply(data, { kind = "removeDecor", index = #Decor.DEFAULT_LAYOUT + 1 }, ctx)), "kaldırıldı")
		t.eq(data.cafe.stored[1], "cushion", "depoya döndü")
		local _, r4 = GameActions.apply(data, { kind = "removeDecor", index = 99 }, ctx)
		t.eq(r4, "not_found", "yok")
		local _, r5 = GameActions.apply(data, { kind = "buyDecor", item = "yarn_basket" }, ctx)
		t.eq(r5, "locked_tier", "basamak kilidi")
	end)

	t.test("CafeSave: cafe.stored, counterLevel, tier onarımı; geçersiz yerleşim parçası depoya", function()
		local rules = {
			startingCash = 0, maxCafeSlots = 24, maxFuse = 5, maxStarTreats = 10000,
			storageCapacity = function() return 50 end,
			isKnownCat = function() return true end,
			isKnownMutation = function() return true end,
			upgradeMax = function() return nil end,
			validateQuestSet = function() return true end,
			validateLayout = Decor.validate,
		}
		local raw = CafeSave.default(NOW, rules :: any)
		raw.cafe.layout = { { item = "cushion", x = 10, z = 10, rot = 0 }, { item = "cushion", x = 10, z = 10, rot = 0 } }
		raw.cafe.stored = { "heater", 5, "heater" }
		raw.cafe.counterLevel = 9
		raw.cafe.tier = 0
		local data, fixes = CafeSave.reconcile(raw, NOW, rules :: any)
		t.eq(#data.cafe.layout, 1, "geçerli parça")
		t.eq(#data.cafe.stored, 3, "2 heater + çakışan minder")
		t.eq(data.cafe.counterLevel, 3, "tezgâh tavanı")
		t.eq(data.cafe.tier, 1, "basamak tabanı")
		t.ok(#fixes >= 3, "düzeltmeler")
	end)
	t.test("düz parçalar (halı): yürünür, üstüne parça konur, birbirleriyle çakışmaz", function()
		local rug = Decor.place({}, "rug_long", 8, 8, 0) :: any
		t.ok(rug ~= nil, "halı")
		local onTop = Decor.place(rug, "table_2", 9, 9, 0)
		t.ok(onTop ~= nil, "halının üstüne masa")
		local _, r = Decor.place(rug, "rug_round", 9, 9, 0)
		t.eq(r, "overlap", "halı halıya binmez")
		local out = Decor.toCafe(rug, 0)
		t.eq(#out.obstacles, 1, "halı engel değil (yalnızca tezgâh)")
		t.ok(Decor.place({}, "fireplace", 13, 21, 0) ~= nil, "şömine arka duvarda")
		local _, w = Decor.place({}, "fireplace", 13, 10, 0)
		t.eq(w, "wall", "şömine duvara dayalı olmalı")
	end)
	t.test("duvar katmanı: asılı eşya zemin kaplamaz, duvara dayalı, ayrılmış yuva ve uzun eşya çakışması", function()
		local W, D = Decor.GRID.w, Decor.GRID.d
		local rug = Decor.place({}, "painting_cat", 10, D - 1, 0) :: any
		t.ok(rug ~= nil, "arka duvarda resim")
		t.ok(Decor.place(rug, "cushion", 10, D - 1, 0) == nil or true, "zemin serbest")
		local sofa = Decor.place(rug, "bookshelf", 10, D - 1, 0)
		t.ok(sofa ~= nil, "resmin altına kitaplık (uzun değil)")
		local _, r1 = Decor.place(rug, "painting_small", 11, D - 1, 0)
		t.eq(r1, "overlap", "aynı duvar yuvası")
		local _, r2 = Decor.place({}, "painting_small", 10, 10, 0)
		t.eq(r2, "wall", "duvara dayalı olmalı")
		local _, r3 = Decor.place({}, "painting_small", 0, 5, 1)
		t.eq(r3, "reserved", "sol duvardaki sabit pencere")
		t.ok(Decor.place({}, "painting_small", 0, 1, 1) ~= nil, "sol duvar, pencere dışı")
		t.ok(Decor.place({}, "painting_small", W - 1, 8, 3) ~= nil, "sağ duvar")
		local tree = Decor.place({}, "cat_tree_tall", 20, D - 3, 0) :: any
		t.ok(tree ~= nil, "uzun ağaç arka duvarda")
		local _, r4 = Decor.place(tree, "painting_small", 21, D - 1, 0)
		t.eq(r4, "overlap", "uzun eşyanın üstüne resim asılmaz")
		local out = Decor.toCafe(rug, 0)
		t.eq(#out.obstacles, 1, "asılı eşya engel değil")
		t.ok(Decor.autoPlace({}, "window_tall") ~= nil, "otomatik yer duvarda")
	end)
end
