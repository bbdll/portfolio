--!strict
-- Oyuncu kaydının şeması: varsayılan değerler, bozuk kayıtları onarma, sürüm kontrolü. Saf modül.
-- Sürüm geçmişi:
--   v1 (M1): money, firstJoin, playSeconds
--   v2 (M2): + creatures = { { species, level, slot } }   (v1 kayıtları boş listeyle yükseltilir)
--   v3 (M3): + shieldBroken (kalkanlıyken çalmaya kalkan oyuncunun kalkanı kalıcı olarak biter)

local Schema = {}

Schema.VERSION = 3

local MAX_INT = 2 ^ 53 - 1

export type Creature = { species: string, level: number, slot: number }

export type Data = {
	version: number,
	money: number,
	firstJoin: number, -- os.time(), ilk giriş
	playSeconds: number, -- toplam oyun süresi; yeni oyuncu kalkanı bundan hesaplanır
	creatures: { Creature },
	shieldBroken: boolean,
}

-- Onarımın bağlı olduğu oyun kuralları. Şema katalogu require etmesin diye dışarıdan verilir.
export type Rules = {
	startingMoney: number,
	maxSlots: number,
	maxLevel: number,
	isKnownSpecies: (any) -> boolean,
}

function Schema.default(now: number, startingMoney: number): Data
	return {
		version = Schema.VERSION,
		money = startingMoney,
		firstJoin = now,
		playSeconds = 0,
		creatures = {},
		shieldBroken = false,
	}
end

-- Kayıt bu koddan daha yeni bir sürümle yazılmışsa (ör. geri alınan güncelleme) üzerine yazılmamalı.
function Schema.isFromFuture(raw: any): boolean
	return type(raw) == "table" and type(raw.version) == "number" and raw.version > Schema.VERSION
end

local function sanitizeInt(value: any, min: number, max: number): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return math.clamp(math.floor(value), min, max)
end

local function isIntInRange(value: any, min: number, max: number): boolean
	return type(value) == "number" and value == value and value >= min and value <= max and math.floor(value) == value
end

-- Yaratık listesini doğrular. Tahmin yürütmez: bozuk kayıt (bilinmeyen tür, geçersiz seviye/yuva,
-- aynı yuvada ikinci yaratık) atılır ve loglanır.
local function reconcileCreatures(raw: any, rules: Rules, fixes: { string }): { Creature }
	local result: { Creature } = {}
	if raw == nil then
		return result
	end
	if type(raw) ~= "table" then
		table.insert(fixes, "creatures tablo değil, boşaltıldı")
		return result
	end
	local usedSlots: { [number]: boolean } = {}
	for _, entry in raw do
		local ok = type(entry) == "table"
			and rules.isKnownSpecies(entry.species)
			and isIntInRange(entry.level, 1, rules.maxLevel)
			and isIntInRange(entry.slot, 1, rules.maxSlots)
			and not usedSlots[entry.slot]
		if ok then
			usedSlots[entry.slot] = true
			table.insert(result, { species = entry.species, level = entry.level, slot = entry.slot })
		else
			local description = if type(entry) == "table"
				then ("%s sv%s yuva%s"):format(tostring(entry.species), tostring(entry.level), tostring(entry.slot))
				else tostring(entry)
			table.insert(fixes, "geçersiz yaratık atıldı: " .. description)
		end
	end
	return result
end

-- Eksik alanları varsayılanla doldurur, bozuk olanları düzeltir.
-- Girdiyi değiştirmez. İkinci dönüş: loglanacak düzeltme listesi (boşsa kayıt temizdi).
-- Not: Gelecek sürüm kontrolü (isFromFuture) bundan ÖNCE yapılmalı; reconcile sürümü her zaman VERSION yapar.
function Schema.reconcile(raw: any, now: number, rules: Rules): (Data, { string })
	local data = Schema.default(now, rules.startingMoney)
	local fixes: { string } = {}
	if raw == nil then
		return data, fixes
	end
	if type(raw) ~= "table" then
		table.insert(fixes, "kayıt tablo değil, sıfırlandı")
		return data, fixes
	end

	local function take(key: string, min: number, max: number)
		local value = raw[key]
		if value == nil then
			return
		end
		local clean = sanitizeInt(value, min, max)
		if clean == nil then
			table.insert(fixes, key .. " geçersiz, varsayılan kullanıldı")
			return
		end
		if clean ~= value then
			table.insert(fixes, key .. " düzeltildi")
		end
		(data :: any)[key] = clean
	end

	take("money", 0, MAX_INT)
	take("firstJoin", 0, now)
	take("playSeconds", 0, MAX_INT)
	data.creatures = reconcileCreatures(raw.creatures, rules, fixes)
	if raw.shieldBroken ~= nil then
		if type(raw.shieldBroken) == "boolean" then
			data.shieldBroken = raw.shieldBroken
		else
			table.insert(fixes, "shieldBroken geçersiz, varsayılan kullanıldı")
		end
	end
	return data, fixes
end

function Schema.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = Schema.copy(item)
	end
	return result
end

return Schema
