-- S4.10 Pass adalet raporu: pass'siz, Starter Paws, 2× Cash, hepsi. GameActions + Passes ile.
-- Çalıştırma: lune run tests/sim/PassReport  (uzun: ~30–40 dk). Çıktı docs/tasarim/ekonomi-rapor.md'ye.
local PlayerModel = require("./PlayerModel")

local HOUR = 3600
local CONFIGS = {
	{ name = "pass'siz", owned = nil },
	{ name = "Starter Paws", owned = { starter_paws = true } },
	{ name = "2× Cash", owned = { double_cash = true } },
	{ name = "hepsi", owned = { starter_paws = true, lucky_paws = true, fast_paws = true, big_storage = true, vip = true, cafe_themes = true, double_cash = true } },
}
local MARKS = { { "1 sa", HOUR, 20 }, { "1 gün", 24 * HOUR, 4 }, { "1 hafta", 168 * HOUR, 2 } }

local function pct(list, q)
	local s = table.clone(list)
	table.sort(s)
	return s[math.clamp(math.ceil(q * #s), 1, #s)]
end

local results = {}
for _, cfg in CONFIGS do
	results[cfg.name] = {}
	for _, mark in MARKS do
		local income, rebirths, legs = {}, {}, {}
		for i = 1, mark[3] do
			local p = PlayerModel.run(PlayerModel.new(i * 7919 + 13, nil, nil, cfg.owned), mark[2])
			table.insert(income, PlayerModel.income(p))
			table.insert(rebirths, p.rebirths)
			table.insert(legs, p.tiers.Legendary or 0)
		end
		results[cfg.name][mark[1]] = { income = income, rebirths = rebirths, legs = legs }
		print(string.format("[UK:Ekonomi] S4.10 %s %s (%d oyuncu): gelir p10 %.3g / p50 %.3g / p90 %.3g/s; rebirth p50 R%d; Legendary p50 %d",
			cfg.name, mark[1], mark[3], pct(income, 0.1), pct(income, 0.5), pct(income, 0.9), pct(rebirths, 0.5), pct(legs, 0.5)))
	end
end
for _, mark in MARKS do
	local base = pct(results["pass'siz"][mark[1]].income, 0.5)
	for _, cfg in CONFIGS do
		local ratio = pct(results[cfg.name][mark[1]].income, 0.5) / base
		print(string.format("[UK:Ekonomi] S4.10 oran %s %s: gelir medyanı ×%.2f (hedef hepsi ≤ ~2.5)", mark[1], cfg.name, ratio))
	end
end
