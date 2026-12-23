local CafeCustomers = require("../src/shared/CafeCustomers")
local Golden = require("./CafeCustomersGolden")
local Strings = require("../src/shared/Strings")
local CatCatalog = require("../src/shared/CatCatalog")

local SESSION = 1_790_000_000.25
local HOUR = 3600

local function makeCafe(star: number, seatCount: number, extra: { [string]: any }?)
	local seats = {}
	for i = 1, 12 do
		table.insert(seats, { id = string.format("s%02d", i), x = i * 3, z = 10 })
	end
	local cafe = {
		seed = 987654321,
		sessionStart = SESSION,
		seats = seats,
		history = { { t = SESSION, star = star, seatCount = seatCount } },
	}
	for key, value in extra or {} do
		(cafe :: any)[key] = value
	end
	return cafe
end

local function testRandom(seed: number)
	local state = seed
	return function(): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state / 4294967296
	end
end

local function sameVisit(a, b): boolean
	for _, key in { "id", "seatId", "species", "regularId", "drink", "favoriteDrink", "star", "arrive", "eat", "endAt" } do
		if a[key] ~= b[key] then
			return false
		end
	end
	return a.interaction.kind == b.interaction.kind and a.interaction.offset == b.interaction.offset
end

-- Bir saatlik bahşiş payı: tipik / anında / AFK servis modelleriyle.
local function tipShare(cafe, mode: string): number
	local passive = 1000
	local random = testRandom(4242)
	local total = 0
	for _, visit in CafeCustomers.visitsBetween(cafe, SESSION, SESSION + HOUR) do
		local servedAt: number? = nil
		local hearts = 0
		if mode == "typical" then
			servedAt = visit.windowStart + 2 + 13 * random()
			hearts = math.floor(random() * 6)
		elseif mode == "best" then
			servedAt = visit.windowStart
			hearts = 5
		end
		total += CafeCustomers.tip(visit, servedAt, cafe, passive, hearts)
	end
	return total / (passive * HOUR)
end

