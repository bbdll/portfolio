-- S2.5 CafeTier: altın liste; tür, menü ve koltuk basamakla artar; kilitler; CafeCustomers basamak
-- düzeni (geçmişte tier) ve yıldız düzeninin değişmediği; GameActions.buyCafeTier.
local CafeCustomers = require("../src/shared/CafeCustomers")
local CafeSave = require("../src/shared/CafeSave")
local CafeTier = require("../src/shared/CafeTier")
local GameActions = require("../src/shared/GameActions")
local Strings = require("../src/shared/Strings")

local NOW = 1_790_000_000

local function cafeWith(tier: number?, seatCount: number)
	local seats = {}
	for i = 1, seatCount do
		table.insert(seats, { id = "s" .. i, x = i, z = 0 })
	end
	return { seed = 11, sessionStart = 0, seats = seats, history = { { t = 0, star = 1, seatCount = seatCount, tier = tier } } }
end

return function(t)
	t.test("altın liste: 10 basamak kimliği, nadirlik sırası, adlar Strings'te", function()
		local golden = { "corner", "cozy", "garden", "lavender", "golden", "sakura", "moonlit", "porcelain", "aurora", "pawsocks_dream" }
		local rarity = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Unique" }
		t.eq(#CafeTier.TIERS, 10, "adet")
		for i, id in golden do
			t.eq(CafeTier.TIERS[i].id, id, "basamak " .. i)
			t.eq(CafeTier.TIERS[i].rarity, rarity[i], "nadirlik " .. i)
			t.ok(Strings.TEXT["cafe_tier_" .. id] ~= nil, "ad " .. id)
			if i > 1 then
				t.ok(CafeTier.cost(i) > CafeTier.cost(i - 1), "bedel artar " .. i)
			end
		end
	end)

	t.test("tür, menü ve koltuk basamakla artar; her basamak en az bir yenilik", function()
		for tier = 2, 10 do
			t.ok(#CafeTier.species(tier) >= #CafeTier.species(tier - 1), "tür " .. tier)
			t.ok(#CafeTier.menu(tier) >= #CafeTier.menu(tier - 1), "menü " .. tier)
			t.ok(CafeTier.seats(tier) >= CafeTier.seats(tier - 1), "koltuk " .. tier)
			t.ok(#CafeTier.newSpecies(tier) >= 1, "yeni tür " .. tier)
		end
		t.eq(CafeTier.seats(1), 4, "T1 4 koltuk")
		t.eq(CafeTier.seats(7), 12, "T7 12 koltuk")
		t.eq(CafeTier.newSpecies(10)[1], "duchess_velvet", "T10 VIP")
	end)

	t.test("canUpgrade: sıra, bedel, rebirth ve Index kilitleri, tavan", function()
		t.ok(CafeTier.canUpgrade(CafeTier.cost(2), 1, 0, 0), "T2")
		t.eq(select(2, CafeTier.canUpgrade(CafeTier.cost(2) - 1, 1, 0, 0)), "not_enough_cash", "para")
		t.eq(select(2, CafeTier.canUpgrade(1e20, 6, 1, 999)), "locked_rebirth", "T7 rebirth")
		t.eq(select(2, CafeTier.canUpgrade(1e20, 6, 2, 10)), "locked_index", "T7 Index")
		t.ok(CafeTier.canUpgrade(1e20, 6, 2, 250), "T7")
		t.eq(select(2, CafeTier.canUpgrade(1e20, 10, 99, 999)), "max_tier", "tavan")
	end)

	t.test("CafeCustomers: basamak düzeninde tür/koltuk basamağa bağlı; tier yoksa yıldız düzeni aynı", function()
		CafeCustomers.clearCache()
		local low = CafeCustomers.visitsBetween(cafeWith(1, 12) :: any, 0, 7200)
		local seatsUsed = {}
		for _, v in low do
			t.ok(v.species == "bunny" or v.species == "hedgehog", "T1 türü " .. v.species)
			t.eq(v.tier, 1, "ziyarette basamak")
			seatsUsed[v.seatId] = true
		end
		local count = 0
		for _ in seatsUsed do
			count += 1
		end
		t.ok(count <= 4, "T1 en fazla 4 koltuk")
		local high = CafeCustomers.visitsBetween(cafeWith(9, 12) :: any, 0, 6 * 3600)
		local seen = {}
		for _, v in high do
			seen[v.species] = true
			t.ok(v.species ~= "duchess_velvet", "T9'da VIP yok")
		end
		t.ok(seen.koala or seen.pandacub, "T4 türleri T9'da")
		-- yıldız düzeni: yeni türler hiç çıkmaz
		local legacy = CafeCustomers.visitsBetween(cafeWith(nil, 12) :: any, 0, 7200)
		for _, v in legacy do
			t.ok(v.tier == nil, "yıldız düzeni")
			t.ok(v.species ~= "koala" and v.species ~= "starwhale", "yeni tür yıldız düzeninde yok")
		end
	end)

	t.test("GameActions.buyCafeTier: bedel, basamak, olay, müşteri çizelgesine kayıt", function()
		local data = CafeSave.default(NOW, { startingCash = 0 } :: any)
		local ctx = { now = NOW, random = function()
			return 0.5
		end, session = GameActions.newSession() }
		ctx.session.cafe = { seed = 1, sessionStart = NOW, seats = { { id = "a", x = 1, z = 1 } }, history = { { t = NOW, star = 3, seatCount = 1 } } }
		local ok, reason = GameActions.apply(data, { kind = "buyCafeTier" }, ctx)
		t.ok(not ok and reason == "not_enough_cash", "para yok")
		data.cash = CafeTier.cost(2) + 5
		ctx.now = NOW + 10
		local ok2, _, events = GameActions.apply(data, { kind = "buyCafeTier" }, ctx)
		t.ok(ok2, "alındı")
		t.eq(data.cafe.tier, 2, "basamak")
		t.eq(data.cash, 5, "bedel")
		local up
		for _, e in events do
			if e.kind == "tier_up" then
				up = e
			end
		end
		t.eq(up.id, "cozy", "olay")
		local last = ctx.session.cafe.history[#ctx.session.cafe.history]
		t.eq(last.tier, 2, "çizelgede basamak")
		t.eq(last.star, 3, "yıldız korunur")
		t.eq(last.t, NOW + 10, "zaman")
	end)
end
