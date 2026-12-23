--!strict

-- Pets, Basic to Divine (Config/Pets). Coin eggs, equip, release, collection unlock.
-- Bonuses are read by SkipService (luck, power) and TankRate (coins) through PetRules.
-- Equipped pet ids ride on the "Pets" player attribute so every client can draw followers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local DivineVfx = require(ReplicatedStorage.Shared.Config.DivineVfx)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Notices = require(script.Parent.Parent.Config.Notices)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local PetRules = require(script.Parent.Parent.PetRules)

local PetService = {}

local rng = Random.new()
local divineSeq = 0

local function reject(player: Player)
	Net.Notice.Fire(player, { code = Notices.Rejected })
end

local function isNight(): boolean
	return NightSchedule.phase(os.time()).night
end

local function attribute(player: Player)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local ids: { string } = {}
	for _, uid in data.Pets.Equipped do
		local rec = data.Pets.Owned[uid]
		if rec ~= nil then
			table.insert(ids, tostring(rec.id))
		end
	end
	player:SetAttribute("Pets", table.concat(ids, ","))
end

-- Sends the owner's pet state. hatchedUid / hatchedPetId / unlockedPetId are 0 unless this push reveals one.
function PetService.push(player: Player, hatchedUid: number?, hatchedPetId: number?, unlockedPetId: number?)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local owned = {}
	for uid, rec in data.Pets.Owned do
		local n = tonumber(uid)
		if n ~= nil and #owned < Pets.storeCap then
			table.insert(owned, { uid = n, petId = rec.id })
		end
	end
	table.sort(owned, function(a, b)
		return a.uid < b.uid
	end)
	local equipped: { number } = {}
	for _, uid in data.Pets.Equipped do
		local n = tonumber(uid)
		if n ~= nil then
			table.insert(equipped, n)
		end
	end
	local seen: { number } = {}
	for _, def in Pets.list do
		if (data.Pets.Seen[tostring(def.id)] or 0) > 0 then
			table.insert(seen, def.id)
		end
	end
	local sum = PetRules.sum(data)
	Net.PetState.Fire(player, {
		owned = owned,
		equipped = equipped,
		seen = seen,
		luck = sum.luck,
		coins = sum.coins,
		power = sum.power,
		night = sum.night,
		hatchedUid = hatchedUid or 0,
		hatchedPetId = hatchedPetId or 0,
		unlockedPetId = unlockedPetId or 0,
	})
	attribute(player)
end

-- Divine hatch or collection reward: every client draws the pillar from the attribute, and the server banner
-- goes out as the "Divine" announce kind (this server only). Lower tiers do nothing.
function PetService.divineMoment(player: Player, petId: number?, unlock: boolean): boolean
	local def = if petId ~= nil then Pets.byId[petId] else nil
	if def == nil or not DivineVfx.isDivine(def.tierIndex) then
		return false
	end
	divineSeq += 1
	player:SetAttribute(DivineVfx.attribute, DivineVfx.moment(def.id, divineSeq, unlock))
	-- Required here, not at the top, so PetService never joins AnnouncementService's require chain.
	local AnnouncementService = require(script.Parent.AnnouncementService) :: any
	task.spawn(AnnouncementService.divine, player, def.id, unlock)
	return true
end

function PetService.hatch(player: Player, eggIndex: number): boolean
	local egg = Pets.eggs[eggIndex]
	if egg == nil then
		reject(player)
		return false
	end
	local newUid: string? = nil
	local newPet: number? = nil
	local unlocked: { number } = {}
	local ok = PlayerSync.tracked(player, "PetEgg", egg.key, function()
		local done = DataService.mutate(player, function(data)
			local before: { [string]: boolean } = {}
			for flag in data.Pets.Unlocks do
				before[flag] = true
			end
			local success, uid, petId = PetRules.hatch(data, egg.key, { isNight = isNight() }, rng:NextNumber())
			if success then
				newUid, newPet = uid, petId
				for flag in data.Pets.Unlocks do
					if before[flag] ~= true then
						table.insert(unlocked, tonumber(flag) or 0)
					end
				end
			end
			return success
		end)
		return done == true
	end)
	if not ok then
		reject(player)
		PetService.push(player)
		return false
	end
	PetService.push(player, tonumber(newUid or "0"), newPet, unlocked[1])
	PetService.divineMoment(player, newPet, false)
	for _, id in unlocked do
		PetService.divineMoment(player, id, true)
	end
	return true
end

function PetService.act(player: Player, action: string, uid: number): boolean
	local key = tostring(uid)
	local unlocked: { number } = {}
	local ok = DataService.mutate(player, function(data)
		if action == "Equip" then
			local success = PetRules.equip(data, key)
			return success
		elseif action == "Unequip" then
			return PetRules.unequip(data, key)
		elseif action == "Release" then
			local pet = data.Pets.Owned[key]
			if not pet or pet.id == Pets.unlocks[1].id or not PetRules.release(data, key) then
				return false
			end
			unlocked = PetRules.checkUnlocks(data)
			return true
		elseif action == "EquipBest" then
			PetRules.equipBest(data, "luck")
			return true
		end
		return false
	end)
	if ok ~= true then
		reject(player)
	end
	PetService.push(player, nil, nil, unlocked[1])
	if ok then
		PlayerSync.coins(player)
		for _, id in unlocked do
			PetService.divineMoment(player, id, true)
		end
	end
	return ok == true
end

function PetService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("HatchEgg", function(player: Player, value: any)
		PetService.hatch(player, value.egg)
	end)
	RemoteIngress.bind("PetAction", function(player: Player, value: any)
		PetService.act(player, value.action, value.uid)
	end)
end

function PetService.start()
	DataService.onReady(function(player: Player)
		DataService.mutate(player, function(data)
			PetRules.sanitize(data)
			PetRules.checkUnlocks(data)
			return true
		end)
		PetService.push(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		player:SetAttribute("Pets", nil)
		player:SetAttribute(DivineVfx.attribute, nil)
	end)
end

return PetService
