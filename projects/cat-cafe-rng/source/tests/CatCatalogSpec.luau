local CatCatalog = require("../src/shared/CatCatalog")
local Strings = require("../src/shared/Strings")
local GOLDEN = require("./CatIdsGolden")

return function(t)
	t.test("300'den fazla kedi, kimlikler benzersiz ve okunur", function()
		t.ok(#CatCatalog.CATS >= 300, "kedi sayısı: " .. #CatCatalog.CATS)
		local seen = {}
		for _, cat in CatCatalog.CATS do
			t.ok(not seen[cat.id], "tekrar: " .. cat.id)
			seen[cat.id] = true
			t.ok(string.match(cat.id, "^[a-z][a-z0-9_]*$") ~= nil, "kimlik biçimi: " .. cat.id)
		end
	end)

	t.test("altın listedeki her kimlik katalogda hâlâ var (silme/yeniden adlandırma yasak)", function()
		for _, id in GOLDEN do
			t.ok(CatCatalog.isKnown(id), "kayboldu: " .. id)
		end
	end)

	t.test("her kedinin geçerli basamağı, pozitif tam sayı geliri ve görünen adı var", function()
		for _, cat in CatCatalog.CATS do
			t.ok(CatCatalog.tier(cat.tier) ~= nil, cat.id .. " basamak")
			t.ok(cat.income > 0 and math.floor(cat.income) == cat.income, cat.id .. " gelir")
			t.ok(type(cat.visual.breed) == "string" and #cat.visual.breed > 0, cat.id .. " ırk")
			local ok, name = pcall(Strings.catName, cat)
			t.ok(ok and #name > 0, cat.id .. " ad: " .. tostring(name))
			t.ok(#Strings.tier(cat.tier) > 0, cat.id .. " basamak adı")
		end
	end)

	t.test("basamaklar: oranlar artarak nadirleşir, her basamakta kedi var", function()
		local previous = 1
		for i, tier in CatCatalog.TIERS do
			if i == 1 then
				t.eq(tier.oneIn, nil, "Common kalan olasılık")
			else
				t.ok(tier.oneIn ~= nil and tier.oneIn > previous, tier.id .. " oranı")
				previous = tier.oneIn :: number
			end
			t.ok(#CatCatalog.ofTier(tier.id) > 0, tier.id .. " boş")
		end
	end)

	t.test("nadir basamak daha çok kazandırır (basamaklar arası gelir sırası)", function()
		local previousMax = 0
		for _, tier in CatCatalog.TIERS do
			local minIncome = math.huge
			local maxIncome = 0
			for _, cat in CatCatalog.ofTier(tier.id) do
				minIncome = math.min(minIncome, cat.income)
				maxIncome = math.max(maxIncome, cat.income)
			end
			t.ok(minIncome > previousMax, tier.id .. " en düşük geliri bir önceki basamağın en yükseğinden büyük olmalı")
			previousMax = maxIncome
		end
	end)

	t.test("Unique basamağı tek kedili ve küresel tek işaretli (Paw)", function()
		local unique = CatCatalog.tier("Unique")
		t.ok(unique ~= nil and unique.unique == true, "unique bayrağı")
		local cats = CatCatalog.ofTier("Unique")
		t.eq(#cats, 1)
		t.eq(cats[1].id, "unique_pawsocks")
		t.eq(Strings.catName(cats[1]), "Paw") -- kullanıcı 2026-09-27: görünen ad Pawsocks → Paw
	end)
end
