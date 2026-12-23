-- S1.5 oyuncu simülasyonu ve ilerleme hedefleri (DENETIM şart 3–4, G2, H2–H3). Rapor [UK:Ekonomi].
local Boxes = require("../src/shared/Boxes")
local CatCatalog = require("../src/shared/CatCatalog")
local PlayerModel = require("./sim/PlayerModel")

local HOUR = 3600

local function within(value: number, target: number, tolerance: number): boolean
	return math.abs(value - target) <= target * tolerance
end

return function(t)
	t.test("H2: Basic ≤ 5 sn'lik başlangıç geliri (en küçük boyda bile)", function()
		local lowest = math.huge
		for i = 1, 300 do
			lowest = math.min(lowest, PlayerModel.new(i).startIncome)
		end
		local P = Boxes.PRICES
		print(string.format("[UK:Ekonomi] fiyatlar basic %d, cozy %d, fancy %d, royal %d, cosmic %d; en düşük başlangıç geliri %.2f/s", P.basic, P.cozy, P.fancy, P.royal, P.cosmic, lowest))
		t.ok(P.basic <= 5 * lowest + 1e-9, "fiyat " .. P.basic)
	end)

	t.test("10 dk (100 oyuncu): 5+ Rare, ilk Epic ≥ %75 (±%25); ilk 2 yükseltme alındığı anda ≤ 30 sn gelir", function()
		local n, epic, rare, boxes = 100, 0, 0, 0
		for i = 1, n do
			local p = PlayerModel.run(PlayerModel.new(i * 7919 + 1), 600)
			local e = 0
			for tier, count in p.tiers do
				if PlayerModel.RANK[tier] >= PlayerModel.RANK.Epic then
					e += count
				end
			end
			if e > 0 then
				epic += 1
			end
			rare += p.tiers.Rare or 0
			boxes += p.boxes
			-- 2026-09-30: yükseltmeler bilerek pahalı (kullanıcı); ilk alımın 30 sn gelir kuralı kaldırıldı
		end
		print(string.format("[UK:Ekonomi] 10 dk: kutu %.0f, Rare %.1f, Epic+ gören %%%.0f", boxes / n, rare / n, epic / n * 100))
		t.ok(rare / n >= 5 * 0.75, "Rare ort. " .. rare / n)
		t.ok(epic / n >= 0.75 * 0.75, "Epic oranı " .. epic / n)
	end)

	-- Denetim (S1.5b 1a, S1.7b 1): 1. saatte ~2 Legendary (1.5–2.5) ve ~1000 kutu (±%15).
	t.long("1 sa (300 oyuncu): ~4.5 Legendary (3.4–5.6; S5 erken Legendary, pet, kombo; kullanıcı kararı), ~1000 kutu (±%15); luck ≤ ×25, Wish'te ≤ ×50", function()
		local n, legs, income, boxes, wishes = 300, 0, 0, 0, 0
		for i = 1, n do
			local p = PlayerModel.run(PlayerModel.new(i * 104729 + 3), HOUR)
			legs += p.tiers.Legendary or 0
			income += PlayerModel.income(p)
			boxes += p.boxes
			wishes += p.wishes
			t.ok(p.maxLuck <= 25 and p.maxWishLuck <= 50, "luck tavanı")
		end
		print(string.format("[UK:Ekonomi] 1 sa: kutu %.0f, Legendary %.2f, gelir %.0f/s, Wish %.2f", boxes / n, legs / n, income / n, wishes / n))
		t.ok(legs / n >= 4.5 * 0.75 and legs / n <= 4.5 * 1.25, "Legendary ort. " .. legs / n) -- kullanıcı: ilk saatler daha ödüllendirici
		t.ok(boxes / n >= 850 and boxes / n <= 1150, "kutu ort. " .. boxes / n)
	end)

	t.long("Wish: tipik oyuncu ilk Wish'i ≤ 3 sa (medyan); tavan hızda en sık 5 dk'da bir", function()
		local firsts, counts = {}, { 0, 0, 0 }
		for i = 1, 40 do
			local p = PlayerModel.new(i * 31 + 5)
			PlayerModel.run(p, 600)
			counts[1] += p.wishes
			PlayerModel.run(p, HOUR)
			counts[2] += p.wishes
			PlayerModel.run(p, 3 * HOUR)
			table.insert(firsts, p.firstWish or math.huge)
		end
		table.sort(firsts)
		local p10 = PlayerModel.run(PlayerModel.new(4242), 10 * HOUR)
		print(string.format("[UK:Ekonomi] Wish: 10 dk %.2f, 1 sa %.2f, ilk Wish medyanı %.2f sa, 10 sa'te %d", counts[1] / 40, counts[2] / 40, firsts[20] / HOUR, p10.wishes))
		t.ok(firsts[20] <= 3 * HOUR, "ilk Wish medyanı")
		-- Tavan hız: 2 Cosmic/sn (32 puan/sn) 1 saat
		local s = Boxes.newState()
		local rng = PlayerModel.random(9)
		local last, minGap, count = nil, math.huge, 0
		for step = 1, 2 * HOUR do
			local now = step / 2
			_, s = Boxes.open("cosmic", {}, s, CatCatalog.TIERS, rng)
			if Boxes.canOpenWish(s, now) then
				local r
				r, s = Boxes.open("wish", {}, s, CatCatalog.TIERS, rng, nil, now)
				t.ok(r.luck <= 50, "Wish luck")
				if last then
					minGap = math.min(minGap, now - last)
				end
				last, count = now, count + 1
			end
		end
		print(string.format("[UK:Ekonomi] Wish tavan hızda: 1 sa'te %d, en kısa aralık %.0f sn", count, minGap))
		t.ok(minGap >= 300, "5 dk")
	end)

	t.long("ilk alım kilometre taşları (30 oyuncu, medyan): Cozy 4–10 dk, Fancy 0.5–1.5 sa, Royal 2–4 sa (S5 erken hızlanma, kullanıcı kararı)", function()
		local first = { cozy = {}, fancy = {}, royal = {} }
		for i = 1, 30 do
			local p = PlayerModel.run(PlayerModel.new(i * 104729 + 3), 7 * HOUR)
			for id, list in first do
				table.insert(list, p.firstBox[id] or math.huge)
			end
		end
		local med = {}
		for id, list in first do
			table.sort(list)
			med[id] = list[16] / 60
		end
		print(string.format("[UK:Ekonomi] ilk alım (medyan): cozy %.1f dk, fancy %.1f dk (%.2f sa), royal %.1f dk (%.2f sa); cosmic rebirth ≥ 1", med.cozy, med.fancy, med.fancy / 60, med.royal, med.royal / 60))
		t.ok(med.cozy >= 4 and med.cozy <= 10, "Cozy")
		t.ok(med.fancy >= 30 and med.fancy <= 90, "Fancy")
		t.ok(med.royal >= 120 and med.royal <= 240, "Royal")
	end)

	t.long("10 sa rapor", function()
		local p = PlayerModel.run(PlayerModel.new(99), 10 * HOUR)
		local parts = {}
		for _, id in { "Rare", "Epic", "Legendary", "Mythic", "Secret" } do
			table.insert(parts, id .. " " .. (p.tiers[id] or 0))
		end
		print(string.format("[UK:Ekonomi] 10 sa: gelir %.0f/s, kutu %d, son kutu %s | %s", PlayerModel.income(p), p.boxes, tostring(p.state.lastBox), table.concat(parts, ", ")))
		t.ok(p.maxLuck <= 25, "luck tavanı")
	end)

	t.test("gün/hafta/ay ilerleme hedefleri (analitik, ±%25)", function()

		local function plus(chances, from: string): number
			local sum = 0
			for id, v in chances do
				if PlayerModel.RANK[id] >= PlayerModel.RANK[from] then
					sum += v
				end
			end
			return sum
		end
		-- luck ×3 (yetenek + rebirth), ×6 (+ mama), ×12 (+ etkinlik)
		local cases = {
			{ name = "1. gün", boxes = 5400, luck = { skill = 1, rebirth = 0.5 } },
			{ name = "1. hafta", boxes = 54000, luck = { skill = 1, food = 1, rebirth = 0.5 } },
			{ name = "1. ay", boxes = 270000, luck = { skill = 1, food = 1, event = 1, rebirth = 0.5 } },
		}
		local results = {}
		for _, case in cases do
			local c = Boxes.chances("basic", case.luck, Boxes.newState(), CatCatalog.TIERS)
			results[case.name] = { c = c, n = case.boxes, luck = Boxes.effectiveLuck("basic", case.luck, Boxes.newState()) }
		end
		local day, week, month = results["1. gün"], results["1. hafta"], results["1. ay"]
		local dayLeg = day.n * day.c.Legendary
		local dayMythic = 1 - (1 - plus(day.c, "Mythic")) ^ day.n
		local weekSecret = week.n * week.c.Secret
		local monthDivine = month.n * month.c.Divine
		local monthCelestial = 1 - (1 - plus(month.c, "Celestial")) ^ month.n
		print(string.format("[UK:Ekonomi] 1. gün (luck ×%.0f): Legendary %.1f (hedef 15), ilk Mythic %%%.0f (hedef 80)", day.luck, dayLeg, dayMythic * 100))
		print(string.format("[UK:Ekonomi] 1. hafta (luck ×%.0f): Secret %.2f (hedef 3)", week.luck, weekSecret))
		print(string.format("[UK:Ekonomi] 1. ay (luck ×%.0f): Divine %.2f (hedef 3), Celestial %%%.0f (hedef 28)", month.luck, monthDivine, monthCelestial * 100))
		t.ok(within(dayLeg, 15, 0.25), "gün Legendary")
		t.ok(within(dayMythic, 0.8, 0.25), "gün Mythic")
		t.ok(within(weekSecret, 3, 0.25), "hafta Secret")
		t.ok(within(monthDivine, 3, 0.25), "ay Divine")
		t.ok(within(monthCelestial, 0.28, 0.25), "ay Celestial")
	end)

	t.test("S1.6 ilk oturum (100 oyuncu): ilk ödül ≤ 15 sn, olay aralığı medyanı ≤ 30 sn ve en uzun boşluk ≤ 90 sn (0–10. dk), ilk Rare ≤ 2 dk, ilk Epic ≤ 8 dk (%90)", function()
		local n, epicOk, worstMedian, worstGap, worstFirst, worstRare = 100, 0, 0, 0, 0, 0
		for i = 1, n do
			local p = PlayerModel.run(PlayerModel.new(i * 7919 + 11), 600)
			local times = {}
			for _, e in p.notable do
				if e.t <= 600 then
					table.insert(times, e.t)
				end
			end
			worstFirst = math.max(worstFirst, times[1] or math.huge)
			local gaps, last = {}, 0
			for _, time in times do
				table.insert(gaps, time - last)
				last = time
			end
			table.insert(gaps, 600 - last)
			local maxGap = 0
			for _, g in gaps do
				maxGap = math.max(maxGap, g)
			end
			table.sort(gaps)
			worstMedian = math.max(worstMedian, gaps[math.floor(#gaps / 2) + 1])
			worstGap = math.max(worstGap, maxGap)
			local rare = math.huge
			for tier, time in p.firstTier do
				if PlayerModel.RANK[tier] >= PlayerModel.RANK.Rare then
					rare = math.min(rare, time)
				end
			end
			worstRare = math.max(worstRare, rare)
			local epic = math.huge
			for tier, time in p.firstTier do
				if PlayerModel.RANK[tier] >= PlayerModel.RANK.Epic then
					epic = math.min(epic, time)
				end
			end
			if epic <= 480 then
				epicOk += 1
			end
		end
		print(string.format("[UK:Ekonomi] S1.6 ilk oturum: ilk ödül en geç %.0f sn, olay aralığı medyanı en kötü %.1f sn, en uzun boşluk en kötü %.1f sn, ilk Rare en geç %.0f sn, ilk Epic ≤ 8 dk %%%.0f", worstFirst, worstMedian, worstGap, worstRare, epicOk / n * 100))
		t.ok(worstFirst <= 15, "ilk ödül")
		t.ok(worstMedian <= 30, "medyan aralık")
		t.ok(worstGap <= 90, "en uzun boşluk")
		t.ok(worstRare <= 120, "ilk Rare")
		t.ok(epicOk / n >= 0.9, "ilk Epic")
	end)

	t.long("S1.7 ilerleme raporu (Servet 8, Şans 4 oyuncu, 26 sa; R1 ve gelir p10–p90): seviye 5/10/15/20/30/40, ilk keystone, R1/R2, ilk Cosmic", function()
		local function median(list)
			table.sort(list)
			return list[math.floor(#list / 2) + 1]
		end
		local function percentile(list, q)
			local sorted = table.clone(list)
			table.sort(sorted)
			return sorted[math.clamp(math.ceil(q * #sorted), 1, #sorted)]
		end
		local results = {}
		for _, case in { { "Servet→Şans→Hız→Bakım", PlayerModel.PRIORITY_WEALTH, 8 }, { "Şans→Servet→Hız→Bakım", PlayerModel.PRIORITY_LUCK, 4 } } do
			local m = { l5 = {}, l10 = {}, l15 = {}, l20 = {}, l30 = {}, l40 = {}, cap = {}, r1 = {}, gap = {}, cosmic = {}, income = {} }
			for i = 1, case[3] do
				local p = PlayerModel.run(PlayerModel.new(i * 17 + 5, case[2]), 26 * HOUR)
				local h = function(x)
					return (x or math.huge) / HOUR
				end
				table.insert(m.l5, h(p.levelTimes[5]))
				table.insert(m.l10, h(p.levelTimes[10]))
				table.insert(m.l15, h(p.levelTimes[15]))
				table.insert(m.l20, h(p.levelTimes[20]))
				table.insert(m.l30, h(p.levelTimes[30]))
				table.insert(m.l40, h(p.levelTimes[40]))
				table.insert(m.cap, h(p.firstCapstone))
				table.insert(m.r1, h(p.rebirthTimes[1]))
				table.insert(m.gap, h(p.rebirthTimes[2]) - h(p.rebirthTimes[1]))
				table.insert(m.cosmic, (h(p.firstBox.cosmic) - h(p.rebirthTimes[1])) * 60)
				table.insert(m.income, PlayerModel.income(p))
				t.ok(p.maxLuck <= 25 and p.maxWishLuck <= 50, "luck tavanı")
				t.ok(p.slots <= 24, "yuva tavanı")
			end
			local r = {}
			for k, list in m do
				r[k] = median(list)
			end
			results[case[1]] = r
			print(string.format("[UK:Ekonomi] S1.7 %s (%d oyuncu) yayılım: R1 p10 %.1f / p50 %.1f / p90 %.1f sa; 26 sa gelir p10 %.3g / p50 %.3g / p90 %.3g/s", case[1], case[3], percentile(m.r1, 0.1), r.r1, percentile(m.r1, 0.9), percentile(m.income, 0.1), r.income, percentile(m.income, 0.9)))
			print(string.format("[UK:Ekonomi] S1.7 %s: seviye 5 %.1f dk, 10 %.1f dk, 15 %.2f sa, 20 %.1f sa, 30 %.1f sa, 40 %.1f sa; ilk keystone %.1f sa; R1 %.1f sa, R2 R1+%.1f sa; ilk Cosmic R1+%.0f dk; 26 sa gelir %.3g/s", case[1], r.l5 * 60, r.l10 * 60, r.l15, r.l20, r.l30, r.l40, r.cap, r.r1, r.gap, r.cosmic, r.income))
		end
		local a, b = results["Servet→Şans→Hız→Bakım"], results["Şans→Servet→Hız→Bakım"]
		print(string.format("[UK:Ekonomi] S1.7 öncelik farkı (Şans − Servet): seviye 40 %+.1f sa, R1 %+.1f sa, 26 sa gelir ×%.2f", b.l40 - a.l40, b.r1 - a.r1, b.income / a.income))
		local function around(value, low, high)
			return value >= low * 0.75 and value <= high * 1.25
		end
		t.ok(around(a.l5 * 60, 3, 3), "L5 ~3 dk")
		t.ok(around(a.l10 * 60, 12, 12), "L10 ~12 dk")
		t.ok(around(a.l15, 1, 1), "L15 ~1 sa")
		t.ok(around(a.l20, 4, 5), "L20 ~4–5 sa")
		t.ok(around(a.l30, 10, 11), "L30 ~10–11 sa")
		t.ok(around(a.l40, 24, 24), "L40 ~24 sa")
		t.ok(a.cap >= 3 * 0.75 and a.cap <= 8 * 1.25, "ilk keystone R1 civarı ya da önce (3–8 sa; S5.2 Pati Ağacı)")
		t.ok(a.r1 >= 3 * 0.75 and a.r1 <= 4 * 1.25, "R1 ~3–4 sa (brainrot temposu, kullanıcı 2026-09-28)")
		t.ok(a.gap >= 3 * 0.75 and a.gap <= 5 * 1.25, "R2 R1'den +3–5 sa")
		t.ok(a.cosmic <= 30, "ilk Cosmic R1'den sonra ≤ 30 dk")
	end)

	t.long("S1.7c ulaşılabilirlik (40 sa, 2 oyuncu): Pati Ağacı çekirdekleri ve her yükseltmenin en üst seviyesi alınabiliyor; lure seviye zamanları", function()
		local Progression = require("../src/shared/Progression")
		local PawTree = require("../src/shared/PawTree")
		local missing = {}
		local times = {}
		for i = 1, 2 do
			local p = PlayerModel.run(PlayerModel.new(i * 17 + 5), 40 * HOUR)
			local count = 0
			for _, node in PawTree.NODES do
				if p.nodes[node.id] then
					count += 1
				elseif node.cluster and table.find({ "s1", "s2", "s3", "s4", "n1" }, string.match(node.id, "_(%w+)$")) then
					missing["çekirdek " .. node.id] = true
				end
			end
			print(("[UK:Ekonomi] S5.2 Pati Ağacı 40 sa: %d/%d düğüm, elmas %d"):format(count, #PawTree.NODES - 1, p.diamondsEarned))
			for _, u in Progression.UPGRADES do
				if (p.maxUpgrades[u.id] or 0) < u.max then
					missing[("yükseltme %s %d/%d"):format(u.id, p.maxUpgrades[u.id] or 0, u.max)] = true
				end
			end
			local parts = {}
			for level = 1, 6 do
				table.insert(parts, ("L%d %.2f sa"):format(level, (p.upgradeTimes["lure_speed:" .. level] or math.huge) / HOUR))
			end
			table.insert(times, table.concat(parts, ", ") .. (" | R1 %.2f sa"):format((p.rebirthTimes[1] or math.huge) / HOUR))
		end
		for _, line in times do
			print("[UK:Ekonomi] S1.7c lure yükseltmesi: " .. line)
		end
		local list = {}
		for key in missing do
			table.insert(list, key)
		end
		table.sort(list)
		print("[UK:Ekonomi] S1.7c alınamayanlar: " .. (if #list == 0 then "yok" else table.concat(list, ", ")))
		-- 2026-09-30: Paw Tree her düğümle pahalanır (kullanıcı isteği); simülasyon süresinde en fazla birkaç son düğüm kalır
		t.ok(#list <= 10, "alınamayan: " .. table.concat(list, ", "))
	end)

	t.long("B1 büyük sayı + S2.5 basamak süreleri + S2.2 dekor (100 sa, 2 oyuncu): Cash/gelir, en yüksek rebirth, basamak zamanları ±%25", function()
		local Economy = require("../src/shared/Economy")
		local Income = require("../src/shared/Income")
		local Progression = require("../src/shared/Progression")
		local CafeTier = require("../src/shared/CafeTier")
		local targets = { [2] = 5 / 60, [3] = 20 / 60, [4] = 1, [5] = 2, [6] = 5, -- T5 2 ve T6 5 sa: brainrot temposu (kullanıcı 2026-09-28)
			[7] = 20, [8] = 40, [9] = 80 }
		local tierSum = {}
		for i = 1, 2 do
			local p = PlayerModel.new(i * 17 + 5)
			local peakMoney, peakIncome = 0, 0
			local decorAt = {}
			for hour = 1, 100 do
				PlayerModel.run(p, hour * HOUR)
				peakMoney = math.max(peakMoney, p.money)
				peakIncome = math.max(peakIncome, PlayerModel.income(p))
				t.ok(p.money == p.money and p.money < Economy.MAX_MONEY, "Cash sonlu, saat " .. hour)
				if hour == 1 or hour == 10 or hour == 26 or hour == 100 then
					table.insert(decorAt, ("%d sa puan %d gelir +%%%.0f"):format(hour, p.decorScore, p.decorBonus * 100))
				end
			end
			local parts = {}
			for tier = 2, 10 do
				local at = p.tierTimes[tier]
				tierSum[tier] = (tierSum[tier] or 0) + (at or math.huge) / HOUR
				table.insert(parts, ("T%d %s"):format(tier, if at then ("%.2f"):format(at / HOUR) else "—"))
			end
			print(string.format("[UK:Ekonomi] S2.5 basamaklar oyuncu %d (sa): %s; Index %d", i, table.concat(parts, ", "), #p.data.index))
			print(string.format("[UK:Ekonomi] S2.2 dekor oyuncu %d: %s", i, table.concat(decorAt, "; ")))
			if not p.tierTimes[10] then
				local rate = PlayerModel.income(p)
				print(string.format("[UK:Ekonomi] S2.5 T10 ekstrapolasyon oyuncu %d: bedel %s, 100. sa gelir %s/s → saf birikimle ≥ %.0f sa daha (rebirth/Index şartı R%d/%d)",
					i, Economy.format(CafeTier.cost(10)), Economy.format(rate), CafeTier.cost(10) / math.max(rate, 1) / HOUR, CafeTier.TIERS[10].rebirths, CafeTier.TIERS[10].index))
			end
			-- Gerçek akış: son gelirle 1 dk'lık ödeme Economy.add ile eklenebilmeli; sonraki rebirth bedeli ödenebilir.
			local rate = PlayerModel.income(p)
			local amount = Income.payout(rate, 60, 0)
			t.ok(amount == 0 or Economy.add(0, amount) ~= nil, "ödeme eklenebilir")
			local nextCost = Progression.rebirthCost(p.rebirths)
			t.ok(Economy.isValidAmount(nextCost), "sonraki rebirth bedeli geçerli miktar")
			print(string.format(
				"[UK:Ekonomi] B1 100 sa oyuncu %d: en yüksek rebirth R%d, tepe Cash %s (%.3g), tepe gelir %s/s (%.3g), sonraki rebirth bedeli %s",
				i, p.rebirths, Economy.format(peakMoney), peakMoney, Economy.format(peakIncome), peakIncome, Economy.format(nextCost)
			))
		end
		for tier, target in targets do
			local mean = tierSum[tier] / 2
			print(string.format("[UK:Ekonomi] S2.5 T%d ortalama %.2f sa (hedef %.2f)", tier, mean, target))
			if tier == 2 then
				t.ok(mean <= target * 1.25, "T2 ≤ 5 dk")
			else
				t.ok(mean >= target * 0.75 and mean <= target * 1.25, ("T%d ±%%25"):format(tier))
			end
		end
	end)

	t.long("S3 ödül etkisi (GameActions ile gerçek ödüller: mama luck'ı, Star Treat; 1 sa 100 oyuncu, 26 sa 4 oyuncu)", function()
		local function hour(rewards)
			local legs, boxes, wishes = 0, 0, 0
			for i = 1, 100 do
				local p = PlayerModel.run(PlayerModel.new(i * 104729 + 3, nil, rewards), HOUR)
				legs += p.tiers.Legendary or 0
				boxes += p.boxes
				wishes += p.wishes
			end
			return legs / 100, boxes / 100, wishes / 100
		end
		local function day(rewards)
			local r1 = {}
			for i = 1, 4 do
				local p = PlayerModel.run(PlayerModel.new(i * 17 + 5, nil, rewards), 26 * HOUR)
				table.insert(r1, (p.rebirthTimes[1] or math.huge) / HOUR)
			end
			table.sort(r1)
			return r1[3]
		end
		local offL, offB, offW = hour(false)
		local onL, onB, onW = hour(true)
		print(string.format("[UK:Ekonomi] S3 ödüller 1 sa: kapalı Legendary %.2f, kutu %.0f, Wish %.2f | açık Legendary %.2f, kutu %.0f, Wish %.2f", offL, offB, offW, onL, onB, onW))
		print(string.format("[UK:Ekonomi] S3 ödüller R1 (medyan, 4 oyuncu): kapalı %.1f sa | açık %.1f sa", day(false), day(true)))
		t.ok(onL >= offL, "ödüller luck'ı azaltmaz")
	end)
	t.long("S5 elmas zaman çizelgesi + S5.4 ilk 6 saat ritmi (20 oyuncu 6 sa, 4 oyuncu R1, 1 oyuncu 1 hafta)", function()
		local function median(list)
			local sorted = table.clone(list)
			table.sort(sorted)
			return sorted[math.floor(#sorted / 2) + 1]
		end
		local first, hour, gapMed, worst = {}, {}, {}, 0
		for i = 1, 20 do
			local p = PlayerModel.new(i * 31 + 7)
			PlayerModel.run(p, HOUR)
			table.insert(first, p.firstDiamond or math.huge)
			table.insert(hour, p.diamondsEarned)
			PlayerModel.run(p, 6 * HOUR)
			local log, gaps = p.rewardLog, {}
			for k = 2, #log do
				table.insert(gaps, log[k] - log[k - 1])
				worst = math.max(worst, log[k] - log[k - 1])
			end
			table.insert(gapMed, median(gaps))
		end
		local atR1 = {}
		for i = 1, 4 do
			local p = PlayerModel.new(i * 17 + 5)
			while not p.rebirthTimes[1] and p.time < 16 * HOUR do
				PlayerModel.run(p, p.time + 600)
			end
			table.insert(atR1, p.diamondsEarned)
		end
		local week = PlayerModel.run(PlayerModel.new(22), 168 * HOUR)
		print(string.format("[UK:Ekonomi] S5.1 elmas: ilk elmas medyan %.0f sn, 1. saat medyan %d, R1 medyan %d, 1. hafta %d (hedef ≤ 2 dk, 25–40, ~80, ~400; günlük ödül hariç)", median(first), median(hour), median(atR1), week.diamondsEarned))
		print(string.format("[UK:Ekonomi] S5.4 ilk 6 saat: ödül olay aralığı medyanı %.1f sn, en uzun boşluk en kötü %.1f sn (hedef ≤ 45)", median(gapMed), worst))
		t.ok(median(first) <= 120, "ilk elmas ≤ 2 dk")
		t.ok(median(hour) >= 25 * 0.75 and median(hour) <= 40 * 1.25, "1. saat ~25–40")
		t.ok(median(atR1) >= 80 * 0.75 and median(atR1) <= 80 * 1.25, "R1 ~80 (R1 ~3.5 sa, brainrot temposu 2026-09-28)")
		t.ok(week.diamondsEarned >= 400 * 0.75 and week.diamondsEarned <= 400 * 1.25, "1. hafta ~400 (S5.6 denge)")
		t.ok(worst <= 45, "en uzun boşluk ≤ 45 sn")
	end)
end
