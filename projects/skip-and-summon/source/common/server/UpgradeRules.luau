--!strict

-- Slot, filter, Night Light, and decor purchases (GDD §4.4, §4.5, §5.4).
-- The +6 Slots pass adds 6 placeable slots once (OneTime.ExtraSlots) and the
-- coin prices still walk base slots 7–24.

local Aquarium = require(game:GetService("ReplicatedStorage").Shared.Config.Aquarium)
local Formulas = require(game:GetService("ReplicatedStorage").Shared.Util.Formulas)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

export type UpgradeKind = "Slot" | "Filter" | "NightLight"

local BONUS = Aquarium.passSlotCap - Aquarium.coinSlotCap

local UpgradeRules = {}

local function grow(data: Profile)
	local slots = data.Aquarium.Slots
	if slots > Aquarium.passSlotCap then
		slots = Aquarium.passSlotCap
		data.Aquarium.Slots = slots
	end
	while #data.Aquarium.Placed < slots do
		table.insert(data.Aquarium.Placed, 0)
	end
	while #data.Aquarium.Decor < Aquarium.decorSpots do
		table.insert(data.Aquarium.Decor, 0)
	end
end

local function passBonus(data: Profile): number
	if data.OneTime.ExtraSlots == true then
		return BONUS
	end
	return 0
end

-- Base slots before the pass bonus. Coin prices use this, not the placeable count.
function UpgradeRules.baseSlots(data: Profile): number
	return data.Aquarium.Slots - passBonus(data)
end

-- Applies the +6 Slots pass once. Later calls do not add another 6.
function UpgradeRules.grantExtraSlots(data: Profile): boolean
	if data.OneTime.ExtraSlots == true then
		return false
	end
	local slots = data.Aquarium.Slots + BONUS
	if slots > Aquarium.passSlotCap then
		slots = Aquarium.passSlotCap
	end
	data.Aquarium.Slots = slots
	data.OneTime.ExtraSlots = true
	grow(data)
	return true
end

local function decorById(id: number): Aquarium.DecorDef?
	for _, def in Aquarium.decor do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Buys the next coin slot, filter level, or Night Light level. Returns the charged coins.
function UpgradeRules.buy(data: Profile, kind: UpgradeKind): (boolean, number)
	if kind == "Slot" then
		local base = UpgradeRules.baseSlots(data)
		if base < Aquarium.startSlots or base >= Aquarium.coinSlotCap then
			return false, 0
		end
		local nextSlot = base + 1
		local level = nextSlot - Aquarium.slot.first + 1
		local cost = Formulas.stepCost(Aquarium.slot.base, Aquarium.slot.growth, level)
		if not EconomyService.debitCoins(data, cost, "Slot", tostring(nextSlot)) then
			return false, 0
		end
		data.Aquarium.Slots = nextSlot + passBonus(data)
		grow(data)
		return true, cost
	end
	if kind == "Filter" then
		if data.Aquarium.Filter < 0 or data.Aquarium.Filter >= Aquarium.filter.maxLevel then
			return false, 0
		end
		local nextLevel = data.Aquarium.Filter + 1
		local cost = Formulas.stepCost(Aquarium.filter.base, Aquarium.filter.growth, nextLevel)
		if not EconomyService.debitCoins(data, cost, "Filter", tostring(nextLevel)) then
			return false, 0
		end
		data.Aquarium.Filter = nextLevel
		return true, cost
	end
	if kind == "NightLight" then
		if data.Aquarium.NightLight < 0 or data.Aquarium.NightLight >= Aquarium.nightLightMax then
			return false, 0
		end
		local nextLevel = data.Aquarium.NightLight + 1
		local cost = Aquarium.nightLightCosts[nextLevel]
		if cost == nil or not EconomyService.debitCoins(data, cost, "NightLight", tostring(nextLevel)) then
			return false, 0
		end
		data.Aquarium.NightLight = nextLevel
		return true, cost
	end
	return false, 0
end

-- Places one catalog decor into an empty spot. Decor does not change income.
function UpgradeRules.buyDecor(data: Profile, decorId: number, spot: number): (boolean, number)
	if spot < 1 or spot > Aquarium.decorSpots or spot % 1 ~= 0 then
		return false, 0
	end
	local def = decorById(decorId)
	if def == nil then
		return false, 0
	end
	grow(data)
	local occupied = data.Aquarium.Decor[spot]
	if occupied ~= nil and occupied ~= 0 then
		return false, 0
	end
	if not EconomyService.debitCoins(data, def.cost, "Decor", def.name) then
		return false, 0
	end
	data.Aquarium.Decor[spot] = def.id
	return true, def.cost
end

return UpgradeRules
