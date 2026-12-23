-- S4.1 CatScene: 24 kedi + 12 müşteri, 60 sn; kare başı < 0.2 ms, ayırma yok, deterministik; LOD.
local CatScene = require("../src/shared/CatScene")
local Decor = require("../src/shared/Decor")

local T0 = 36000

local function build()
	local layout = Decor.DEFAULT_LAYOUT
	for i, spot in { { 0, 3 }, { 10, 3 }, { 22, 3 } } do -- masa 4 × 4 hücre (Mac, 2026-09-27)
		layout = Decor.place(layout, "table_4", spot[1], spot[2], 0) :: any
		assert(layout, "masa " .. i)
	end
	for _, spot in { { 7, 13 }, { 9, 13 }, { 11, 13 }, { 13, 13 }, { 15, 13 }, { 17, 13 } } do
		layout = Decor.place(layout, "cushion", spot[1], spot[2], 0) or layout
	end
	local out = Decor.toCafe(layout, 0)
	local uids = {}
	for i = 1, 24 do
		table.insert(uids, "c" .. i)
	end
	local seats = {}
	for i = 1, math.min(12, #out.seats) do
		table.insert(seats, out.seats[i])
	end
	local cats = { seed = 42, catIds = uids, pois = out.pois, obstacles = out.obstacles, bounds = out.bounds, entrance = out.entrance }
	local customers = { seed = 7, sessionStart = 0, seats = seats, history = { { t = 0, star = 8, seatCount = #seats, tier = 7 } } }
	return CatScene.new(cats, customers, {}), #seats
end

return function(t)
	t.test("kare: 24 kedi konumlu, müşteriler koltukta, sonuç deterministik", function()
		local a, seatCount = build()
		local b = build()
		t.eq(seatCount, 12, "12 koltuk")
		local sawCustomer = false
		for step = 0, 600 do
			local time = T0 + step * 0.1
			local fa = CatScene.frame(a, time)
			local fb = CatScene.frame(b, time)
			t.eq(fa.catCount, 24, "kedi sayısı")
			for i = 1, fa.catCount do
				local ca, cb = fa.cats[i], fb.cats[i]
				t.ok(ca.x == cb.x and ca.z == cb.z and ca.pose == cb.pose and ca.yaw == cb.yaw, "deterministik " .. i)
				t.ok(ca.x >= 0 and ca.x <= Decor.BOUNDS.maxX and ca.z >= 0 and ca.z <= Decor.BOUNDS.maxZ, "içeride")
				t.ok(ca.blend >= 0 and ca.blend <= 1, "geçiş")
			end
			if fa.customerCount > 0 then
				sawCustomer = true
				t.eq(fa.customerCount, fb.customerCount, "müşteri sayısı")
			end
		end
		t.ok(sawCustomer, "müşteri görüldü")
	end)

	t.test("performans: 60 sn × 60 fps, kare başı < 0.2 ms; kare başı bellek ayırma yok", function()
		local scene = build()
		CatScene.prefetch(scene, T0)
		CatScene.frame(scene, T0) -- havuzlar ısınsın
		for step = 0, 3599 do
			CatScene.frame(scene, T0 + step / 60)
		end
		local before = collectgarbage("count")
		local start = os.clock()
		for step = 0, 3599 do
			CatScene.frame(scene, T0 + step / 60)
		end
		local per = (os.clock() - start) / 3600
		local grown = collectgarbage("count") - before
		print(string.format("[UK:Perf] CatScene 24 kedi + 12 müşteri: kare başı %.4f ms, 3600 karede bellek +%.1f KB", per * 1000, grown))
		t.ok(per < 0.0002, "kare " .. per * 1000 .. " ms")
		t.ok(grown < 16, "ayırma yok (" .. grown .. " KB)")
	end)

	t.test("LOD: visibleSet en yakın budget kedi, sıralı; tablo yeniden kullanılır", function()
		local scene = build()
		local frame = CatScene.frame(scene, T0 + 5)
		local list = CatScene.visibleSet(scene, Decor.ENTRANCE.x, 0, 8)
		t.eq(#list, 8, "bütçe")
		local function d(uid)
			for i = 1, frame.catCount do
				local c = frame.cats[i]
				if c.uid == uid then
					return (c.x - Decor.ENTRANCE.x) ^ 2 + c.z ^ 2
				end
			end
			return math.huge
		end
		for i = 2, #list do
			t.ok(d(list[i - 1]) <= d(list[i]), "sıralı")
		end
		t.eq(CatScene.visibleSet(scene, 0, 0, 30), list, "aynı tablo")
		t.eq(#list, 24, "bütçe kedi sayısından büyükse hepsi")
	end)
end
