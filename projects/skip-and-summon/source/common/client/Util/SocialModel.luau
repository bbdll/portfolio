--!strict

-- Visits, gifts, and the welcome-back card. One join popup at most, and never before the first throw.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Social = require(ReplicatedStorage.Shared.Config.Social)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)
local QuestModel = require(script.Parent.QuestModel)

type State = ClientStore.State
type Row = MenuRow.Row

local SocialModel = {}

local function styleOf(plot: ClientStore.TankRow): number
	local style = 0
	for _, decorId in plot.decor do
		for _, def in Aquarium.decor do
			if def.id == decorId then
				style += def.style
			end
		end
	end
	return style
end

function SocialModel.visitRows(state: State, names: { [number]: string }, rates: { [number]: number }): { Row }
	local rows: { Row } = {}
	for _, plot in state.plots do
		if plot.plot ~= state.plotId then
			local name = names[plot.plot]
			if name == nil or name == "" then
				name = tostring(plot.plot)
			end
			local style = styleOf(plot)
			local shells = Format.short(plot.shells)
			local rate = rates[plot.plot]
			local text = if rate ~= nil
				then string.format(Strings.visit.row, name, Format.short(rate), style, shells)
				else string.format(Strings.visit.rowNoRate, name, style, shells)
			local detail = Strings.visit.go
			if state.shellsGiven[plot.plot] == true then
				detail = string.format(Strings.visit.already, name)
			elseif state.shellsToday >= Social.shellsGivenPerDay then
				detail = string.format(Strings.visit.daily, Social.shellsGivenPerDay, Social.shellsGivenPerDay)
			end
			table.insert(rows, MenuRow.make(`visit:{plot.plot}`, text, detail, true, false, ""))
		end
	end
	if #rows == 0 then
		table.insert(rows, MenuRow.make("visit:empty", Strings.visit.empty, "", false, false, ""))
	end
	return rows
end

function SocialModel.shellLine(name: string, givenToday: number): string
	return string.format(Strings.visit.given, givenToday, Social.shellsGivenPerDay) .. " · " .. name
end

function SocialModel.giftHold(creatureName: string, friendName: string): string
	return string.format(Strings.gift.hold, creatureName, friendName)
end

function SocialModel.holdReady(elapsed: number): boolean
	return elapsed >= Social.gift.holdSec
end

function SocialModel.incoming(fromName: string, creatureName: string): string
	return string.format(Strings.gift.incoming, fromName, creatureName)
end

function SocialModel.blocked(reason: string, name: string): string
	if reason == "time" then
		return Strings.gift.locked
	end
	return string.format(Strings.gift.full, name)
end

-- Offline coins, or a login row after the first throw. A fresh account with no throw stays clear.
function SocialModel.showWelcome(state: State, shown: boolean): boolean
	if shown or not state.ready then
		return false
	end
	if state.welcomeOffline > 0 or state.pendingOffline > 0 then
		return true
	end
	return state.throwsDone >= 1 and state.streak >= 1
end

function SocialModel.welcomeRows(state: State): { Row }
	local rows: { Row } = {}
	if state.welcomeOffline > 0 then
		table.insert(
			rows,
			MenuRow.make(
				"offline:claim",
				string.format(Strings.welcome.offline, Format.short(state.welcomeOffline)),
				Strings.welcome.claim,
				true,
				false,
				""
			)
		)
	end
	if state.streak >= 1 then
		local reward = QuestModel.dayReward(state.streak)
		table.insert(
			rows,
			MenuRow.make(
				"login:claim",
				string.format(Strings.welcome.login, state.streak, reward),
				Strings.welcome.claim,
				true,
				false,
				""
			)
		)
	end
	table.insert(rows, MenuRow.make("welcome:upsell", Strings.welcome.upsell, "", false, false, ""))
	return rows
end

return SocialModel
