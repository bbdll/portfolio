-- S2.4 Events: UTC'ye bağlı deterministik zamanlama, Cumartesi partisi, Kutu Arabası stoğu, luck tavanı
-- ve etkinliklerin gün/hafta/ay hedeflerine etkisi (analitik rapor).
local Boxes = require("../src/shared/Boxes")
local CatCatalog = require("../src/shared/CatCatalog")
local Events = require("../src/shared/Events")

local T0 = 1_790_000_000

return function(t)
	t.test("altın liste; luck tavanı Boxes ile aynı", function()
		t.eq(Events.DEFS[1].id, "catnip_rain")
		t.eq(Events.DEFS[2].id, "cat_party")
		t.eq(Events.EVENT_CAP, Boxes.LUCK_CAPS.event, "tavan")
	end)

	t.test("Catnip Rain: her 30 dk'da 3 dk; nextStart; tüm sunucularda aynı (yalnız t'ye bağlı)", function()
		local start = Events.nextStart("catnip_rain", T0) :: number
		t.eq(start % 1800, 0, "yarım saat başı")
		t.eq(#Events.activeAt(start - 1) == 0 or Events.activeAt(start - 1)[1].id ~= "catnip_rain", true, "öncesinde yok")
		local a = Events.activeAt(start + 10)
		t.eq(a[1].id, "catnip_rain", "başladı")
		t.eq(a[1].endsAt, start + 180, "3 dk")
		t.eq(Events.luckAt(start + 179), 0.5, "luck")
		t.eq(Events.luckAt(start + 180), 0, "bitti")
		t.eq(Events.nextStart("catnip_rain", start + 10), start + 1800, "sonraki")
		local minutes = 0
		for s = 0, 86400 - 1, 60 do
			if Events.luckAt(T0 + s) > 0 then
				minutes += 1
			end
		end
		t.ok(math.abs(minutes - 384) <= 3, "günde ~48 × 3 dk yağmur + 24 × 10 dk Şanslı Saat (S5.5): " .. minutes)
	end)

	t.test("Cat Party: her Cumartesi 1 sa, luck ×2 ve özel kutu; iki etkinlik üst üste binince toplam ≤ +2.0", function()
		local start = Events.nextStart("cat_party", T0) :: number
		local weekday = (math.floor(start / 86400) + 4) % 7 -- 0 = Pazar
		t.eq(weekday, 6, "Cumartesi")
		local party
		for _, e in Events.activeAt(start + 60) do
			if e.id == "cat_party" then
				party = e
			end
		end
		t.ok(party ~= nil and party.specialBox == "party", "özel kutu")
		t.eq(party.endsAt - party.startedAt, 3600, "1 sa")
		t.eq(Events.luckAt(start + 60), 1.5, "parti + yağmur (yarım saat başı)")
		t.ok(Events.luckAt(start + 60) <= Events.EVENT_CAP, "tavan")
		t.eq(Events.nextStart("cat_party", start + 60), start + 7 * 86400, "haftaya")
		local ctx = Events.contextAt(start + 60)
		t.eq(ctx and ctx.id, "cat_party", "HUD bağlamı en geç biten")
		t.eq(Events.contextAt(start - 1000), nil, "etkinlik yok")
	end)

	t.test("Kutu Arabası: 5 dk'lık dilimle deterministik stok, oyuncu başı 1–3 adet, R3 özel teklif", function()
		local a = Events.cartStock(T0, 77)
		local b = Events.cartStock(T0 + 10, 77)
		t.eq(a.slot, b.slot, "aynı dilim")
		for i, offer in a.offers do
			t.eq(offer.box, b.offers[i].box, "aynı stok")
			t.ok(offer.limit >= 1 and offer.limit <= 3, "limit")
			t.ok(Boxes.price(offer.box) ~= nil, "gerçek kutu")
		end
		t.eq(#a.offers, Events.CART_OFFERS, "3 teklif")
		t.eq(a.endsAt % Events.CART_PERIOD, 0, "dilim sonu")
		local changed = false
		for k = 1, 20 do
			local c = Events.cartStock(T0 + k * 300, 77)
			for i, offer in c.offers do
				if offer.box ~= a.offers[i].box then
					changed = true
				end
			end
		end
		t.ok(changed, "stok değişir")
		local special = Events.cartStock(T0, 77, true)
		t.eq(special.offers[#special.offers].box, "cosmic", "R3 özel")
	end)

	t.test("rapor: etkinliklerin ortalama luck etkisi ve gün/hafta/ay hedefleri (±%25)", function()
		local avg = Events.averageMultiplier()
		print(string.format("[UK:Ekonomi] S2.4 etkinlik ortalama luck çarpanı ×%.3f (yağmur %%10 zaman +0.5, parti haftada 1 sa +1.0, Şanslı Saat %%17 zaman +1.0)", avg))
		t.ok(avg > 1 and avg < 1.3, "ortalama etki ≤ ×1.3 (S5.5 Şanslı Saat dahil)")
		-- 1. gün: yetenek + rebirth; etkinlik zamanı ağırlıklı ortalama (Legendary sayısı luck ile ~doğrusal)
		local base = { skill = 1, rebirth = 0.5 }
		local c0 = Boxes.chances("basic", base, Boxes.newState(), CatCatalog.TIERS)
		local rain = { skill = 1, rebirth = 0.5, event = 0.5 }
		local c1 = Boxes.chances("basic", rain, Boxes.newState(), CatCatalog.TIERS)
		local share = 180 / 1800
		local dayLeg = 5400 * ((1 - share) * c0.Legendary + share * c1.Legendary)
		print(string.format("[UK:Ekonomi] S2.4 1. gün Legendary etkinliksiz %.1f → yağmurla %.1f (hedef 15 ±%%25)", 5400 * c0.Legendary, dayLeg))
		t.ok(dayLeg >= 15 * 0.75 and dayLeg <= 15 * 1.25, "gün Legendary")
	end)
end
