--!strict

-- HUD strings: coins, income, next-goal pill, chips, and boost timers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Boosts = require(ReplicatedStorage.Shared.Config.Boosts)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local TextNum = require(script.Parent.TextNum)
local ClientStore = require(script.Parent.ClientStore)

type State = ClientStore.State

export type Goal = {
	text: string,
	progress: number,
}

local HudModel = {}

function HudModel.weatherLine(weather: string, night: string): string
	if night == "" then
		return weather
	end
	return if weather == "" then night else weather .. " · " .. night
end

local function contains(list: { number }, id: number): boolean
	for _, owned in list do
		if owned == id then
			return true
		end
	end
	return false
end

local function lakeOpen(state: State, gate: number?): boolean
	if gate == nil or gate == 0 then
		return true
	end
	return state.unlocked[gate] == true
end

local function caughtIn(state: State, lakeId: number): number
	local total = 0
	for _, def in Creatures.list do
		if def.lake == lakeId and (state.index[def.id] or 0) > 0 then
			total += 1
		end
	end
	return total
end

local function countLake(lakeId: number): number
	local total = 0
	for _, def in Creatures.list do
		if def.lake == lakeId then
			total += 1
		end
	end
	return total
end

function HudModel.coins(amount: number, ready: boolean): string
	if not ready then
		return ""
	end
	return string.format(Strings.hud.coins, Format.short(amount))
end

function HudModel.income(perSec: number, ready: boolean): string
	if not ready then
		return ""
	end
	return string.format(Strings.hud.income, Format.short(perSec))
end

function HudModel.goal(state: State): Goal
	if not state.ready then
		return { text = "", progress = 0 }
	end
	local bestCost = math.huge
	local bestText = ""
	local bestProgress = 0
	for _, def in Stones.list do
		if not contains(state.ownedStones, def.id) then
			if lakeOpen(state, def.gateLakeId) then
				bestCost = def.cost
				bestText = string.format(Strings.hud.goalGear, def.name, Format.short(def.cost))
				bestProgress = if def.cost <= 0 then 1 else math.clamp(state.coins / def.cost, 0, 1)
			end
			break
		end
	end
	for _, def in Launchers.list do
		if not contains(state.ownedLaunchers, def.id) then
			if lakeOpen(state, def.gateLakeId) and def.cost < bestCost then
				bestCost = def.cost
				bestText = string.format(Strings.hud.goalGear, def.name, Format.short(def.cost))
				bestProgress = if def.cost <= 0 then 1 else math.clamp(state.coins / def.cost, 0, 1)
			end
			break
		end
	end
	for _, def in Lakes.list do
		if state.unlocked[def.id] ~= true and def.unlockCost ~= nil and def.unlockCost < bestCost then
			local gateLake = def.gateLakeId or 0
			local need = def.indexGate
			local have = caughtIn(state, gateLake)
			local origin = Lakes.byId[gateLake]
			local originName = if origin ~= nil then origin.name else ""
			bestCost = def.unlockCost
			bestText = string.format(Strings.hud.goalLake, def.name, Format.short(def.unlockCost), need, originName)
			local coinRatio = if def.unlockCost <= 0 then 1 else math.clamp(state.coins / def.unlockCost, 0, 1)
			local creatureRatio = if need <= 0 then 1 else math.clamp(have / need, 0, 1)
			bestProgress = math.min(coinRatio, creatureRatio)
			break
		end
	end
	if bestText == "" then
		return { text = "", progress = 1 }
	end
	return { text = bestText, progress = bestProgress }
end

function HudModel.tide(state: State, now: number): string
	if not state.ready then
		return ""
	end
	local meterOn = state.tideEndsAt > now
	local admin = Events.byId[2]
	local adminOn = state.event == admin.id and state.eventEndsAt > now
	if not meterOn and not adminOn then
		return string.format(Strings.hud.tide, state.tide, Boosts.goldenTide.points)
	end
	local mult: number
	local endsAt: number
	if meterOn and adminOn then
		mult = state.resolvedTideMult
		if mult ~= mult or mult < 1 or mult == math.huge then
			mult = math.max(Boosts.goldenTide.mult, admin.luckMult)
		end
		endsAt = if mult + 1e-6 >= admin.luckMult then state.eventEndsAt else state.tideEndsAt
	elseif adminOn then
		mult = admin.luckMult
		endsAt = state.eventEndsAt
	else
		mult = Boosts.goldenTide.mult
		endsAt = state.tideEndsAt
	end
	return string.format(Strings.hud.tideLive, TextNum.mult(mult), Format.clock(math.max(0, endsAt - now)))
