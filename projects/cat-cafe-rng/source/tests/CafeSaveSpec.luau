-- S2.1 CafeSave: şema, reconcile, askı, boyut (docs/tasarim/CafeSave.md; denetim S2.1 + B1).
local CafeSave = require("../src/shared/CafeSave")
local Economy = require("../src/shared/Economy")
local Strings = require("../src/shared/Strings")

local NOW = 1_790_000_000
local known = { tabby = true, calico = true, tuxedo = true }
local mutations = { none = true, golden = true, rainbow = true, galaxy = true }
local upgradeMax = { lure_speed = 6, cat_slots = 12, box_spots = 1, storage = 10 }

-- Oyuncuya göre depo: 50 + 10/seviye (+50 cozy_storage), tavan 200 (Progression.storageSlots benzeri).
local function makeRules(overrides: { [string]: any }?)
	local rules = {
		startingCash = 25,
		maxCafeSlots = 24,
		storageCapacity = function(progression)
			local level = progression.upgrades.storage or 0
			local bonus = if table.find(progression.nodes, "cozy_storage") then 50 else 0
			return 50 + 10 * level + bonus
		end,
		maxFuse = 5,
		maxStarTreats = 10000,
		isKnownCat = function(id)
			return known[id] == true
		end,
		isKnownMutation = function(id)
			return mutations[id] == true
		end,
		upgradeMax = function(id)
			return upgradeMax[id]
		end,
		validateQuestSet = function(set)
			return type(set) == "table" and type(set.kind) == "string" and type(set.quests) == "table"
		end,
	}
	for k, v in overrides or {} do
		(rules :: any)[k] = v
	end
	return rules
end
local RULES = makeRules()

local function cat(uid, catId, slot, extra: { [string]: any }?)
	local c = { uid = uid, catId = catId, size = 1.2, mutation = "none", fuseLevel = 1, friendshipXp = 0, slot = slot }
	for k, v in extra or {} do
		c[k] = v
	end
	return c
end

-- Küçük JSON kodlayıcı (boyut testi için; require yok, DataStore/HttpService benzeri).
local function encode(value: any): string
	local kind = type(value)
	if kind == "nil" then
		return "null"
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "number" then
		if value == math.floor(value) and math.abs(value) < 2 ^ 53 then
			return string.format("%d", value)
		end
		return string.format("%.17g", value)
	elseif kind == "string" then
		return '"' .. string.gsub(value, '[%c"\\]', function(ch)
			return string.format("\\u%04x", string.byte(ch))
		end) .. '"'
	elseif kind == "table" then
		if #value > 0 or next(value) == nil then
			local parts = {}
			for _, item in ipairs(value) do
				table.insert(parts, encode(item))
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for key in value do
			assert(type(key) == "string", "JSON: string olmayan anahtar " .. tostring(key))
			table.insert(keys, key)
		end
		table.sort(keys)
		local parts = {}
		for _, key in keys do
			table.insert(parts, encode(key) .. ":" .. encode(value[key]))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	error("JSON: desteklenmeyen tür " .. kind)
end

local function sameData(a, b): boolean
	return encode(a) == encode(b)
end

