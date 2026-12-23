--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Login = require(ReplicatedStorage.Shared.Config.Login)
local Quests = require(ReplicatedStorage.Shared.Config.Quests)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local MenuRow = require(script.Parent.MenuRow)

type State = ClientStore.State
type Row = MenuRow.Row

local QuestModel = {}

local function rewardText(day: Login.LoginReward): string
	if day.minutes and day.superLuck and day.cosmetic then
		return string.format(Strings.quests.minutes, day.minutes)
			.. " · "
			.. string.format(Strings.quests.super, day.superLuck)
			.. " · "
			.. day.cosmetic
			.. " / "
			.. (day.cosmeticRepeat or "")
	end
	if day.minutes ~= nil then
		return string.format(Strings.quests.minutes, day.minutes)
	end
	if day.luckyBait ~= nil then
		return string.format(Strings.quests.bait, day.luckyBait)
	end
	if day.luckPotion ~= nil then
		return string.format(Strings.quests.potion, day.luckPotion)
	end
	if day.superLuck ~= nil then
		return string.format(Strings.quests.super, day.superLuck)
	end
	if day.cosmetic ~= nil then
		return day.cosmetic
	end
	return ""
end

local function targetOf(id: string, weekly: boolean, lake: number): number
	local pool = if weekly then Quests.weekly else Quests.daily
	for _, def in pool do
		if def.id == id then
			if def.chainTargets ~= nil then
				local picked = def.chainTargets[lake]
				if picked ~= nil then
					return picked
				end
			end
			return def.target
		end
	end
	return 1
end

local function questRows(rows: { ClientStore.QuestRow }, weekly: boolean, lake: number): { Row }
	local built: { Row } = {}
	for index, row in rows do
		local target = row.goal or targetOf(row.id, weekly, lake)
		local done = row.progress >= target and not row.claimed
		local detail = if row.claimed then Strings.quests.claimed elseif done then Strings.quests.claim else ""
		table.insert(
			built,
			MenuRow.make(
				if weekly then `quest:{index}:weekly` else `quest:{index}:daily`,
				string.format(
					Strings.quests.row,
					(if weekly then Strings.quests.weekly else Strings.quests.daily)
						.. " · "
						.. (Strings.quests.names[row.id] or row.id),
					row.progress,
					target
				),
				detail,
				done,
				false,
				""
			)
		)
	end
	return built
end

function QuestModel.rows(state: State, tab: string): { Row }
	if tab == "Story" then
		local rows = {}
		local caught = 0
		for _, def in Creatures.list do
			if (state.index[def.id] or 0) > 0 then
				caught += 1
			end
		end
		for i, page in Strings.quests.chapters do
			local open = if i == 1
				then state.throwsDone > 0
				elseif i == 4 then caught == #Creatures.list
				else state.unlocked[i] == true
			table.insert(
				rows,
				MenuRow.make(`story:{i}`, page.title, if open then page.line else page.hint, false, false, "")
			)
		end
		return rows
	end
	if tab == "Codes" then
		return {
			MenuRow.make("code:input", Strings.quests.codeHint, "", false, false, ""),
			MenuRow.make("code:submit", Strings.quests.redeem, "", true, false, ""),
		}
	end
	if tab == "Login" then
		local rows: { Row } = {}
		for _, day in Login.days do
			local reward = rewardText(day)
			local current = day.day == state.streak
			table.insert(
				rows,
				MenuRow.make(
					if current then "login:claim" else `login:{day.day}`,
					string.format(Strings.quests.day, day.day, reward),
					if current then Strings.quests.claim else "",
					current,
					false,
					""
				)
			)
		end
		table.insert(rows, MenuRow.make("nav:Settings", Strings.quests.settings, "", true, false, ""))
		return rows
	end
	local rows = questRows(state.daily, false, state.lake)
	for _, row in questRows(state.weekly, true, state.lake) do
		table.insert(rows, row)
	end
	table.insert(rows, MenuRow.make("nav:Settings", Strings.quests.settings, "", true, false, ""))
	return rows
end

function QuestModel.dayReward(dayIndex: number): string
	for _, day in Login.days do
		if day.day == dayIndex then
			return rewardText(day)
		end
	end
	return ""
end

return QuestModel
