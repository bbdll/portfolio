local Inventory = require("../src/shared/Inventory")
local Catalog = require("../src/shared/CreatureCatalog")

local function creatures(list)
	local result = {}
	for _, entry in list do
		table.insert(result, { species = entry[1], level = entry[2], slot = entry[3] })
	end
	return result
end

return function(t)
	t.test("gelir formülü", function()
		t.eq(Inventory.incomeOf(1, 1), 1)
		t.eq(Inventory.incomeOf(10, 2), 36)
		t.eq(Inventory.incomeOf(10, 3), 126)
		t.eq(Inventory.incomeOf(10, 4), 432)
		t.eq(Inventory.incomeOf(10, 5), 1458)
		t.eq(Inventory.incomeOf(5, 2), 18, "kayan nokta: 5*3*1.2")
		t.eq(Inventory.incomeOf(1, 2), 4, "taban 1: formül 3 verir, prim için en az 3×1+1")
		t.eq(Inventory.incomeOf(1, 3), 13, "taban 1, Sv3: en az 3×4+1")
	end)

	t.test("birleştirme gelir artırır (3 ayrı yaratıktan fazla)", function()
		for level = 1, 4 do
			t.ok(Inventory.incomeOf(10, level + 1) > 3 * Inventory.incomeOf(10, level), "sv" .. level)
		end
	end)

	t.test("katalogdaki her tür için her seviyede birleştirme primi > 0", function()
		for _, species in Catalog.SPECIES do
			for level = 1, Catalog.MAX_LEVEL - 1 do
				local before = 3 * Inventory.incomeOf(species.income, level)
				local after = Inventory.incomeOf(species.income, level + 1)
				t.ok(after > before, ("%s Sv%d->Sv%d: %d > %d"):format(species.id, level, level + 1, after, before))
			end
		end
	end)

	t.test("katalogda arbitraj yok: satış her seviyede harcanandan az", function()
		for _, species in Catalog.SPECIES do
			for level = 1, Catalog.MAX_LEVEL do
				local spent = species.price * 3 ^ (level - 1)
				t.ok(Inventory.sellPrice(species.price, level) < spent, species.id .. " Sv" .. level)
			end
		end
	end)

	t.test("satış fiyatı", function()
		t.eq(Inventory.sellPrice(25, 1), 12)
		t.eq(Inventory.sellPrice(25, 2), 37)
		t.eq(Inventory.sellPrice(1, 1), 1, "en az 1")
	end)

	t.test("ilk boş yuva ve ekleme", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Blip", 1, 3 } })
		t.eq(Inventory.firstFreeSlot(list, 4), 2)
		t.eq(Inventory.add(list, "Zipzip", 1, 4), 2)
		t.eq(Inventory.add(list, "Zipzip", 1, 4), 4)
		t.eq(Inventory.add(list, "Zipzip", 1, 4), nil, "dolu")
		t.eq(#list, 4)
	end)

	t.test("silme", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Blip", 2, 5 } })
		local removed = Inventory.remove(list, 5)
		t.eq(removed and removed.level, 2)
		t.eq(#list, 1)
		t.eq(Inventory.remove(list, 5), nil, "boş yuva")
	end)

	t.test("birleştirme: hedef + en küçük numaralı 2 eş", function()
		local list = creatures({
			{ "Blip", 1, 7 },
			{ "Blip", 1, 2 },
			{ "Blip", 2, 3 }, -- farklı seviye
			{ "Zipzip", 1, 4 }, -- farklı tür
			{ "Blip", 1, 9 },
			{ "Blip", 1, 5 },
		})
		local ok, freed = Inventory.merge(list, 9, 5)
		t.ok(ok, "başarılı")
		t.eq(freed[1], 2)
		t.eq(freed[2], 5)
		local _, target = Inventory.findBySlot(list, 9)
		t.eq(target.level, 2)
		t.eq(#list, 4)
		local _, untouched = Inventory.findBySlot(list, 7)
		t.eq(untouched.level, 1, "7. yuva seçilmedi")
	end)

	t.test("birleştirme hataları listeyi değiştirmez", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Blip", 1, 2 }, { "Blip", 5, 3 }, { "Blip", 5, 4 }, { "Blip", 5, 5 } })
		local ok, err = Inventory.merge(list, 1, 5)
		t.ok(not ok, "yetersiz")
		t.eq(err, "yetersiz")
		ok, err = Inventory.merge(list, 3, 5)
		t.ok(not ok, "maksimum")
		t.eq(err, "maksimum")
		ok, err = Inventory.merge(list, 12, 5)
		t.eq(err, "yok")
		t.eq(#list, 5)
	end)

	t.test("meşgul (taşınan) yaratık ne hedef ne eş olabilir", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Blip", 1, 2 }, { "Blip", 1, 3 }, { "Blip", 1, 4 } })
		local busy = { [2] = true }
		local function isBusy(slot)
			return busy[slot] == true
		end
		local ok, err = Inventory.merge(list, 2, 5, isBusy)
		t.ok(not ok, "meşgul hedef")
		t.eq(err, "mesgul")
		local freed
		ok, freed = Inventory.merge(list, 1, 5, isBusy)
		t.ok(ok, "meşgul eş atlanarak birleşti")
		t.eq(freed[1], 3, "2. yuva atlandı")
		t.eq(freed[2], 4)
		local _, stillThere = Inventory.findBySlot(list, 2)
		t.eq(stillThere and stillThere.level, 1, "taşınan yaratığa dokunulmadı")
	end)

	t.test("meşgul eş yüzünden yetersiz kalırsa birleşmez", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Blip", 1, 2 }, { "Blip", 1, 3 } })
		local ok, err = Inventory.merge(list, 1, 5, function(slot)
			return slot == 3
		end)
		t.ok(not ok, "birleşmemeli")
		t.eq(err, "yetersiz")
		t.eq(#list, 3)
	end)

	t.test("toplam gelir", function()
		local list = creatures({ { "Blip", 1, 1 }, { "Kedi", 2, 2 }, { "Silinmis", 1, 3 } })
		local base = { Blip = 1, Kedi = 10 }
		local total = Inventory.totalIncome(list, function(id)
			return base[id]
		end)
		t.eq(total, 1 + 36, "bilinmeyen tür 0 sayılır")
	end)
end
