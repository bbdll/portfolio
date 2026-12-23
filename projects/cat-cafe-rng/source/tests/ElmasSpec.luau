-- S5 Elmas, Pati Ağacı, aksesuarlar: altın listeler, ağaç bağlılığı, iade kopukluğu, elmas kaynakları,
-- aksesuar gelir katmanı ve kayıt onarımı.
local Accessories = require("../src/shared/Accessories")
local CafeSave = require("../src/shared/CafeSave")
local Diamonds = require("../src/shared/Diamonds")
local GameActions = require("../src/shared/GameActions")
local IncomeTick = require("../src/shared/IncomeTick")
local PawTree = require("../src/shared/PawTree")
local Progression = require("../src/shared/Progression")
local Strings = require("../src/shared/Strings")

local NOW = 1_790_000_000

local function setup()
	local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
	local ctx = { now = NOW, random = function()
		return 0.5
	end, session = GameActions.newSession(), userId = 1, star = 1 }
	return data, ctx
end

local function cat(uid: string, slot: number?)
	return { uid = uid, catId = "persian_white", size = 1, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = slot }
end

return function(t)
	t.test("PawTree altın liste: küme sırası, 150–220 düğüm, kimlikler tekil ve yapıdan türetilmiş", function()
		local clusters = { "luck", "wealth", "speed", "care", "customers", "fusion", "mutation", "index" }
		for i, id in clusters do
			t.eq(PawTree.CLUSTERS[i].id, id, "küme " .. i)
		end
		t.ok(#PawTree.NODES >= 150 and #PawTree.NODES <= 220, "düğüm sayısı " .. #PawTree.NODES)
		t.eq(PawTree.NODES[1].id, "start", "ilk start")
		t.eq(PawTree.NODES[2].id, "luck_s1", "ilk küme düğümü")
		t.eq(PawTree.NODES[#PawTree.NODES].id, "bridge_index", "son köprü")
		local seen = {}
		local kinds = {}
		for _, node in PawTree.NODES do
			t.ok(not seen[node.id], "tekil " .. node.id)
			seen[node.id] = true
			kinds[node.kind] = (kinds[node.kind] or 0) + 1
			t.ok(math.abs(node.x) <= 1000 and math.abs(node.y) <= 1000, "düzlem " .. node.id)
			t.ok(node.name == nil or Strings.TEXT[node.name] ~= nil or node.kind == "start", "ad " .. node.id)
			t.eq(node.cost, PawTree.COST[node.kind], "bedel " .. node.id)
		end
		t.eq(kinds.keystone, 8, "keystone")
		t.eq(kinds.notable, 32, "notable")
		for _, cluster in PawTree.CLUSTERS do
			local plus, minus = false, false
			for _, v in cluster.keystone.effect do
				plus = plus or v > 0
				minus = minus or v < 0
			end
			t.ok(plus and minus, "keystone artı + eksi: " .. cluster.id)
		end
	end)

	t.test("PawTree bağlılık: bağlar iki yönlü, her düğüm start'a ulaşır; iade kopukluğu", function()
		for _, node in PawTree.NODES do
			for _, other in node.links do
				local o = PawTree.node(other)
				t.ok(o ~= nil and table.find((o :: any).links, node.id) ~= nil, "iki yönlü " .. node.id .. "↔" .. other)
			end
		end
		local seen, queue = { start = true }, { "start" }
		while #queue > 0 do
			for _, other in (PawTree.node(table.remove(queue)) :: any).links do
				if not seen[other] then
					seen[other] = true
					table.insert(queue, other)
				end
			end
		end
		for _, node in PawTree.NODES do
			t.ok(seen[node.id], "ulaşılır " .. node.id)
		end
		local nodes = { wealth_s1 = true, wealth_s2 = true, wealth_a1 = true }
		t.ok(not PawTree.canRefund(nodes, "wealth_s1"), "orta düğüm koparır")
		t.ok(not PawTree.canRefund(nodes, "wealth_s2"), "dal düğümü koparır")
		t.ok(PawTree.canRefund(nodes, "wealth_a1"), "uç düğüm")
		t.ok(not PawTree.canRefund(nodes, "start"), "start iade edilmez")
		-- köprüyle halka: iki yoldan bağlı düğüm iade edilebilir
		t.eq(select(2, PawTree.canAllocate({}, "wealth_s2", 99, 99)), "not_adjacent", "komşuluk")
		t.eq(select(2, PawTree.canAllocate({}, "luck_s1", 99, 10)), "locked", "şans kümesi seviye kapısı")
	end)

	t.test("PawTree etkileri: tüm ağaç tavanlarda, keystone eksisi negatife düşürmez; eski düğüm iadesi", function()
		local all = {}
		for _, node in PawTree.NODES do
			all[node.id] = true
		end
		local e = PawTree.effects(all)
		t.ok(e.fuseBonusChance <= PawTree.MAX_FUSE_BONUS and e.tipBonus <= PawTree.MAX_TIP_BONUS, "tavanlar")
		t.eq(e.lureNodes, 3, "3 cezbetme düğümü (eski ağaçla aynı)")
		t.eq(e.extraSpots, 1, "1 ek kutu yeri")
		t.eq(e.slots, 4, "chonky love")
		t.ok(e.zoomies, "zoomies")
		local only = PawTree.effects({ luck_k1 = true })
		t.eq(only.incomeSkill, 0, "eksi 0'da kalır")
		local kept, refund = PawTree.migrateLegacy({ "purr_profits_1", "golden_bowl", "wealth_s1" })
		t.eq(refund, 5, "1 + 4 puan")
		t.eq(#kept, 1, "yeni düğüm kalır")
	end)

	t.test("Diamonds: kaynaklar ve GameActions olayları (yeni tür, rebirth, eski ağaç iadesi)", function()
		t.eq(Diamonds.forSpecies("Legendary"), 1, "Legendary 1")
		t.eq(Diamonds.forSpecies("Common"), 0, "Common kilometre taşından")
		t.eq(Diamonds.forRebirth(1), 12, "R1")
		t.eq(Diamonds.forLevels(4, 11), 7, "seviye başına 1")
		t.eq(Diamonds.forLevels(30, 36), 2, "30. seviyeden sonra her 3 seviyede bir")
		t.eq(Diamonds.forIndex(24, 25), 2, "25 tür")
		t.eq(Diamonds.forIndex(25, 49), 0, "taş yok")
		t.eq(Diamonds.add(3, -10), 0, "negatif olmaz")
		local data, ctx = setup()
		data.progression.nodes = { "purr_profits_1", "purr_profits_2" }
		local ok, _, events = GameActions.apply(data, { kind = "login" }, ctx)
		t.ok(ok, "login")
		t.eq(data.diamonds, 2, "eski ağaç iadesi")
		t.eq(#data.progression.nodes, 0, "eski düğümler çıktı")
		local found = false
		for _, ev in events do
			found = found or (ev.kind == "diamonds_changed" and ev.source == "legacy" and ev.delta == 2)
		end
		t.ok(found, "olay")
		for i = 1, 24 do
			table.insert(data.index, ("aa%02d"):format(i)) -- sıralı sahte türler (gerçeklerden önce)
		end
		ok = GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(ok and data.diamonds == 4, "25. tür kilometre taşı → +2 elmas")
		data.cash = Progression.rebirthCost(0)
		local okR, _, evR = GameActions.apply(data, { kind = "rebirth" }, ctx)
		t.ok(okR, "rebirth")
		local fromRebirth = 0
		for _, ev in evR do
			if ev.kind == "diamonds_changed" and ev.source == "rebirth" then
				fromRebirth += ev.delta
			end
		end
		t.eq(fromRebirth, 12, "rebirth elması")
	end)

	t.test("Accessories: altın liste, yalnızca elmas, giy/taşı/çıkar, gelir katmanı ve satınca envantere dönüş", function()
		t.eq(#Accessories.ITEMS, 32, "32 aksesuar")
		t.eq(Accessories.ITEMS[1].id, "strawberry_beret", "ilk")
		t.eq(Accessories.ITEMS[32].id, "phoenix_wings", "son")
		for i, slot in Accessories.SLOTS do
			t.eq(CafeSave.ACCESSORY_SLOTS[i], slot, "yuva " .. slot)
		end
		for _, item in Accessories.ITEMS do
			t.ok(Strings.TEXT["acc_" .. item.id] ~= nil, "ad " .. item.id)
			t.ok(table.find(Accessories.SLOTS, item.slot) ~= nil and Accessories.RARITY[item.rarity] ~= nil, "yuva/nadirlik " .. item.id)
		end
		local data, ctx = setup()
		table.insert(data.cats, cat("c1", 1))
		table.insert(data.cats, cat("c2", 2))
		table.insert(data.cats, cat("c3", nil))
		local base = IncomeTick.rate(data, ctx)
		local _, r = GameActions.apply(data, { kind = "buyAccessory", id = "royal_crown" }, ctx)
		t.eq(r, "not_enough_diamonds", "elmas şartı")
		data.diamonds = 200
		t.ok((GameActions.apply(data, { kind = "buyAccessory", id = "royal_crown" }, ctx)), "alındı")
		t.eq(data.diamonds, 50, "150 elmas")
		_, r = GameActions.apply(data, { kind = "equipAccessory", id = "royal_crown", uid = "c1", slot = "face" }, ctx)
		t.eq(r, "wrong_slot", "yuva")
		t.ok((GameActions.apply(data, { kind = "equipAccessory", id = "royal_crown", uid = "c1", slot = "head" }, ctx)), "giydi")
		t.ok(math.abs(IncomeTick.rate(data, ctx) - base * 1.2) < 1e-9, "c1 geliri ×1.4 (iki kediden biri) → toplam ×1.2")
		t.ok((GameActions.apply(data, { kind = "equipAccessory", id = "royal_crown", uid = "c2", slot = "head" }, ctx)), "taşındı")
		t.eq(data.accessories.worn.c1, nil, "c1'den çıktı")
		t.eq(Accessories.available(data.accessories :: any, "royal_crown"), 0, "giyili")
		t.eq(Accessories.catBonus({ head = "royal_crown", face = "galaxy_eyepatch", neck = "rainbow_ruff" }), Accessories.MAX_CAT_BONUS, "kedi tavanı")
		t.ok((GameActions.apply(data, { kind = "sellCat", uid = "c2" }, ctx)), "sat")
		t.eq(data.accessories.worn.c2, nil, "giyim düştü")
		t.eq(Accessories.available(data.accessories :: any, "royal_crown"), 1, "envantere döndü")
		_, r = GameActions.apply(data, { kind = "unequipAccessory", uid = "c1", slot = "head" }, ctx)
		t.eq(r, "nothing", "boş yuva")
	end)

	t.test("S5.4 ritim ve Şanslı Pati: ilk 6 saatte her 12. kutu ≥ Rare, her 60. ≥ Epic; 2/4/6. saatte Legendary", function()
		local Onboarding = require("../src/shared/Onboarding")
		t.eq(Onboarding.rhythmTier(10, 0), nil, "11. kutu değil")
		t.eq(Onboarding.rhythmTier(11, 100), "Rare", "12. kutu")
		t.eq(Onboarding.rhythmTier(59, 100), "Epic", "60. kutu")
		t.eq(Onboarding.rhythmTier(23, 6 * 3600 - 1), "Rare", "6 saate kadar")
		t.eq(Onboarding.rhythmTier(23, 6 * 3600), nil, "6 saatten sonra yok")
		t.eq(Onboarding.luckyMoment({}, 3600), nil, "1. saatte yok")
		t.eq(Onboarding.luckyMoment({}, 2 * 3600), "lucky_2h", "2. saat")
		t.eq(Onboarding.luckyMoment({ lucky_2h = true }, 5 * 3600), "lucky_4h", "sırayla")
		local data, ctx = setup()
		GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx) -- başlangıç kutusu
		data.playSeconds = 2 * 3600
		data.onboarding.boxes = 50 -- başlangıç garantileri geride
		data.cash = 1000
		ctx.now += 100
		local ok, _, events = GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(ok, "açıldı")
		local ev
		for _, e in events do
			if e.kind == "box_opened" then
				ev = e
			end
		end
		t.eq(ev.guarantee, "lucky_2h", "olayda kimlik")
		t.eq(ev.hype, 3, "en büyük kutlama")
		t.ok(ev.result.tier ~= "Common" and ev.result.tier ~= "Uncommon" and ev.result.tier ~= "Rare" and ev.result.tier ~= "Epic", "en az Legendary: " .. ev.result.tier)
		t.ok(table.find(data.onboarding.consumed, "lucky_2h") ~= nil, "bir kez")
	end)

	t.test("S5.4 petler kutudan: ilki 20. kutuda garanti, sonrakiler sırayla şansla; oyuncu takar, gelir +%15", function()
		local Pets = require("../src/shared/Pets")
		local save = { owned = {} }
		t.eq(Pets.rollDrop(save, 19, 0), nil, "19. kutu değil")
		t.eq((Pets.rollDrop(save, 20, 0.99) :: any).id, "mochi", "20. kutuda garanti")
		save.owned = { "mochi" }
		t.eq(Pets.rollDrop(save, 21, 1 / 600 + 1e-9), nil, "şans dışı")
		t.eq((Pets.rollDrop(save, 21, 0) :: any).id, "clover_bunny", "sıradaki")
		local data, ctx = setup()
		table.insert(data.cats, cat("c1", 1))
		GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx) -- başlangıç kutusu
		data.cats = { cat("c1", 1) }
		data.index = {}
		local base = IncomeTick.rate(data, ctx)
		data.onboarding.boxes = 19
		data.cash = 1000
		ctx.now += 100
		local ok, _, events = GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		t.ok(ok, "20. kutu")
		local found = false
		for _, ev in events do
			found = found or (ev.kind == "pet_found" and ev.id == "mochi")
		end
		t.ok(found, "pet_found olayı")
		t.eq(data.pets.equipped, nil, "otomatik takılmaz")
		t.ok((GameActions.apply(data, { kind = "equipPet", id = "mochi" }, ctx)), "oyuncu takar")
		data.cats = { cat("c1", 1) }
		data.index = {}
		t.ok(math.abs(IncomeTick.rate(data, ctx) - base * 1.15) < 1e-9, "+%15")
		local _, r = GameActions.apply(data, { kind = "equipPet", id = "sun_dragon" }, ctx)
		t.eq(r, "not_owned", "sahip olunmayan takılmaz")
		-- Divine her oyuncu için, Celestial/Unique bağımlılar için; envanterde "1 in N"
		t.eq(Pets.get("aurora_lynx").oneIn, 15000, "Divine 1/15000")
		t.eq(Pets.get("celestial_whale").oneIn, 250000, "Celestial 1/250000")
		t.ok( Pets.get("pawsocks_phoenix").oneIn >= 1000000, "Celestial/Unique çok nadir")
		local HudModel = require("../src/shared/HudModel")
		local list = HudModel.pets(data)
		t.eq(#list, #Pets.PETS + #Pets.PASS_PETS, "hepsi listede (Starter Paws peti dahil)")
		t.ok(list[1].owned and string.find(list[1].oddsText, "Guaranteed on box 20") ~= nil, "Mochi garanti metni")
		t.ok(string.find(list[2].oddsText, "1 in 600 per box") ~= nil, "Clover Bunny 1 in 600: " .. list[2].oddsText)
		t.ok(string.find(list[7].oddsText, "Drops after Sun Dragon") ~= nil, "sıra şartı")
	end)

	t.test("S5.5 bağlılık: kombo, duyuru, çevrimdışı sürpriz, sunucu hedefi, ziyaret, vitrin, sezon peti, hedefler", function()
		local Hooks = require("../src/shared/Hooks")
		local Pets = require("../src/shared/Pets")
		local HudModel = require("../src/shared/HudModel")
		-- kombo
		local c = Hooks.comboAfter(nil, 100, 3)
		c = Hooks.comboAfter(c, 105, 3)
		t.eq(c.count, 2, "seri sürer")
		t.eq(Hooks.comboAfter(c, 200, 3).count, 1, "ara verince sıfır")
		t.eq(Hooks.comboLuck(1000), Hooks.COMBO_MAX, "tavan")
		-- sürpriz
		t.eq(Hooks.offlineSurprise(600, 0), nil, "kısa yokluk yok")
		t.eq((Hooks.offlineSurprise(7200, 0.1) :: any).boxes.cozy, 1, "Cozy")
		t.eq((Hooks.offlineSurprise(7200, 0.9) :: any).diamonds, 3, "elmas")
		local data, ctx = setup()
		GameActions.apply(data, { kind = "openBox", box = "basic" }, ctx)
		data.lastSeen = ctx.now - 7200
		ctx.now += 7200
		local ok, _, events = GameActions.apply(data, { kind = "login" }, ctx)
		local surprised = false
		for _, ev in events do
			surprised = surprised or ev.kind == "offline_surprise"
		end
		t.ok(ok and surprised, "girişte sürpriz")
		-- sunucu hedefi
		ctx.serverBoxes = 600
		t.ok((GameActions.apply(data, { kind = "claimServerGift", tier = 1 }, ctx)), "500 kutu hediyesi")
		local _, r = GameActions.apply(data, { kind = "claimServerGift", tier = 1 }, ctx)
		t.eq(r, "already_claimed", "saatte bir")
		_, r = GameActions.apply(data, { kind = "claimServerGift", tier = 2 }, ctx)
		t.eq(r, "not_reached", "2000'e ulaşmadı")
		-- ziyaret
		_, r = GameActions.apply(data, { kind = "visitCafe", userId = 7 }, ctx)
		t.eq(r, "bad_action", "sunucu doğrulaması şart")
		ctx.visitedUserId = 7
		t.ok((GameActions.apply(data, { kind = "visitCafe", userId = 7 }, ctx)), "ziyaret hediyesi")
		_, r = GameActions.apply(data, { kind = "visitCafe", userId = 7 }, ctx)
		t.eq(r, "already_claimed", "aynı arkadaş günde bir")
		-- vitrin
		local uid = data.cats[1].uid
		t.ok((GameActions.apply(data, { kind = "setShowcase", uids = { uid } }, ctx)), "vitrin")
		_, r = GameActions.apply(data, { kind = "setShowcase", uids = { "c999" } }, ctx)
		t.eq(r, "not_found", "olmayan kedi")
		-- sezon peti
		local idx = Hooks.seasonAt(0, #Pets.SEASONAL)
		t.eq(idx, 1, "ilk sezon")
		t.eq((Pets.rollSeasonal({ owned = {} }, 1, 0, 3000) :: any).id, "sakura_kitsune", "sezon peti")
		t.eq(Pets.rollSeasonal({ owned = { "sakura_kitsune" } }, 1, 0, 3000), nil, "bir kez")
		-- hedefler ve yarın
		local goals = HudModel.goals(data, ctx :: any)
		local ids = {}
		for _, g in goals do
			ids[g.id] = true
			t.ok(type(g.text) == "string" and #g.text > 0, "metin " .. g.id)
		end
		t.ok(ids.rhythm and ids.pity_Epic and ids.next_pet and ids.lucky_hour, "temel hedefler")
		t.ok(#HudModel.dailyPreview(data, ctx.now).text > 0, "yarın önizlemesi")
		ctx.session.combo = { count = 12, lastAt = ctx.now }
		t.eq(HudModel.build(data, ctx :: any).comboText, "×12 combo · +11% luck", "Cash altı kombo satırı")
	end)

	t.test("S5.6 oynama süresi: basamaklar, 30. dakikada AUTO kalıcı, sonraki oturumda büyük hediye; Starter Paws peti", function()
		local PlaytimeRewards = require("../src/shared/PlaytimeRewards")
		local Passes = require("../src/shared/Passes")
		local HudModel = require("../src/shared/HudModel")
		local data, ctx = setup()
		ctx.session.joinedAt = ctx.now
		local _, r = GameActions.apply(data, { kind = "claimPlaytime", step = 1 }, ctx)
		t.eq(r, "not_ready", "1 dk dolmadı")
		ctx.now += 60
		t.ok((GameActions.apply(data, { kind = "claimPlaytime", step = 1 }, ctx)), "1. dk")
		_, r = GameActions.apply(data, { kind = "claimPlaytime", step = 1 }, ctx)
		t.eq(r, "already_claimed", "bir kez")
		t.eq(HudModel.playtime(data, ctx :: any).step, 2, "sıradaki 3. dk")
		ctx.now += 29 * 60
		local ok, _, events = GameActions.apply(data, { kind = "claimPlaytime", step = #PlaytimeRewards.STEPS }, ctx)
		t.ok(ok, "30. dk")
		t.ok(table.find(data.claims, "auto_unlock") ~= nil, "AUTO kalıcı")
		t.ok(events[#events].autoUnlocked, "olay")
		t.ok(HudModel.playtime(data, ctx :: any).autoUnlocked, "HUD")
		ctx.session = GameActions.newSession() -- yeni oturum
		ctx.session.joinedAt = ctx.now
		ctx.now += 30 * 60
		GameActions.apply(data, { kind = "claimPlaytime", step = #PlaytimeRewards.STEPS }, ctx)
		t.eq(data.giftBoxes.royal, 1, "sonraki oturumda Royal")
		-- yeniden girişle kısa basamaklar aynı gün tekrar alınmaz (yayın denetimi: elmas çiftliği)
		_, r = GameActions.apply(data, { kind = "claimPlaytime", step = 1 }, ctx)
		t.eq(r, "already_claimed", "aynı gün 1. dk yeniden alınmaz")
		ctx.now += 86400
		ctx.session = GameActions.newSession()
		ctx.session.joinedAt = ctx.now
		ctx.now += 60
		t.ok((GameActions.apply(data, { kind = "claimPlaytime", step = 1 }, ctx)), "ertesi gün yeniden")
		-- Starter Paws peti
		ctx.passes = Passes.effects({ starter_paws = true }) :: any
		ok, _, events = GameActions.apply(data, { kind = "setShowcase", uids = {} }, ctx)
		t.ok(ok, "herhangi bir eylem")
		t.eq(data.pets.equipped, "scarf_kitten", "verildi ve takıldı")
		local found = false
		for _, ev in events do
			found = found or (ev.kind == "pet_found" and ev.pass)
		end
		t.ok(found, "kutlama olayı")
		local Pets = require("../src/shared/Pets")
		for _, pet in Pets.PETS do
			t.ok(pet.id ~= "scarf_kitten", "sıralı listede yok (kutudan düşmez)")
		end
	end)

	t.test("CafeSave: elmas ve aksesuar onarımı (olmayan kedi, fazla giyim, bozuk sayı)", function()
		local raw = CafeSave.default(NOW, { startingCash = 0 } :: any) :: any
		raw.diamonds = -5
		raw.cats = { cat("c1", 1) }
		raw.accessories = { owned = { halo = 1, bad = "x" }, worn = { c1 = { head = "halo", face = "halo" }, c9 = { head = "halo" } } }
		local rules = {
			startingCash = 0, maxCafeSlots = 24, maxFuse = 5, maxStarTreats = 10000,
			storageCapacity = function()
				return 50
			end,
			isKnownCat = function()
				return true
			end,
			isKnownMutation = function()
				return true
			end,
			upgradeMax = function()
				return 10
			end,
			validateQuestSet = function()
				return true
			end,
		}
		local data, fixes = CafeSave.reconcile(raw, NOW, rules :: any)
		t.eq(data.diamonds, 0, "negatif elmas")
		t.eq(data.accessories.owned.halo, 1, "sahip")
		t.eq(data.accessories.owned.bad, nil, "bozuk sayı")
		t.eq(data.accessories.worn.c1.head, "halo", "ilk yuva")
		t.eq(data.accessories.worn.c1.face, nil, "sahip olunandan fazla giyilmez")
		t.eq(data.accessories.worn.c9, nil, "olmayan kedi")
		t.ok(#fixes >= 3, "düzeltmeler loglandı")
	end)
end
