-- S3.1 GameActions: her eylemin başarılı ve reddedilen yolları; red → veri değişmez; para asla negatif
-- değil; Unique tek (talep başarısızsa yeniden zar); deterministik (aynı tohum → aynı sonuç).
local Boxes = require("../src/shared/Boxes")
local CafeCustomers = require("../src/shared/CafeCustomers")
local CafeSave = require("../src/shared/CafeSave")
local GameActions = require("../src/shared/GameActions")
local Income = require("../src/shared/Income")
local Onboarding = require("../src/shared/Onboarding")
local PawTree = require("../src/shared/PawTree")
local Progression = require("../src/shared/Progression")
local Quests = require("../src/shared/Quests")

local NOW = 1_790_000_000

local function rng(seed: number): () -> number
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

local function setup(seed: number?, cash: number?)
	local data = CafeSave.default(NOW, { startingCash = cash or 0 } :: any)
	local ctx = { now = NOW, random = rng(seed or 5), session = GameActions.newSession(), userId = 42, star = 1 }
	return data, ctx
end

local function apply(data, action, ctx)
	return GameActions.apply(data, action, ctx)
end

local function deepEqual(a, b): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Reddedilen eylem veriyi değiştirmemeli.
local function rejects(t, data, action, ctx, reason: string)
	local before = CafeSave.copy(data)
	local ok, got, events = apply(data, action, ctx)
	t.ok(not ok, "reddedilmeli: " .. tostring(action.kind))
	t.eq(got, reason, "neden " .. tostring(action.kind))
	t.eq(#events, 0, "redde olay yok")
	t.ok(deepEqual(before, data), "red veriyi değiştirmedi: " .. tostring(action.kind))
end

local function hasEvent(events, kind: string)
	for _, e in events do
		if e.kind == kind then
			return e
		end
	end
	return nil
end

return function(t)
	t.test("altın liste: eylemler ve red nedenleri; bilinmeyen eylem", function()
		local actions = { "login", "openBox", "buyUpgrade", "rebirth", "respec", "buyNode", "moveCat", "sellCat", "petCat",
			"serveCustomer", "claimTip", "claimQuest", "claimQuestBonus", "rerollQuest", "claimOffline", "buyDecor", "placeDecor", "removeDecor", "buyCafeTier", "useProduct", "claimGroupGift", "careCat", "claimDaily" }
		for i, id in actions do
			t.eq(GameActions.ACTIONS[i], id, "eylem " .. i)
		end
		local data, ctx = setup()
		rejects(t, data, { kind = "fly" }, ctx, "unknown_action")
		rejects(t, data, "openBox" :: any, ctx, "bad_action")
		-- olaylardaki notable kimlikleri Onboarding listesinde
		local ok, _, events = apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(ok, "ilk kutu")
		for _, e in events do
			if e.notable then
				t.ok(table.find(Onboarding.NOTABLE_EVENTS, e.notable) ~= nil, "notable " .. e.notable)
			end
		end
	end)

	t.test("openBox: ücretsiz başlangıç kutusu garantili Uncommon; sonra fiyat, cezbetme, kutu yeri", function()
		local data, ctx = setup()
		local ok, _, events = apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(ok, "başlangıç kutusu bedava")
		local opened = hasEvent(events, "box_opened")
		t.eq(opened.result.tier, "Uncommon", "garanti")
		t.eq(opened.placed, "cafe", "kafeye")
		t.ok(opened.newSpecies, "yeni tür")
		t.eq(#data.cats, 1, "bir kedi")
		t.eq(data.stats.boxesOpened, 1, "sayaç")
		rejects(t, data, { kind = "openBox", box = "basic" }, ctx, "not_enough_cash")
		rejects(t, data, { kind = "openBox", box = "nope" }, ctx, "unknown_box")
		rejects(t, data, { kind = "openBox", box = "cosmic" }, ctx, "locked")
		rejects(t, data, { kind = "openBox", box = "wish" }, ctx, "not_ready")
		data.cash = 100
		t.ok((apply(data, { kind = "openBox", box = "basic" }, ctx)), "ikinci kutu")
		t.eq(data.cash, 100 - Boxes.PRICES.basic, "fiyat ödendi")
		rejects(t, data, { kind = "openBox", box = "basic" }, ctx, "cooldown") -- tek kutu yeri
		local lure = GameActions.lure(data, ctx)
		ctx.now = NOW + lure
		t.ok((apply(data, { kind = "openBox", box = "basic" }, ctx)), "cezbetme sonrası")
	end)

	t.test("openBox: kafe ve depo doluysa storage_full (askıya atma yok)", function()
		local data, ctx = setup(9, 1e6)
		for i = 1, 8 + 50 do
			table.insert(data.cats, { uid = "c" .. i, catId = "persian_white", size = 1, mutation = "none", fuseLevel = 5, friendshipXp = 0, slot = if i <= 8 then i else nil })
		end
		data.nextUid = 100
		data.onboarding.boxes = 50
		rejects(t, data, { kind = "openBox", box = "basic" }, ctx, "storage_full")
		t.eq(#data.quarantine, 0, "askı boş")
	end)

	t.test("Unique: talep başarısızsa yeniden zar (Unique çıkmaz), başarılıysa Unique", function()
		for _, claim in { false, true } do
			local data, ctx = setup(3, 1000)
			data.onboarding.boxes = 50
			ctx.random = function()
				return 0
			end
			ctx.claimUnique = function()
				return claim
			end
			local ok, _, events = apply(data, { kind = "openBox", box = "basic" }, ctx)
			t.ok(ok, "açıldı")
			local tier = hasEvent(events, "box_opened").result.tier
			if claim then
				t.eq(tier, "Unique", "talep başarılı")
			else
				t.ok(tier ~= "Unique", "talep başarısız → yeniden zar")
			end
		end
	end)

	t.test("buyUpgrade: bedel, en üst seviye, bilinmeyen; cat_slots boş yuvayı depodan doldurur", function()
		local data, ctx = setup(1, 0)
		rejects(t, data, { kind = "buyUpgrade", id = "lure_speed" }, ctx, "not_enough_cash")
		rejects(t, data, { kind = "buyUpgrade", id = "rocket" }, ctx, "unknown_upgrade")
		data.cash = 1e9
		for i = 1, 9 do
			table.insert(data.cats, { uid = "c" .. i, catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 2, friendshipXp = 0, slot = if i <= 8 then i else nil })
		end
		local ok, _, events = apply(data, { kind = "buyUpgrade", id = "cat_slots" }, ctx)
		t.ok(ok, "alındı")
		t.eq(data.progression.upgrades.cat_slots, 1, "seviye")
		t.eq(data.cash, 1e9 - Progression.upgradeCost("cat_slots", 0), "bedel")
		t.ok(hasEvent(events, "upgrade_bought").notable == "first_upgrade", "notable")
		t.eq(#CafeSave.cafeCats(data), 9, "boş yuva doldu")
		data.progression.upgrades.box_spots = 1
		rejects(t, data, { kind = "buyUpgrade", id = "box_spots" }, ctx, "max_level")
	end)

	t.test("rebirth: bedel, sıfırlama, taşan kediler askıya (silinmez) ve yükseltmeyle geri döner", function()
		local data, ctx = setup(1, 0)
		rejects(t, data, { kind = "rebirth" }, ctx, "not_enough_cash")
		data.cash = Progression.rebirthCost(0)
		data.progression.upgrades = { cat_slots = 6, storage = 10, lure_speed = 3 }
		for i = 1, 20 + 150 do
			table.insert(data.cats, { uid = "c" .. i, catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 5, friendshipXp = 0, slot = if i <= 20 then i else nil })
		end
		local ok, _, events = apply(data, { kind = "rebirth" }, ctx)
		t.ok(ok, "rebirth")
		t.eq(data.cash, 0, "Cash sıfır")
		t.eq(data.progression.rebirths, 1, "sayaç")
		t.eq(next(data.progression.upgrades), nil, "yükseltmeler sıfır")
		t.ok(hasEvent(events, "spa_changed") ~= nil, "askı olayı")
		t.eq(#data.cats + #data.quarantine, 170, "hiçbir kedi silinmedi")
		t.eq(#CafeSave.cafeCats(data), 8, "8 yuva")
		t.eq(#CafeSave.storageCats(data), 50, "50 depo")
		data.cash = 1e12
		for _ = 1, 10 do
			apply(data, { kind = "buyUpgrade", id = "storage" }, ctx)
		end
		t.eq(#CafeSave.storageCats(data), 130, "depo genişleyince askıdakiler döndü")
	end)

	t.test("S5.2 Pati Ağacı: eski buyNode kapalı; allocate/refund/reset, depo taşıyorsa ret, ilk sıfırlama bedava", function()
		local data, ctx = setup(1, 0)
		rejects(t, data, { kind = "buyNode", id = "purr_profits_1" }, ctx, "cannot_learn")
		rejects(t, data, { kind = "respec" }, ctx, "nothing")
		rejects(t, data, { kind = "allocateNode", id = "wealth_s1" }, ctx, "not_enough_diamonds")
		data.diamonds = 10
		rejects(t, data, { kind = "allocateNode", id = "wealth_s2" }, ctx, "not_adjacent")
		rejects(t, data, { kind = "allocateNode", id = "luck_s1" }, ctx, "locked") -- şans kümesi L15
		t.ok((apply(data, { kind = "allocateNode", id = "wealth_s1" }, ctx)), "s1")
		t.ok((apply(data, { kind = "allocateNode", id = "wealth_s2" }, ctx)), "s2")
		t.eq(data.diamonds, 7, "1 + 2 elmas harcandı (her düğüm sonrakini pahalılaştırır)")
		rejects(t, data, { kind = "refundNode", id = "wealth_s1" }, ctx, "disconnected")
		t.ok((apply(data, { kind = "refundNode", id = "wealth_s2" }, ctx)), "uç düğüm iadesi")
		t.eq(data.diamonds, 9, "elmas geri")
		t.ok((apply(data, { kind = "resetTree" }, ctx)), "ilk sıfırlama bedava")
		t.eq(data.diamonds, 10, "hepsi geri")
		t.eq(#data.progression.nodes, 0, "boş")
		-- depo taşıyacaksa ret: bakım kümesi depo düğümleri + dolu depo
		local d2, c2 = setup(2, 1e15)
		d2.progression.nodes = { "care_s1", "care_s2", "care_s3" }
		local e = PawTree.effects(CafeSave.toMap(d2.progression.nodes))
		local cap = Progression.storageSlots(0, e)
		for i = 1, Progression.catSlots(0, e) + cap do
			table.insert(d2.cats, { uid = "c" .. i, catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 5, friendshipXp = 0, slot = if i <= Progression.catSlots(0, e) then i else nil })
		end
		rejects(t, d2, { kind = "resetTree" }, c2, "storage_full")
		rejects(t, d2, { kind = "refundNode", id = "care_s3" }, c2, "storage_full")
	end)

	t.test("moveCat, sellCat: doğrulamalı taşıma ve satış", function()
		local data, ctx = setup(1, 0)
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		table.insert(data.cats, { uid = "c2", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 })
		rejects(t, data, { kind = "moveCat", uid = "c1", to = "moon" }, ctx, "bad_action")
		rejects(t, data, { kind = "moveCat", uid = "c9", to = "cafe" }, ctx, "not_found")
		rejects(t, data, { kind = "moveCat", uid = "c1", to = "cafe" }, ctx, "already_in_cafe")
		t.ok((apply(data, { kind = "moveCat", uid = "c2", to = "cafe" }, ctx)), "kafeye")
		t.ok((apply(data, { kind = "moveCat", uid = "c1", to = "storage" }, ctx)), "depoya")
		local ok, _, events = apply(data, { kind = "sellCat", uid = "c1" }, ctx)
		t.ok(ok, "satıldı")
		t.eq(data.cash, hasEvent(events, "cat_sold").price, "fiyat Cash'e")
		rejects(t, data, { kind = "sellCat", uid = "c2" }, ctx, "last_cat")
	end)

	t.test("petCat: kafedeki kedi, 30 sn bekleme, başkasının kafesi; gelir ×1.2", function()
		local data, ctx = setup(1, 0)
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		table.insert(data.cats, { uid = "c2", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 })
		rejects(t, data, { kind = "petCat", uid = "c2" }, ctx, "not_found") -- depodaki kedi sevilemez
		local IncomeTick = require("../src/shared/IncomeTick")
		local before = IncomeTick.rate(data, ctx)
		t.ok((apply(data, { kind = "petCat", uid = "c1" }, ctx)), "sevildi")
		t.ok(math.abs(IncomeTick.rate(data, ctx) - before * Income.PET_MULTIPLIER) < 1e-9, "×1.2")
		rejects(t, data, { kind = "petCat", uid = "c1" }, ctx, "cooldown")
		ctx.now += Income.PET_SECONDS
		t.eq(IncomeTick.rate(data, ctx), before, "30 sn sonra biter")
		-- başkasının kedisi: sayaç sahibinin oturumunda
		local other, otherCtx = setup(2, 0)
		table.insert(other.cats, { uid = "c7", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		ctx.target = { data = other, session = otherCtx.session }
		t.ok((apply(data, { kind = "petCat", uid = "c7" }, ctx)), "başkasının kedisi")
		t.eq(otherCtx.session.petted.c7, ctx.now, "sahibin oturumunda")
	end)

	t.test("serveCustomer ve claimTip: pencere doğrulaması, tek servis, bahşiş ve memnuniyet", function()
		local data, ctx = setup(1, 0)
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		rejects(t, data, { kind = "serveCustomer", seatId = "s1" }, ctx, "no_cafe")
		local cafe = { seed = 7, sessionStart = NOW, seats = { { id = "s1", x = 1, z = 0 } }, history = { { t = NOW, star = 1, seatCount = 1 } } }
		ctx.session.cafe = cafe
		local visit = CafeCustomers.visitsBetween(cafe, NOW, NOW + 600)[1]
		ctx.now = visit.arrive
		rejects(t, data, { kind = "serveCustomer", seatId = "s1" }, ctx, "no_customer") -- pencereden önce
		ctx.now = visit.windowStart + 2
		t.ok((apply(data, { kind = "serveCustomer", seatId = "s1" }, ctx)), "servis")
		t.eq(data.stats.customersServed, 1, "sayaç")
		rejects(t, data, { kind = "serveCustomer", seatId = "s1" }, ctx, "already_served")
		rejects(t, data, { kind = "claimTip", seatId = "s1" }, ctx, "no_tip") -- ödeme anından önce
		ctx.now = visit.payAt
		local ok, _, events = apply(data, { kind = "claimTip", seatId = "s1" }, ctx)
		t.ok(ok, "bahşiş")
		local tip = hasEvent(events, "tip")
		t.ok(tip.amount >= 1 and data.cash == tip.amount, "Cash")
		t.eq(tip.notable, "tip", "notable")
		t.eq(data.cafe.satisfactionCount, 1, "memnuniyet sayacı")
		rejects(t, data, { kind = "claimTip", seatId = "s1" }, ctx, "already_tipped")
	end)

	t.test("login + görevler: setler üretilir, giriş ödülü, başlangıç zinciri sırayla alınır, ödüller", function()
		local data, ctx = setup(1, 0)
		local ok, _, events = apply(data, { kind = "login" }, ctx)
		t.ok(ok, "giriş")
		t.ok(data.quests.starter and data.quests.daily and data.quests.weekly, "setler")
		t.eq(data.quests.daily.period, Quests.dayNumber(NOW), "gün")
		t.ok(hasEvent(events, "daily_ready") ~= nil, "günlük ödül hatırlatması (S4.3)")
		t.eq(data.boxState.starTreats, 0, "girişte ödül yok (claimDaily ile)")
		rejects(t, data, { kind = "claimQuest", set = "starter", index = 1 }, ctx, "not_ready")
		rejects(t, data, { kind = "claimQuest", set = "moon", index = 1 }, ctx, "bad_action")
		local _, _, opened = apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(hasEvent(opened, "quest_ready") ~= nil, "görev hazır olayı")
		local xp, treats = data.progression.xp, data.boxState.starTreats
		local ok2, _, claimed = apply(data, { kind = "claimQuest", set = "starter", index = 1 }, ctx)
		t.ok(ok2, "ilk görev alındı")
		t.eq(hasEvent(claimed, "quest_complete").notable, "quest_complete", "notable")
		t.eq(data.progression.xp, xp + Progression.XP.quest, "görev XP")
		t.eq(data.boxState.starTreats, treats + 50, "ödül: +50 Star Treat")
		rejects(t, data, { kind = "claimQuest", set = "starter", index = 1 }, ctx, "not_ready")
		rejects(t, data, { kind = "claimQuestBonus", set = "daily" }, ctx, "not_ready")
		t.ok((apply(data, { kind = "rerollQuest", index = 1 }, ctx)), "günlük değiştirme")
		rejects(t, data, { kind = "rerollQuest", index = 1 }, ctx, "not_ready")
	end)

	t.test("çevrimdışı: login bekleyen kazancı hesaplar, claimOffline bir kez öder", function()
		local data, ctx = setup(1, 0)
		table.insert(data.cats, { uid = "c1", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		data.lastSeen = NOW - 3600
		local _, _, events = apply(data, { kind = "login" }, ctx)
		local ready = hasEvent(events, "offline_ready")
		t.ok(ready ~= nil, "bekleyen kazanç")
		t.eq(ready.amount, math.floor(10 * 1.03 * 3600 * Income.OFFLINE_RATE), "1 sa × 10/s × başlangıç dekoru %3 × %50")
		t.eq(data.lastSeen, NOW, "lastSeen güncel")
		local cash = data.cash
		t.ok((apply(data, { kind = "claimOffline" }, ctx)), "alındı")
		t.eq(data.cash, cash + ready.amount, "ödendi")
		rejects(t, data, { kind = "claimOffline" }, ctx, "nothing")
	end)

	t.test("deterministik ve güvenli: aynı tohumla 300 kutu aynı sonuç; Cash asla negatif, uid benzersiz", function()
		local function run(seed)
			local data, ctx = setup(seed, 0)
			apply(data, { kind = "login" }, ctx)
			local tiers = {}
			for i = 1, 300 do
				data.cash += 50
				ctx.now = NOW + i * 5
				local ok, _, events = apply(data, { kind = "openBox", box = "basic" }, ctx)
				if ok then
					table.insert(tiers, hasEvent(events, "box_opened").result.tier)
				end
				t.ok(data.cash >= 0, "Cash negatif değil")
			end
			local seen = {}
			for _, c in data.cats do
				t.ok(not seen[c.uid], "uid benzersiz")
				seen[c.uid] = true
			end
			return tiers, data
		end
		local a, da = run(77)
		local b, db = run(77)
		t.eq(#a, #b, "açılış sayısı")
		for i = 1, #a do
			t.eq(a[i], b[i], "basamak " .. i)
		end
		t.ok(deepEqual(da, db), "aynı son veri")
	end)
	t.test("sellCats, setAutoSell, otomatik satış, moveDecor (Mac, 2026-09-27)", function()
		local CatCatalog = require("../src/shared/CatCatalog")
		local Decor = require("../src/shared/Decor")
		-- toplu satış: bulunamayan atlanır, son kedi satılmaz, fiyatlar toplanır
		local data, ctx = setup(1, 0)
		for i = 1, 3 do
			table.insert(data.cats, { uid = "c" .. i, catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 })
		end
		local ok, _, events = apply(data, { kind = "sellCats", uids = { "c1", "c9", "c2", "c3" } }, ctx)
		t.ok(ok, "toplu satış")
		t.eq(#data.cats, 1, "son kedi kaldı")
		t.eq(hasEvent(events, "cats_sold").count, 2, "iki kedi satıldı")
		t.eq(data.cash, hasEvent(events, "cats_sold").price, "toplam fiyat Cash'e")
		rejects(t, data, { kind = "sellCats", uids = { "c3" } }, ctx, "last_cat")
		-- ayar: yalnızca izinli nadirlikler, tekrarsız
		t.ok((apply(data, { kind = "setAutoSell", tiers = { "Common", "Mythic", "Common", "Rare" } }, ctx)), "ayar")
		t.eq(#data.settings.autoSell, 2, "Mythic ve tekrar atıldı")
		-- otomatik satış: Index'teki, mutasyonsuz, seçili nadirlik → saklanmaz, Cash'e
		local d2, c2 = setup(3, 1e12)
		for _, cat in CatCatalog.CATS do
			table.insert(d2.index, cat.id)
		end
		d2.onboarding.boxes = 5
		d2.settings.autoSell = table.clone(CafeSave.AUTO_SELL_TIERS)
		local soldSeen = 0
		for i = 1, 30 do
			c2.now = NOW + i * 600
			local before, catsBefore = d2.cash, #d2.cats
			local okOpen, _, ev = apply(d2, { kind = "openBox", box = "basic" }, c2)
			t.ok(okOpen, "kutu " .. i)
			local opened = hasEvent(ev, "box_opened")
			if opened.autoSold then
				soldSeen += 1
				t.eq(#d2.cats, catsBefore, "satılan kedi saklanmadı")
				t.ok(d2.cash - (before - (Boxes.price("basic") :: number)) == opened.soldFor, "satış fiyatı Cash'e")
				t.ok(opened.result.mutation == "none", "mutasyonlu satılmaz")
			else
				local swept = hasEvent(ev, "auto_sold")
				t.eq(#d2.cats, catsBefore + 1 - (if swept then swept.count else 0), "satılmayan saklandı")
			end
		end
		t.ok(soldSeen > 20, "çoğu otomatik satıldı: " .. soldSeen)
		-- ayar açılınca depodaki eşleşen kediler hemen satılır; kafedekiler, mutasyonlu ve birleştirilmiş kalır
		local d4, c4 = setup(1, 0)
		local common = nil
		for _, cat in CatCatalog.CATS do
			if cat.tier == "Common" then
				common = cat.id
				break
			end
		end
		d4.cats = {
			{ uid = "k1", catId = common, size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 },
			{ uid = "k2", catId = common, size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 },
			{ uid = "k3", catId = common, size = 1, mutation = "golden", fuseLevel = 1, friendshipXp = 0 },
			{ uid = "k4", catId = common, size = 1, mutation = "none", fuseLevel = 2, friendshipXp = 0 },
			{ uid = "k5", catId = common, size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0 },
		}
		local okSet, _, evSet = apply(d4, { kind = "setAutoSell", tiers = { "Common" } }, c4)
		t.ok(okSet, "ayar açıldı")
		t.eq(hasEvent(evSet, "auto_sold").count, 2, "depodaki iki sade kedi satıldı")
		t.eq(#d4.cats, 3, "kafe, mutasyonlu ve birleştirilmiş kaldı")
		t.ok(d4.cash > 0, "satış Cash'e")
		-- taşıma: geçerli hücreye taşınır, geçersizde yerinde kalır
		local d3, c3 = setup(1, 0)
		d3.cafe.layout = CafeSave.copy(Decor.DEFAULT_LAYOUT)
		t.ok((apply(d3, { kind = "moveDecor", index = 1, x = 10, z = 4, rot = 1 }, c3)), "taşındı")
		local moved = d3.cafe.layout[#d3.cafe.layout]
		t.eq(moved.item, "table_2", "aynı parça")
		t.eq(moved.x, 10, "yeni x")
		rejects(t, d3, { kind = "moveDecor", index = 1, x = 0, z = 18, rot = 0 }, c3, "reserved")
		rejects(t, d3, { kind = "moveDecor", index = #d3.cafe.layout + 1, x = 3, z = 3, rot = 0 }, c3, "not_found")
	end)
	t.test("özellik ipuçları: koşul, görüldü, hepsini kapat (Mac, 2026-09-30)", function()
		local FeatureTips = require("../src/shared/FeatureTips")
		local data, ctx = setup(1, 0)
		t.eq(FeatureTips.next(data, { canTier = false, dailyReady = false }), nil, "koşul yoksa ipucu yok")
		t.eq(FeatureTips.next(data, { canTier = false, dailyReady = true }).id, "daily", "günlük hediye")
		t.ok((apply(data, { kind = "tipSeen", id = "daily" }, ctx)), "görüldü")
		t.eq(FeatureTips.next(data, { canTier = true, dailyReady = true }).id, "cafe_tier", "sıradaki")
		rejects(t, data, { kind = "tipSeen", id = "yok" }, ctx, "bad_action")
		t.ok((apply(data, { kind = "hideTips" }, ctx)), "kapat")
		t.eq(FeatureTips.next(data, { canTier = true, dailyReady = true }), nil, "kapalıyken yok")
	end)
	t.test("setCafeTheme: yalnızca Café Themes pass'iyle, 0–10 (Mac, 2026-09-29)", function()
		local data, ctx = setup(1, 0)
		rejects(t, data, { kind = "setCafeTheme", theme = 5 }, ctx, "not_owned")
		ctx.passes = { themes = true } :: any
		t.ok((apply(data, { kind = "setCafeTheme", theme = 7 }, ctx)), "tema seçildi")
		t.eq(data.settings.cafeTheme, 7, "kayıtta")
		rejects(t, data, { kind = "setCafeTheme", theme = 11 }, ctx, "bad_action")
		t.ok((apply(data, { kind = "setCafeTheme", theme = 0 }, ctx)), "basamağın teması")
		t.eq(data.settings.device, "", "cihaz seçilmemiş")
		t.ok((apply(data, { kind = "setDevice", device = "phone" }, ctx)), "telefon seçildi")
		t.eq(data.settings.device, "phone", "cihaz kaydedildi")
		rejects(t, data, { kind = "setDevice", device = "console" }, ctx, "bad_action")
		t.eq(data.settings.cafeTheme, 0, "sıfır")
	end)
	t.test("equipBest: kafe yuvalarına en değerli kediler (Mac, 2026-09-27)", function()
		local data, ctx = setup(1, 0)
		table.insert(data.cats, { uid = "c1", catId = "tabby_orange", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = 1 })
		table.insert(data.cats, { uid = "c2", catId = "persian_white", size = 1, mutation = "none", fuseLevel = 5, friendshipXp = 0 })
		local ok, _, events = apply(data, { kind = "equipBest" }, ctx)
		t.ok(ok, "equipBest")
		t.ok(hasEvent(events, "cats_equipped") ~= nil, "olay")
		local inCafe = 0
		for _, cat in data.cats do
			if cat.slot then
				inCafe += 1
			end
		end
		t.eq(inCafe, 2, "iki kedi de kafede (yuva yeterli)")
	end)
end