end

function HudModel.weather(state: State, now: number): string
	if not state.ready or state.weather == 0 then
		return ""
	end
	if state.weather == 1 then
		return string.format(Strings.hud.rain, Format.clock(math.max(0, state.weatherEndsAt - now)))
	end
	if state.weather == 2 then
		return Strings.hud.tailwind
	end
	if state.weather == 3 then
		return Strings.hud.fog
	end
	if state.weather == 4 then
		return Strings.hud.sunshower
	end
	return ""
end

function HudModel.surging(state: State, now: number): string
	if not state.ready then
		return ""
	end
	local id = state.surging[state.lake]
	if id == nil or id == 0 then
		return ""
	end
	local def = Creatures.byId[id]
	if def == nil then
		return ""
	end
	return string.format(Strings.hud.surging, def.name, Format.clock(math.max(0, state.surgingEndsAt - now)))
end

function HudModel.night(state: State, now: number): string
	if not state.ready then
		return ""
	end
	local phase = NightSchedule.phase(now)
	if phase.night then
		return string.format(Strings.hud.nightLeft, Format.clock(math.max(0, phase.nightEnd - now)))
	end
	return string.format(Strings.hud.nightIn, Format.clock(math.max(0, phase.nightStart - now)))
end

local function eligible(restricted: boolean, earned: number, paid: number): number
	if earned > 0 or paid > 0 then
		if restricted then
			return earned
		end
		return math.max(earned, paid)
	end
	return 0
end

function HudModel.boosts(state: State, now: number?): string
	if not state.ready then
		return ""
	end
	local at = if now == nil then 0 else now
	local parts: { string } = {}
	local hasSplit = state.earnedSuperSec > 0
		or state.paidSuperSec > 0
		or state.earnedPotionSec > 0
		or state.paidPotionSec > 0
	local superLeft = if hasSplit
		then eligible(state.restricted, state.earnedSuperSec, state.paidSuperSec)
		else state.superSec
	local potionLeft = if hasSplit
		then eligible(state.restricted, state.earnedPotionSec, state.paidPotionSec)
		else state.potionSec
	if superLeft > 0 then
		table.insert(
			parts,
			string.format(Strings.hud.luck, TextNum.mult(Boosts.superLuck.mult), Format.clock(superLeft))
		)
	elseif potionLeft > 0 then
		table.insert(
			parts,
			string.format(Strings.hud.luck, TextNum.mult(Boosts.luckPotion.mult), Format.clock(potionLeft))
		)
	end
	if state.baitSec > 0 then
		table.insert(
			parts,
			string.format(Strings.hud.bait, TextNum.mult(Boosts.luckyBait.mult), Format.clock(state.baitSec))
		)
	end
	if not state.restricted and state.serverLuckEndsAt > at then
		local left = state.serverLuckEndsAt - at
		table.insert(parts, string.format(Strings.hud.server, TextNum.mult(Boosts.serverLuck.mult), Format.clock(left)))
	elseif not state.restricted and state.serverMult > 1 and state.serverLuckEndsAt == 0 then
		table.insert(parts, string.format(Strings.hud.serverOn, TextNum.mult(state.serverMult)))
	end
	if state.friendMult > 1 then
		table.insert(parts, string.format(Strings.hud.friends, TextNum.mult(state.friendMult)))
	end
	return table.concat(parts, if #parts == 2 then "\n" else " · ")
end

function HudModel.autoVisible(state: State): boolean
	return state.autoSkipPass == true
end

function HudModel.autoOn(state: State): boolean
	return state.autoSkip == 1
end

function HudModel.indexTotal(lakeId: number): number
	return countLake(lakeId)
end

return HudModel
