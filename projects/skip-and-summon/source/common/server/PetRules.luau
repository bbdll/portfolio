--!strict

-- Pets, Basic to Divine: coin eggs, equip, passive bonuses with caps, collection unlocks.
-- Pure rules on the profile; PetService wires them to players and the network.
-- Eggs cost Coins only. Robux never buys an egg, so no paid random item is sold here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local EconomyService = require(script.Parent.Services.EconomyService)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData
type PetDef = Pets.PetDef
type EggDef = Pets.EggDef

export type HatchContext = {
	isNight: boolean,
}

export type Bonuses = {
	luck: number,
	coins: number,
	power: number,
	night: number,
	extraThrows: number,
}

local PetRules = {}

local function lakeOpen(data: Profile, lake: number): boolean
	return lake <= 1 or data.Lakes.Unlocked[tostring(lake)] == true
end

local function ownedCount(data: Profile): number
	local n = 0
	for _ in data.Pets.Owned do
		n += 1
	end
	return n
end

-- Picks a pet id from an egg with a roll in [0, 1).
function PetRules.roll(egg: EggDef, r: number): number
	local total = 0
	for _, row in egg.weights do
		total += row.w
	end
	local target = math.clamp(r, 0, 0.999999999) * total
	local acc = 0
	for _, row in egg.weights do
		acc += row.w
		if target < acc then
			return row.id
		end
	end
	return egg.weights[#egg.weights].id
end

-- Why an egg cannot be bought right now, or nil when it can.
function PetRules.blocked(data: Profile, egg: EggDef, ctx: HatchContext): string?
	if not lakeOpen(data, egg.lake) then
		return "LakeLocked"
	end
	if egg.nightOnly and not ctx.isNight then
		return "NightOnly"
	end
	if ownedCount(data) >= Pets.storeCap then
		return "Full"
	end
	if data.Coins - data.PaidCoins < egg.price then
		return "Coins"
	end
	return nil
end

local function grant(data: Profile, petId: number): string
	local uid = data.Pets.NextUid
	data.Pets.NextUid = uid + 1
	local key = tostring(uid)
	data.Pets.Owned[key] = { id = petId }
	local seen = tostring(petId)
	data.Pets.Seen[seen] = (data.Pets.Seen[seen] or 0) + 1
	return key
end

-- Grants collection unlocks the player now qualifies for. Each unlock fires once.
function PetRules.checkUnlocks(data: Profile): { number }
	local granted: { number } = {}
	for _, unlock in Pets.unlocks do
		local flag = tostring(unlock.id)
		if data.Pets.Unlocks[flag] == true then
			continue
		end
		local all = true
		for _, need in unlock.requires do
			if (data.Pets.Seen[tostring(need)] or 0) < 1 then
				all = false
				break
			end
		end
		if all and ownedCount(data) < Pets.storeCap then
			data.Pets.Unlocks[flag] = true
			grant(data, unlock.id)
			table.insert(granted, unlock.id)
		end
	end
	return granted
end

-- Buys and opens one egg. Returns the new pet's uid and id.
function PetRules.hatch(
	data: Profile,
	eggKey: string,
	ctx: HatchContext,
	r: number
): (boolean, string?, number?, string?)
	local egg = Pets.eggByKey[eggKey]
	if egg == nil then
		return false, nil, nil, "UnknownEgg"
	end
	local why = PetRules.blocked(data, egg, ctx)
	if why ~= nil then
		return false, nil, nil, why
	end
	if not EconomyService.debitCoins(data, egg.price, "PetEgg", egg.key) then
		return false, nil, nil, "Coins"
	end
	local petId = PetRules.roll(egg, r)
	local uid = grant(data, petId)
	PetRules.checkUnlocks(data)
	return true, uid, petId, nil
end

function PetRules.isEquipped(data: Profile, uid: string): boolean
	return table.find(data.Pets.Equipped, uid) ~= nil
end

function PetRules.equip(data: Profile, uid: string): (boolean, string?)
	if data.Pets.Owned[uid] == nil then
		return false, "NotOwned"
	end
	if PetRules.isEquipped(data, uid) then
		return true, nil
	end
	if #data.Pets.Equipped >= Pets.equipCap then
		return false, "EquipFull"
	end
	table.insert(data.Pets.Equipped, uid)
	return true, nil
end

function PetRules.unequip(data: Profile, uid: string): boolean
	local at = table.find(data.Pets.Equipped, uid)
	if at == nil then
		return false
	end
	table.remove(data.Pets.Equipped, at)
	return true
end

-- Deletes a pet (release). Equipped pets are unequipped first. Seen counts stay.
function PetRules.release(data: Profile, uid: string): boolean
	if data.Pets.Owned[uid] == nil then
		return false
	end
	PetRules.unequip(data, uid)
	data.Pets.Owned[uid] = nil
	return true
end

-- Equips the strongest pets for one bonus kind, best first.
function PetRules.equipBest(data: Profile, kind: string): { string }
	local rows: { { uid: string, score: number, id: number } } = {}
	for uid, rec in data.Pets.Owned do
		local def = Pets.byId[rec.id]
		if def == nil then
			continue
		end
		local score = 0
		if def.bonus.kind == kind then
			score += def.bonus.pct
		end
		if def.bonus2 ~= nil and def.bonus2.kind == kind then
			score += def.bonus2.pct
		end
		table.insert(rows, { uid = uid, score = score * 1000 + def.tierIndex, id = rec.id })
	end
	table.sort(rows, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return (tonumber(a.uid) or 0) < (tonumber(b.uid) or 0)
	end)
	table.clear(data.Pets.Equipped)
	for i = 1, math.min(Pets.equipCap, #rows) do
		table.insert(data.Pets.Equipped, rows[i].uid)
	end
	return data.Pets.Equipped
end

-- Summed bonus fractions of the equipped pets, each kind capped (Pets.caps).
function PetRules.sum(data: Profile): Bonuses
	local out: Bonuses = { luck = 0, coins = 0, power = 0, night = 0, extraThrows = 0 }
	for _, uid in data.Pets.Equipped do
		local rec = data.Pets.Owned[uid]
		local def = if rec ~= nil then Pets.byId[rec.id] else nil
		if def == nil then
			continue
		end
		out.extraThrows = math.max(out.extraThrows, Pets.extraThrows[def.tier])
		for _, b in { def.bonus, def.bonus2 } do
			if b ~= nil then
				local k = b.kind :: string
				if k == "luck" then
					out.luck += b.pct / 100
				elseif k == "coins" then
					out.coins += b.pct / 100
				elseif k == "power" then
					out.power += b.pct / 100
				elseif k == "night" then
					out.night += b.pct / 100
				end
			end
		end
	end
	out.luck = Pets.caps.luck * out.luck / (out.luck + Pets.luckKnee)
	out.coins = math.min(out.coins, Pets.caps.coins)
	out.power = math.min(out.power, Pets.caps.power)
	out.night = math.min(out.night, Pets.caps.night)
	return out
end

-- Index milestones use distinct catches. Pets never write to the Index.
function PetRules.indexThrows(extraThrows: number, species: number): number
	return math.min(extraThrows, math.floor(species / Pets.indexSpeciesPerThrow))
end

-- Multiplier on throwLuck (before the lake cap). Night luck only applies at night.
function PetRules.luckMult(data: Profile, isNight: boolean): number
	local s = PetRules.sum(data)
	return 1 + s.luck + (if isNight then s.night else 0)
end

function PetRules.coinMult(data: Profile): number
	return 1 + PetRules.sum(data).coins
end

function PetRules.powerMult(data: Profile): number
	return 1 + PetRules.sum(data).power
end

-- Drops unknown pets and stale equips; keeps the cap. Used after load and in tests.
function PetRules.sanitize(data: Profile)
	for uid, rec in data.Pets.Owned do
		if Pets.byId[rec.id] == nil then
			data.Pets.Owned[uid] = nil
		end
	end
	local kept: { string } = {}
	for _, uid in data.Pets.Equipped do
		if data.Pets.Owned[uid] ~= nil and table.find(kept, uid) == nil and #kept < Pets.equipCap then
			table.insert(kept, uid)
		end
	end
	data.Pets.Equipped = kept
end

return PetRules
