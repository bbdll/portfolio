--!strict
-- Para hesapları. Saf modül: Roblox API'si ve require kullanmaz, birim testle doğrulanır.

local Economy = {}

-- B1 büyük sayı politikası (denetim S2.1): idle ekonomisi 2^53'ü aşar (R10 ≈ 1.5e19), bu yüzden
-- tavan sonlu bir double. Tam sayı şartı yalnızca EXACT_LIMIT altında; üstünde double kabul.
Economy.MAX_MONEY = 1e300
Economy.EXACT_LIMIT = 2 ^ 53 -- bunun altında tam sayı hassasiyeti var

-- Son ekler 1e63'e (Vg) kadar; ötesi bilimsel gösterim ("1.23e66").
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg" }
Economy.SUFFIXES = SUFFIXES

-- Pozitif, sonlu, sınır içinde; 2^53 altındaysa tam sayı mı?
function Economy.isValidAmount(amount: any): boolean
	return type(amount) == "number"
		and amount == amount -- NaN değil
		and amount > 0
		and amount <= Economy.MAX_MONEY
		and (amount >= Economy.EXACT_LIMIT or math.floor(amount) == amount)
end

-- Bakiye 0..MAX_MONEY aralığında geçerli mi? (0 geçerli bakiye, geçerli miktar değil.)
function Economy.isValidBalance(balance: any): boolean
	return balance == 0 or Economy.isValidAmount(balance)
end

-- Yeni bakiyeyi döner; bakiye ya da miktar geçersizse nil. Sonuç MAX_MONEY'de kesilir.
-- Bozuk bir bakiye (NaN, negatif) asla yayılmaz ve kayda yazılmaz.
function Economy.add(balance: number, amount: number): number?
	if not Economy.isValidBalance(balance) or not Economy.isValidAmount(amount) then
		return nil
	end
	return math.min(balance + amount, Economy.MAX_MONEY)
end

-- Yeni bakiyeyi döner; bakiye ya da miktar geçersizse veya para yetmiyorsa nil.
function Economy.spend(balance: number, cost: number): number?
	if not Economy.isValidBalance(balance) or not Economy.isValidAmount(cost) or cost > balance then
		return nil
	end
	return balance - cost
end

-- 1234 -> "1.2K", 5000000 -> "5M". Aşağı yuvarlar: 999999 -> "999.9K". 1e66 ve üstü -> "1.23e66".
function Economy.format(amount: number): string
	if amount ~= amount then
		return "0"
	end
	if amount == math.huge or amount == -math.huge then
		return if amount > 0 then "∞" else "-∞"
	end
	local sign = if amount < 0 then "-" else ""
	local value = math.abs(amount)
	if value >= 1e66 then
		local exponent = math.floor(math.log10(value))
		local mantissa = value / 10 ^ exponent
		-- kayan nokta düzeltmesi: log10 bir eksik/fazla verebilir
		if mantissa >= 10 - 1e-12 then
			exponent += 1
			mantissa /= 10
		elseif mantissa < 1 then
			exponent -= 1
			mantissa *= 10
		end
		local text = string.format("%.2f", math.floor(mantissa * 100 + 1e-9) / 100)
		text = (string.gsub(text, "%.?0+$", ""))
		return sign .. text .. "e" .. tostring(exponent)
	end
	local index = 1
	while value >= 1000 - 1e-9 and index < #SUFFIXES do -- 1e33 / 1000^11 = 999.99… hatasına tolerans
		value /= 1000
		index += 1
	end
	if index == 1 then
		return sign .. tostring(math.floor(value))
	end
	-- Küçük epsilon: 2.3 * 10 gibi kayan nokta hataları 22.999... olup yanlış aşağı yuvarlanmasın.
	local text = string.format("%.1f", math.floor(value * 10 + 1e-9) / 10)
	text = (string.gsub(text, "%.0$", ""))
	return sign .. text .. SUFFIXES[index]
end

return Economy
