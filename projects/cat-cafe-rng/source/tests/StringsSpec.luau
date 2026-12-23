local Strings = require("../src/shared/Strings")
local Catalog = require("../src/shared/CreatureCatalog")

local STEAL_ERRORS = { "kendi", "kilitli", "uzak", "tasiyor", "mesgul", "kalkan", "koruma", "tekrar", "yer" }
local CARRY_EVENTS = { "teslim", "sahipYakaladi", "hirsizOldu", "hirsizCikti", "kurbanCikti", "sureDoldu", "hile" }
local MERGE_ERRORS = { "yok", "mesgul", "maksimum", "yetersiz" }

return function(t)
	t.test("her anahtar dolu bir metin, yer tutucular geçerli ve doldurulabiliyor", function()
		for key, template in Strings.TEXT do
			t.ok(type(template) == "string" and #template > 0, key .. " boş")
			local params = {}
			for _, name in Strings.placeholders(template) do
				params[name] = "X"
			end
			local text = Strings.get(key, params)
			t.ok(not string.find(text, "[{}]"), key .. " doldurulduktan sonra süslü parantez kaldı: " .. text)
		end
	end)

	t.test("bilinmeyen anahtar ve eksik parametre hata verir", function()
		t.ok(not pcall(Strings.get, "yok_boyle_bir_anahtar"), "bilinmeyen anahtar")
		t.ok(not pcall(Strings.get, "notify_merged", { creature = "Blip" }), "eksik level")
		t.eq(Strings.get("notify_merged", { creature = "Blip", level = 2 }), "Blip reached level 2!")
	end)

	t.test("sayılar ayrı parametre olarak geçer", function()
		t.eq(Strings.placeholders("{creature} reached level {level}!")[2], "level")
		t.eq(Strings.get("hud_shield", { minutes = 9, seconds = "05" }), "🛡️ New player shield: 9:05")
	end)

	t.test("katalogdaki her tür ve nadirliğin görünen adı var", function()
		for _, species in Catalog.SPECIES do
			t.ok(#Strings.species(species.id) > 0, species.id)
		end
		for _, rarity in Catalog.RARITIES do
			t.ok(#Strings.rarity(rarity.id) > 0, rarity.id)
		end
	end)

	t.test("her çalma hatası, taşıma olayı ve birleştirme hatası için metin var", function()
		for _, err in STEAL_ERRORS do
			t.ok(Strings.TEXT["steal_error_" .. err] ~= nil, "steal_error_" .. err)
		end
		for _, event in CARRY_EVENTS do
			t.ok(Strings.TEXT["return_thief_" .. event] ~= nil, "return_thief_" .. event)
			t.ok(Strings.TEXT["return_owner_" .. event] ~= nil, "return_owner_" .. event)
		end
		for _, err in MERGE_ERRORS do
			t.ok(Strings.TEXT["merge_error_" .. err] ~= nil, "merge_error_" .. err)
		end
	end)
end