return function(t)
	t.test("altın liste: tür, müdavim, hediye, içecek, etkileşim kimlikleri sabit", function()
		for i, id in Golden.species do
			t.eq(CafeCustomers.SPECIES[i].id, id, "tür " .. i)
		end
		for i, id in Golden.regulars do
			t.eq(CafeCustomers.REGULARS[i].id, id, "müdavim " .. i)
			t.eq(CafeCustomers.REGULARS[i].gift, Golden.gifts[i], "hediye " .. i)
		end
		for i, id in Golden.drinks do
			t.eq(CafeCustomers.DRINKS[i].id, id, "içecek " .. i)
		end
		for i, id in Golden.interactions do
			t.eq(CafeCustomers.INTERACTIONS[i].id, id, "etkileşim " .. i)
		end
	end)

	t.test("adlar Strings'te; müdavim favorileri geçerli; her türde 2–3 müdavim", function()
		local breeds = {}
		for _, tier in CatCatalog.TIERS do
			for _, cat in CatCatalog.ofTier(tier.id) do
				breeds[cat.visual.breed] = true
			end
		end
		local drinks = {}
		for _, d in CafeCustomers.DRINKS do
			drinks[d.id] = true
			t.ok(Strings.TEXT["drink_" .. d.id] ~= nil, "drink_" .. d.id)
		end
		local count = {}
		for _, r in CafeCustomers.REGULARS do
			t.ok(Strings.TEXT["regular_" .. r.id] ~= nil, "regular_" .. r.id)
			t.ok(breeds[r.favoriteBreed], r.id .. " favori ırk " .. r.favoriteBreed)
			t.ok(drinks[r.favoriteDrink], r.id .. " favori içecek")
			count[r.species] = (count[r.species] or 0) + 1
		end
		for _, s in CafeCustomers.SPECIES do
			t.ok(Strings.TEXT["customer_" .. s.id] ~= nil, "customer_" .. s.id)
			if not s.vip then
				t.ok((count[s.id] or 0) >= 2 and (count[s.id] or 0) <= 3, s.id .. " müdavim sayısı")
			end
		end
	end)

	t.test("determinizm: aynı girdi aynı ziyaretler; oturum başlangıcı değişince farklı", function()
		local cafe = makeCafe(6, 12)
		local a = CafeCustomers.visitsBetween(cafe, SESSION, SESSION + 1800)
		CafeCustomers.clearCache()
		local b = CafeCustomers.visitsBetween(makeCafe(6, 12), SESSION, SESSION + 1800)
		t.eq(#a, #b, "sayı")
		for i = 1, #a do
			t.ok(sameVisit(a[i], b[i]), "ziyaret " .. i)
		end
		local other = makeCafe(6, 12, { sessionStart = SESSION + 7 })
		other.history[1].t = SESSION + 7
		local c = CafeCustomers.visitsBetween(other, SESSION + 7, SESSION + 1807)
		local differs = #c ~= #a
		for i = 1, math.min(#a, #c) do
			differs = differs or a[i].species ~= c[i].species or math.abs((a[i].arrive - SESSION) - (c[i].arrive - SESSION - 7)) > 1e-6
		end
		t.ok(differs, "farklı oturum farklı müşteriler")
	end)

	t.test("akış: 63–83 sn, pencere 30, yeme 20–40, etkileşim 10–15 servis→ödeme içinde, fazlar", function()
		local cafe = makeCafe(10, 12)
		local visits = CafeCustomers.visitsBetween(cafe, SESSION, SESSION + 2 * HOUR)
		t.ok(#visits > 500, "yeterli ziyaret " .. #visits)
		for _, v in visits do
			local length = v.endAt - v.arrive
			t.ok(length >= 63 - 1e-6 and length <= 83 + 1e-6, "süre " .. length)
			t.ok(math.abs(v.windowEnd - v.windowStart - 30) < 1e-9, "pencere")
			t.ok(v.eat >= 20 - 1e-9 and v.eat <= 40 + 1e-9, "yeme " .. v.eat)
			t.ok(v.interaction.duration >= 10 and v.interaction.duration <= 15, "etkileşim süresi")
			for _, servedAt in { v.windowStart + 3, v.windowEnd, nil :: number? } do
				local served = servedAt or v.windowEnd
				local found = nil
				local step = 0.25
				local time = served
				while time < v.payAt do
					found = found or CafeCustomers.interactionAt(v, time, servedAt)
					time += step
				end
				t.ok(found ~= nil and found.t0 >= served - 1e-9 and found.t1 <= v.payAt + 1e-9, "etkileşim aralıkta")
			end
		end
		local v = visits[1]
		local served = v.windowStart + 4
		local expected = {
			{ v.arrive + 1, "enter" },
			{ v.windowStart + 1, "waiting" },
			{ served + 1, "eating" },
			{ served + v.eat + 1, "linger" },
			{ v.payAt + 1, "pay" },
			{ v.leaveAt + 1, "exit" },
		}
		for _, pair in expected do
			t.eq(CafeCustomers.phaseAt(v, pair[1], served), pair[2], "faz @" .. pair[1] - v.arrive)
		end
		t.eq(CafeCustomers.phaseAt(v, v.endAt + 0.01, served), nil, "sonra yok")
		-- servis yoksa pencere sonuna kadar bekler, sonra kafe servisiyle yer (oyalanma yok)
		t.eq(CafeCustomers.phaseAt(v, v.windowEnd - 0.01, nil), "waiting", "servissiz bekler")
		t.eq(CafeCustomers.phaseAt(v, v.windowEnd + 0.01, nil), "eating", "kafe servisi")
		t.eq(CafeCustomers.phaseAt(v, v.payAt - 0.01, nil), "eating", "oyalanma yok")
	end)

	t.test("koltuklar: çakışma yok, sadece aktif koltuklar, koltuk azalınca yenisi gelmez", function()
		local visits = CafeCustomers.visitsBetween(makeCafe(1, 12), SESSION, SESSION + 2 * HOUR)
		local bySeat = {}
		for _, v in visits do
			t.ok(v.seatIndex <= 4, "1★'da en fazla 4 koltuk: " .. v.seatId)
			bySeat[v.seatId] = bySeat[v.seatId] or {}
			table.insert(bySeat[v.seatId], v)
		end
		for _, list in bySeat do
			for i = 1, #list - 1 do
				t.ok(list[i].endAt <= list[i + 1].arrive + 1e-9, "aynı koltukta çakışma")
			end
		end
		local change = SESSION + 1200
		local shrink = makeCafe(10, 12)
		table.insert(shrink.history, { t = change, star = 10, seatCount = 6 })
		for _, v in CafeCustomers.visitsBetween(shrink, SESSION, SESSION + 2 * HOUR) do
			if v.arrive >= change then
				t.ok(v.seatIndex <= 6, "azaldıktan sonra koltuk " .. v.seatId)
			end
		end
	end)

	t.test("ilk müşteri oturum + 20 sn'de ilk koltukta", function()
		local visit = CafeCustomers.visitAt(makeCafe(1, 4), "s01", SESSION + 21)
		t.ok(visit ~= nil and math.abs(visit.arrive - (SESSION + 20)) < 1e-9, "ilk varış")
	end)

	t.test("varış hızı: doymamış düzende aralık I(yıldız) ±%10, doygunda daha uzun", function()
		for _, case in { { 1, 4 }, { 5, 8 }, { 10, 12 } } do
			local cafe = makeCafe(case[1], case[2])
			local n = #CafeCustomers.visitsBetween(cafe, SESSION + 600, SESSION + 600 + 3 * HOUR)
			local interval = 3 * HOUR / n
			local expected = CafeCustomers.arrivalInterval(case[1])
			print(string.format("[UK:CafeCustomers] %d★/%d koltuk: aralık %.2f sn (hedef %.2f)", case[1], case[2], interval, expected))
			t.ok(math.abs(interval - expected) / expected <= 0.10, ("%d★ aralık %.2f"):format(case[1], interval))
		end
		local saturated = #CafeCustomers.visitsBetween(makeCafe(10, 4), SESSION, SESSION + HOUR)
		t.ok(HOUR / saturated > 15, "4 koltukta 10★ doyar")
	end)

	t.test("yıldız değişince değişiklikten önce gelen ziyaretler birebir aynı", function()
		local change = SESSION + 1000
		local plain = makeCafe(5, 12)
		local changed = makeCafe(5, 12)
		table.insert(changed.history, { t = change, star = 9, seatCount = 12 })
		local a = CafeCustomers.visitsBetween(plain, SESSION, change)
		local b = CafeCustomers.visitsBetween(changed, SESSION, change)
		t.eq(#a, #b, "sayı")
		for i = 1, #a do
			t.ok(sameVisit(a[i], b[i]), "ziyaret " .. a[i].id)
		end
		local after = CafeCustomers.visitsBetween(changed, change + 200, SESSION + 2 * HOUR)
		local sawNew = false
		for _, v in after do
			t.eq(v.star, 9, "sonrası yeni yıldızla")
			sawNew = sawNew or v.seatIndex > CafeCustomers.maxSeats(5)
		end
		t.ok(sawNew, "yeni açılan koltuklar kullanılıyor")
	end)

	t.test("türler yıldıza göre açılır; nadir oranı ±%25; müdavim aynı anda iki koltukta değil", function()
		for _, star in { 1, 3, 5 } do
			for _, v in CafeCustomers.visitsBetween(makeCafe(star, 12), SESSION, SESSION + HOUR) do
				local species = CafeCustomers.species(v.species)
				t.ok(species ~= nil and species.star <= star and not species.rare and not species.vip, star .. "★ tür " .. v.species)
			end
		end
		local cafe = makeCafe(10, 12)
		local visits = CafeCustomers.visitsBetween(cafe, SESSION, SESSION + 10 * HOUR)
		local rare, normal = 0, 0
		for _, v in visits do
			local species = CafeCustomers.species(v.species)
			if species and not species.vip then
				normal += 1
				if species.rare then
					rare += 1
				end
			end
		end
		local ratio = rare / normal
		t.ok(math.abs(ratio - 0.08) / 0.08 <= 0.25, "nadir oranı " .. ratio)
		local byRegular = {}
		for _, v in visits do
			if v.regularId then
				byRegular[v.regularId] = byRegular[v.regularId] or {}
				table.insert(byRegular[v.regularId], v)
			end
		end
		local regulars = 0
		for _, list in byRegular do
			regulars += #list
			for i = 1, #list - 1 do
				t.ok(list[i].endAt <= list[i + 1].arrive + 1e-9, "müdavim çakışması " .. list[i].regularId)
			end
		end
		t.ok(regulars / #visits > 0.2, "müdavim oranı " .. regulars / #visits)
		t.ok(CafeCustomers.debugMaxDepth(cafe) <= 1, "özyineleme derinliği")
	end)

	t.test("S1.2b VIP: gerçek zamana bağlı; oran 0.30 ± 0.05; pencere başına en fazla 1", function()
		local cafe = makeCafe(10, 4)
		local with = 0
		for w = 1, 2000 do
			if CafeCustomers.vipPlan(cafe, w) then
				with += 1
			end
		end
		local ratio = with / 2000
		print(string.format("[UK:CafeCustomers] VIP gelen pencere oranı: %.3f", ratio))
		t.ok(math.abs(ratio - 0.30) <= 0.05, "oran " .. ratio)

		-- Oturum ne zaman başlarsa başlasın VIP aynı anda gelir (çık-gir ile yeniden deneme yok).
		local tried = 0
		for w = 1, 400 do
			local plan = CafeCustomers.vipPlan(cafe, w)
			if plan and tried < 6 then
				tried += 1
				local seen = {}
				for _, delay in { 1200, 600, 0 } do
					local session = makeCafe(10, 4, { sessionStart = plan.arrive - delay - 1 })
					session.history[1].t = session.sessionStart
					local count, at = 0, nil
					for _, v in CafeCustomers.visitsBetween(session, plan.arrive - 3 * 3600, plan.arrive + 3 * 3600) do
						if v.species == "duchess_velvet" then
							count += 1
							at = v.arrive
						end
					end
					t.eq(count, 1, "pencerede tek VIP")
					table.insert(seen, at)
				end
				t.ok(seen[1] == seen[2] and seen[2] == seen[3] and seen[1] == plan.arrive, "oturumdan bağımsız VIP zamanı")
				-- VIP'den sonra açılan oturumda VIP yok (kaçırıldı)
				local late = makeCafe(10, 4, { sessionStart = plan.arrive + 1 })
				late.history[1].t = late.sessionStart
				for _, v in CafeCustomers.visitsBetween(late, late.sessionStart, late.sessionStart + 3600) do
					t.ok(v.species ~= "duchess_velvet" or v.arrive > plan.arrive + 3600, "kaçırılan VIP geri gelmez")
				end
				-- 7★'da gelmez
				local low = makeCafe(7, 4, { sessionStart = plan.arrive - 601 })
				low.history[1].t = low.sessionStart
				for _, v in CafeCustomers.visitsBetween(low, plan.arrive - 600, plan.arrive + 600) do
					t.ok(v.species ~= "duchess_velvet", "7★'da VIP yok")
				end
			end
		end
		t.eq(tried, 6, "yeterli VIP penceresi")
	end)

	t.test("waitingAt: sadece sipariş penceresinde", function()
		local cafe = makeCafe(5, 8)
		local v = CafeCustomers.visitsBetween(cafe, SESSION + 600, SESSION + 900)[1]
		t.ok(CafeCustomers.waitingAt(cafe, v.seatId, v.windowStart) ~= nil, "pencere başı")
		t.ok(CafeCustomers.waitingAt(cafe, v.seatId, v.windowStart + 15).id == v.id, "pencere içi")
		t.ok(CafeCustomers.waitingAt(cafe, v.seatId, v.windowEnd) ~= nil, "pencere sonu")
		t.eq(CafeCustomers.waitingAt(cafe, v.seatId, v.windowStart - 0.01), nil, "giriş sırasında")
		t.eq(CafeCustomers.waitingAt(cafe, v.seatId, v.windowEnd + 0.01), nil, "pencere sonrası")
		t.eq(CafeCustomers.waitingAt(cafe, "yok", v.windowStart + 1), nil, "bilinmeyen koltuk")
		t.eq(CafeCustomers.waitingAt(cafe, "s12", v.windowStart + 1), nil, "kapalı koltuk (5★'da 8 koltuk)")
	end)

	t.test("memnuniyet ve bahşiş formülü sınırları; menü yıldızla açılır", function()
		local cafe = makeCafe(1, 4)
		local v = table.clone(CafeCustomers.visitsBetween(cafe, SESSION, SESSION + 600)[1])
		v.regularId, v.favoriteDrink = nil, false
		t.eq(CafeCustomers.satisfaction(v, v.windowStart, cafe), 1, "anında")
		t.eq(CafeCustomers.satisfaction(v, v.windowEnd, cafe), 0.5, "pencere sonu")
		t.eq(CafeCustomers.satisfaction(v, nil, cafe), 0.4, "kafe servisi")
		t.eq(CafeCustomers.satisfaction(v, v.windowEnd + 1, cafe), 0.4, "geç servis = kafe servisi")
		local r = CafeCustomers.REGULARS[1]
		v.regularId, v.favoriteDrink = r.id, true
		local withBreed = makeCafe(1, 4, { catBreeds = { r.favoriteBreed } })
		t.eq(CafeCustomers.satisfaction(v, v.windowStart, withBreed), 1.2, "tavan 1.2")
		t.eq(CafeCustomers.tip(v, nil, cafe, 0, 0), 0, "pasif gelir 0")
		t.ok(CafeCustomers.tip(v, nil, cafe, 0.001, 0) == 1, "en az 1")
		t.ok(CafeCustomers.tip(v, v.windowStart, cafe, 1000, 5) > CafeCustomers.tip(v, v.windowStart, cafe, 1000, 0), "kalp artırır")
		t.eq(table.concat(CafeCustomers.menu(1), ","), "latte,cocoa", "1★ menü")
		t.eq(table.concat(CafeCustomers.menu(9), ","), "latte,cocoa,matcha,berry_tea,honey_milk,caramel", "9★ menü")
		for _, visit in CafeCustomers.visitsBetween(cafe, SESSION, SESSION + HOUR) do
			t.ok(visit.drink == "latte" or visit.drink == "cocoa", "1★'da kapalı içecek istenmez")
			if visit.regularId then
				local regular = CafeCustomers.regular(visit.regularId)
				if regular and visit.favoriteDrink then
					t.ok(regular.favoriteDrink == "latte" or regular.favoriteDrink == "cocoa", "kapalı favori bonus almaz")
				end
			end
		end
	end)

	t.test("bahşiş payı (1 saat): tipik %15–25, en iyi ≤ %25, AFK raporlanır", function()
		for _, case in { { 1, 4 }, { 5, 8 }, { 10, 12 } } do
			local cafe = makeCafe(case[1], case[2])
			local typical = tipShare(cafe, "typical")
			local best = tipShare(makeCafe(case[1], case[2], { catBreeds = { "ScottishFold", "Calico", "Munchkin", "Tabby", "NorwegianForest", "Persian", "TurkishVan", "Tortie", "Shorthair", "RussianBlue", "MaineCoon", "Abyssinian", "Ragdoll", "Bengal", "Bicolor", "Tuxedo", "TurkishAngora", "Siamese", "Sphynx" } }), "best")
			local afk = tipShare(cafe, "afk")
			print(string.format("[UK:CafeCustomers] %d★/%d koltuk bahşiş payı: tipik %.3f, en iyi %.3f, AFK %.3f", case[1], case[2], typical, best, afk))
			t.ok(typical >= 0.15 and typical <= 0.25, ("%d★ tipik %.3f"):format(case[1], typical))
			t.ok(best <= 0.25, ("%d★ en iyi %.3f"):format(case[1], best))
			t.ok(afk > 0 and afk < typical, "AFK düşük ama sıfır değil")
		end
	end)

	t.test("Kafe Yıldızı ve kalpler", function()
		t.eq(CafeCustomers.star({ satisfactionAvg = 0.4, decorScore = 0, collectionCount = 0 }), 1, "en düşük")
		t.eq(CafeCustomers.star({ satisfactionAvg = 1.2, decorScore = 35, collectionCount = 150 }), 10, "en yüksek")
		local last = 0
		for step = 0, 20 do
			local f = step / 20
			local star = CafeCustomers.star({ satisfactionAvg = 0.4 + 0.8 * f, decorScore = 35 * f, collectionCount = 150 * f })
			t.ok(star >= last, "monoton")
			last = star
		end
		for points, hearts in { [0] = 1, [4] = 1, [5] = 2, [14] = 2, [15] = 3, [30] = 4, [49] = 4, [50] = 5, [999] = 5 } do
			t.eq(CafeCustomers.heartsFor(points), hearts, "kalp " .. points)
		end
		local cafe = makeCafe(1, 4)
		local v = table.clone(CafeCustomers.visitsBetween(cafe, SESSION, SESSION + 600)[1])
		local r = CafeCustomers.REGULARS[1]
		v.regularId, v.favoriteDrink = r.id, true
		t.eq(CafeCustomers.heartPoints(v, v.windowStart + 1, r.favoriteBreed), 3, "hepsi")
		t.eq(CafeCustomers.heartPoints(v, nil, nil), 1, "kafe servisi: sadece favori içecek")
		v.regularId = nil
		t.eq(CafeCustomers.heartPoints(v, v.windowStart, r.favoriteBreed), 0, "anonim")
	end)

	t.test("performans: 12 koltuk × 1 saat < 5 ms", function()
		local cafe = makeCafe(10, 12, { seed = 13579 })
		CafeCustomers.clearCache()
		local start = os.clock()
		CafeCustomers.visitsBetween(cafe, SESSION, SESSION + HOUR)
		local elapsed = os.clock() - start
		print(string.format("[UK:Perf] CafeCustomers 12 koltuk × 1 saat: %.2f ms", elapsed * 1000))
		t.ok(elapsed < 0.005, "süre " .. elapsed * 1000 .. " ms")
	end)
end
