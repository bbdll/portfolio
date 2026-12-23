--!strict
-- Üsteki yaratıklar: yuva (slot) yönetimi, birleştirme, gelir ve satış formülleri. Saf modül.
-- Liste, oyuncu kaydındaki `creatures` dizisidir; fonksiyonlar onu yerinde değiştirir.

local Inventory = {}

export type Creature = { species: string, level: number, slot: number }

-- Birleştirme: aynı tür + aynı seviyeden 3 yaratık -> 1 yaratık, seviye +1.
Inventory.MERGE_COUNT = 3

-- Seviye başına gelir çarpanı: 3 yaratığın toplamı + %20 birleştirme primi (seviye başına artar).
-- Sv1 x1, Sv2 x3.6, Sv3 x12.6, Sv4 x43.2, Sv5 x145.8
-- (1 + 0.2 * (L-1)) = (4 + L) / 5; tam sayılarla hesaplanır ki 3 * 1.2 = 3.5999… gibi hatalar olmasın.
-- Küçük tabanlarda aşağı yuvarlama primi sıfırlamasın diye her seviye en az "3 × önceki + 1" olur
-- (ör. taban 1: Sv2 = 4, formül 3 verirdi).
function Inventory.incomeOf(baseIncome: number, level: number): number
	local income = baseIncome
	for current = 2, level do
		local formula = math.floor(baseIncome * 3 ^ (current - 1) * (4 + current) / 5)
		income = math.max(formula, 3 * income + 1)
	end
	return income
end

-- Satış: harcanan paranın yarısı (Sv2 = 3 yaratık -> 3 fiyatın yarısı). En az 1.
function Inventory.sellPrice(basePrice: number, level: number): number
	return math.max(1, math.floor(basePrice * 3 ^ (level - 1) / 2))
end

function Inventory.findBySlot(creatures: { Creature }, slot: number): (number?, Creature?)
	for index, creature in creatures do
		if creature.slot == slot then
			return index, creature
		end
	end
	return nil, nil
end

function Inventory.firstFreeSlot(creatures: { Creature }, maxSlots: number): number?
	local used: { [number]: boolean } = {}
	for _, creature in creatures do
		used[creature.slot] = true
	end
	for slot = 1, maxSlots do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

-- İlk boş yuvaya ekler. Yer yoksa nil.
function Inventory.add(creatures: { Creature }, species: string, level: number, maxSlots: number): number?
	local slot = Inventory.firstFreeSlot(creatures, maxSlots)
	if slot == nil then
		return nil
	end
	table.insert(creatures, { species = species, level = level, slot = slot })
	return slot
end

function Inventory.remove(creatures: { Creature }, slot: number): Creature?
	local index, creature = Inventory.findBySlot(creatures, slot)
	if index == nil then
		return nil
	end
	table.remove(creatures, index)
	return creature
end

export type MergeError = "yok" | "mesgul" | "maksimum" | "yetersiz"

-- Hedef yuvadaki yaratığı, aynı tür ve seviyedeki en küçük numaralı 2 yaratıkla birleştirir.
-- isBusy(yuva) true dönen yaratıklar (ör. o an taşınanlar) ne hedef ne eş olabilir.
-- Başarılıysa (true, boşalan yuvalar), değilse (false, hata).
function Inventory.merge(creatures: { Creature }, slot: number, maxLevel: number, isBusy: ((number) -> boolean)?): (boolean, any)
	local _, target = Inventory.findBySlot(creatures, slot)
	if target == nil then
		return false, "yok" :: MergeError
	end
	if isBusy and isBusy(slot) then
		return false, "mesgul" :: MergeError
	end
	if target.level >= maxLevel then
		return false, "maksimum" :: MergeError
	end
	local partners: { Creature } = {}
	for _, creature in creatures do
		local eligible = creature ~= target
			and creature.species == target.species
			and creature.level == target.level
			and not (isBusy and isBusy(creature.slot))
		if eligible then
			table.insert(partners, creature)
		end
	end
	if #partners < Inventory.MERGE_COUNT - 1 then
		return false, "yetersiz" :: MergeError
	end
	table.sort(partners, function(a, b)
		return a.slot < b.slot
	end)
	local freed: { number } = {}
	for i = 1, Inventory.MERGE_COUNT - 1 do
		table.insert(freed, partners[i].slot)
		Inventory.remove(creatures, partners[i].slot)
	end
	target.level += 1
	return true, freed
end

-- Saniyelik toplam gelir. Bilinmeyen tür 0 sayılır.
function Inventory.totalIncome(creatures: { Creature }, getBaseIncome: (string) -> number?): number
	local total = 0
	for _, creature in creatures do
		local base = getBaseIncome(creature.species)
		if base then
			total += Inventory.incomeOf(base, creature.level)
		end
	end
	return total
end

return Inventory