return function(t)
	t.test("yayın denetimi: okunamayan kayıt tespiti, makbuz listesi ve oynama süresi alanı onarımı", function()
		t.ok(not CafeSave.isUnreadable(nil), "yeni oyuncu okunabilir")
		t.ok(CafeSave.isUnreadable("bozuk"), "tablo değil")
		t.ok(CafeSave.isUnreadable({ cash = 5 }), "sürüm yok")
		t.ok(CafeSave.isUnreadable({ version = 0 / 0 }), "NaN sürüm")
		t.ok(not CafeSave.isUnreadable(CafeSave.default(NOW, RULES)), "geçerli kayıt")
		local raw = CafeSave.default(NOW, RULES) :: any
		raw.receipts = {}
		for i = 1, CafeSave.MAX_RECEIPTS + 5 do
			table.insert(raw.receipts, "r" .. i)
		end
		table.insert(raw.receipts, "r10") -- yinelenen
		table.insert(raw.receipts, 42) -- geçersiz
		raw.playtime = { day = 7, steps = { 1, 1, 3, 2.5, -1, "x" } }
		local data = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(#data.receipts, CafeSave.MAX_RECEIPTS, "makbuzlar sınırlı")
		t.eq(data.receipts[1], "r6", "en eskiler atıldı")
		t.eq(data.receipts[#data.receipts], "r105", "sıra korunur")
		t.eq(data.playtime.day, 7, "gün")
		t.eq(#data.playtime.steps, 2, "yalnızca geçerli, tekil basamaklar")
	end)

	t.test("altın liste: store adı, sürüm, alan adları", function()
		t.eq(CafeSave.STORE_NAME, "KediKafesi_Oyuncu_v1")
		t.eq(CafeSave.VERSION, 1)
		local golden = { "version", "cash", "carry", "firstJoin", "lastSeen", "playSeconds", "nextUid", "cats", "quarantine",
			"index", "boxState", "onboarding", "progression", "quests", "achievements", "cafe", "regulars", "buffs", "settings", "stats", "claims", "giftBoxes", "daily", "cosmetics", "weekly", "tutorial" }
		for i, id in golden do
			t.eq(CafeSave.FIELDS[i], id, "alan " .. i)
		end
		for i, id in { "boxesOpened", "fuses", "maxFuseLevel", "customersServed", "regularMaxHearts", "wishes", "tips" } do
			t.eq(CafeSave.STAT_FIELDS[i], id, "sayaç " .. i)
		end
		local catGolden = { "uid", "catId", "size", "mutation", "fuseLevel", "friendshipXp", "slot" }
		for i, id in catGolden do
			t.eq(CafeSave.CAT_FIELDS[i], id, "kedi alanı " .. i)
		end
		-- varsayılan kayıttaki her alan listede, listedeki her alan (slot hariç isteğe bağlı) kayıtta
		local data = CafeSave.default(NOW, RULES)
		for key in data do
			t.ok(table.find(CafeSave.FIELDS, key) ~= nil, "listede yok: " .. key)
		end
		for _, key in CafeSave.FIELDS do
			t.ok((data :: any)[key] ~= nil, "varsayılanda yok: " .. key)
		end
		t.eq(CafeSave.MAX_MONEY, Economy.MAX_MONEY, "B1 tavanı Economy ile aynı")
	end)

	t.test("yeni oyuncu varsayılanı; reconcile idempotent", function()
		local data, fixes = CafeSave.reconcile(nil, NOW, RULES)
		t.eq(#fixes, 0)
		t.eq(data.cash, 25)
		t.eq(data.firstJoin, NOW)
		t.eq(data.nextUid, 1)
		local again, fixes2 = CafeSave.reconcile(CafeSave.copy(data), NOW, RULES)
		t.eq(#fixes2, 0, "temiz kayıt düzeltme üretmez")
		t.ok(sameData(data, again), "aynı sonuç")
	end)

	t.test("dolu ve temiz kayıt aynen yüklenir; iki kez reconcile aynı sonuç", function()
		local raw = CafeSave.default(NOW - 500, RULES)
		raw.cash = 12345
		raw.cats = { cat("c1", "tabby", 1), cat("c2", "calico", nil, { mutation = "golden", fuseLevel = 3 }) }
		raw.nextUid = 3
		raw.index = { "calico", "tabby" }
		raw.progression.nodes = { "cozy_storage" }
		raw.progression.upgrades = { lure_speed = 2 }
		raw.quests.daily = { kind = "daily", quests = {} }
		raw.regulars = { reg_mila = { points = 12, giftClaimed = true } }
		raw.cafe.layout = { { item = "cushion", x = 2, z = 3, rot = 1 } }
		raw.buffs = { food = { luck = 0.5, expiresAt = NOW + 60 } }
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(#fixes, 0, "düzeltme: " .. table.concat(fixes, "; "))
		t.ok(sameData(data, raw), "kayıt değişmedi")
		local again, fixes2 = CafeSave.reconcile(CafeSave.copy(data), NOW, RULES)
		t.eq(#fixes2, 0)
		t.ok(sameData(again, data), "idempotent")
	end)

	t.test("tablo olmayan, sürümsüz ve eski sürüm kayıt sıfırlanır; gelecek sürüm algılanır", function()
		for _, bad in { "çöp", 42, {}, { version = 0 }, { version = 0 / 0 } } do
			local data, fixes = CafeSave.reconcile(bad, NOW, RULES)
			t.eq(data.cash, 25)
			t.ok(#fixes >= 1, "düzeltme notu")
		end
		t.ok(CafeSave.isFromFuture({ version = 2 }), "v2")
		t.ok(not CafeSave.isFromFuture({ version = 1 }), "v1")
		t.ok(not CafeSave.isFromFuture("x"), "tablo değil")
	end)

	t.test("sürüm yükseltme kancası: MIGRATIONS zinciri", function()
		-- geçici: v1'i v0'dan yükselten sahte göç (gerçekte v1 → v2 için yer)
		CafeSave.MIGRATIONS[0] = function(raw)
			local copy = table.clone(raw)
			copy.cash = raw.money
			copy.money = nil
			copy.version = 1
			return copy
		end
		local ok, data, fixes = pcall(CafeSave.reconcile, { version = 0.5, money = 777 }, NOW, RULES)
		CafeSave.MIGRATIONS[0] = nil
		t.ok(ok, tostring(data))
		t.ok(#fixes >= 1, "sürüm 1'den küçük: design adım 1 ile sıfırlanır")
		local _, fixes2 = CafeSave.reconcile({ version = 1, cash = 5 }, NOW, RULES)
		t.eq(#fixes2, 0)
	end)

	t.test("bozuk sayılar: NaN, sonsuz, negatif, yanlış tür, kesir onarılır", function()
		local raw = {
			version = 1,
			cash = -5,
			carry = 1.5,
			firstJoin = NOW + 999,
			lastSeen = NOW + 50, -- saat kayması
			playSeconds = 0 / 0,
			nextUid = "x",
			boxState = { opened = 12.7, sinceEpic = -3, sinceLegendary = math.huge, starTreats = 99999, lastBox = 5, lastWishAt = NOW + 10 },
			onboarding = { boxes = -1, bestRank = 500, consumed = "x" },
			progression = { xp = -10, rebirths = 2.5, respecs = "iki", upgrades = { lure_speed = 99, storage = -2, mystery = 7, cat_slots = 0 / 0 } },
			quests = { streak = -1, lastLoginDay = 1.5, daily = "bozuk", weekly = { kind = "weekly", quests = {} } },
			cafe = { satisfactionAvg = 3, satisfactionCount = -1, layout = { { item = "cushion", x = 1.7, z = 2, rot = 5 }, { x = 1 } } },
			regulars = { reg_a = { points = -5, giftClaimed = "evet" }, [3] = {} },
			buffs = { food = { luck = 9, expiresAt = NOW + 99999 } },
			settings = { musicVolume = 5, sfxVolume = -1, reducedMotion = "evet", showTips = false },
		}
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(data.cash, 0, "negatif cash")
		t.eq(data.carry, 0, "carry ≥ 1")
		t.eq(data.firstJoin, NOW, "gelecek firstJoin")
		t.eq(data.lastSeen, NOW, "saat kayması")
		t.eq(data.playSeconds, 0, "NaN")
		t.eq(data.nextUid, 1, "yanlış tür")
		t.eq(data.boxState.opened, 12)
		t.eq(data.boxState.sinceEpic, 0)
		t.eq(data.boxState.sinceLegendary, 0)
		t.eq(data.boxState.starTreats, 10000, "maxStarTreats")
		t.eq(data.boxState.lastBox, nil)
		t.eq(data.boxState.lastWishAt, NOW)
		t.eq(data.onboarding.boxes, 0)
		t.eq(data.onboarding.bestRank, 100)
		t.eq(#data.onboarding.consumed, 0)
		t.eq(data.progression.xp, 0)
		t.eq(data.progression.rebirths, 2)
		t.eq(data.progression.respecs, 0)
		t.eq(data.progression.upgrades.lure_speed, 6, "upgradeMax")
		t.eq(data.progression.upgrades.storage, 0)
		t.eq(data.progression.upgrades.mystery, 7, "bilinmeyen yükseltme tutulur")
		t.eq(data.progression.upgrades.cat_slots, 0)
		t.eq(data.quests.streak, 0)
		t.eq(data.quests.lastLoginDay, 1)
		t.eq(data.quests.daily, nil, "geçersiz set yeniden üretilecek")
		t.ok(data.quests.weekly ~= nil, "geçerli set kalır")
		t.eq(data.cafe.satisfactionAvg, 1.2)
		t.eq(data.cafe.satisfactionCount, 0)
		t.eq(#data.cafe.layout, 1, "bozuk parça atıldı")
		t.eq(data.cafe.layout[1].x, 1)
		t.eq(data.cafe.layout[1].rot, 1)
		t.eq(data.regulars.reg_a.points, 0)
		t.eq(data.regulars.reg_a.giftClaimed, false)
		t.eq(data.buffs.food and data.buffs.food.luck, 2)
		t.eq(data.buffs.food and data.buffs.food.expiresAt, NOW + 3600)
		t.eq(data.settings.musicVolume, 1)
		t.eq(data.settings.sfxVolume, 0)
		t.eq(data.settings.reducedMotion, false)
		t.eq(data.settings.showTips, false)
		t.ok(#fixes >= 25, "her onarım loglanır: " .. #fixes)
		-- onarılmış kayıt temiz
		local _, fixes2 = CafeSave.reconcile(CafeSave.copy(data), NOW, RULES)
		t.eq(#fixes2, 0, "ikinci geçiş: " .. table.concat(fixes2, "; "))
	end)

	t.test("eksik alt tablolar varsayılanla dolar, düzeltme sayılmaz; süresi dolmuş mama sessizce düşer", function()
		local data, fixes = CafeSave.reconcile({ version = 1, cash = 7, buffs = { food = { luck = 1, expiresAt = NOW - 1 } } }, NOW, RULES)
		t.eq(data.cash, 7)
		t.eq(data.buffs.food, nil)
		t.eq(#fixes, 0)
		t.eq(data.settings.musicVolume, 0.6)
	end)

	t.test("B1: cash 0..MAX_MONEY; 2^53 üstü double korunur, sayaçlar MAX_INT", function()
		local data, fixes = CafeSave.reconcile({ version = 1, cash = 1.5e19, playSeconds = 1e20 }, NOW, RULES)
		t.eq(data.cash, 1.5e19, "R10 bedeli kadar Cash kırpılmaz")
		t.eq(data.playSeconds, CafeSave.MAX_INT, "sayaç MAX_INT")
		t.eq(#fixes, 1)
		local big = CafeSave.reconcile({ version = 1, cash = 1e301 }, NOW, RULES)
		t.eq(big.cash, 1e300)
		local frac = CafeSave.reconcile({ version = 1, cash = 10.7 }, NOW, RULES)
		t.eq(frac.cash, 10, "2^53 altında tam sayı")
		local inf = CafeSave.reconcile({ version = 1, cash = math.huge }, NOW, RULES)
		t.eq(inf.cash, 25, "sonsuz → varsayılan")
	end)

	t.test("kümeler: string olmayanlar atılır, tekrarsız ve sıralı; bilinmeyen kimlik korunur", function()
		local data, fixes = CafeSave.reconcile({ version = 1, index = { "tabby", "zz_removed", "tabby", 5, "calico" }, achievements = { "b", "a", "b" }, progression = { nodes = { "gone_node", "lucky_paws_1", {} } } }, NOW, RULES)
		t.eq(table.concat(data.index, ","), "calico,tabby,zz_removed")
		t.eq(table.concat(data.achievements, ","), "a,b")
		t.eq(table.concat(data.progression.nodes, ","), "gone_node,lucky_paws_1")
		t.eq(#fixes, 4)
		local map = CafeSave.toMap(data.index)
		t.ok(map.tabby and map.zz_removed, "toMap")
		t.eq(table.concat(CafeSave.toList(map), ","), "calico,tabby,zz_removed", "toList sıralı")
	end)

	t.test("kediler: bilinmeyen catId ve mutasyon askıya; katalog dönünce geri gelir, uid korunur", function()
		local raw = { version = 1, nextUid = 4, cats = { cat("c1", "tabby", 1), cat("c2", "space_cat", 2), cat("c3", "calico", nil, { mutation = "void" }) } }
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(#data.cats, 1)
		t.eq(#data.quarantine, 2)
		t.eq(data.quarantine[1].reason, "unknown_cat")
		t.eq(data.quarantine[2].reason, "unknown_mutation")
		t.eq(data.quarantine[1].at, NOW)
		t.eq(#fixes, 2)
		-- tekrar reconcile: askı korunur, yeni düzeltme yok, zaman damgası değişmez
		local again, fixes2 = CafeSave.reconcile(CafeSave.copy(data), NOW + 100, RULES)
		t.eq(#again.quarantine, 2)
		t.eq(again.quarantine[1].at, NOW)
		t.eq(#fixes2, 0)
		-- katalog döndü: kedi depoya geri (yuvası değil), uid aynı
		known.space_cat = true
		mutations.void = true
		local back, fixes3 = CafeSave.reconcile(CafeSave.copy(again), NOW + 200, RULES)
		known.space_cat = nil
		mutations.void = nil
		t.eq(#back.cats, 3)
		t.eq(#back.quarantine, 0)
		t.eq(back.cats[2].uid, "c2")
		t.eq(back.cats[2].slot, nil, "askıdan dönen depoya")
		t.ok(#fixes3 == 2, "dönüşler loglanır")
	end)

	t.test("kediler: uid tekrarı / eksikliği düzelir, askıdaki uid'lerle çakışmaz", function()
		local raw = { version = 1, nextUid = 1, cats = { cat("c1", "tabby", 1), cat("c1", "calico", 2), cat(nil, "tuxedo", nil), cat("x9", "tabby", nil) }, quarantine = { { raw = cat("c7", "space_cat"), reason = "unknown_cat", at = NOW - 5 } } }
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		local seen = {}
		for _, c in data.cats do
			t.ok(not seen[c.uid], "tekrar: " .. c.uid)
			seen[c.uid] = true
			t.ok(c.uid ~= "c7", "askıdaki uid kullanılmaz")
		end
		t.eq(#data.cats, 4)
		t.eq(data.nextUid, 11, "c8, c9, c10 atandı")
		t.eq(#fixes, 3)
	end)

	t.test("kediler: yuva çakışması ve tavan aşımı depoya; alan onarımı", function()
		local raw = { version = 1, cats = {
			cat("c1", "tabby", 1),
			cat("c2", "calico", 1), -- çakışma
			cat("c3", "tuxedo", 25), -- tavan üstü
			cat("c4", "tabby", 2.5), -- kesirli
			cat("c5", "tabby", 3, { size = 9, fuseLevel = 8, friendshipXp = -4 }),
		} }
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(#CafeSave.cafeCats(data), 2)
		t.eq(#CafeSave.storageCats(data), 3)
		t.eq(data.cats[5].size, 1.6)
		t.eq(data.cats[5].fuseLevel, 5)
		t.eq(data.cats[5].friendshipXp, 0)
		t.eq(#fixes, 4)
	end)

	t.test("depo taşması askıya (en düşük değerli), kedi hiç silinmez; yer açılınca döner", function()
		local cats = {}
		for i = 1, 60 do
			table.insert(cats, cat("c" .. i, "tabby", nil, { fuseLevel = if i <= 5 then 1 else 3 }))
		end
		local raw = { version = 1, nextUid = 61, cats = cats } -- kapasite 50
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.eq(#data.cats, 50)
		t.eq(#data.quarantine, 10)
		t.eq(#data.cats + #data.quarantine, 60, "toplam korunur")
		local parked = {}
		for _, q in data.quarantine do
			t.eq(q.reason, "overflow")
			parked[q.raw.uid] = true
		end
		for i = 1, 5 do
			t.ok(parked["c" .. i], "düşük değerli c" .. i .. " askıda")
		end
		t.ok(not CafeSave.fitsStorage(CafeSave.reconcile(raw, NOW, makeRules({ storageCapacity = function() return 50 end })) :: any, 40), "fitsStorage: 40 < 50")
		t.ok(CafeSave.fitsStorage(data, 50))
		t.eq(#fixes, 10)
		-- yükseltme alındı (storage 1 → 60): askıdakiler geri döner
		data.progression.upgrades.storage = 1
		local back = CafeSave.reconcile(CafeSave.copy(data), NOW + 10, RULES)
		t.eq(#back.cats, 60)
		t.eq(#back.quarantine, 0)
		-- Strings: askı metni
		t.eq(Strings.get("cat_spa_napping", { count = #data.quarantine }), "10 cats are napping at the Cat Spa")
		t.ok(#Strings.get("cat_spa_napping_one") > 0 and #Strings.get("cat_spa_hint") > 0)
		t.eq(CafeSave.quarantineCount(data), 10)
	end)

	t.test("depo kapasitesi oyuncuya göre, mutlak tavan 200; bozuk kural 0 sayılır", function()
		local cats = {}
		for i = 1, 230 do
			table.insert(cats, cat("c" .. i, "calico", nil))
		end
		local rules = makeRules({ storageCapacity = function() return 999 end })
		local data = CafeSave.reconcile({ version = 1, cats = cats }, NOW, rules)
		t.eq(#data.cats, 200, "tavan 200")
		t.eq(#data.quarantine, 30)
		t.ok(not CafeSave.fitsStorage(data, 150), "yetenek sıfırlaması depoyu taşırır")
		t.ok(CafeSave.fitsStorage(data, 999))
		local broken = makeRules({ storageCapacity = function() error("x") end })
		local d2 = CafeSave.reconcile({ version = 1, cats = { cat("c1", "tabby", 1), cat("c2", "tabby", nil) } }, NOW, broken)
		t.eq(#d2.cats, 1, "yuvadaki kalır")
		t.eq(#d2.quarantine, 1, "depodaki askıya, silinmez")
	end)

	t.test("newCat: boş yuva → depo → askı; uid sayacı artar", function()
		local data = CafeSave.default(NOW, RULES)
		local c1, where1 = CafeSave.newCat(data, "tabby", 1.234, "golden", 1, 1, NOW)
		t.eq(where1, "cafe")
		t.eq(c1.uid, "c1")
		t.eq(c1.slot, 1)
		t.eq(c1.size, 1.23)
		local _, where2 = CafeSave.newCat(data, "tabby", 1, "none", 1, 1, NOW)
		t.eq(where2, "storage")
		local c3, where3 = CafeSave.newCat(data, "tabby", 1, "none", 1, 1, NOW)
		t.eq(where3, "quarantine")
		t.eq(c3.uid, "c3")
		t.eq(data.nextUid, 4)
		t.eq(#data.cats + #data.quarantine, 3)
		local _, fixes = CafeSave.reconcile(CafeSave.copy(data), NOW, makeRules({ storageCapacity = function() return 1 end }))
		t.eq(#fixes, 0, "newCat sonucu temiz kayıt")
	end)

	t.test("validateLayout kancası uygulanır; hata verirse yerleşim korunur", function()
		local rules = makeRules({ validateLayout = function(layout)
			local kept = {}
			for _, item in layout do
				if item.x >= 0 then
					table.insert(kept, item)
				end
			end
			return kept, { "sınır dışı parça depoya" }
		end })
		local raw = { version = 1, cafe = { layout = { { item = "cushion", x = 1, z = 1, rot = 0 }, { item = "heater", x = -5, z = 1, rot = 0 } } } }
		local data, fixes = CafeSave.reconcile(raw, NOW, rules)
		t.eq(#data.cafe.layout, 1)
		t.eq(#fixes, 1)
		local failing = makeRules({ validateLayout = function() error("x") end })
		local d2, f2 = CafeSave.reconcile(raw, NOW, failing)
		t.eq(#d2.cafe.layout, 2)
		t.eq(#f2, 1)
	end)

	t.test("girdi değiştirilmez", function()
		local raw = { version = 1, cash = -5, cats = { cat("c1", "space_cat", 1) } }
		local before = encode(raw)
		CafeSave.reconcile(raw, NOW, RULES)
		t.eq(encode(raw), before)
	end)

	t.test("boyut: en kötü durum JSON < 200 KB", function()
		local data = CafeSave.default(NOW, RULES)
		data.cash = 1.234567890123e250
		data.carry = 0.123456789
		data.progression.upgrades = { lure_speed = 6, cat_slots = 12, box_spots = 1, storage = 10 }
		data.progression.nodes = {}
		for i = 1, 28 do
			table.insert(data.progression.nodes, ("skill_node_%02d_long_name"):format(i))
		end
		data.progression.xp, data.progression.rebirths = 9.87654321e12, 25
		for i = 1, 224 do
			table.insert(data.cats, { uid = "c" .. (100000 + i), catId = ("cat_species_long_id_%03d"):format(i % 310), size = 1.37, mutation = "rainbow", fuseLevel = 5, friendshipXp = 123456.789, slot = if i <= 24 then i else nil })
		end
		for i = 1, 30 do
			table.insert(data.quarantine, { raw = data.cats[i], reason = "unknown_cat", at = NOW })
		end
		for i = 1, 310 do
			table.insert(data.index, ("cat_species_long_id_%03d"):format(i))
		end
		for i = 1, 80 do
			table.insert(data.achievements, ("achievement_long_id_%03d"):format(i))
		end
		local function questSet(kind, n)
			local quests, pool = {}, {}
			for i = 1, n do
				table.insert(quests, { id = ("quest_template_%02d"):format(i), target = 123456, progress = 65432, claimed = false })
			end
			for i = 1, 40 do
				table.insert(pool, ("quest_template_%02d"):format(i))
			end
			return { kind = kind, period = 20720, quests = quests, pool = pool, nextPool = 7, rerollsLeft = 1, bonusClaimed = false }
		end
		data.quests = { daily = questSet("daily", 3), weekly = questSet("weekly", 5), starter = questSet("starter", 10), streak = 999, lastLoginDay = 20720 }
		for i = 1, 100 do
			data.regulars[("regular_customer_%03d"):format(i)] = { points = 1234, giftClaimed = true }
		end
		for i = 1, 60 do
			table.insert(data.cafe.layout, { item = "cat_tree_tall", x = i, z = i * 2, rot = 3 })
		end
		data.boxState = { opened = 9.9e9, sinceEpic = 100, sinceLegendary = 1000, starTreats = 10000, lastBox = "cosmic", lastWishAt = NOW }
		data.onboarding.consumed = { "first_uncommon", "second_same_cat", "third_same_cat", "fifth_rare", "epic_by_40" }
		data.buffs.food = { luck = 1, expiresAt = NOW + 600 }
		-- S2/S3/S4 alanları dolu (S4.8)
		for i = 1, 60 do
			table.insert(data.cafe.stored, "cat_tree_tall")
		end
		data.cafe.counterLevel, data.cafe.tier = 3, 10
		for _, key in CafeSave.STAT_FIELDS do
			data.stats[key] = 9.9e12
		end
		for i = 1, 30 do
			table.insert(data.claims, ("claim_long_identifier_%02d"):format(i))
			table.insert(data.cosmetics, ("cosmetic_long_identifier_%02d"):format(i))
		end
		data.giftBoxes = { basic = 999, cozy = 999, fancy = 999, royal = 999, cosmic = 999 }
		data.daily = { streak = 99999, lastDay = 20720, graceUsed = true }
		data.weekly = { week = 2960, points = 9.9e9, hour = 497280, hourPoints = 600 }
		data.tutorial = { step = 7, since = NOW, skipped = true }
		local json = encode(data)
		print(("[UK:Kayit] en kötü durum kayıt boyutu: %.1f KB (%d kedi, %d askı, %d Index)"):format(#json / 1024, #data.cats, #data.quarantine, #data.index))
		t.ok(#json < 200 * 1024, "boyut " .. #json)
	end)

	t.test("S4.8: sona eklenen alanlar bozukken onarılır; temiz kayıt ikinci reconcile'da değişmez", function()
		local raw = CafeSave.default(NOW, RULES) :: any
		raw.stats = { boxesOpened = -5, fuses = 0 / 0, wishes = "x" }
		raw.claims = { "group_gift", 7, "group_gift" }
		raw.giftBoxes = { fancy = 3, cozy = -1, [5] = 2 }
		raw.daily = { streak = -1, lastDay = NOW, graceUsed = "yes" }
		raw.cosmetics = "crown"
		raw.weekly = { week = 0 / 0, points = -9 }
		raw.tutorial = { step = 0, since = NOW + 999, skipped = 1 }
		raw.cafe.counterLevel = 99
		raw.cafe.tier = -3
		raw.cafe.stored = { "cushion", {}, "" }
		raw.settings.autoPlace = "no"
		local data, fixes = CafeSave.reconcile(raw, NOW, RULES)
		t.ok(#fixes >= 10, "düzeltmeler " .. #fixes)
		t.eq(data.stats.boxesOpened, 0, "negatif sayaç")
		t.eq(data.stats.fuses, 0, "NaN sayaç")
		t.eq(#data.claims, 1, "tekil talep")
		t.eq(data.giftBoxes.fancy, 3, "geçerli hediye")
		t.eq(data.giftBoxes.cozy, nil, "negatif hediye atıldı")
		t.eq(data.daily.streak, 0, "seri")
		t.eq(data.daily.graceUsed, false, "bool")
		t.eq(#data.cosmetics, 0, "süs listesi")
		t.eq(data.weekly.points, 0, "puan")
		t.eq(data.tutorial.step, 1, "adım tabanı")
		t.eq(data.tutorial.since, NOW, "gelecek zaman kırpıldı")
		t.eq(data.cafe.counterLevel, 3, "tezgâh tavanı")
		t.eq(data.cafe.tier, 1, "basamak tabanı")
		t.eq(#data.cafe.stored, 1, "depo")
		t.eq(data.settings.autoPlace, true, "ayar varsayılanı")
		local again, fixes2 = CafeSave.reconcile(CafeSave.copy(data), NOW, RULES)
		t.eq(#fixes2, 0, "temiz kayıt: düzeltme yok")
		t.ok(sameData(again, data), "idempotent")
	end)

	t.test("S4.8 göç örneği: v1 → (sahte) v2; alan adı taşınır, eksikler varsayılanla, gelecekten kayıt korunur", function()
		-- Tasarım: sürüm < 1 sıfırlanır (v0 hiç yayınlanmadı). Kanca örneği bu yüzden geçici v2 ile.
		local saved = CafeSave.VERSION
		CafeSave.VERSION = 2
		CafeSave.MIGRATIONS[1] = function(raw)
			local copy = CafeSave.copy(raw)
			copy.version = 2
			copy.cash = raw.coins -- sahte: v1'de alan adı farklıymış
			copy.coins = nil
			return copy
		end
		local ok, data = pcall(CafeSave.reconcile, { version = 1, coins = 777, cats = {} }, NOW, RULES)
		local future = CafeSave.isFromFuture({ version = 3 })
		CafeSave.MIGRATIONS[1] = nil
		CafeSave.VERSION = saved
		t.ok(ok, tostring(data))
		t.eq(data.version, 2, "sürüm")
		t.eq(data.cash, 777, "alan taşındı")
		t.eq(data.tutorial.step, 1, "yeni alan varsayılan")
		t.eq(data.weekly.points, 0, "yeni alan varsayılan")
		t.ok(future, "daha yeni sürüm üzerine yazılmaz")
	end)
end
