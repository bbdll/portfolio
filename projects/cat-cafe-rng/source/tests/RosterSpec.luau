-- S2.6 Roster: ekleme, birleşme zinciri, uid, kapasite ve askı, otomatik yerleşim, taşıma, deterministiklik.
local CafeSave = require("../src/shared/CafeSave")
local CatCatalog = require("../src/shared/CatCatalog")
local Roster = require("../src/shared/Roster")

local NOW = 1_790_000_000

local function fresh()
	local data = CafeSave.default(NOW, {
		startingCash = 0,
		maxCafeSlots = 24,
		storageCapacity = function()
			return 50
		end,
		maxFuse = 5,
		maxStarTreats = 10000,
		isKnownCat = CatCatalog.isKnown,
		isKnownMutation = function()
			return true
		end,
		upgradeMax = function()
			return nil
		end,
		validateQuestSet = function()
			return true
		end,
	})
	return data
end

local function rng(seed: number): () -> number
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

local function ctx(slots: number, capacity: number, extra: { [string]: any }?)
	local c = { slots = slots, capacity = capacity, now = NOW, random = rng(7), fuseBonusChance = 0 }
	for k, v in extra or {} do
		c[k] = v
	end
	return c
end

local function cat(catId: string, mutation: string?, size: number?)
	return { catId = catId, size = size or 1, mutation = mutation or "none" }
end

local function uniqueUids(data): boolean
	local seen = {}
	for _, c in data.cats do
		if seen[c.uid] then
			return false
		end
		seen[c.uid] = true
	end
	for _, q in data.quarantine do
		if seen[q.raw.uid] then
			return false
		end
		seen[q.raw.uid] = true
	end
	return true
end

