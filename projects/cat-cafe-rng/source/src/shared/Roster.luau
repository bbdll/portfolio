--!strict
-- S2.6 Kedi listesi: yeni kedi, otomatik birleştirme, kafe yerleşimi, taşıma ve askıdan dönüş.
-- CafeSave verisi üstünde çalışır; eskiden tests/sim/PlayerModel içindeki addCat/catFromTier mantığı
-- (tek gerçek kaynak). Sunucu kutu açılışında GameActions üzerinden çağırır.
-- Birleştirici modül (S3): kardeş saf modülleri require eder (Lune ve Roblox dize require'ı, "./X").
-- Roblox API'si yok. Rastgelelik çağırandan (ctx.random), zaman ctx.now.

local Accessories = require("./Accessories")
local CafeSave = require("./CafeSave")
local CatCare = require("./CatCare")
local CatCatalog = require("./CatCatalog")
local CatSize = require("./CatSize")
local Income = require("./Income")
local Progression = require("./Progression")

local Roster = {}

Roster.SELL_SECONDS = 30 -- satış fiyatı = kedinin 30 sn'lik çıplak geliri (bonussuz)

export type NewCat = { catId: string, size: number, mutation: string }
export type AddContext = {
	slots: number, -- kafe yuvası (Progression.catSlots)
	capacity: number, -- depo kapasitesi (Progression.storageSlots; ≤ 200)
	now: number,
	random: () -> number,
	fuseBonusChance: number?, -- fuse_master düğümü
	autoPlace: boolean?, -- varsayılan açık (ayar ile kapanır)
}
export type Fused = { uid: string, level: number }
export type AddEvents = {
	placed: string, -- "cafe" | "storage" | "quarantine"
	cat: CafeSave.Cat, -- son hâl (birleştiyse birleşmiş kedi)
	fused: { Fused },
	newSpecies: boolean,
	swapped: string?, -- otomatik yerleşimde depoya inen kedinin uid'i
}

local MUTATION_RANK: { [string]: number } = {}
for i, m in Income.MUTATIONS do
	MUTATION_RANK[m.id] = i
end

-- Kedinin çıplak geliri (katalog tabanı × birleşme × mutasyon × boy): yerleşim ve satış değeri.
function Roster.value(cat: CafeSave.Cat): number
	local entry = CatCatalog.get(cat.catId)
	if not entry then
		return 0
	end
	return Income.catIncome({ base = entry.income, fuseLevel = cat.fuseLevel, mutation = cat.mutation, size = cat.size }, {})
end

-- Kutu sonucundan kedi: basamaktaki kediler arasından eşit seçim + boy zarı. forceCatId (başlangıç
-- garantisi "aynı kedi") seçilirse mutasyon yok. Zar sırası simülasyonla aynı: önce seçim, sonra boy.
function Roster.catFromResult(result: { tier: string, mutation: string }, random: () -> number, sizeBoost: number?, forceCatId: string?): NewCat
	if forceCatId and CatCatalog.isKnown(forceCatId) then
		return { catId = forceCatId, size = CatSize.roll(random, sizeBoost), mutation = "none" }
	end
	local list = CatCatalog.ofTier(result.tier)
	assert(#list > 0, "Roster: basamakta kedi yok " .. tostring(result.tier))
	local pick = list[math.floor(random() * #list) + 1]
	return { catId = pick.id, size = CatSize.roll(random, sizeBoost), mutation = result.mutation }
end

-- Yardımcılar -------------------------------------------------------------------------------------

local function find(data: CafeSave.Data, uid: string): (CafeSave.Cat?, number?)
	for i, cat in data.cats do
		if cat.uid == uid then
			return cat, i
		end
	end
	return nil, nil
end

local function usedSlots(data: CafeSave.Data): { [number]: CafeSave.Cat }
	local used = {}
	for _, cat in data.cats do
		if cat.slot then
			used[cat.slot] = cat
		end
	end
	return used
end

local function firstFree(data: CafeSave.Data, slots: number): number?
	local used = usedSlots(data)
	for slot = 1, math.min(slots, Progression.MAX_CAT_SLOTS) do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

local function storageCount(data: CafeSave.Data): number
	local n = 0
	for _, cat in data.cats do
		if cat.slot == nil then
			n += 1
		end
	end
	return n
end

local function capOf(capacity: number): number
	return math.min(math.max(0, math.floor(capacity)), CafeSave.STORAGE_HARD_CAP)
end

-- Index kümesi sıralı dizi (CafeSave): yoksa sıralı ekler, eklendiyse true.
local function addToIndex(data: CafeSave.Data, catId: string): boolean
	local index = data.index
	local low, high = 1, #index
	while low <= high do
		local mid = (low + high) // 2
		if index[mid] == catId then
			return false
		elseif index[mid] < catId then
			low = mid + 1
		else
			high = mid - 1
		end
	end
	table.insert(index, low, catId)
	return true
end

function Roster.hasSpecies(data: CafeSave.Data, catId: string): boolean
	for _, id in data.index do
		if id == catId then
			return true
		end
	end
	return false
end

-- Kafede boş yuva ya da depoda yer var mı? (GameActions: yoksa "storage_full", askıya atma yok.)
function Roster.hasRoom(data: CafeSave.Data, slots: number, capacity: number): boolean
	return firstFree(data, slots) ~= nil or storageCount(data) < capOf(capacity)
end

-- Birleştirme -------------------------------------------------------------------------------------

-- Aynı catId ve fuseLevel'dan 3 kedi (liste sırasıyla ilk üçü) birleşir; zincirleme sürer.
local function fuseAll(data: CafeSave.Data, ctx: AddContext, fused: { Fused }): CafeSave.Cat?
	local last: CafeSave.Cat? = nil
	while true do
		local groups: { [string]: { number } } = {}
		local found: { number }? = nil
		for i, cat in data.cats do
			if cat.fuseLevel < Income.MAX_FUSE_LEVEL then
				local key = cat.catId .. ":" .. cat.fuseLevel
				local list = groups[key]
				if not list then
					list = {}
					groups[key] = list
				end
				table.insert(list, i)
				if #list == 3 then
					found = list
					break
				end
			end
		end
		if not found then
			return last
		end
		local a, b, c = data.cats[found[1]], data.cats[found[2]], data.cats[found[3]]
		local best = a
		local slot: number? = nil
		local friendship = 0
		for _, x in { a, b, c } do
			if (MUTATION_RANK[x.mutation] or 0) > (MUTATION_RANK[best.mutation] or 0) then
				best = x
			end
			if x.slot and (slot == nil or x.slot < slot) then
				slot = x.slot
			end
			friendship = math.max(friendship, x.friendshipXp)
		end
		local merged: CafeSave.Cat = {
			uid = "c" .. data.nextUid,
			catId = a.catId,
			size = CatSize.merged({ a.size, b.size, c.size }),
			mutation = best.mutation,
			fuseLevel = Progression.fuseResultLevel(a.fuseLevel, ctx.random(), ctx.fuseBonusChance or 0),
			friendshipXp = friendship,
			slot = slot,
		}
		data.nextUid += 1
		for k = 3, 1, -1 do
			table.remove(data.cats, found[k])
		end
		table.insert(data.cats, merged)
		table.insert(fused, { uid = merged.uid, level = merged.fuseLevel })
		last = merged
	end
end

-- Depodaki en değerli kediler boş kafe yuvalarına (1..slots). Taşınan kedi sayısı.
function Roster.fillEmpty(data: CafeSave.Data, slots: number): number
	if not firstFree(data, slots) then
		return 0
	end
	local stored = CafeSave.storageCats(data)
	local value: { [CafeSave.Cat]: number } = {}
	for _, cat in stored do
		value[cat] = Roster.value(cat)
	end
	table.sort(stored, function(x, y)
		return value[x] > value[y]
	end)
	local moved = 0
	for _, cat in stored do
		local slot = firstFree(data, slots)
		if not slot then
			break
		end
		cat.slot = slot
		moved += 1
	end
	return moved
end

-- Ekleme ------------------------------------------------------------------------------------------

-- Yeni kediyi ekler, birleştirir ve yerleştirir. data yerinde değişir.
-- Sıra: kedi önce depoya (yuvasız) girer → birleşme (dolu depoyu da kurtarabilir) → yerleşim:
-- boş yuva varsa kafe; yoksa depo; depo taşıyorsa askı ("overflow", silinmez).
-- Otomatik yerleşim: kafe doluysa ve gelen kedi kafedeki en düşükten değerliyse yer değiştirir;
-- birleşmeyle boşalan yuvalar depodaki en değerlilerle dolar.
function Roster.add(data: CafeSave.Data, newCat: NewCat, ctx: AddContext): (CafeSave.Data, AddEvents)
	local cat: CafeSave.Cat = {
		uid = "c" .. data.nextUid,
		catId = newCat.catId,
		size = math.floor(CatSize.clamp(newCat.size) * 100 + 0.5) / 100,
		mutation = newCat.mutation,
		fuseLevel = 1,
		friendshipXp = 0,
		slot = nil,
	}
	data.nextUid += 1
	table.insert(data.cats, cat)
	local newSpecies = addToIndex(data, cat.catId)

	local fused: { Fused } = {}
	local final = fuseAll(data, ctx, fused) or cat
	local autoPlace = ctx.autoPlace ~= false
	local events: AddEvents = { placed = "storage", cat = final, fused = fused, newSpecies = newSpecies }

	if final.slot then
		events.placed = "cafe"
	else
		local slot = firstFree(data, ctx.slots)
		if slot then
			final.slot = slot
			events.placed = "cafe"
		elseif autoPlace then
			local worst: CafeSave.Cat?, worstValue = nil, math.huge
			for _, other in data.cats do
				if other.slot and other.slot <= ctx.slots then
					local v = Roster.value(other)
					if v < worstValue then
						worst, worstValue = other, v
					end
				end
			end
			if worst and Roster.value(final) > worstValue then
				final.slot, worst.slot = worst.slot, nil
				events.placed = "cafe"
				events.swapped = worst.uid
			end
		end
	end
	if autoPlace and #fused > 0 then
		Roster.fillEmpty(data, ctx.slots)
		if final.slot then
			events.placed = "cafe"
		end
	end
	-- Depo taşıyorsa en düşük değerli depo kedisi askıya (dolu depoya ekleme; GameActions önler).
	local capacity = capOf(ctx.capacity)
	while storageCount(data) > capacity do
		local worst: CafeSave.Cat?, worstIndex: number?, worstValue = nil, nil, math.huge
		for i, other in data.cats do
			if other.slot == nil then
				local v = Roster.value(other)
				if v < worstValue then
					worst, worstIndex, worstValue = other, i, v
				end
			end
		end
		assert(worst and worstIndex)
		table.remove(data.cats, worstIndex)
		table.insert(data.quarantine, { raw = worst, reason = "overflow", at = ctx.now })
		if worst == final then
			events.placed = "quarantine"
		end
	end
	return data, events
end

-- Taşıma ("Put in Café" / "Go to Storage") ---------------------------------------------------------

-- Depodaki kediyi ilk boş kafe yuvasına taşır. reason: "not_found" | "already_in_cafe" | "cafe_full".
function Roster.toCafe(data: CafeSave.Data, uid: string, slots: number): (CafeSave.Data?, string?)
	local cat = find(data, uid)
	if not cat then
		return nil, "not_found"
	end
	if cat.slot then
		return nil, "already_in_cafe"
	end
	local slot = firstFree(data, slots)
	if not slot then
		return nil, "cafe_full"
	end
	cat.slot = slot
	return data, nil
end

-- Kafedeki kediyi depoya indirir. reason: "not_found" | "already_in_storage" | "storage_full".
function Roster.toStorage(data: CafeSave.Data, uid: string, capacity: number): (CafeSave.Data?, string?)
	local cat = find(data, uid)
	if not cat then
		return nil, "not_found"
	end
	if not cat.slot then
		return nil, "already_in_storage"
	end
	if storageCount(data) >= capOf(capacity) then
		return nil, "storage_full"
	end
	cat.slot = nil
	return data, nil
end

-- Satış: kedi silinir, fiyatı döner (Roster.SELL_SECONDS × çıplak gelir, en az 1).
-- reason: "not_found" | "last_cat" (oyuncunun tek kedisi satılamaz).
function Roster.sell(data: CafeSave.Data, uid: string): (number?, string?)
	local cat, index = find(data, uid)
	if not cat or not index then
		return nil, "not_found"
	end
	if #data.cats <= 1 then
		return nil, "last_cat"
	end
	table.remove(data.cats, index)
	return math.max(1, math.floor(Roster.value(cat) * Roster.SELL_SECONDS)), nil
end

-- Yuva ya da depo değiştiğinde (rebirth, yetenek, yükseltme): askıdaki "overflow" kedileri geri
-- denenir; otomatik yerleşim açıksa kafede en değerli `slots` kedi olur (yuvası olan yerinde kalır),
-- kapalıysa yalnızca fazla kafe kedileri (en değersizler) depoya iner. Taşan depo askıya ("overflow",
-- silinmez; DENETIM S2.1 cevap 2). Dönüş: (yeni askıya giden, askıdan dönen) sayıları.
function Roster.fit(data: CafeSave.Data, slots: number, capacity: number, now: number, autoPlace: boolean?): (number, number)
	local limit = math.min(slots, Progression.MAX_CAT_SLOTS)
	local cap = capOf(capacity)
	-- askıdaki taşma kedileri geçici olarak depoya
	local restored: { [CafeSave.Cat]: boolean } = {}
	local keep: { CafeSave.QuarantineEntry } = {}
	for _, q in data.quarantine do
		if q.reason == "overflow" and type(q.raw) == "table" and CatCatalog.isKnown(q.raw.catId) then
			local cat = q.raw :: CafeSave.Cat
			cat.slot = nil
			table.insert(data.cats, cat)
			restored[cat] = true
		else
			table.insert(keep, q)
		end
	end
	data.quarantine = keep

	local value: { [CafeSave.Cat]: number } = {}
	for _, cat in data.cats do
		value[cat] = Roster.value(cat)
	end
	local cafe: { CafeSave.Cat } = {}
	if autoPlace ~= false then
		local sorted = table.clone(data.cats)
		table.sort(sorted, function(x, y)
			if value[x] ~= value[y] then
				return value[x] > value[y]
			end
			return (x.slot or math.huge) < (y.slot or math.huge) -- eşitlikte kafedeki kalır
		end)
		for i, cat in sorted do
			if i <= limit then
				table.insert(cafe, cat)
			else
				cat.slot = nil
			end
		end
	else
		for _, cat in data.cats do
			if cat.slot then
				table.insert(cafe, cat)
			end
		end
		table.sort(cafe, function(x, y)
			return value[x] > value[y]
		end)
		while #cafe > limit do
			(table.remove(cafe) :: CafeSave.Cat).slot = nil
		end
	end
	-- kafe kedilerine yuva: geçerli yuvası olan tutar, kalanlar boş yuvalara
	local used: { [number]: boolean } = {}
	for _, cat in cafe do
		if cat.slot and cat.slot <= limit and not used[cat.slot] then
			used[cat.slot] = true
		else
			cat.slot = nil
		end
	end
	local nextSlot = 1
	for _, cat in cafe do
		if not cat.slot then
			while used[nextSlot] do
				nextSlot += 1
			end
			cat.slot = nextSlot
			used[nextSlot] = true
		end
	end
	-- depo taşıyorsa en değersizler askıya
	local stored: { CafeSave.Cat } = {}
	for _, cat in data.cats do
		if cat.slot == nil then
			table.insert(stored, cat)
		end
	end
	local out, back = 0, 0
	if #stored > cap then
		table.sort(stored, function(x, y)
			return value[x] > value[y]
		end)
		local drop: { [CafeSave.Cat]: boolean } = {}
		for i = cap + 1, #stored do
			drop[stored[i]] = true
		end
		local remaining: { CafeSave.Cat } = {}
		for _, cat in data.cats do
			if drop[cat] then
				table.insert(data.quarantine, { raw = cat, reason = "overflow", at = now })
				if not restored[cat] then
					out += 1
				end
			else
				table.insert(remaining, cat)
			end
		end
		data.cats = remaining
	end
	for cat in restored do
		if table.find(data.cats, cat) then
			back += 1
		end
	end
	return out, back
end

-- Gelir girdisi: kafedeki kediler (yuva sırasıyla). petted: uid → son 30 sn'de sevildi mi (sunucu).
function Roster.cafeIncomeInputs(data: CafeSave.Data, petted: { [string]: boolean }?): { Income.CatIncomeInput }
	local list = {}
	local worn = data.accessories and data.accessories.worn
	for _, cat in CafeSave.cafeCats(data) do
		local entry = CatCatalog.get(cat.catId)
		if entry then
			table.insert(list, {
				base = entry.income,
				fuseLevel = cat.fuseLevel,
				mutation = cat.mutation,
				size = cat.size,
				friendship = CatCare.level(cat.friendshipXp), -- S2.3 (%2/seviye)
				petted = if petted then petted[cat.uid] == true else nil,
				accessory = if worn then Accessories.catBonus(worn[cat.uid]) else nil, -- S5.3
			})
		end
	end
	return list
end

return Roster
