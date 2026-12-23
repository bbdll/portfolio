--!strict
-- S4.2 Uzak olay argüman doğrulayıcıları: istemciden gelen her şey şüpheli (roblox-security ilkesi).
-- GameActions eylem şemaları için tek kaynak: Validate.action(raw) → (temiz eylem?, neden?).
-- Temiz eylem yalnızca şemadaki alanları taşır (fazla alanlar atılır; tablo/metatable/fonksiyon kabul
-- edilmez). Tip, aralık, NaN/inf, uzunluk ve bilinen kimlik kontrolü. Sunucu yalnızca bunun çıktısını
-- GameActions.apply'a verir. Birleştirici modül (S3/S4): kimlik listeleri için kardeş modüller.

local Accessories = require("./Accessories")
local Boxes = require("./Boxes")
local CafeSave = require("./CafeSave")
local FeatureTips = require("./FeatureTips")
local Decor = require("./Decor")
local CatCare = require("./CatCare")
local Passes = require("./Passes")
local PawTree = require("./PawTree")
local Pets = require("./Pets")
local Tutorial = require("./Tutorial")
local Progression = require("./Progression")

local Validate = {}

Validate.MAX_STRING = 64
Validate.MAX_FIELDS = 8
Validate.MAX_INDEX = 1000

-- Red nedenleri (altın liste).
Validate.REASONS = { "not_table", "bad_kind", "too_many_fields", "bad_field" }

type Check = (value: any) -> boolean
export type Schema = { [string]: Check }

