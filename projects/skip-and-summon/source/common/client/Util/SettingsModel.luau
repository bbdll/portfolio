--!strict

-- Setting steps mirror server Settings.accept. Sliders move by 10. Choices wrap. Pass-gated values stay put.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local ClientStore = require(script.Parent.ClientStore)
local TextNum = require(script.Parent.TextNum)
local MenuRow = require(script.Parent.MenuRow)

type State = ClientStore.State
type Row = MenuRow.Row

local SLIDERS = { Music = true, SFX = true, UI = true, Shake = true }
local TOGGLES = {
	Flashes = true,
	Numbers = true,
	AutoPlace = true,
	ShowStones = true,
	Announcements = true,
	AutoSkip = true,
	Spooky = true,
}

local SettingsModel = {}

local function whole(value: number): number?
	if value ~= value or value % 1 ~= 0 or value < 0 or value > 100 then
		return nil
	end
	return value
end

function SettingsModel.accept(key: string, value: number, turbo: boolean, autoSkip: boolean): number?
	local n = whole(value)
	if n == nil then
		return nil
	end
	if SLIDERS[key] == true then
		return n
	end
	if TOGGLES[key] == true and key ~= "AutoSkip" then
		if n > 1 then
			return nil
		end
		return n
	end
	if key == "AutoSkip" then
		if n > 1 then
			return nil
		end
		if n == 1 and not autoSkip then
			return nil
		end
		return n
	end
	if key == "ClipCam" or key == "AutoSell" or key == "SkipSpeed" then
		if n > 2 then
			return nil
		end
		if key == "SkipSpeed" and n == 2 and not turbo then
			return nil
		end
		return n
	end
	return nil
end

local function current(state: State, key: string): number
	if key == "Music" then
		return state.music
	end
	if key == "SFX" then
		return state.sfx
	end
	if key == "UI" then
		return state.uiVolume
	end
	if key == "Shake" then
		return state.shake
	end
	if key == "Flashes" then
		return state.flashes
	end
	if key == "Numbers" then
		return state.numbers
	end
	if key == "ClipCam" then
		return state.clipCam
	end
	if key == "AutoPlace" then
		return state.autoPlace
	end
	if key == "SkipSpeed" then
		return state.skipSpeed
	end
	if key == "AutoSell" then
		return state.autoSell
	end
	if key == "AutoSkip" then
		return state.autoSkip
	end
	if key == "ShowStones" then
		return state.showStones
	end
	if key == "Announcements" then
		return state.announcements
	end
	if key == "Spooky" then
		return state.spooky
	end
	return 0
end

function SettingsModel.read(state: State, key: string): number
	return current(state, key)
end

function SettingsModel.step(state: State, key: string, direction: number): number?
	local now = current(state, key)
	local candidate = now
	local wrap = key == "ClipCam" or key == "AutoSell" or (key == "SkipSpeed" and state.turboPass)
	if SLIDERS[key] == true then
		local delta = if direction < 0 then -10 else 10
		candidate = math.clamp(now + delta, 0, 100)
	elseif wrap then
		local delta = if direction < 0 then -1 else 1
		candidate = (now + delta) % 3
	else
		candidate = if now == 0 then 1 else 0
	end
	return SettingsModel.accept(key, candidate, state.turboPass, state.autoSkipPass)
end

-- Slider values land on steps of 10.
function SettingsModel.snap(value: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	local stepped = math.floor(value / 10 + 0.5) * 10
	return math.clamp(stepped, 0, 100)
end

-- Drag delta across the track, then snap. `anchor` is the value at pointer-down.
function SettingsModel.fromTrack(anchor: number, deltaPx: number, trackPx: number): number
	if trackPx ~= trackPx or trackPx <= 0 or deltaPx ~= deltaPx then
		return SettingsModel.snap(anchor)
	end
	return SettingsModel.snap(anchor + (deltaPx / trackPx) * 100)
end

-- A failed save puts the slider back. A good save shows the check.
function SettingsModel.resolve(saved: number, proposed: number, ok: boolean): (number, boolean)
	if not ok then
		return saved, false
	end
	return proposed, true
end

local function onOff(value: number): string
	if value == 1 then
		return Strings.settings.on
	end
	return Strings.settings.off
end

function SettingsModel.label(key: string, value: number): string
	if key == "ClipCam" then
		if value == 2 then
			return Strings.settings.clipAlways
		end
		if value == 0 then
			return Strings.settings.clipOff
		end
		return Strings.settings.clipBig
	end
	if key == "SkipSpeed" then
		if value == 2 then
			return string.format(Strings.settings.speedTurbo, TextNum.mult(Pipeline.Skip.params.turboSpeed))
		end
		if value == 0 then
			return Strings.settings.speed1
		end
		return string.format(Strings.settings.speed15, TextNum.mult(Pipeline.Skip.params.freeSpeed))
	end
	if key == "AutoSell" then
		if value == 2 then
			return Strings.settings.sellUncommon
		end
		if value == 0 then
			return Strings.settings.sellOff
		end
		return Strings.settings.sellCommon
	end
	if key == "Spooky" then
		if value == 1 then
			return Strings.settings.spookyMild
		end
		return Strings.settings.spookyFull
	end
	if SLIDERS[key] == true then
		return tostring(value)
	end
	return onOff(value)
end

local GROUPS = {
	{
		id = "Sound",
		title = Strings.settings.sound,
		rows = {
			{ "Music", Strings.settings.music },
			{ "SFX", Strings.settings.sfx },
			{ "UI", Strings.settings.ui },
		},
	},
	{
		id = "Comfort",
		title = Strings.settings.comfort,
		rows = {
			{ "Shake", Strings.settings.shake },
			{ "Flashes", Strings.settings.flashes },
			{ "Numbers", Strings.settings.numbers },
			{ "ClipCam", Strings.settings.clip },
			{ "Spooky", Strings.settings.spooky },
		},
	},
	{
		id = "Play",
		title = Strings.settings.play,
		rows = {
			{ "SkipSpeed", Strings.settings.speed },
			{ "AutoPlace", Strings.settings.autoPlace },
			{ "AutoSell", Strings.settings.autoSell },
			{ "AutoSkip", Strings.settings.autoSkip },
		},
	},
	{
		id = "Other",
		title = Strings.settings.other,
		rows = {
			{ "ShowStones", Strings.settings.stones },
			{ "Announcements", Strings.settings.announcements },
		},
	},
}

function SettingsModel.rows(state: State): { Row }
	local rows: { Row } = {}
	for _, group in GROUPS do
		table.insert(rows, MenuRow.make(`group:{group.id}`, group.title, "", false, false, ""))
		rows[#rows].kind = "header"
		for _, pair in group.rows do
			local key = pair[1]
			local title = pair[2]
			if key == "AutoSkip" and not state.autoSkipPass then
				local locked = MenuRow.make(`setting:{key}:up`, title, Strings.settings.passOnly, false, false, "")
				locked.kind = "choice"
				table.insert(rows, locked)
				continue
			end
			local value = current(state, key)
			local row = MenuRow.make(`setting:{key}:up`, title, SettingsModel.label(key, value), true, false, "")
			if SLIDERS[key] == true then
				row.kind = "slider"
				row.value = value
			else
				row.kind = "choice"
			end
			table.insert(rows, row)
			if key == "Spooky" then
				local note = MenuRow.make("note:Spooky", Strings.settings.spookyNote, "", false, false, "")
				note.kind = "header"
				table.insert(rows, note)
			end
		end
	end
	return rows
end

return SettingsModel
