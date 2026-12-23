local Catalog = require("../src/shared/CreatureCatalog")
local Odds = require("../src/shared/Odds")

return function(t)
	t.test("kimlikler tekil", function()
		local seen = {}
		for _, species in Catalog.SPECIES do
			t.ok(not seen[species.id], "tekrar eden tür: " .. species.id)
			seen[species.id] = true
		end
		local rarities = {}
		for _, rarity in Catalog.RARITIES do
			t.ok(not rarities[rarity.id], "tekrar eden nadirlik: " .. rarity.id)
			rarities[rarity.id] = true
		end
	end)

	t.test("her türün nadirliği var, fiyat ve gelir pozitif tam sayı", function()
		for _, species in Catalog.SPECIES do
			t.ok(Catalog.getRarity(species.rarity) ~= nil, species.id .. " nadirliği")
			t.ok(species.price > 0 and math.floor(species.price) == species.price, species.id .. " fiyatı")
			t.ok(species.income > 0 and math.floor(species.income) == species.income, species.id .. " geliri")
			t.eq(#species.color, 3, species.id .. " rengi")
		end
	end)

	t.test("her nadirlikte en az bir tür var (bant boş listeden çekmesin)", function()
		for _, rarity in Catalog.RARITIES do
			t.ok(#Catalog.speciesOfRarity(rarity.id) > 0, rarity.id)
		end
	end)

	t.test("olasılıklar %100 eder ve gösterilen değerler", function()
		local percentages = Odds.percentages(Catalog.RARITIES)
		local sum = 0
		for _, value in percentages do
			sum += value
		end
		t.ok(math.abs(sum - 100) < 1e-9, "toplam 100")
		t.eq(Odds.formatPercent(percentages.Toz), "62%")
		t.eq(Odds.formatPercent(percentages.Nebula), "25%")
		t.eq(Odds.formatPercent(percentages.Kuasar), "10%")
		t.eq(Odds.formatPercent(percentages.KaraDelik), "2.8%")
		t.eq(Odds.formatPercent(percentages.Supernova), "0.2%")
	end)

	t.test("nadirlik arttıkça ağırlık azalır", function()
		for index = 2, #Catalog.RARITIES do
			t.ok(Catalog.RARITIES[index].weight < Catalog.RARITIES[index - 1].weight, Catalog.RARITIES[index].id)
		end
	end)

	t.test("geri ödeme 2-5 dk ve nadirlik arttıkça uzuyor", function()
		local previous = 0
		for _, rarity in Catalog.RARITIES do
			for _, species in Catalog.speciesOfRarity(rarity.id) do
				local payback = species.price / species.income
				t.ok(payback >= 120 and payback <= 300, ("%s geri ödeme %.0f sn"):format(species.id, payback))
				t.ok(payback >= previous, species.id .. " öncekinden kısa olmamalı")
				previous = payback
			end
		end
	end)

	t.test("kayıttaki kimlikler değişmedi (silme ve yeniden adlandırma yasak, sadece ekleme)", function()
		-- Bu liste oyuncu kayıtlarında saklanan kimliklerdir. Buradan bir şey silmek eski kayıtları bozar.
		local SPECIES_IDS = { "Blip", "Zipzip", "TostUzayli", "KozmikKedi", "Bulutcuk", "RoketHamster", "MeteorManda", "KaraDelikAhtapotu", "GalaksiEjderi" }
		local RARITY_IDS = { "Toz", "Nebula", "Kuasar", "KaraDelik", "Supernova" }
		for _, id in SPECIES_IDS do
			t.ok(Catalog.isKnownSpecies(id), "tür kimliği kayboldu: " .. id)
		end
		for _, id in RARITY_IDS do
			t.ok(Catalog.getRarity(id) ~= nil, "nadirlik kimliği kayboldu: " .. id)
		end
	end)

	t.test("isKnownSpecies", function()
		t.ok(Catalog.isKnownSpecies("Blip"), "Blip")
		t.ok(not Catalog.isKnownSpecies("Yok"), "Yok")
		t.ok(not Catalog.isKnownSpecies(5), "sayı")
		t.ok(not Catalog.isKnownSpecies(nil), "nil")
	end)
end
