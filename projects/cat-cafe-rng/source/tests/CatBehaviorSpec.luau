local CatBehavior = require("../src/shared/CatBehavior")
local CafeCustomers = require("../src/shared/CafeCustomers")

-- Test kafesi: 48×40 alan, tezgâh + 4 masa, 5 POI (biri yüksek pencere), kapı güneyde.
local function makeCafe(count: number, extra: { [string]: any }?)
	local ids = {}
	for i = 1, count do
		table.insert(ids, string.format("cat%02d", i))
	end
	local cafe = {
		seed = CatBehavior.seedFromUserId(123456789),
		catIds = ids,
		bounds = { minX = 0, maxX = 48, minZ = 0, maxZ = 40 },
		entrance = { x = 24, z = 0.5 },
		obstacles = {
			{ minX = 4, maxX = 16, minZ = 4, maxZ = 7 }, -- tezgâh
			{ minX = 22, maxX = 25, minZ = 10, maxZ = 13 },
			{ minX = 32, maxX = 35, minZ = 10, maxZ = 13 },
			{ minX = 22, maxX = 25, minZ = 20, maxZ = 23 },
			{ minX = 32, maxX = 35, minZ = 20, maxZ = 23 },
		},
		pois = {
			{ id = "cushion1", kind = "cushion", x = 6, z = 34, capacity = 1 },
			{ id = "bowl1", kind = "bowl", x = 42, z = 4, capacity = 2 },
			{ id = "window1", kind = "window", x = 24, z = 39.5, y = 3, capacity = 1, approachX = 24, approachZ = 37 },
			{ id = "yarn1", kind = "yarn", x = 14, z = 20, capacity = 1 },
			{ id = "tree1", kind = "tree", x = 44, z = 30, y = 4, capacity = 2, approachX = 42, approachZ = 30 },
		},
	}
	for key, value in extra or {} do
		(cafe :: any)[key] = value
	end
	return cafe
end

local BLOCK = CatBehavior.BLOCK_SECONDS
local ANCHOR_OVERRUN = 10 -- denetim: çapa segmenti bütçe üst sınırını en fazla bu kadar aşabilir
local EXPANDED = {}
for _, o in makeCafe(0).obstacles do
	local r = CatBehavior.CAT_RADIUS
	table.insert(EXPANDED, { minX = o.minX - r, maxX = o.maxX + r, minZ = o.minZ - r, maxZ = o.maxZ + r })
end

-- Bağımsız kesişim testi: parçayı ince örnekleyip engelin (payla) içine giren nokta var mı.
local function crossesObstacle(seg): boolean
	for k = 0, 200 do
		local f = k / 200
		local x = seg.fromX + (seg.toX - seg.fromX) * f
		local z = seg.fromZ + (seg.toZ - seg.fromZ) * f
		for _, r in EXPANDED do
			if x > r.minX + 1e-6 and x < r.maxX - 1e-6 and z > r.minZ + 1e-6 and z < r.maxZ - 1e-6 then
				return true
			end
		end
	end
	return false
end

local function classOf(state: string): string
	if state == "groomFace" or state == "groomFlank" then
		return "groom"
	end
	return state
end

