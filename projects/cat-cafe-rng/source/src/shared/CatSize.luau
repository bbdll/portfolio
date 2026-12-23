--!strict
-- Kedi boyu: her çekilişte ayrı bir boy zarı. Boy hem görsel ölçeği hem geliri (doğrusal) belirler.
-- Tavan 1.60: kedi yuvaya sığsın, aşırı büyük olmasın. Saf modül; zar dışarıdan verilir.

local CatSize = {}

CatSize.MIN = 0.8
CatSize.MAX = 1.6

export type Band = { id: string, oneIn: number?, low: number, high: number }

-- Sıralı kontrol (en nadirden): Giant 1/500, Huge 1/60, Big 1/8, Tiny 1/6, kalan Normal (~%71.6).
-- Sınırlar 2 ondalıklı ve çakışmaz: yuvarlama bir boyu komşu banda taşıyamaz.
CatSize.BANDS = {
	{ id = "Normal", low = 0.90, high = 1.10 },
	{ id = "Tiny", oneIn = 6, low = 0.80, high = 0.89 },
	{ id = "Big", oneIn = 8, low = 1.11, high = 1.30 },
	{ id = "Huge", oneIn = 60, low = 1.31, high = 1.50 },
	{ id = "Giant", oneIn = 500, low = 1.51, high = 1.60 },
} :: { Band }

-- Her bandın gerçek olasılığı (sıralı model; gösterim ve çekiliş aynı hesaptan).
-- boost (S1.7 growth_treats): Big ve üstünün N'sini böler (en fazla ×1.5).
local function bandOneIn(band: Band, boost: number?): number
	local b = math.clamp(if type(boost) == "number" and boost == boost then boost else 1, 1, 1.5)
	if band.low >= 1.11 then
		return (band.oneIn :: number) / b
	end
	return band.oneIn :: number
end

function CatSize.chances(boost: number?): { [string]: number }
	local result: { [string]: number } = {}
	local remaining = 1
	for index = #CatSize.BANDS, 2, -1 do
		local band = CatSize.BANDS[index]
		local n = bandOneIn(band, boost)
		result[band.id] = remaining / n
		remaining *= 1 - 1 / n
	end
	result[CatSize.BANDS[1].id] = remaining
	return result
end

-- İki zarla boy üretir: random() [0,1). 2 ondalığa yuvarlanır (kayıtta böyle saklanır).
function CatSize.roll(random: () -> number, boost: number?): number
	local chosen = CatSize.BANDS[1]
	for index = #CatSize.BANDS, 2, -1 do
		local band = CatSize.BANDS[index]
		if random() < 1 / bandOneIn(band, boost) then
			chosen = band
			break
		end
	end
	local value = chosen.low + (chosen.high - chosen.low) * random()
	return CatSize.clamp(value)
end

function CatSize.clamp(size: any): number
	if type(size) ~= "number" or size ~= size then
		return 1
	end
	return math.clamp(math.floor(size * 100 + 0.5) / 100, CatSize.MIN, CatSize.MAX)
end

function CatSize.band(size: number): string
	local clamped = CatSize.clamp(size)
	for _, band in CatSize.BANDS do
		if clamped >= band.low - 1e-9 and clamped <= band.high + 1e-9 then
			return band.id
		end
	end
	return "Normal"
end

-- Gelir çarpanı: doğrusal, tavanlı (en fazla x1.6).
function CatSize.incomeMultiplier(size: number): number
	return CatSize.clamp(size)
end

-- Birleştirmede sonuç boyu: girenlerin en büyüğü.
function CatSize.merged(sizes: { number }): number
	local best = CatSize.MIN
	for _, size in sizes do
		best = math.max(best, CatSize.clamp(size))
	end
	return best
end

return CatSize
