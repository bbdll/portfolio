-- Hızlı tempo ölçümü (ekonomi ayarı için; tam uzun koşu yerine): N oyuncu, H saat. Basamak ve rebirth zamanları,
-- ilk Legendary/Mythic, saatlik gelir. Kullanım: lune run tests/sim/Tempo [oyuncu] [saat]
local process = require("@lune/process")
local PlayerModel = require("./PlayerModel")
local Economy = require("../../src/shared/Economy")

local N = tonumber(process.args[1]) or 4
local HOURS = tonumber(process.args[2]) or 12
local HOUR = 3600

local tierSum, tierCount = {}, {}
local rebirthSum, rebirthCount = {}, {}
local incomeAt = {}
local firstLeg, firstMyth = {}, {}
for i = 1, N do
	local p = PlayerModel.new(i * 17 + 5)
	local legAt, mythAt = nil, nil
	for step = 1, HOURS * 12 do -- 5 dk adım
		PlayerModel.run(p, step * 300)
		if not legAt and (p.tiers.Legendary or 0) > 0 then
			legAt = p.time
		end
		if not mythAt and (p.tiers.Mythic or 0) > 0 then
			mythAt = p.time
		end
		if step % 12 == 0 then
			local h = step // 12
			incomeAt[h] = (incomeAt[h] or 0) + PlayerModel.income(p) / N
		end
	end
	for tier, at in p.tierTimes do
		if tier >= 2 then
			tierSum[tier] = (tierSum[tier] or 0) + at / HOUR
			tierCount[tier] = (tierCount[tier] or 0) + 1
		end
	end
	for r, at in p.rebirthTimes do
		rebirthSum[r] = (rebirthSum[r] or 0) + at / HOUR
		rebirthCount[r] = (rebirthCount[r] or 0) + 1
	end
	table.insert(firstLeg, if legAt then legAt / 60 else -1)
	table.insert(firstMyth, if mythAt then mythAt / HOUR else -1)
end
local parts = {}
for tier = 2, 10 do
	if tierCount[tier] then
		table.insert(parts, ("T%d %.2f sa (%d/%d)"):format(tier, tierSum[tier] / tierCount[tier], tierCount[tier], N))
	end
end
print("[Tempo] basamaklar: " .. table.concat(parts, ", "))
parts = {}
for r = 1, 10 do
	if rebirthCount[r] then
		table.insert(parts, ("R%d %.2f sa (%d/%d)"):format(r, rebirthSum[r] / rebirthCount[r], rebirthCount[r], N))
	end
end
print("[Tempo] rebirth: " .. (if #parts > 0 then table.concat(parts, ", ") else "yok"))
parts = {}
for h = 1, HOURS do
	if h <= 3 or h % 3 == 0 then
		table.insert(parts, ("%d sa %s/s"):format(h, Economy.format(incomeAt[h] or 0)))
	end
end
print("[Tempo] gelir: " .. table.concat(parts, ", "))
local legs, myths = {}, {}
for i = 1, N do
	table.insert(legs, ("%.0f dk"):format(firstLeg[i]))
	table.insert(myths, ("%.1f sa"):format(firstMyth[i]))
end
print("[Tempo] ilk Legendary: " .. table.concat(legs, ", ") .. " · ilk Mythic: " .. table.concat(myths, ", "))