return function(t)
	t.test("catFromResult: basamaktan eşit seçim, forceCatId mutasyonsuz, aynı tohum aynı kedi", function()
		local a = Roster.catFromResult({ tier = "Rare", mutation = "golden" }, rng(3))
		local b = Roster.catFromResult({ tier = "Rare", mutation = "golden" }, rng(3))
		t.eq(a.catId, b.catId, "deterministik")
		t.eq(a.size, b.size, "boy")
		t.eq(CatCatalog.get(a.catId).tier, "Rare", "basamak")
		t.eq(a.mutation, "golden", "mutasyon")
		local f = Roster.catFromResult({ tier = "Common", mutation = "galaxy" }, rng(3), nil, "tabby_gray")
		t.eq(f.catId, "tabby_gray", "zorunlu kedi")
		t.eq(f.mutation, "none", "zorunlu kedide mutasyon yok")
	end)

	t.test("add: boş yuva → kafe, yuva dolu → depo; Index ve newSpecies", function()
		local data = fresh()
		local _, e1 = Roster.add(data, cat("tabby_orange"), ctx(1, 5))
		t.eq(e1.placed, "cafe", "ilk kedi kafede")
		t.ok(e1.newSpecies, "yeni tür")
		t.eq(e1.cat.slot, 1, "yuva 1")
		local _, e2 = Roster.add(data, cat("tabby_orange"), ctx(1, 5))
		t.eq(e2.placed, "storage", "yuva dolu → depo")
		t.ok(not e2.newSpecies, "tür zaten Index'te")
		t.eq(#data.index, 1, "Index")
		t.eq(data.nextUid, 3, "uid sayacı")
	end)

	t.test("birleşme: 3 aynı kedi → 1 (L2), en iyi mutasyon ve en büyük boy, yuva devri, yeni uid", function()
		local data = fresh()
		Roster.add(data, cat("tabby_orange", "none", 0.9), ctx(4, 10))
		Roster.add(data, cat("tabby_orange", "golden", 1.1), ctx(4, 10))
		local _, e = Roster.add(data, cat("tabby_orange", "none", 1.4), ctx(4, 10))
		t.eq(#data.cats, 1, "tek kedi kaldı")
		t.eq(#e.fused, 1, "bir birleşme")
		local merged = data.cats[1]
		t.eq(merged.fuseLevel, 2, "seviye 2")
		t.eq(merged.mutation, "golden", "en iyi mutasyon")
		t.eq(merged.size, 1.4, "en büyük boy")
		t.eq(merged.slot, 1, "en küçük kafe yuvası devralındı")
		t.eq(merged.uid, "c4", "yeni uid")
		t.eq(e.placed, "cafe", "yerleşim")
		t.ok(uniqueUids(data), "uid benzersiz")
	end)

	t.test("birleşme zinciri: 9 aynı kedi → L3; fuse_master şansı %100 → bir seviye fazla", function()
		local data = fresh()
		local total = 0
		for _ = 1, 9 do
			local _, e = Roster.add(data, cat("tabby_gray"), ctx(8, 50))
			total += #e.fused
		end
		t.eq(#data.cats, 1, "tek kedi")
		t.eq(data.cats[1].fuseLevel, 3, "L3")
		t.eq(total, 4, "3 × L1→L2 + 1 × L2→L3")
		local d2 = fresh()
		for _ = 1, 3 do
			Roster.add(d2, cat("tabby_gray"), ctx(8, 50, { fuseBonusChance = 1 }))
		end
		t.eq(d2.cats[1].fuseLevel, 3, "şanslı birleşme L1→L3")
		t.ok(uniqueUids(data), "uid benzersiz")
	end)

	t.test("otomatik yerleşim: kafe doluysa değerli kedi en düşükle yer değiştirir; ayar kapalıysa değişmez", function()
		local data = fresh()
		Roster.add(data, cat("tabby_orange"), ctx(2, 10))
		Roster.add(data, cat("tabby_gray"), ctx(2, 10))
		local _, e = Roster.add(data, cat("persian_white"), ctx(2, 10))
		t.eq(e.placed, "cafe", "Rare kafeye")
		t.ok(e.swapped ~= nil, "biri depoya indi")
		t.eq(#CafeSave.cafeCats(data), 2, "kafe 2")
		t.eq(#CafeSave.storageCats(data), 1, "depo 1")
		local d2 = fresh()
		Roster.add(d2, cat("tabby_orange"), ctx(1, 10))
		local _, e2 = Roster.add(d2, cat("persian_white"), ctx(1, 10, { autoPlace = false }))
		t.eq(e2.placed, "storage", "otomatik kapalı")
	end)

	t.test("kapasite: dolu depoya eklenen en düşük değerli kedi askıya (silinmez); hasRoom", function()
		local data = fresh()
		Roster.add(data, cat("tabby_orange"), ctx(1, 1))
		Roster.add(data, cat("tabby_gray"), ctx(1, 1))
		t.ok(not Roster.hasRoom(data, 1, 1), "dolu")
		local _, e = Roster.add(data, cat("persian_white"), ctx(1, 1))
		t.eq(#data.quarantine, 1, "askıda bir kedi")
		t.eq(data.quarantine[1].reason, "overflow", "neden")
		t.ok(e.placed ~= "quarantine", "değerli yeni kedi kaldı")
		t.eq(#data.cats, 2, "kafe + depo")
		t.ok(uniqueUids(data), "uid benzersiz")
		-- dolu depoda birleşme yer açar
		local d2 = fresh()
		Roster.add(d2, cat("tabby_gray"), ctx(0, 2))
		Roster.add(d2, cat("tabby_gray"), ctx(0, 2))
		local _, e2 = Roster.add(d2, cat("tabby_gray"), ctx(0, 2))
		t.eq(#d2.quarantine, 0, "birleşme kurtardı")
		t.eq(e2.placed, "storage", "depoda")
	end)

	t.test("toCafe / toStorage: doğrulamalı taşıma ve nedenler", function()
		local data = fresh()
		local _, a = Roster.add(data, cat("tabby_orange"), ctx(1, 2))
		local _, b = Roster.add(data, cat("tabby_gray"), ctx(1, 2))
		local _, r1 = Roster.toCafe(data, b.cat.uid, 1)
		t.eq(r1, "cafe_full", "kafe dolu")
		local _, r2 = Roster.toCafe(data, "c999", 1)
		t.eq(r2, "not_found", "yok")
		local _, r3 = Roster.toCafe(data, a.cat.uid, 1)
		t.eq(r3, "already_in_cafe", "zaten kafede")
		t.ok(Roster.toStorage(data, a.cat.uid, 2) ~= nil, "depoya indi")
		t.ok(Roster.toCafe(data, b.cat.uid, 1) ~= nil, "kafeye çıktı")
		local _, r4 = Roster.toStorage(data, b.cat.uid, 1)
		t.eq(r4, "storage_full", "depo dolu")
		local _, r5 = Roster.toStorage(data, a.cat.uid, 2)
		t.eq(r5, "already_in_storage", "zaten depoda")
	end)

	t.test("fit: yuva/depo küçülünce taşanlar askıya, yer açılınca en değerliden geri döner", function()
		local data = fresh()
		for _, id in { "tabby_orange", "tabby_gray", "persian_white", "persian_cream", "prince_persian" } do
			Roster.add(data, cat(id), ctx(4, 10))
		end
		local out = Roster.fit(data, 2, 1, NOW)
		t.eq(#CafeSave.cafeCats(data), 2, "2 yuva")
		t.eq(#CafeSave.storageCats(data), 1, "1 depo")
		t.eq(out, 2, "2 askıda")
		t.eq(#data.cats + #data.quarantine, 5, "hiçbiri silinmedi")
		local cafe = CafeSave.cafeCats(data)
		local ids = {}
		for _, c in cafe do
			ids[c.catId] = true
		end
		t.ok(ids.prince_persian, "en değerli kafede kaldı")
		local _, back = Roster.fit(data, 4, 10, NOW)
		t.eq(back, 2, "geri döndü")
		t.eq(#data.quarantine, 0, "askı boş")
		t.eq(#CafeSave.cafeCats(data), 4, "boş yuvalar doldu")
		t.ok(uniqueUids(data), "uid benzersiz")
	end)

	t.test("sell: fiyat 30 sn'lik çıplak gelir; tek kedi satılamaz", function()
		local data = fresh()
		local _, a = Roster.add(data, cat("persian_white"), ctx(2, 5))
		local _, r = Roster.sell(data, a.cat.uid)
		t.eq(r, "last_cat", "tek kedi")
		Roster.add(data, cat("tabby_gray"), ctx(2, 5))
		local price = Roster.sell(data, a.cat.uid)
		t.eq(price, 10 * Roster.SELL_SECONDS, "Rare 10/s × 30")
		t.eq(#data.cats, 1, "silindi")
	end)

	t.test("cafeIncomeInputs: yalnızca kafe kedileri, yuva sırasıyla, sevme", function()
		local data = fresh()
		local _, a = Roster.add(data, cat("persian_white"), ctx(1, 5))
		Roster.add(data, cat("tabby_gray"), ctx(1, 5))
		local inputs = Roster.cafeIncomeInputs(data, { [a.cat.uid] = true })
		t.eq(#inputs, 1, "bir kafe kedisi")
		t.eq(inputs[1].base, 10, "taban")
		t.eq(inputs[1].petted, true, "sevildi")
	end)

	t.test("deterministik ve tutarlı: aynı tohumla 400 kedi aynı sonuç; uid benzersiz, kapasite korunur", function()
		local function run(seed)
			local data = fresh()
			local random = rng(seed)
			for _ = 1, 400 do
				local tier = if random() < 0.8 then "Common" else "Uncommon"
				local newCat = Roster.catFromResult({ tier = tier, mutation = "none" }, random)
				Roster.add(data, newCat, { slots = 8, capacity = 20, now = NOW, random = random, fuseBonusChance = 0.1 })
				t.ok(#CafeSave.storageCats(data) <= 20, "depo tavanı")
				t.ok(#CafeSave.cafeCats(data) <= 8, "yuva tavanı")
			end
			return data
		end
		local a, b = run(11), run(11)
		t.eq(#a.cats, #b.cats, "kedi sayısı")
		t.eq(a.nextUid, b.nextUid, "uid sayacı")
		for i, c in a.cats do
			t.eq(c.uid, b.cats[i].uid, "uid " .. i)
			t.eq(c.fuseLevel, b.cats[i].fuseLevel, "seviye " .. i)
		end
		t.ok(uniqueUids(a), "uid benzersiz")
	end)
end
