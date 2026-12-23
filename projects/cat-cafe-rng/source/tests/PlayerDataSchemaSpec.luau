local Schema = require("../src/shared/PlayerDataSchema")

local NOW = 1_790_000_000
local KNOWN = { Blip = true, KozmikKedi = true }
local RULES = {
	startingMoney = 100,
	maxSlots = 12,
	maxLevel = 5,
	isKnownSpecies = function(id)
		return type(id) == "string" and KNOWN[id] == true
	end,
}

return function(t)
	t.test("yeni oyuncu varsayılanları", function()
		local data, fixes = Schema.reconcile(nil, NOW, RULES)
		t.eq(data.version, Schema.VERSION)
		t.eq(data.money, 100)
		t.eq(data.firstJoin, NOW)
		t.eq(data.playSeconds, 0)
		t.eq(#data.creatures, 0)
		t.eq(#fixes, 0)
	end)

	t.test("temiz kayıt aynen yüklenir", function()
		local raw = { version = 1, money = 5000, firstJoin = NOW - 100, playSeconds = 42 }
		local data, fixes = Schema.reconcile(raw, NOW, RULES)
		t.eq(data.money, 5000)
		t.eq(data.firstJoin, NOW - 100)
		t.eq(data.playSeconds, 42)
		t.eq(#fixes, 0)
	end)

	t.test("eksik alan varsayılanla dolar, düzeltme sayılmaz", function()
		local data, fixes = Schema.reconcile({ version = 1, money = 7 }, NOW, RULES)
		t.eq(data.money, 7)
		t.eq(data.playSeconds, 0)
		t.eq(#fixes, 0)
	end)

	t.test("bozuk alanlar düzeltilir", function()
		local raw = { money = -50, firstJoin = NOW + 999, playSeconds = 12.7 }
		local data, fixes = Schema.reconcile(raw, NOW, RULES)
		t.eq(data.money, 0, "negatif para 0'a")
		t.eq(data.firstJoin, NOW, "gelecekteki tarih bugüne")
		t.eq(data.playSeconds, 12, "kesirli süre aşağı")
		t.eq(#fixes, 3)
	end)

	t.test("NaN / sonsuz / yanlış tür varsayılana döner", function()
		local data, fixes = Schema.reconcile({ money = 0 / 0, playSeconds = math.huge, firstJoin = "dün" }, NOW, RULES)
		t.eq(data.money, 100)
		t.eq(data.playSeconds, 0)
		t.eq(data.firstJoin, NOW)
		t.eq(#fixes, 3)
	end)

	t.test("tablo olmayan kayıt sıfırlanır", function()
		local data, fixes = Schema.reconcile("çöp", NOW, RULES)
		t.eq(data.money, 100)
		t.eq(#fixes, 1)
	end)

	t.test("girdi değiştirilmez", function()
		local raw = { money = -50 }
		Schema.reconcile(raw, NOW, RULES)
		t.eq(raw.money, -50)
	end)

	t.test("v1 kaydı güncel sürüme yükseltilir (yaratık listesi boş, kalkan bozulmamış)", function()
		local data, fixes = Schema.reconcile({ version = 1, money = 300, firstJoin = NOW - 5, playSeconds = 9 }, NOW, RULES)
		t.eq(data.version, Schema.VERSION)
		t.eq(data.shieldBroken, false)
		t.eq(data.money, 300)
		t.eq(#data.creatures, 0)
		t.eq(#fixes, 0)
	end)

	t.test("geçerli yaratıklar korunur", function()
		local raw = { version = 2, creatures = { { species = "Blip", level = 1, slot = 1 }, { species = "KozmikKedi", level = 3, slot = 12 } } }
		local data, fixes = Schema.reconcile(raw, NOW, RULES)
		t.eq(#data.creatures, 2)
		t.eq(data.creatures[2].level, 3)
		t.eq(#fixes, 0)
	end)

	t.test("bozuk yaratıklar atılır", function()
		local raw = {
			creatures = {
				{ species = "Blip", level = 1, slot = 1 },
				{ species = "Yok", level = 1, slot = 2 }, -- bilinmeyen tür
				{ species = "Blip", level = 6, slot = 3 }, -- seviye > max
				{ species = "Blip", level = 1, slot = 13 }, -- yuva > max
				{ species = "Blip", level = 1.5, slot = 4 }, -- kesirli seviye
				{ species = "Blip", level = 1, slot = 1 }, -- aynı yuva
				"çöp",
			},
		}
		local data, fixes = Schema.reconcile(raw, NOW, RULES)
		t.eq(#data.creatures, 1)
		t.eq(data.creatures[1].slot, 1)
		t.eq(#fixes, 6)
	end)

	t.test("yaratık listesi tablo değilse boşalır", function()
		local data, fixes = Schema.reconcile({ creatures = 5 }, NOW, RULES)
		t.eq(#data.creatures, 0)
		t.eq(#fixes, 1)
	end)

	t.test("reconcile yaratık girdisini paylaşmaz", function()
		local entry = { species = "Blip", level = 1, slot = 1 }
		local data = Schema.reconcile({ creatures = { entry } }, NOW, RULES)
		data.creatures[1].level = 2
		t.eq(entry.level, 1)
	end)

	t.test("shieldBroken korunur, bozuk değer varsayılana döner", function()
		local data, fixes = Schema.reconcile({ version = 3, shieldBroken = true }, NOW, RULES)
		t.eq(data.shieldBroken, true)
		t.eq(#fixes, 0)
		data, fixes = Schema.reconcile({ version = 3, shieldBroken = "evet" }, NOW, RULES)
		t.eq(data.shieldBroken, false)
		t.eq(#fixes, 1)
	end)

	t.test("gelecek sürüm algılanır", function()
		t.ok(Schema.isFromFuture({ version = Schema.VERSION + 1 }), "yeni sürüm")
		t.ok(not Schema.isFromFuture({ version = Schema.VERSION }), "aynı sürüm")
		t.ok(not Schema.isFromFuture(nil), "nil")
		t.ok(not Schema.isFromFuture({}), "sürümsüz")
	end)

	t.test("derin kopya bağımsızdır", function()
		local original = { money = 1, nested = { a = 1 } }
		local copy = Schema.copy(original)
		copy.nested.a = 2
		t.eq(original.nested.a, 1)
	end)
end
