-- S4.2 Validate: her GameActions eyleminin şeması var; bozuk ve kötü niyetli girdiler reddedilir;
-- temiz eylem yalnızca şema alanlarını taşır.
local GameActions = require("../src/shared/GameActions")
local Validate = require("../src/shared/Validate")

return function(t)
	t.test("her GameActions eyleminin şeması var (ve fazlası yok)", function()
		for _, kind in GameActions.ACTIONS do
			t.ok(Validate.SCHEMAS[kind] ~= nil, "şema: " .. kind)
		end
		for kind in Validate.SCHEMAS do
			t.ok(table.find(GameActions.ACTIONS, kind) ~= nil, "fazla şema: " .. kind)
		end
	end)

	t.test("geçerli eylemler temiz kopya döner; fazla alan atılır", function()
		local clean = Validate.action({ kind = "openBox", box = "cozy", hack = true })
		t.ok(clean ~= nil, "geçerli")
		t.eq(clean.box, "cozy")
		t.eq(clean.hack, nil, "fazla alan atıldı")
		t.ok(Validate.action({ kind = "placeDecor", item = "cushion", x = 10, z = 5, rot = 3 }) ~= nil, "dekor")
		t.ok(Validate.action({ kind = "moveCat", uid = "c12", to = "cafe" }) ~= nil, "taşıma")
		t.ok(Validate.action({ kind = "claimQuest", set = "daily", index = 2 }) ~= nil, "görev")
		t.ok(Validate.action({ kind = "rebirth" }) ~= nil, "alansız")
	end)

	t.test("kötü niyetli ve bozuk girdiler", function()
		local bad = {
			{ nil, "not_table" },
			{ "openBox", "not_table" },
			{ setmetatable({ kind = "openBox", box = "basic" }, {}), "not_table" },
			{ { kind = "fly" }, "bad_kind" },
			{ { kind = 5 }, "bad_kind" },
			{ { kind = "useProduct", id = "treat_potion" }, "bad_kind" }, -- yalnız sunucu
			{ { kind = "claimGroupGift" }, "bad_kind" },
			{ { kind = "openBox", box = "mega" }, "bad_field" },
			{ { kind = "openBox" }, "bad_field" },
			{ { kind = "openBox", box = string.rep("a", 500) }, "bad_field" },
			{ { kind = "moveCat", uid = "c1; drop", to = "cafe" }, "bad_field" },
			{ { kind = "moveCat", uid = "c1", to = "moon" }, "bad_field" },
			{ { kind = "placeDecor", item = "cushion", x = 0 / 0, z = 1, rot = 0 }, "bad_field" },
			{ { kind = "placeDecor", item = "cushion", x = math.huge, z = 1, rot = 0 }, "bad_field" },
			{ { kind = "placeDecor", item = "cushion", x = 1.5, z = 1, rot = 0 }, "bad_field" },
			{ { kind = "placeDecor", item = "cushion", x = 1, z = 1, rot = 7 }, "bad_field" },
			{ { kind = "claimQuest", set = "daily", index = -1 }, "bad_field" },
			{ { kind = "removeDecor", index = 1e9 }, "bad_field" },
			{ { kind = "buyNode", id = { "lucky_paws_1" } }, "bad_field" },
			{ { kind = "openBox", box = "basic", a = 1, b = 2, c = 3, d = 4, e = 5, f = 6, g = 7, h = 8 }, "too_many_fields" },
			{ { kind = "openBox", box = "basic", [1] = "x" }, "too_many_fields" },
		}
		for i, case in bad do
			local clean, reason = Validate.action(case[1])
			t.eq(clean, nil, "reddedilmeli " .. i)
			t.eq(reason, case[2], "neden " .. i)
		end
		t.ok(Validate.action({ kind = "useProduct", id = "treat_potion" }, true) ~= nil, "sunucu çağırabilir")
	end)

	t.test("rastgele bulanık girdi: hata fırlatmaz, geçen her eylem şemaya uyar", function()
		local state = 99
		local function r(n)
			state = (state * 1103515245 + 12345) % 2147483648
			return state % n
		end
		local values = { 0, -1, 1, 3, 2.5, 0 / 0, math.huge, "basic", "c1", "", "cafe", true, {}, "daily", 5000 }
		local kinds = {}
		for k in Validate.SCHEMAS do
			table.insert(kinds, k)
		end
		for _ = 1, 3000 do
			local raw = { kind = kinds[r(#kinds) + 1] }
			for _, field in { "box", "id", "uid", "to", "set", "index", "item", "x", "z", "rot", "seatId", "care" } do
				if r(2) == 0 then
					raw[field] = values[r(#values) + 1]
				end
			end
			local ok, clean = pcall(Validate.action, raw)
			t.ok(ok, "hata yok")
			if clean then
				for key in clean do
					t.ok(key == "kind" or Validate.SCHEMAS[clean.kind][key] ~= nil, "şema dışı alan yok")
				end
			end
		end
	end)
	t.test("liste alanları: sellCats, setAutoSell (Mac, 2026-09-27)", function()
		t.ok(Validate.action({ kind = "sellCats", uids = { "c1", "c2" } }) ~= nil, "uid listesi")
		t.ok(Validate.action({ kind = "sellCats", uids = {} }) == nil, "boş liste yok")
		t.ok(Validate.action({ kind = "sellCats", uids = { "c1", 5 } }) == nil, "karışık liste yok")
		t.ok(Validate.action({ kind = "sellCats", uids = { a = "c1" } }) == nil, "sözlük yok")
		local big = {}
		for i = 1, 101 do
			big[i] = "c" .. i
		end
		t.ok(Validate.action({ kind = "sellCats", uids = big }) == nil, "en fazla 100")
		t.ok(Validate.action({ kind = "setAutoSell", tiers = {} }) ~= nil, "boş ayar olur")
		t.ok(Validate.action({ kind = "setAutoSell", tiers = { "Mythic" } }) == nil, "Mythic otomatik satılamaz")
		local raw = { kind = "sellCats", uids = { "c1" } }
		local clean = Validate.action(raw)
		t.ok(clean.uids ~= raw.uids, "liste kopyalanır")
	end)
end