local function isString(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= Validate.MAX_STRING and utf8.len(value) ~= nil
end

local function isInt(low: number, high: number): Check
	return function(value: any): boolean
		return type(value) == "number" and value == value and value >= low and value <= high and math.floor(value) == value
	end
end

local function oneOf(set: { [string]: boolean }): Check
	return function(value: any): boolean
		return isString(value) and set[value] == true
	end
end

local function setOf(list: { any }, field: string?, filter: ((any) -> boolean)?): { [string]: boolean }
	local set = {}
	for _, item in list do
		if filter == nil or filter(item) then
			set[if field then item[field] else item] = true
		end
	end
	return set
end

-- Dizi: metatable'sız, 1..n sıralı, n ≤ max (allowEmpty ise 0 olabilir), her öğe check'ten geçer.
local function listOf(check: Check, max: number, allowEmpty: boolean?): Check
	return function(value: any): boolean
		if type(value) ~= "table" or getmetatable(value) ~= nil then
			return false
		end
		local n = 0
		for key in value do
			n += 1
			if type(key) ~= "number" or n > max then
				return false
			end
		end
		if n ~= #value or (n == 0 and not allowEmpty) then
			return false
		end
		for _, item in value do
			if not check(item) then
				return false
			end
		end
		return true
	end
end

local function isUid(value: any): boolean
	return isString(value) and string.match(value, "^c%d+$") ~= nil and #value <= 20
end

local BOXES = setOf(Boxes.BOXES, "id")
local UPGRADES = setOf(Progression.UPGRADES, "id")
local SKILLS = setOf(Progression.SKILLS, "id")
local DECOR = setOf(Decor.ITEMS, "id")
local TREE = setOf(PawTree.NODES, "id")
local ACCESSORIES = setOf(Accessories.ITEMS, "id")
local SLOTS = setOf(Accessories.SLOTS)
local PETS = setOf(Pets.PETS, "id")
for _, pet in Pets.SEASONAL do
	PETS[pet.id] = true
end
for _, pet in Pets.PASS_PETS do
	PETS[pet.id] = true
end
local PRODUCTS = setOf(Passes.ITEMS, "id", function(item)
	return item.kind == "product"
end)
local CARE = setOf(CatCare.KINDS)
local SETS = { starter = true, daily = true, weekly = true }
local BONUS_SETS = { daily = true, weekly = true }
local MOVE_TO = { cafe = true, storage = true }
local AUTO_SELL = setOf(CafeSave.AUTO_SELL_TIERS)
local TUTORIAL_ACK = setOf(Tutorial.STEPS, "id", function(step)
	return step.ack == true
end)

-- Eylem şemaları (GameActions.ACTIONS ile aynı kimlikler; ValidateSpec kontrol eder).
Validate.SCHEMAS = {
	login = {},
	openBox = { box = oneOf(BOXES) },
	buyUpgrade = { id = oneOf(UPGRADES) },
	rebirth = {},
	respec = {},
	buyNode = { id = oneOf(SKILLS) },
	moveCat = { uid = isUid, to = oneOf(MOVE_TO) },
	sellCat = { uid = isUid },
	petCat = { uid = isUid },
	serveCustomer = { seatId = isString },
	claimTip = { seatId = isString },
	claimQuest = { set = oneOf(SETS), index = isInt(1, 20) },
	claimQuestBonus = { set = oneOf(BONUS_SETS) },
	rerollQuest = { index = isInt(1, 20) },
	claimOffline = {},
	buyDecor = { item = oneOf(DECOR) },
	placeDecor = { item = oneOf(DECOR), x = isInt(0, Decor.GRID.w - 1), z = isInt(0, Decor.GRID.d - 1), rot = isInt(0, 3) },
	removeDecor = { index = isInt(1, Validate.MAX_INDEX) },
	buyCafeTier = {},
	useProduct = { id = oneOf(PRODUCTS) },
	claimGroupGift = {},
	careCat = { uid = isUid, care = oneOf(CARE) },
	claimDaily = {},
	tutorialAck = { step = oneOf(TUTORIAL_ACK) },
	tutorialSkip = {},
	tipSeen = { id = oneOf(FeatureTips.IDS) },
	hideTips = {},
	sellCats = { uids = listOf(isUid, 100) },
	equipBest = {},
	setAutoSell = { tiers = listOf(oneOf(AUTO_SELL), #CafeSave.AUTO_SELL_TIERS, true) },
	moveDecor = { index = isInt(1, Validate.MAX_INDEX), x = isInt(0, Decor.GRID.w - 1), z = isInt(0, Decor.GRID.d - 1), rot = isInt(0, 3) },
	allocateNode = { id = oneOf(TREE) },
	refundNode = { id = oneOf(TREE) },
	resetTree = {},
	buyAccessory = { id = oneOf(ACCESSORIES) },
	equipAccessory = { id = oneOf(ACCESSORIES), uid = isUid, slot = oneOf(SLOTS) },
	unequipAccessory = { uid = isUid, slot = oneOf(SLOTS) },
	equipPet = { id = oneOf(PETS) },
	claimServerGift = { tier = isInt(1, 10) },
	visitCafe = { userId = isInt(1, 2 ^ 53 - 1) },
	setShowcase = { uids = listOf(isUid, 3, true) },
	claimPlaytime = { step = isInt(1, 20) },
	setCafeTheme = { theme = isInt(0, CafeSave.THEME_COUNT) }, -- Café Themes pass'i (0 = basamağın teması)
	setDevice = { device = oneOf(CafeSave.DEVICES) }, -- oyun başı cihaz seçimi (telefon: hafif grafik)
} :: { [string]: Schema }

-- İstemci göndermemeli: sunucu kendisi çağırır (ürün satın alma makbuzu, grup üyeliği doğrulaması).
Validate.SERVER_ONLY = { useProduct = true, claimGroupGift = true, login = true, visitCafe = true }

-- Ham istemci eylemi → temiz kopya ya da (nil, neden). fromServer: sunucunun kendi çağrısı.
function Validate.action(raw: any, fromServer: boolean?): (any?, string?)
	if type(raw) ~= "table" or getmetatable(raw) ~= nil then
		return nil, "not_table"
	end
	local kind = rawget(raw, "kind")
	local schema = if isString(kind) then Validate.SCHEMAS[kind] else nil
	if not schema or (Validate.SERVER_ONLY[kind] and not fromServer) then
		return nil, "bad_kind"
	end
	local count = 0
	for key in raw do
		count += 1
		if count > Validate.MAX_FIELDS or type(key) ~= "string" then
			return nil, "too_many_fields"
		end
	end
	local clean: { [string]: any } = { kind = kind }
	for field, check in schema do
		local value = rawget(raw, field)
		if not check(value) then
			return nil, "bad_field"
		end
		clean[field] = if type(value) == "table" then table.clone(value) else value
	end
	return clean, nil
end

-- Genel yardımcılar (başka uzak olaylar için).
Validate.isString = isString
Validate.isUid = isUid
Validate.isInt = isInt
Validate.listOf = listOf

function Validate.isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

return Validate
