--!strict

-- Live tank rate and the wire snapshot. Logout rate excludes the 2× Coins pass;
-- credit applies that flag from the snapshot (GDD §14.7). `eventMult` is
-- GDD §3.5 eventIncomeMult; callers pass WorldService.incomeMult (1 until an
-- event publishes one).

local Income = require(game:GetService("ReplicatedStorage").Shared.Util.Income)
local PetRules = require(script.Parent.PetRules)
local ProfileSchema = require(script.Parent.ProfileSchema)

type Profile = ProfileSchema.ProfileData

export type TankCreature = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
}

export type TankView = {
	plot: number,
	slots: { TankCreature },
	decor: { number },
	shells: number,
	incomePerSec: number,
}

local TankRate = {}

local U16 = 65535
local U8 = 255
local U32 = 4294967295

local function placedIds(data: Profile): { number }
	local ids: { number } = {}
	for _, uid in data.Aquarium.Placed do
		if uid > 0 then
			table.insert(ids, uid)
		end
	end
	return ids
end

local function query(data: Profile): Income.AquariumQuery
	local placed: { Income.IncomeRec } = {}
	for _, uid in placedIds(data) do
		local rec = data.Creatures[tostring(uid)]
		if rec ~= nil then
			table.insert(placed, {
				id = rec.id,
				m = rec.m,
				s = rec.s,
				h = rec.h,
				lake = rec.lake,
			})
		end
	end
	return {
		placed = placed,
		filter = data.Aquarium.Filter,
	}
end

local function eventMultiplier(eventMult: number?): number
	if type(eventMult) ~= "number" or eventMult ~= eventMult or eventMult <= 0 or eventMult == math.huge then
		return 1
	end
	return eventMult
end

-- Coins per second. `coinsPass` is the live 2× Coins entitlement, not the logout snapshot.
function TankRate.perSec(data: Profile, coinsPass: boolean, eventMult: number?): number
	local mult = eventMultiplier(eventMult) * PetRules.coinMult(data)
	local ok, rate = pcall(function()
		return Income.aquariumIncome(query(data), {
			coinsPass = coinsPass,
			eventIncomeMult = mult,
		})
	end)
	if not ok or type(rate) ~= "number" or rate ~= rate or rate < 0 or rate == math.huge then
		return 0
	end
	return rate
end

-- Aquarium rate with the 2× Coins pass and temporary multipliers off.
function TankRate.logoutRate(data: Profile): number
	return TankRate.perSec(data, false)
end

local function mutsOf(source: { number }): { number }
	local copy: { number } = {}
	local count = #source
	if count > 2 then
		count = 2
	end
	for index = 1, count do
		local id = source[index]
		if type(id) == "number" and id == id and id % 1 == 0 and id >= 0 and id <= U8 then
			table.insert(copy, id)
		end
	end
	return copy
end

-- Occupied slots in tank order, six decor ids, lifetime Shells, and the resolved coins/s.
-- `coinsPass` is the live 2× Coins entitlement. Callers already rate-limit the push.
function TankRate.tank(data: Profile, plot: number, coinsPass: boolean, eventMult: number?): TankView
	local slots: { TankCreature } = {}
	for _, uid in data.Aquarium.Placed do
		if uid <= 0 then
			continue
		end
		local rec = data.Creatures[tostring(uid)]
		if rec == nil or rec.id < 1 or rec.id > U16 or rec.id % 1 ~= 0 then
			continue
		end
		table.insert(slots, {
			creatureId = rec.id,
			muts = mutsOf(rec.m),
			shiny = rec.s == true,
			huge = rec.h == true,
		})
		if #slots >= 30 then
			break
		end
	end
	local decor: { number } = {}
	for spot = 1, 6 do
		local id = data.Aquarium.Decor[spot]
		if type(id) ~= "number" or id ~= id or id % 1 ~= 0 or id < 0 or id > U8 then
			id = 0
		end
		decor[spot] = id
	end
	local shells = data.Stats.ShellsReceived
	if type(shells) ~= "number" or shells ~= shells or shells < 0 or shells % 1 ~= 0 then
		shells = 0
	end
	if shells > U32 then
		shells = U32
	end
	return {
		plot = plot,
		slots = slots,
		decor = decor,
		shells = shells,
		incomePerSec = TankRate.perSec(data, coinsPass, eventMult),
	}
end

return TankRate
