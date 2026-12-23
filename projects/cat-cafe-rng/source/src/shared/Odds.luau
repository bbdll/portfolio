--!strict
-- Ağırlıklı çekiliş ve olasılık gösterimi. Aynı fonksiyonlar hem bantta hem arayüzde kullanılır,
-- böylece gösterilen oran ile gerçek oran ayrışamaz. Zar (roll) dışarıdan verilir: [0, 1). Saf modül.

local Odds = {}

export type Weighted = { id: string, weight: number }

function Odds.totalWeight(entries: { any }): number
	local total = 0
	for _, entry in entries do
		assert(type(entry.weight) == "number" and entry.weight >= 0, "ağırlık negatif olamaz: " .. tostring(entry.id))
		total += entry.weight
	end
	return total
end

-- Her kaydın yüzdesi (0..100), kimliğe göre.
function Odds.percentages(entries: { any }): { [string]: number }
	local total = Odds.totalWeight(entries)
	assert(total > 0, "toplam ağırlık sıfır")
	local result: { [string]: number } = {}
	for _, entry in entries do
		result[entry.id] = entry.weight * 100 / total -- önce çarp: 0.3 * 100 gibi yuvarlama hataları olmasın
	end
	return result
end

local function clampRoll(roll: number): number
	if roll ~= roll or roll < 0 then
		return 0
	end
	return math.min(roll, 1 - 1e-12)
end

-- roll ∈ [0, 1). Ağırlığı 0 olan kayıt asla seçilmez.
function Odds.pick<T>(entries: { T }, roll: number): T
	local total = Odds.totalWeight(entries :: { any })
	assert(total > 0, "toplam ağırlık sıfır")
	local threshold = clampRoll(roll) * total
	local cumulative = 0
	local last: T? = nil
	for _, entry in entries do
		local weight = (entry :: any).weight
		if weight > 0 then
			cumulative += weight
			last = entry
			if threshold < cumulative then
				return entry
			end
		end
	end
	return last :: T -- kayan nokta kenar durumu
end

-- Listeden eşit olasılıkla seçer.
function Odds.pickUniform<T>(list: { T }, roll: number): T
	assert(#list > 0, "boş liste")
	local index = math.floor(clampRoll(roll) * #list) + 1
	return list[index]
end

-- ── Sıralı basamak modeli (Sol's RNG tarzı "1 in N") ────────────────
-- En naditen başlanır: her basamak kendi 1/N'siyle denenir, hiçbiri tutmazsa ilk basamak (Common).
-- Luck, luckFrom ve üstündeki basamakların N'sini böler (en az 1). Ekrandaki oran ile çekilişin gerçek oranı
-- AYNI fonksiyondan gelir: tierChances analitik olasılıkları, rollTier çekilişi verir.
export type SequentialTier = { id: string, oneIn: number? }

local function effectiveOneIn(tier: SequentialTier, index: number, luck: number, luckFrom: number): number?
	if tier.oneIn == nil then
		return nil
	end
	if index >= luckFrom then
		return math.max(1, tier.oneIn / luck)
	end
	return tier.oneIn
end

-- Her basamağın gerçek olasılığı (0..1). skip[id] = true olan basamak denenmez (ör. sahiplenilmiş tek kedi).
function Odds.tierChances(tiers: { SequentialTier }, luck: number, luckFrom: number, skip: { [string]: boolean }?): { [string]: number }
	local result: { [string]: number } = {}
	local remaining = 1
	for index = #tiers, 2, -1 do
		local tier = tiers[index]
		local n = effectiveOneIn(tier, index, luck, luckFrom)
		if n == nil or (skip and skip[tier.id]) then
			result[tier.id] = 0
		else
			result[tier.id] = remaining / n
			remaining *= 1 - 1 / n
		end
	end
	result[tiers[1].id] = remaining
	return result
end

-- Çekiliş: random() [0,1) döndüren fonksiyon (sunucuda Random:NextNumber).
function Odds.rollTier(tiers: { SequentialTier }, luck: number, luckFrom: number, random: () -> number, skip: { [string]: boolean }?): SequentialTier
	for index = #tiers, 2, -1 do
		local tier = tiers[index]
		local n = effectiveOneIn(tier, index, luck, luckFrom)
		if n ~= nil and not (skip and skip[tier.id]) and random() < 1 / n then
			return tier
		end
	end
	return tiers[1]
end

-- Olasılığı "1 in N" biçimine çevirir (N yuvarlanmış). 0 -> nil.
function Odds.oneInText(probability: number): string?
	if probability <= 0 then
		return nil
	end
	local n = 1 / probability
	if n < 10 then
		return ("1 in %.1f"):format(n)
	end
	local rounded = math.floor(n + 0.5)
	local text = tostring(rounded):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "1 in " .. (string.gsub(text, "^,", ""))
end

-- 62 -> "62%", 62.5 -> "62.5%", 2.8 -> "2.8%", 0.05 -> "0.05%"
function Odds.formatPercent(percent: number): string
	local text
	if percent == math.floor(percent) then
		text = string.format("%.0f", percent)
	elseif percent >= 0.1 then
		text = string.format("%.1f", percent)
	else
		text = string.format("%.2f", percent)
	end
	text = (string.gsub(text, "(%.%d-)0+$", "%1"))
	text = (string.gsub(text, "%.$", ""))
	return text .. "%"
end

return Odds