-- Aynı anda en çok kaç segment örtüşüyor (başlangıç/bitiş süpürmesi; bitiş aynı anda başlayandan önce).
local function maxOverlap(intervals): number
	local events = {}
	for _, iv in intervals do
		table.insert(events, { iv[1], 1 })
		table.insert(events, { iv[2], -1 })
	end
	table.sort(events, function(a, b)
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	local current, best = 0, 0
	for _, e in events do
		current += e[2]
		best = math.max(best, current)
	end
	return best
end

local function stateAt(list, t)
	for _, seg in list do
		if seg.t0 <= t and t < seg.t1 then
			return seg
		end
	end
	return nil
end

local function sameSegment(a, b): boolean
	for _, key in { "state", "poiId", "fromX", "fromZ", "toX", "toZ", "t0", "t1" } do
		if a[key] ~= b[key] then
			return false
		end
	end
	return true
end

return function(t)
	t.test("altın liste: durum ve POI türü kimlikleri sabit", function()
		local states = { "sleep", "loaf", "sit", "walk", "groomFace", "groomFlank", "stretch", "poi", "leave" }
		local kinds = { "cushion", "bowl", "window", "yarn", "box", "scratcher", "tree", "heater", "lap" }
		for i, id in states do
			t.eq(CatBehavior.STATES[i], id, "durum " .. i)
		end
		for i, id in kinds do
			t.eq(CatBehavior.POI_KINDS[i], id, "POI türü " .. i)
		end
	end)

	t.test("determinizm: aynı girdi aynı sonuç; kedi sırası ve önbellek fark etmez", function()
		local cafe = makeCafe(12)
		local tq = 5 * BLOCK + 123.4
		local a = CatBehavior.at(cafe, tq)
		CatBehavior.clearCache()
		local shuffled = makeCafe(12)
		local ids = shuffled.catIds :: { string }
		for i = 1, #ids // 2 do
			ids[i], ids[#ids - i + 1] = ids[#ids - i + 1], ids[i]
		end
		local b = CatBehavior.at(shuffled, tq)
		local n = 0
		for id, seg in a do
			n += 1
			t.ok(b[id] ~= nil and sameSegment(seg, b[id]), "aynı segment " .. id)
		end
		t.eq(n, 12, "her kedinin segmenti var")
	end)

	-- 24 kedi, 6 saat: tüm yapısal kontroller tek simülasyonda.
	local cafe24 = makeCafe(24)
	local hours6 = CatBehavior.segments(cafe24, 0, 6 * 3600)

	t.test("dağılım: 24 kedi × 6 saat, her durum hedefe ±%3", function()
		local total, by = 0, {}
		for _, list in hours6 do
			for _, seg in list do
				local t0, t1 = math.max(seg.t0, 0), math.min(seg.t1, 6 * 3600)
				if t1 > t0 then
					local class = classOf(seg.state)
					by[class] = (by[class] or 0) + (t1 - t0)
					total += t1 - t0
				end
			end
		end
		local report = {}
		for class, entry in CatBehavior.BUDGET do
			local share = (by[class] or 0) / total
			table.insert(report, string.format("%s %.3f", class, share))
			t.ok(math.abs(share - entry.share) <= 0.03, string.format("%s pay %.3f hedef %.2f", class, share, entry.share))
		end
		table.sort(report)
		print("[UK:CatBehavior] dağılım " .. table.concat(report, ", "))
	end)

	t.test("süreler aralıkta; yürüyüş ≤ 8 sn, ≤ 12 stud, hız 1.5 ±%15", function()
		for _, list in hours6 do
			for _, seg in list do
				local d = seg.t1 - seg.t0
				if seg.state == "walk" or seg.state == "leave" then
					local length = math.sqrt((seg.toX - seg.fromX) ^ 2 + (seg.toZ - seg.fromZ) ^ 2)
					t.ok(d <= 8 + 1e-6 and length <= 12 + 1e-6, "bacak " .. d)
					if not seg.cut then
						local speed = length / d
						t.ok(math.abs(speed - 1.5) <= 0.225, "hız " .. speed)
					end
				elseif not seg.cut then
					local range = CatBehavior.BUDGET[classOf(seg.state)]
					-- çapa segmentleri sınırı kapsar: öncesi kısalabilir, üst sınır yine geçerli
					-- çapaya erken varışta (slack + tavan beklemesi) sınırı kapsayan segment biraz uzayabilir
					local spans = math.floor(seg.t0 / BLOCK) ~= math.floor(seg.t1 / BLOCK)
					t.ok(d <= range.max + (if spans then ANCHOR_OVERRUN else 0) + 1e-6, seg.state .. " uzun: " .. d)
					t.ok(d >= range.min - 1e-6 or seg.t0 % BLOCK > BLOCK - 200 or seg.t1 % BLOCK < 200, seg.state .. " kısa: " .. d)
				else
					t.ok(d > 0, "kesik segment pozitif")
				end
			end
		end
	end)

	t.test("uyku sonrası %70 ±5 gerinme", function()
		local sleeps, stretches = 0, 0
		for _, list in hours6 do
			for i = 1, #list - 1 do
				if list[i].state == "sleep" and not list[i].cut and list[i + 1].t0 > list[i].t0 then
					sleeps += 1
					if list[i + 1].state == "stretch" then
						stretches += 1
					end
				end
			end
		end
		local ratio = stretches / sleeps
		t.ok(sleeps > 200, "yeterli örnek " .. sleeps)
		t.ok(math.abs(ratio - 0.7) <= 0.05, "oran " .. ratio)
	end)

	t.test("POI kapasitesi hiçbir anda aşılmaz; y döner", function()
		local byPoi, sawY = {}, false
		for _, list in hours6 do
			for _, seg in list do
				if seg.state == "poi" then
					byPoi[seg.poiId] = byPoi[seg.poiId] or {}
					table.insert(byPoi[seg.poiId], { seg.t0, seg.t1 })
					sawY = sawY or (seg.poiId == "window1" and seg.y == 3)
				end
			end
		end
		for _, p in cafe24.pois do
			t.ok(byPoi[p.id] ~= nil, "POI kullanıldı " .. p.id)
			t.ok(maxOverlap(byPoi[p.id] or {}) <= p.capacity, "kapasite " .. p.id)
		end
		t.ok(sawY, "pencere segmentinde y = 3")
	end)

	t.test("yürüme tavanı: 24 kedide ≤ 7; zorunlu aşım ve geç varış 0", function()
		local walks = {}
		for _, list in hours6 do
			for _, seg in list do
				if seg.state == "walk" then
					table.insert(walks, { seg.t0, seg.t1 })
				end
			end
		end
		-- ardışık bacaklar aynı kedide bitiş = başlangıç; süpürme bitişi önce saydığı için çift sayılmaz
		local maxSeen = maxOverlap(walks)
		t.ok(maxSeen <= 7, "en çok yürüyen " .. maxSeen)
		for block = 0, 5 do
			local stats = CatBehavior.blockStats(cafe24, block)
			t.eq(stats.forced, 0, "zorunlu " .. block)
			t.eq(stats.late, 0, "geç " .. block)
		end
	end)

	t.test("tavan kuralı: N ≤ 3 → 1, N ≥ 4 → max(2, floor(0.3N))", function()
		for n, expected in { [0] = 1, [1] = 1, [2] = 1, [3] = 1, [4] = 2, [6] = 2, [7] = 2, [9] = 2, [10] = 3, [24] = 7, [30] = 9 } do
			t.eq(CatBehavior.walkCap(n), expected, "N=" .. n)
		end
	end)

	t.test("N = 1…30, 1 saat: zorunlu tavan aşımı ve geç varış 0; yürüyen sayısı tavanı geçmez", function()
		for n = 1, 30 do
			local cafe = makeCafe(n)
			for block = 0, 5 do
				local stats = CatBehavior.blockStats(cafe, block)
				t.ok(stats.forced == 0 and stats.late == 0, ("N=%d blok %d: zorunlu %d, geç %d"):format(n, block, stats.forced, stats.late))
			end
			local walks = {}
			for _, list in CatBehavior.segments(cafe, 0, 3600) do
				for _, seg in list do
					if seg.state == "walk" then
						table.insert(walks, { seg.t0, seg.t1 })
					end
				end
			end
			t.ok(maxOverlap(walks) <= CatBehavior.walkCap(n), ("N=%d en çok yürüyen %d"):format(n, maxOverlap(walks)))
		end
	end)

	t.test("çapa segmenti bütçe üst sınırını en fazla +10 sn aşar", function()
		local spanning = 0
		for _, list in hours6 do
			for _, seg in list do
				if math.floor(seg.t0 / BLOCK) ~= math.floor(seg.t1 / BLOCK) and seg.state ~= "walk" then
					spanning += 1
					local range = CatBehavior.BUDGET[classOf(seg.state)]
					local over = (seg.t1 - seg.t0) - range.max
					t.ok(over <= ANCHOR_OVERRUN + 1e-6, ("%s sınırı %.2f sn aştı"):format(seg.state, over))
				end
			end
		end
		t.ok(spanning >= 24 * 5, "yeterli çapa segmenti " .. spanning)
	end)

	t.test("süreklilik: boşluk yok, ışınlanma yok (blok sınırları dahil)", function()
		for id, list in hours6 do
			for i = 1, #list - 1 do
				local a, b = list[i], list[i + 1]
				t.ok(math.abs(a.t1 - b.t0) < 1e-6, ("%s zaman boşluğu %.4f→%.4f"):format(id, a.t1, b.t0))
				t.ok(math.abs(a.toX - b.fromX) < 1e-6 and math.abs(a.toZ - b.fromZ) < 1e-6, id .. " konum sıçraması @" .. b.t0)
			end
		end
	end)

	t.test("engeller: hiçbir yürüyüş engelden geçmez; duraklar ve konumlar alan içinde", function()
		for _, list in hours6 do
			for _, seg in list do
				if seg.state == "walk" then
					t.ok(not crossesObstacle(seg), ("engel kesişimi @%.2f"):format(seg.t0))
				end
				for _, p in { { seg.fromX, seg.fromZ }, { seg.toX, seg.toZ } } do
					t.ok(p[1] >= 0 and p[1] <= 48 and p[2] >= 0 and p[2] <= 40, "alan dışı")
				end
			end
		end
	end)

	t.test("çapalar: blok sınırında kediler birbirinden ve POI'lerden ≥ 2 stud, engel dışında", function()
		for block = 1, 5 do
			local now = CatBehavior.at(cafe24, block * BLOCK)
			local points = {}
			for _, seg in now do
				t.ok(seg.state == "sleep" or seg.state == "loaf", "çapa durumu " .. seg.state)
				table.insert(points, { seg.toX, seg.toZ })
			end
			t.eq(#points, 24, "tüm kediler")
			for i = 1, #points do
				for j = i + 1, #points do
					local d = math.sqrt((points[i][1] - points[j][1]) ^ 2 + (points[i][2] - points[j][2]) ^ 2)
					t.ok(d >= 2 - 1e-9, "çapa aralığı " .. d)
				end
				for _, p in cafe24.pois do
					local ax, az = p.approachX or p.x, p.approachZ or p.z
					t.ok(math.sqrt((points[i][1] - ax) ^ 2 + (points[i][2] - az) ^ 2) >= 2 - 1e-9, "POI yakını")
				end
			end
		end
	end)

	t.test("büyük t (1.8e9): süreklilik, NaN yok, blok süresi (D7)", function()
		local base = 1.8e9
		local all = CatBehavior.segments(cafe24, base - 300, base + 900)
		-- D7: bağlam hazırken 5 ayrı (önbellekte olmayan) bloğun ortalaması
		local first = math.floor(base / BLOCK) + 100
		local start = os.clock()
		for block = first, first + 4 do
			CatBehavior.blockStats(cafe24, block)
		end
		local perBlock = (os.clock() - start) / 5
		print(string.format("[UK:Perf] CatBehavior 24 kedi: blok başına %.1f ms", perBlock * 1000))
		for id, list in all do
			for i, seg in list do
				for _, v in { seg.fromX, seg.fromZ, seg.toX, seg.toZ, seg.t0, seg.t1 } do
					t.ok(v == v and math.abs(v) < math.huge, "sayı geçerli")
				end
				if i > 1 then
					t.ok(math.abs(list[i - 1].t1 - seg.t0) < 1e-6, id .. " boşluk")
					t.ok(math.abs(list[i - 1].toX - seg.fromX) < 1e-6, id .. " sıçrama")
				end
			end
		end
		t.ok(perBlock < 0.05, "blok süresi " .. perBlock * 1000 .. " ms")
	end)

	t.test("D2: liste değişince öncesi birebir aynı, sonrası sürekli; giriş ve leave", function()
		local tChange = 2 * BLOCK + 250
		local plain = makeCafe(10)
		local oldIds = plain.catIds :: { string }
		local newIds = table.clone(oldIds)
		table.remove(newIds, 3) -- cat03 satıldı
		table.insert(newIds, "cat99") -- yeni kedi
		local changed = makeCafe(10, {
			history = { { t = -math.huge, catIds = oldIds }, { t = tChange, catIds = newIds } },
		})
		local a = CatBehavior.segments(plain, 0, 4 * BLOCK)
		local b = CatBehavior.segments(changed, 0, 4 * BLOCK)
		for id, list in a do
			for _, seg in list do
				if seg.t1 <= tChange then
					local match = false
					for _, other in b[id] do
						if sameSegment(seg, other) then
							match = true
							break
						end
					end
					t.ok(match, ("%s @%.2f değişiklik öncesi farklı"):format(id, seg.t0))
				end
			end
		end
		-- süreklilik
		for id, list in b do
			for i = 1, #list - 1 do
				t.ok(math.abs(list[i].t1 - list[i + 1].t0) < 1e-6, id .. " boşluk")
				t.ok(math.abs(list[i].toX - list[i + 1].fromX) < 1e-6 and math.abs(list[i].toZ - list[i + 1].fromZ) < 1e-6, id .. " sıçrama")
			end
		end
		-- yeni kedi kapıdan girer
		local first = b.cat99[1]
		t.eq(first.state, "walk", "ilk segment walk")
		t.eq(first.t0, tChange, "giriş anı")
		t.ok(math.abs(first.fromX - 24) < 1e-9 and math.abs(first.fromZ - 0.5) < 1e-9, "girişten")
		-- çıkan kedi kapıya yürür ve kaybolur
		local gone = b.cat03
		local last = gone[#gone]
		t.eq(last.state, "leave", "son segment leave")
		t.ok(math.abs(last.toX - 24) < 1e-9 and math.abs(last.toZ - 0.5) < 1e-9, "kapıya")
		t.ok(CatBehavior.at(changed, last.t1 + 1).cat03 == nil, "sonra yok")
		t.ok(CatBehavior.at(changed, 3 * BLOCK + 10).cat99 ~= nil, "yeni kedi sonraki blokta var")
	end)

	t.test("D2: art arda bloklarda değişiklikler, geri ekleme ve blok sınırında değişiklik", function()
		local ids = makeCafe(8).catIds :: { string }
		local function without(list, id)
			local copy = {}
			for _, v in list do
				if v ~= id then
					table.insert(copy, v)
				end
			end
			return copy
		end
		local h2 = without(ids, "cat02")
		local h3 = table.clone(ids)
		table.insert(h3, "cat50")
		local cafe = makeCafe(8, {
			history = {
				{ t = -math.huge, catIds = ids },
				{ t = BLOCK + 100, catIds = h2 },
				{ t = BLOCK + 105, catIds = ids }, -- geri eklendi (ayrılırken)
				{ t = 2 * BLOCK, catIds = h3 }, -- tam blok sınırında
				{ t = 3 * BLOCK - 3, catIds = without(h3, "cat05") }, -- blok sonuna 3 sn kala
			},
		})
		local all = CatBehavior.segments(cafe, 0, 5 * BLOCK)
		for id, list in all do
			for i = 1, #list - 1 do
				if list[i].state == "leave" and list[i + 1].t0 > list[i].t1 + 1e-6 then
					-- kapıdan çıkmıştı, geri eklenince yine kapıdan girer (arada yok)
					t.ok(math.abs(list[i + 1].fromX - 24) < 1e-9 and math.abs(list[i + 1].fromZ - 0.5) < 1e-9, id .. " kapıdan dönüş")
					continue
				end
				t.ok(math.abs(list[i].t1 - list[i + 1].t0) < 1e-6, id .. " boşluk @" .. list[i].t1)
				t.ok(math.abs(list[i].toX - list[i + 1].fromX) < 1e-6 and math.abs(list[i].toZ - list[i + 1].fromZ) < 1e-6, id .. " sıçrama @" .. list[i + 1].t0)
				if list[i].state == "walk" then
					t.ok(not crossesObstacle(list[i]), id .. " engel")
				end
			end
		end
		t.ok(CatBehavior.at(cafe, 4 * BLOCK).cat05 == nil, "cat05 gitti")
		t.ok(CatBehavior.at(cafe, 4 * BLOCK).cat02 ~= nil, "cat02 geri döndü")
	end)

	t.test("kenar durumları: 0 kedi, POI yok, kapasite 0, bilinmeyen tür", function()
		local empty = CatBehavior.at(makeCafe(0), 1000)
		t.eq(next(empty), nil, "boş kafe")
		local noPoi = makeCafe(6, { pois = {} })
		for _, list in CatBehavior.segments(noPoi, 0, 1800) do
			for _, seg in list do
				t.ok(seg.state ~= "poi", "POI yokken poi durumu yok")
			end
		end
		local zero = makeCafe(6, { pois = { { id = "box1", kind = "box", x = 10, z = 30, capacity = 0 } } })
		for _, list in CatBehavior.segments(zero, 0, 1800) do
			for _, seg in list do
				t.ok(seg.state ~= "poi", "kapasite 0 seçilmez")
			end
		end
		local ok = pcall(CatBehavior.at, makeCafe(2, { pois = { { id = "x", kind = "sofa", x = 1, z = 1, capacity = 1 } } }), 0)
		t.ok(not ok, "bilinmeyen POI türü hata verir")
	end)

	t.test("D6: tohum sadece UserId'den (deterministik, kullanıcıya göre farklı)", function()
		t.eq(CatBehavior.seedFromUserId(42), CatBehavior.seedFromUserId(42), "aynı")
		t.ok(CatBehavior.seedFromUserId(42) ~= CatBehavior.seedFromUserId(43), "farklı")
		t.ok(CatBehavior.seedFromUserId(8_000_000_000) ~= CatBehavior.seedFromUserId(8_000_000_001), "büyük UserId")
	end)

	t.test("S1.1c: zaman pencereli lap POI'leri pencere ve kapasiteye uyar; engel kesilmez", function()
		local seats = {}
		for i, pos in { { 21, 11.5 }, { 26.5, 11.5 }, { 31, 11.5 }, { 36.5, 11.5 }, { 21, 21.5 }, { 26.5, 21.5 }, { 31, 21.5 }, { 36.5, 21.5 } } do
			table.insert(seats, { id = "seat" .. i, x = pos[1], z = pos[2] })
		end
		local session = 0
		local shop = { seed = 5, sessionStart = session, seats = seats, history = { { t = session, star = 8, seatCount = 8 } } }
		local laps = CafeCustomers.lapPois(shop, 0, 3600)
		t.ok(#laps > 100, "lap sayısı " .. #laps)
		local cafe = makeCafe(12, { timedPois = laps })
		local all = CatBehavior.segments(cafe, 0, 3600)
		t.eq(CatBehavior.skippedTimedPois(cafe), 0, "atlanan yok")
		local window = {}
		for _, entry in laps do
			window[entry.poi.id] = entry
		end
		local used, byLap = 0, {}
		for _, list in all do
			for i, seg in list do
				if seg.state == "poi" and seg.poiKind == "lap" then
					used += 1
					local w = window[seg.poiId]
					t.ok(w ~= nil and seg.t0 >= w.t0 - 1e-9 and seg.t1 <= w.t1 + 1e-9, "pencere içinde " .. seg.poiId)
					byLap[seg.poiId] = byLap[seg.poiId] or {}
					table.insert(byLap[seg.poiId], { seg.t0, seg.t1 })
				end
				if seg.state == "walk" then
					t.ok(not crossesObstacle(seg), "engel")
				end
				if i > 1 then
					t.ok(math.abs(list[i - 1].t1 - seg.t0) < 1e-6, "süreklilik")
				end
			end
		end
		for id, intervals in byLap do
			t.ok(maxOverlap(intervals) <= 1, "kapasite 1: " .. id)
		end
		local visited = 0
		for _ in byLap do
			visited += 1
		end
		print(string.format("[UK:CatBehavior] lap: %d müşteri penceresi, %d lap ziyareti, kedi gelen müşteri %%%.0f", #laps, used, visited / #laps * 100))
		t.ok(used > 0, "kediler masaya geliyor")

		-- Üst küme bağımsızlığı: uzak zamanlı fazladan POI'ler sonucu değiştirmez.
		local extra = table.clone(laps)
		for _, entry in CafeCustomers.lapPois(shop, 20000, 21000) do
			table.insert(extra, entry)
		end
		local again = CatBehavior.segments(makeCafe(12, { timedPois = extra }), 0, 3600)
		for id, list in all do
			t.eq(#again[id], #list, "aynı segment sayısı " .. id)
			for i, seg in list do
				t.ok(sameSegment(seg, again[id][i]), "aynı segment " .. id)
			end
		end

		-- Yaklaşma noktası engel içindeyse atlanır (hata yok).
		local bad = makeCafe(4, { timedPois = { { poi = { id = "x", kind = "lap", x = 23, z = 11, capacity = 1 }, t0 = 0, t1 = 600 } } })
		CatBehavior.at(bad, 100)
		t.eq(CatBehavior.skippedTimedPois(bad), 1, "engel içindeki lap atlandı")
	end)
end
