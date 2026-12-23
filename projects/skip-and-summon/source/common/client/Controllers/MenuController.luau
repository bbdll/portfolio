--!strict

-- Shop, lakes, quests, login, index, settings, aquarium, visits, gifts, welcome, and the free odds panel.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Events = require(ReplicatedStorage.Shared.Config.Events)
local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Night = require(ReplicatedStorage.Shared.Config.Night)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local Roll = require(ReplicatedStorage.Shared.Util.Roll)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Variants = require(ReplicatedStorage.Shared.Config.Variants)
local QuoteController = require(script.Parent.QuoteController)
local RevealController = require(script.Parent.RevealController)
local SoundController = require(script.Parent.SoundController)
local AquariumController = require(script.Parent.AquariumController)
local AquariumModel = require(script.Parent.Parent.Util.AquariumModel)
local BoardSchedule = require(script.Parent.Parent.Util.BoardSchedule)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local IndexModel = require(script.Parent.Parent.Util.IndexModel)
local InspectModel = require(script.Parent.Parent.Util.InspectModel)
local LakeModel = require(script.Parent.Parent.Util.LakeModel)
local LayoutPlan = require(script.Parent.Parent.Util.LayoutPlan)
local LeaderboardModel = require(script.Parent.Parent.Util.LeaderboardModel)
local MenuRow = require(script.Parent.Parent.Util.MenuRow)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local NoticeMap = require(script.Parent.Parent.Util.NoticeMap)
local OddsModel = require(script.Parent.Parent.Util.OddsModel)
local QuestModel = require(script.Parent.Parent.Util.QuestModel)
local SettingsModel = require(script.Parent.Parent.Util.SettingsModel)
local ShopFlow = require(script.Parent.Parent.Util.ShopFlow)
local ShopModel = require(script.Parent.Parent.Util.ShopModel)
local SocialModel = require(script.Parent.Parent.Util.SocialModel)
local Sheet = require(script.Parent.Parent.UI.Sheet)

type SettingKey =
	"Shake"
	| "Music"
	| "SFX"
	| "UI"
	| "ClipCam"
	| "AutoPlace"
	| "Numbers"
	| "Flashes"
	| "AutoSkip"
	| "SkipSpeed"
	| "AutoSell"
	| "ShowStones"
	| "Announcements"
	| "Spooky"

type UpgradeKind = "Slot" | "Filter" | "NightLight"
type GearKind = "Stone" | "Launcher"
type Row = MenuRow.Row
type Offer = {
	transferId: string,
	fromName: string,
	creatureId: number,
}

local MenuController = {}

local sheet: Sheet.Handle? = nil
local shown = false
local screen = ""
local tab = ""
local selected = 0
local confirmSell = false
local includeMythic = false
local review: AquariumModel.Batch? = nil
local preview: AquariumModel.Batch? = nil
local giftUid = 0
local giftPlot = 0
local visiting = 0
local offer: Offer? = nil
local holdStart = 0
local oddsKey = ""
local codeNotice = ""
local welcomed = false
local shopFunnel = false
local welcomeFunnel = false
local dirty = false
local nextPaint = 0
local cacheKey = ""
local cacheRows: { Row } = {}
local cacheFooter = ""
local shopPick = ""
local shopPending = ""
local shopPendingAt = 0
local shopWait = ""
local shopThanks = ""
local shopThanksAt = 0
local shopNotice = ""
local shopNoticeAt = 0
local keepSelect = false
local inspectPlot = 0
local inspectSlot = 0
local inspectCreature = 0
local inspectAccent = ""
local paint: (boolean) -> ()
local indexOpen = ""
local highlightCatch = 0
local seenIndex = false
local previousIndex: { [number]: number } = {}
local refocusNext = false
local savedKey = ""
local boardId = 1
local boardScope = 0
local boardRows: { LeaderboardModel.PageRow } = {}
local boardArrived = false
local boardFailed = false
local boardAt = 0
local settingFlight: { key: string, previous: number, at: number }? = nil

local function reduced(): boolean
	local state = ClientStore.get()
	return MotionPlan.reduced(state.flashes, state.shake)
end

local function integer(text: string?): number?
	if text == nil then
		return nil
	end
	local value = tonumber(text)
	if value == nil or value ~= value or value ~= math.floor(value) then
		return nil
	end
	return value
end

local function split(id: string): { string }
	local out: { string } = {}
	local startAt = 1
	while startAt <= #id do
		local found = string.find(id, ":", startAt, true)
		if found == nil then
			table.insert(out, string.sub(id, startAt))
			break
		end
		table.insert(out, string.sub(id, startAt, found - 1))
		startAt = found + 1
	end
	return out
end

local function asSetting(key: string): SettingKey?
	if
		key == "Shake"
		or key == "Music"
		or key == "SFX"
		or key == "UI"
		or key == "ClipCam"
		or key == "AutoPlace"
		or key == "Numbers"
		or key == "Flashes"
		or key == "AutoSkip"
		or key == "SkipSpeed"
		or key == "AutoSell"
		or key == "ShowStones"
		or key == "Announcements"
		or key == "Spooky"
	then
		return key
	end
	return nil
end

local function asUpgrade(key: string): UpgradeKind?
	if key == "Slot" or key == "Filter" or key == "NightLight" then
		return key
	end
	return nil
end

local function asGear(key: string): GearKind?
	if key == "stone" then
		return "Stone"
	end
	if key == "launcher" then
		return "Launcher"
	end
	return nil
end

local function creatureName(id: number): string
	local def = Creatures.byId[id]
	if def == nil then
		return ""
	end
	return def.name
end

-- Placed-Huge cards on the own aquarium sheet. Hidden until two or more are placed.
local function appendHugeCards(rows: { Row }, state: ClientStore.State)
	local cards = AquariumController.hugeCards(state.inventory, AquariumController.getHugeSlot(), creatureName)
	if #cards < 1 then
		return
	end
	local at = 1
	for index, row in rows do
		if string.sub(row.id, 1, 4) == "nav:" then
			at = index + 1
		end
	end
	for offset, card in cards do
		local row = MenuRow.make(card.id, card.text, card.detail, true, false, "")
		row.highlight = card.selected
		table.insert(rows, at + offset - 1, row)
	end
end

local function findUid(state: ClientStore.State, uid: number): ClientStore.CreatureRow?
	for _, row in state.inventory do
		if row.uid == uid then
			return row
		end
	end
	return nil
end

local function emptySlot(state: ClientStore.State): number?
	local used: { [number]: boolean } = {}
	for _, row in state.inventory do
		if row.slot > 0 then
			used[row.slot] = true
		end
	end
	for slot = 1, state.slots do
		if used[slot] ~= true then
			return slot
		end
	end
	return nil
end

local function buzz()
	SoundController.play("buzz")
end

local function click()
	SoundController.play("click")
end

local function defaultTab(name: string, state: ClientStore.State): string
	if name == "Shop" then
		return "Stones"
	end
	if name == "Quests" then
		return "Quests"
	end
	if name == "Index" then
		return tostring(state.lake)
	end
	if name == "Leaderboards" then
		return "1"
	end
	return ""
end

local function oddsRows(state: ClientStore.State): ({ Row }, string)
	local throw = state.throw
	if throw == nil then
		return { MenuRow.make("odds:empty", Strings.odds.heading, "", false, false, "") }, ""
	end
	local surging = state.surging[state.lake] or 0
	-- Rebuild on phase, happening and pity changes, even when luck stays capped.
	local now = Workspace:GetServerTimeNow()
	local mods = NightSchedule.mods(now)
	local pity = mods.night and Players.LocalPlayer:GetAttribute(Night.pityAttribute) == true
	local key =
		`{state.lake}:{surging}:{state.weather}:{throw.luck}:{throw.zone}:{throw.skips}:{throw.chain}:{state.event}:{NightSchedule.signature(
			now
		)}:{pity}`
	if key == cacheKey then
		return cacheRows, cacheFooter
	end
	local shinyMult = 1
	local hugeMult = 1
	if state.weather == 4 then
		shinyMult = Variants.shiny.sunshowerMult
	end
	if state.weather == 3 then
		hugeMult *= Variants.huge.fogMult
	end
	if throw.zone == "Shore" then
		hugeMult *= Variants.huge.shoreMult
	end
	local rowsOut: { Row } = {}
	local ok, outcomes = pcall(function()
		return Roll.outcomeOdds({
			luck = throw.luck,
			lakeId = state.lake,
			chain = throw.chain,
			rain = state.weather == 1,
			surgingId = if surging > 0 then surging else nil,
			eventId = if state.event > 0 then state.event else nil,
			shinyMult = shinyMult * mods.shinyMult,
			hugeMult = hugeMult * mods.hugeMult,
			mutationMult = mods.mutationMult,
			nightMutationChance = mods.nightMutationChance,
			night = mods.night,
			secretPity = pity,
		})
	end)
	if ok then
		local sections = OddsModel.sections(outcomes, surging)
		local index = 0
		for _, section in sections do
			index += 1
			table.insert(rowsOut, MenuRow.make(`odds:title:{index}`, section.title, "", false, false, ""))
			for _, line in section.lines do
				index += 1
				table.insert(rowsOut, MenuRow.make(`odds:line:{index}`, line.text, "", false, false, ""))
			end
		end
	else
		table.insert(rowsOut, MenuRow.make("odds:empty", Strings.odds.heading, "", false, false, ""))
	end
	local stone = Stones.byId[state.stone]
	local launcher = Launchers.byId[state.launcher]
	local footer = OddsModel.footer({
		luck = throw.luck,
		stone = if stone ~= nil then stone.luck else 1,
		launcherName = if launcher ~= nil then launcher.name else "",
		launcher = if launcher ~= nil then launcher.luck else 1,
		zone = throw.zone,
		skips = throw.skips,
		perfects = throw.perfects,
		chain = throw.chain,
	})
	cacheKey = key
	cacheRows = rowsOut
	cacheFooter = footer
	return rowsOut, footer
end

local function decorRows(state: ClientStore.State): { Row }
	local count, style, spot = AquariumModel.decorStatus(state)
	local rows: { Row } = {}
	for _, def in Aquarium.decor do
		local poor = state.coins < def.cost
		local full = spot > Aquarium.decorSpots
		local detail = Strings.shop.buy
		if full then
			detail = string.format(Strings.aquarium.decor, count, Aquarium.decorSpots, style)
		elseif poor then
			detail = string.format(Strings.shop.need, Format.short(def.cost - state.coins))
		end
		table.insert(
			rows,
			MenuRow.make(
				`decor:{def.id}:{math.clamp(spot, 1, Aquarium.decorSpots)}`,
				def.name,
				`{Format.short(def.cost)} · {detail}`,
				not poor and not full,
				false,
				""
			)
		)
	end
	return rows
end

local function plotNames(): { [number]: string }
	local names: { [number]: string } = {}
	local plots = Workspace:FindFirstChild("Plots")
	if plots == nil then
		return names
	end
	for _, child in plots:GetChildren() do
		local digits = string.match(child.Name, "^Plot(%d+)$")
		local plot = if digits ~= nil then tonumber(digits) else nil
		if plot ~= nil then
			local name = child:GetAttribute("OwnerName")
			if type(name) == "string" and name ~= "" then
				names[plot] = name
			end
		end
	end
	return names
end

local function giftRows(state: ClientStore.State): { Row }
	local rows: { Row } = {}
	local incoming = offer
	if incoming ~= nil then
		table.insert(
			rows,
			MenuRow.make(
				"gift:info",
				SocialModel.incoming(incoming.fromName, creatureName(incoming.creatureId)),
				"",
				false,
				false,
				""
			)
		)
		table.insert(rows, MenuRow.make("gift:accept", Strings.gift.accept, "", true, false, ""))
		table.insert(rows, MenuRow.make("gift:decline", Strings.gift.decline, "", true, false, ""))
		return rows
	end
	local names = plotNames()
	for _, plot in state.plots do
		if plot.plot ~= state.plotId then
			table.insert(
				rows,
				MenuRow.make(
					`giftto:{plot.plot}`,
					names[plot.plot] or tostring(plot.plot),
					Strings.gift.header,
					true,
					false,
					""
				)
			)
		end
	end
	if #rows == 0 then
		table.insert(rows, MenuRow.make("gift:info", Strings.visit.empty, "", false, false, ""))
	end
	if giftUid > 0 and giftPlot > 0 then
		local held = findUid(state, giftUid)
		local creatureId = if held ~= nil then held.creatureId else 0
		table.insert(
			rows,
			MenuRow.make(
				"gift:hold",
				SocialModel.giftHold(creatureName(creatureId), names[giftPlot] or tostring(giftPlot)),
				"",
				true,
				false,
				""
			)
		)
	end
	return rows
end

local function spec(): Sheet.Spec
	local state = ClientStore.get()
	local rows: { Row } = {}
	local tabs: { Sheet.Tab } = {}
	local title = ""
	local footer = ""
	local current = tab
	if screen == "Aquarium" then
		title = AquariumModel.header(state)
		rows, preview = AquariumModel.rows(state, selected, confirmSell, includeMythic, review)
		appendHugeCards(rows, state)
	elseif screen == "Shop" then
		title = Strings.shop.open
		current = if current == "" then "Stones" else current
		for _, name in ShopModel.tabs() do
			table.insert(tabs, { id = name, text = ShopModel.tabLabel(name) })
		end
		local moon = Events.byId[1]
		local elapsed = Workspace:GetServerTimeNow() - moon.startsAt
		if elapsed >= 0 and elapsed % moon.periodSec < moon.windowSec then
			table.insert(tabs, { id = "Moon", text = Strings.shop.event })
			if current == "Moon" then
				title = string.format(Strings.shop.shards, state.moon.shards)
			end
		elseif current == "Moon" then
			current = "Stones"
			tab = current
			shopPick = ""
		end
		rows = ShopModel.rows(state, current, { pending = shopPending, thanks = shopThanks })
		table.insert(rows, MenuRow.make("nav:Odds", Strings.odds.header, "", true, false, ""))
		footer = if current == "Moon"
			then string.format(Strings.shop.moonTrack, state.moon.earned)
			else ShopModel.footer(state, current)
		if shopNotice ~= "" then
			footer = shopNotice
		end
	elseif screen == "Lakes" then
		title = Strings.lakes.header
		rows = LakeModel.rows(state)
	elseif screen == "Quests" then
		title = Strings.quests.header
		current = if current == "" then "Quests" else current
		tabs = {
			{ id = "Quests", text = Strings.quests.header },
			{ id = "Login", text = Strings.quests.login },
			{ id = "Story", text = Strings.quests.story },
			{ id = "Codes", text = Strings.quests.codes },
		}
		rows = QuestModel.rows(state, current)
		if current == "Codes" then
			footer = codeNotice
		elseif current == "Login" and state.streak == 0 then
			footer = Strings.quests.tomorrow
		end
	elseif screen == "Index" then
		title = Strings.index.header
		for _, def in Lakes.list do
			if def.id <= 3 then
				table.insert(tabs, { id = tostring(def.id), text = def.name })
			end
		end
		local lakeId = integer(current) or state.lake
		rows = IndexModel.rows(state, lakeId, highlightCatch, indexOpen)
	elseif screen == "Settings" then
		title = Strings.settings.header
		rows = SettingsModel.rows(state)
		for _, row in rows do
			if savedKey ~= "" and row.id == `setting:{savedKey}:up` then
				row.saved = true
			end
		end
	elseif screen == "Leaderboards" then
		title = Strings.leaderboards.header
		current = if current == "" then tostring(boardId) else current
		local picked = integer(current)
		if picked ~= nil then
			boardId = picked
		end
		for _, board in LeaderboardModel.boards() do
			table.insert(tabs, { id = tostring(board.id), text = board.name })
		end
		local status = LeaderboardModel.status(boardAt, os.clock(), boardArrived, #boardRows, boardFailed)
		rows = LeaderboardModel.rows(boardId, boardScope, status, boardRows)
	elseif screen == "Visit" then
		title = Strings.visit.header
		rows = SocialModel.visitRows(state, plotNames(), {})
		if visiting >= 1 and visiting <= 8 and not state.shellsGiven[visiting] then
			table.insert(rows, MenuRow.make(`shell:{visiting}`, Strings.visit.shell, "", true, false, ""))
		end
	elseif screen == "Gift" then
		title = Strings.gift.header
		rows = giftRows(state)
	elseif screen == "Welcome" then
		title = Strings.welcome.title
		rows = SocialModel.welcomeRows(state)
		if state.welcomeOffline <= 0 and state.pendingOffline > 0 then
			table.insert(
				rows,
				1,
				MenuRow.make(
					"offline:claim",
					string.format(Strings.welcome.offline, Format.short(state.pendingOffline)),
					Strings.welcome.claim,
					true,
					false,
					""
				)
			)
		end
	elseif screen == "Odds" then
		title = Strings.odds.header
		rows, footer = oddsRows(state)
	elseif screen == "Decor" then
		title = Strings.aquarium.placeDecor
		rows = decorRows(state)
	elseif screen == "Inspect" then
		local card = InspectModel.card(state, inspectPlot, inspectSlot, inspectCreature)
		title = card.title
		footer = card.body
		rows = card.rows
		inspectAccent = card.accent
	end
	local camera = Workspace.CurrentCamera
	local width = if camera ~= nil then camera.ViewportSize.X else 844
	local height = if camera ~= nil then camera.ViewportSize.Y else 390
	local scaleX, offsetX, scaleY, offsetY, rowMin = LayoutPlan.menu(screen, width, height)
	local columns, cardH, artPx = LayoutPlan.indexGrid(width, height)
	if screen == "Shop" then
		columns = LayoutPlan.shopColumns(width, height)
		cardH = if LayoutPlan.stacked(width, height)
			then 136
			else if LayoutPlan.kind(width, height) == "desktop" then 144 else 120
		artPx = if LayoutPlan.kind(width, height) == "desktop" then 48 else 32
	end
	local layout = "list"
	if screen == "Index" then
		layout = if indexOpen ~= "" then "split" else "grid"
		if layout == "split" and LayoutPlan.detailSide(width, height) then
			columns = 3
		end
	elseif screen == "Shop" then
		layout = "split"
	elseif screen == "Inspect" then
		layout = "inspect"
	end
	local frameSX, frameOX, frameSY, frameOY = scaleX, offsetX, scaleY, offsetY
	local anchorX: number? = nil
	local anchorY: number? = nil
	local posX: number? = nil
	local posOX = 0
	local posY: number? = nil
	local posOY = 0
	if screen == "Inspect" then
		local frame = LayoutPlan.inspect(width, height)
		frameSX, frameOX, frameSY, frameOY = frame.sx, frame.ox, frame.sy, frame.oy
		anchorX, anchorY = frame.ax, frame.ay
		posX, posOX, posY, posOY = frame.px, frame.pox, frame.py, frame.poy
	end
	local focus = "default"
	if screen == "Settings" then
		focus = "settings"
	elseif screen == "Shop" and shopPick ~= "" then
		local buy = string.find(shopPick, ":buy", 1, true) ~= nil
			or string.find(shopPick, ":equip", 1, true) ~= nil
			or string.find(shopPick, "upgrade:", 1, true) ~= nil
		local details = string.find(shopPick, "product:", 1, true) ~= nil
		focus = if details then "shopDetail" elseif buy then "shopBuy" else "shopBuy"
	end
	local detailTitle = ""
	local detailBody = ""
	local detailId = ""
	local detailLabel = ""
	local detailOn = false
	local pickedRow: Row? = nil
	local pickId = if screen == "Shop" then shopPick elseif screen == "Index" then indexOpen else ""
	if pickId ~= "" then
		for _, row in rows do
			if row.id == pickId then
				pickedRow = row
				break
			end
		end
	end
	if pickId ~= "" then
		for _, row in rows do
			if row.id == pickId and MenuRow.selectionRing(row.id, true) ~= nil then
				row.focus = true
			end
		end
	end
	local picked = pickedRow
	if picked ~= nil then
		detailTitle = picked.text
		detailBody = picked.detail
		if screen == "Shop" and picked.enabled then
			detailId, detailLabel, detailOn = ShopFlow.detail(picked.id, true, picked.detail)
		elseif screen == "Shop" then
			detailLabel = picked.detail
			detailOn = false
			detailId = ""
		end
	end
	local shouldRefocus = refocusNext
	refocusNext = false
	return {
		title = title,
		tabs = tabs,
		tab = current,
		rows = rows,
		footer = footer,
		panelSX = frameSX,
		panelOX = frameOX,
		panelSY = frameSY,
		panelOY = frameOY,
		anchorX = anchorX,
		anchorY = anchorY,
		posX = posX,
		posOX = posOX,
		posY = posY,
		posOY = posOY,
		accent = if screen == "Inspect" then inspectAccent else nil,
		rowMin = rowMin,
		layout = layout,
		columns = columns,
		cardH = cardH,
		artPx = artPx,
		stacked = LayoutPlan.stacked(width, height),
		uiScale = LayoutPlan.uiScale(width, height),
		touch = LayoutPlan.touchPx(LayoutPlan.uiScale(width, height)),
		detailSide = LayoutPlan.detailSide(width, height),
		detailTitle = detailTitle,
		detailBody = detailBody,
		detailId = detailId,
		detailLabel = detailLabel,
		detailOn = detailOn,
		focus = focus,
		refocus = shouldRefocus,
	}
end

function paint(animate: boolean)
	local ui = sheet
	if ui == nil or screen == "" or ui:dragging() or (not animate and not ui:isOpen()) then
		return
	end
	ui:show(spec(), reduced(), animate)
end

local function tryWelcome()
	if welcomed or shown or RevealController.isOpen() then
		return
	end
	local player = Players.LocalPlayer
	if player ~= nil and player:GetAttribute("SkipBusy") == true then
		return
	end
	if SocialModel.showWelcome(ClientStore.get(), false) then
		MenuController.open("Welcome")
	end
end

local function tryGift()
	if offer == nil or shown or RevealController.isOpen() then
		return
	end
	local player = Players.LocalPlayer
	if player ~= nil and player:GetAttribute("SkipBusy") == true then
		return
	end
	MenuController.open("Gift")
end

function MenuController.isOpen(): boolean
	return shown
end

function MenuController.nudge(direction: string)
	local ui = sheet
	if ui == nil then
		return
	end
	if screen == "Settings" and (direction == "left" or direction == "right") then
		local id = ui:selected()
		if string.sub(id, 1, 8) == "setting:" then
			local parts = split(id)
			local key = asSetting(parts[2] or "")
			if key ~= nil then
				local signed = if direction == "left" then -1 else 1
				local state = ClientStore.get()
				local nextValue = SettingsModel.step(state, key, signed)
				if nextValue ~= nil then
					local previous = SettingsModel.read(state, key)
					settingFlight = { key = key, previous = previous, at = os.clock() }
					savedKey = key
					Net.SetSetting.Fire({ key = key, value = nextValue })
					ClientStore.commit(ClientStore.applySetting(ClientStore.get(), key, nextValue))
					click()
					paint(false)
				else
					buzz()
				end
				return
			end
		end
	end
	ui:step(direction)
end

local function requestBoard()
	boardArrived = false
	boardFailed = false
	boardAt = os.clock()
	local scopes = LeaderboardModel.scopes(boardId)
	local allowed = false
	for _, id in scopes do
		if id == boardScope then
			allowed = true
		end
	end
	if not allowed then
		boardScope = scopes[1]
	end
	BoardSchedule.setMenuBusy(true)
	Net.RequestLeaderboard.Fire({
		board = boardId,
		scope = boardScope,
		page = 0,
	})
end

-- Read-only card for the tapped creature. Slot order cycles with next and previous.
function MenuController.inspect(plot: number, slot: number, creatureId: number)
	local state = ClientStore.get()
	inspectPlot = plot
	inspectSlot = slot
	inspectCreature = creatureId
	MenuController.open(InspectModel.screen(plot == state.plotId))
end

function MenuController.open(name: string, initialTab: string?)
	local state = ClientStore.get()
	review = nil
	if name ~= screen then
		tab = initialTab or defaultTab(name, state)
	end
	if name == "Aquarium" and screen ~= "Aquarium" and not keepSelect then
		selected = 0
		confirmSell = false
		includeMythic = false
	end
	if name == "Shop" and not shopFunnel then
		shopFunnel = true
		Net.FunnelStep.Fire({ funnel = "Shop", step = 1 })
	end
	if name == "Odds" then
		local surging = state.surging[state.lake] or 0
		oddsKey = OddsModel.fingerprint(state.lake, surging, state.weather)
	end
	if name == "Welcome" then
		welcomed = true
		if not welcomeFunnel and (state.welcomeOffline > 0 or state.pendingOffline > 0) then
			welcomeFunnel = true
			Net.FunnelStep.Fire({ funnel = "OfflineReturn", step = 1 })
		end
	end
	if name == "Leaderboards" then
		boardId = integer(tab) or boardId
		requestBoard()
	end
	if not shown then
		SoundController.duckReason("menu", true)
		SoundController.play("whoosh")
	end
	local animate = not shown
	screen = name
	shown = true
	paint(animate)
end

function MenuController.close(after: (() -> ())?)
	review = nil
	if not shown then
		return
	end
	local ui = sheet
	if ui == nil then
		shown = false
		screen = ""
		return
	end
	ui:close(reduced(), function()
		shown = false
		screen = ""
		if RevealController.isOpen() then
			RevealController.refocus()
		end
		tryWelcome()
		tryGift()
		SoundController.duckReason("menu", false)
		if after then
			after()
		end
	end)
end

local function setTab(id: string)
	tab = id
	shopPick = ""
	indexOpen = ""
	if screen == "Leaderboards" then
		local nextBoard = integer(id)
		if nextBoard ~= nil then
			boardId = nextBoard
			boardScope = LeaderboardModel.scopes(boardId)[1]
			requestBoard()
		end
	end
	click()
	paint(false)
end

local function onHold(id: string, down: boolean)
	if id ~= "gift:hold" then
		return
	end
	if down then
		holdStart = os.clock()
		return
	end
	local elapsed = os.clock() - holdStart
	holdStart = 0
	if not SocialModel.holdReady(elapsed) or giftPlot < 1 or giftPlot > 8 or giftUid < 1 then
		buzz()
		return
	end
	Net.GiftOffer.Fire({
		plot = giftPlot,
		uid = giftUid,
	})
	Net.FunnelStep.Fire({ funnel = "Gift", step = 1 })
	SoundController.play("jingle")
end

local function activate(id: string, fromDetail: boolean?)
	if id == "gift:hold" or id == "gift:info" or id == "odds:empty" then
		return
	end
	if string.find(id, ":poor", 1, true) ~= nil or string.find(id, ":max", 1, true) ~= nil then
		buzz()
		return
	end
	local state = ClientStore.get()
	local parts = split(id)
	local head = parts[1]
	if review and id ~= "bulk:confirm" then
		review = nil
		dirty = true
	end
	if head == "redeem" then
		local code = parts[2] or ""
		if #code > 20 or not code:match("^[A-Z0-9]+$") then
			codeNotice = Strings.quests.invalid
		else
			codeNotice = ""
			Net.RedeemCode.Fire({ code = code })
		end
		paint(false)
		return
	end
	if head == "detail" then
		activate(string.sub(id, 8), true)
		return
	end
	if head == "index" then
		if indexOpen == id then
			indexOpen = ""
		else
			indexOpen = id
		end
		refocusNext = true
		click()
		paint(false)
		return
	end
	if head == "scope" then
		local nextScope = integer(parts[2])
		if nextScope == nil then
			buzz()
			return
		end
		boardScope = nextScope
		requestBoard()
		click()
		paint(false)
		return
	end
	if id == "lb:retry" then
		boardFailed = false
		requestBoard()
		click()
		paint(false)
		return
	end
	if ShopFlow.pickFirst(id, fromDetail == true, screen) then
		shopThanks = ShopFlow.retarget(shopThanks, id)
		shopPick = id
		refocusNext = true
		click()
		paint(false)
		return
	end
	if head == "use" then
		Net.UseItem.Fire({ itemId = parts[2], pool = parts[3] })
		click()
		return
	end
	if head == "moon" then
		local offerId = integer(parts[2])
		if offerId then
			Net.BuyEventOffer.Fire({ offerId = offerId })
		end
		click()
		return
	end
	if head == "inspect" then
		local dir = if parts[2] == "next" then 1 else -1
		local roster = InspectModel.roster(state, inspectPlot)
		local nxt = InspectModel.step(roster, inspectSlot, dir)
		if nxt ~= nil then
			inspectSlot = nxt.slot
			inspectCreature = nxt.creatureId
			click()
			paint(false)
		else
			buzz()
		end
		return
	end
	if head == "nav" then
		click()
		if parts[2] == "Pets" or parts[2] == "Jobs" or parts[2] == "Invite" then
			MenuController.close(function()
				require(script.Parent.HUDController).openRail(parts[2])
			end)
		elseif parts[2] == "Index" then
			MenuController.open("Index")
		elseif parts[2] == "Settings" then
			MenuController.open("Settings")
		elseif parts[2] == "Leaderboards" then
			MenuController.open("Leaderboards")
		elseif parts[2] == "Odds" then
			MenuController.open("Odds")
		end
		return
	end
	if head == "creature" then
		local uid = integer(parts[2])
		if uid == nil then
			return
		end
		selected = uid
		confirmSell = false
		click()
		paint(false)
		return
	end
	if head == "place" then
		local uid = integer(parts[2])
		local slot = emptySlot(state)
		if uid == nil or slot == nil then
			buzz()
			return
		end
		Net.PlaceCreature.Fire({ uid = uid, slot = slot })
		selected = 0
		click()
		return
	end
	if head == "remove" then
		local slot = integer(parts[2])
		if slot == nil or slot < 1 or slot > 30 then
			buzz()
			return
		end
		Net.RemoveCreature.Fire({ slot = slot })
		click()
		return
	end
	if head == "lock" then
		local uid = integer(parts[2])
		local row = if uid ~= nil then findUid(state, uid) else nil
		if uid == nil or row == nil then
			buzz()
			return
		end
		Net.LockCreature.Fire({ uid = uid, locked = not row.locked })
		click()
		return
	end
	if head == "gift" and parts[2] ~= "accept" and parts[2] ~= "decline" then
		local uid = integer(parts[2])
		if uid == nil then
			buzz()
			return
		end
		giftUid = uid
		giftPlot = 0
		click()
		MenuController.open("Gift")
		return
	end
	if head == "sellask" then
		local uid = integer(parts[2])
		if uid == nil then
			return
		end
		selected = uid
		confirmSell = true
		click()
		paint(false)
		return
	end
	if id == "sell:cancel" then
		confirmSell = false
		click()
		paint(false)
		return
	end
	if head == "sell" then
		local uid = integer(parts[2])
		if uid == nil then
			buzz()
			return
		end
		Net.SellCreatures.Fire({
			uids = { uid },
			includeMythic = true,
		})
		confirmSell = false
		selected = 0
		click()
		return
	end
	if head == "bulk" then
		local current = AquariumModel.batch(state, includeMythic)
		if id == "bulk:mythic" then
			includeMythic = not includeMythic
		elseif id == "bulk:ask" and AquariumModel.matches(preview, current) then
			review = preview
		elseif id == "bulk:confirm" then
			local sale = review
			review = nil
			if sale and AquariumModel.matches(sale, current) and #sale.uids > 0 then
				Net.SellCreatures.Fire({ uids = sale.uids, includeMythic = sale.includeMythic })
			else
				buzz()
			end
		end
		confirmSell = false
		click()
		paint(false)
		return
	end
	if head == "huge" then
		local slot = integer(parts[2])
		if slot == nil then
			buzz()
			return
		end
		local allowed = false
		local cards = AquariumController.hugeCards(state.inventory, slot, creatureName)
		for _, card in cards do
			if card.slot == slot then
				allowed = true
				break
			end
		end
		if not allowed then
			buzz()
			return
		end
		AquariumController.setHugeSlot(slot)
		click()
		paint(false)
		return
	end
	if head == "decor" and parts[2] == "open" then
		click()
		MenuController.open("Decor")
		return
	end
	if head == "decor" then
		local decorId = integer(parts[2])
		local spot = integer(parts[3])
		if decorId == nil or spot == nil or spot < 1 or spot > Aquarium.decorSpots then
			buzz()
			return
		end
		Net.BuyDecor.Fire({ decorId = decorId, spot = spot })
		click()
		return
	end
	if head == "setting" then
		local key = asSetting(parts[2] or "")
		if key == nil then
			buzz()
			return
		end
		local direction = if parts[3] == "down" then -1 else 1
		local nextValue = SettingsModel.step(state, key, direction)
		if nextValue == nil then
			buzz()
			return
		end
		Net.SetSetting.Fire({ key = key, value = nextValue })
		ClientStore.commit(ClientStore.applySetting(ClientStore.get(), key, nextValue))
		click()
		paint(false)
		return
	end
	if head == "product" then
		local index = integer(parts[2])
		if index == nil or index < 1 or index > 32 then
			buzz()
			return
		end
		local def = Products.products[index]
		if def == nil or def.productId < 1 then
			buzz()
			return
		end
		QuoteController.request(index, false)
		shopPending = ShopFlow.pendingAfter("details", shopPending, index)
		click()
		return
	end
	if head == "cosmetic" then
		local index = integer(parts[2])
		if index == nil or index < 1 or index > 32 then
			buzz()
			return
		end
		local def = Products.products[index]
		if def == nil or def.productId < 1 then
			buzz()
			return
		end
		QuoteController.request(index, true)
		click()
		return
	end
	if head == "pass" then
		local key = parts[2]
		local gamepassId = 0
		if key ~= nil then
			for _, pass in Products.passes do
				if pass.key == key then
					gamepassId = pass.gamepassId
				end
			end
		end
		local player = Players.LocalPlayer
		if gamepassId < 1 or player == nil then
			buzz()
			return
		end
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, gamepassId)
		end)
		if ok then
			click()
		else
			buzz()
		end
		return
	end
	if head == "upgrade" then
		local kind = asUpgrade(parts[2] or "")
		if kind == nil then
			buzz()
			return
		end
		Net.BuyUpgrade.Fire({ kind = kind })
		shopPending = id
		shopThanks = ""
		click()
		paint(false)
		return
	end
	if head == "stone" or head == "launcher" then
		local kind = asGear(head)
		local gearId = integer(parts[2])
		if kind == nil or gearId == nil or gearId < 1 or gearId > 255 then
			buzz()
			return
		end
		if parts[3] == "equip" then
			Net.Equip.Fire({ kind = kind, id = gearId })
		elseif parts[3] == "buy" then
			shopPending = `{head}:{gearId}`
			shopThanks = ""
			Net.BuyGear.Fire({ kind = kind, id = gearId })
		else
			buzz()
			return
		end
		click()
		paint(false)
		return
	end
	if head == "lake" then
		local lakeId = integer(parts[2])
		if lakeId == nil or lakeId < 1 or lakeId > 255 then
			buzz()
			return
		end
		if parts[3] == "unlock" then
			Net.UnlockLake.Fire({ lakeId = lakeId })
			Net.FunnelStep.Fire({ funnel = "LakeUnlock", step = 1 })
		elseif parts[3] == "travel" then
			Net.TravelLake.Fire({ lakeId = lakeId })
		else
			buzz()
			return
		end
		click()
		return
	end
	if head == "quest" then
		local index = integer(parts[2])
		if index == nil or index < 1 or index > 5 then
			buzz()
			return
		end
		Net.ClaimQuest.Fire({
			index = index,
			weekly = parts[3] == "weekly",
		})
		click()
		return
	end
	if id == "login:claim" then
		Net.ClaimLogin.Fire()
		click()
		return
	end
	if id == "offline:claim" then
		Net.ClaimOffline.Fire()
		click()
		return
	end
	if head == "visit" then
		local plot = integer(parts[2])
		if plot == nil or plot < 1 or plot > 8 then
			buzz()
			return
		end
		Net.Visit.Fire({ plot = plot })
		visiting = plot
		Net.FunnelStep.Fire({ funnel = "Visit", step = 1 })
		click()
		paint(false)
		return
	end
	if head == "shell" then
		local plot = integer(parts[2])
		if plot == nil or plot < 1 or plot > 8 then
			buzz()
			return
		end
		Net.GiveShell.Fire({ plot = plot })
		SoundController.play("bubble")
		return
	end
	if head == "giftto" then
		local plot = integer(parts[2])
		if plot == nil or plot < 1 or plot > 8 then
			buzz()
			return
		end
		giftPlot = plot
		click()
		paint(false)
		return
	end
	if id == "gift:accept" or id == "gift:decline" then
		local incoming = offer
		if incoming == nil or #incoming.transferId < 16 or #incoming.transferId > 64 then
			buzz()
			return
		end
		Net.GiftRespond.Fire({
			transferId = incoming.transferId,
			accept = id == "gift:accept",
		})
		offer = nil
		click()
		MenuController.close()
		return
	end
end

function MenuController.init() end

local function onSlide(id: string, value: number, commit: boolean)
	if not commit then
		return
	end
	local parts = split(id)
	local key = asSetting(parts[2] or "")
	if key == nil then
		buzz()
		return
	end
	local state = ClientStore.get()
	local saved = SettingsModel.read(state, key)
	local snapped = SettingsModel.snap(value)
	local accepted = SettingsModel.accept(key, snapped, state.turboPass, state.autoSkipPass)
	local nextValue, mark = SettingsModel.resolve(saved, snapped, accepted ~= nil)
	if not mark then
		paint(false)
		return
	end
	settingFlight = { key = key, previous = saved, at = os.clock() }
	savedKey = key
	Net.SetSetting.Fire({ key = key, value = nextValue })
	ClientStore.commit(ClientStore.applySetting(ClientStore.get(), key, nextValue))
	click()
	paint(false)
end

local function noteShop(state: ClientStore.State)
	if ShopFlow.ownershipWins(shopWait, state.oneTime) then
		shopPending = ""
		shopPendingAt = 0
		shopWait = ""
		shopThanks = ""
		shopNotice = ""
		return
	end
	local pending, thanks = ShopFlow.settle(shopPending, shopThanks, state.oneTime)
	shopPending = pending
	shopThanks = thanks
	if shopPending == "" then
		return
	end
	local kind, digits = string.match(shopPending, "^(%a+):(%d+)$")
	local id = if digits ~= nil then tonumber(digits) else nil
	local owned = false
	if kind == "stone" and id ~= nil then
		for _, item in state.ownedStones do
			if item == id then
				owned = true
			end
		end
	elseif kind == "launcher" and id ~= nil then
		for _, item in state.ownedLaunchers do
			if item == id then
				owned = true
			end
		end
	end
	if owned then
		shopThanks = shopPending
		shopPending = ""
		shopThanksAt = os.clock()
	end
end

function MenuController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local parent = player:WaitForChild("PlayerGui")
	QuoteController.onConfirm(function(index: number)
		shopPending = ShopFlow.pendingAfter("confirm", shopPending, index)
		shopPendingAt = os.clock()
		local def = Products.products[index]
		shopWait = if def ~= nil then def.key else ""
		shopThanks = ""
		shopThanksAt = 0
		shopNotice = ""
		dirty = true
	end)
	QuoteController.onDismiss(function()
		shopPending = ShopFlow.pendingAfter("dismiss", shopPending, 0)
		shopPendingAt = 0
		shopWait = ""
		dirty = true
	end)
	QuoteController.onBlocked(function()
		shopPending = ""
		shopPendingAt = 0
		shopWait = ""
		shopThanks = ""
		dirty = true
	end)
	sheet = Sheet.mount(
		parent,
		function()
			MenuController.close()
		end,
		setTab,
		function(id: string)
			activate(id, false)
		end,
		onHold,
		onSlide
	)
	RevealController.onOdds(function()
		MenuController.open("Odds")
	end)
	RevealController.onClosed(function()
		task.defer(function()
			tryWelcome()
			tryGift()
		end)
	end)
	Net.GiftIncoming.On(function(payload)
		offer = {
			transferId = payload.transferId,
			fromName = payload.fromName,
			creatureId = payload.catch.creatureId,
		}
		tryGift()
	end)
	ClientStore.subscribe(function(state)
		if review and not AquariumModel.matches(review, AquariumModel.batch(state, includeMythic)) then
			review = nil
		end
		if not seenIndex then
			seenIndex = true
		else
			local fresh = IndexModel.fresh(previousIndex, state.index)
			if fresh ~= nil then
				highlightCatch = fresh
			end
		end
		previousIndex = table.clone(state.index)
		noteShop(state)
		if
			shown
			and screen == "Welcome"
			and state.welcomeOffline <= 0
			and state.pendingOffline <= 0
			and state.streak == 0
		then
			MenuController.close()
		end
		if screen == "Odds" then
			local surging = state.surging[state.lake] or 0
			if OddsModel.stale(oddsKey, state.lake, surging, state.weather) then
				MenuController.close()
			end
		end
		tryWelcome()
		tryGift()
		dirty = true
	end)
	Net.LeaderboardPage.On(function(page)
		if page.board ~= boardId or page.scope ~= boardScope then
			return
		end
		BoardSchedule.setMenuBusy(false)
		boardArrived = true
		boardFailed = false
		boardRows = page.rows
		if shown and screen == "Leaderboards" then
			paint(false)
		end
	end)
	Net.Notice.On(function(notice)
		if screen == "Quests" and tab == "Codes" then
			if notice.code == NoticeMap.code.CodeRedeemed then
				codeNotice = Strings.toast.code
			elseif notice.code == NoticeMap.code.Rejected then
				codeNotice = Strings.quests.refused
			end
			dirty = true
		end
		if notice.code == NoticeMap.code.Rejected then
			local flight = settingFlight
			if flight ~= nil and os.clock() - flight.at < 2 then
				local restored = SettingsModel.resolve(flight.previous, flight.previous, false)
				settingFlight = nil
				savedKey = ""
				ClientStore.commit(ClientStore.applySetting(ClientStore.get(), flight.key, restored))
				if shown and screen == "Settings" then
					paint(false)
				end
			end
		end
		local nextPending = ShopFlow.notice(shopPending, notice.code)
		if nextPending ~= shopPending then
			shopPending = nextPending
			shopPendingAt = 0
			shopWait = ""
			shopThanks = ""
			if shown and screen == "Shop" then
				paint(false)
			end
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(_userId: number, _productId: number, purchased: boolean)
			if shopPending == "" then
				return
			end
			local once = false
			local digits = string.match(shopPending, "^product:(%d+)$")
			local index = if digits ~= nil then tonumber(digits) else nil
			if index ~= nil then
				local def = Products.products[index]
				once = def ~= nil and def.once == true
			end
			local nextPending, nextThanks = ShopFlow.purchaseFinished(shopPending, purchased, once)
			shopPending = nextPending
			shopThanks = nextThanks
			if nextThanks ~= "" then
				shopThanksAt = os.clock()
			end
			if shown and screen == "Shop" then
				paint(false)
			end
		end
	)
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local nextPending, token = ShopFlow.confirmAge(shopPending, shopPendingAt, now)
		if token ~= "" then
			shopPending = nextPending
			shopPendingAt = 0
			shopNotice = Strings.shop.confirmLate
			shopNoticeAt = now
			dirty = true
		end
		if shopThanks ~= "" and ShopFlow.thanksLeft(shopThanks, shopThanksAt, now) == "" then
			shopThanks = ""
			dirty = true
		end
		if shopNotice ~= "" and ShopFlow.thanksLeft(shopNotice, shopNoticeAt, now) == "" then
			shopNotice = ""
			dirty = true
		end
		if not boardArrived and BoardSchedule.menuBusy() then
			if LeaderboardModel.status(boardAt, os.clock(), false, 0, false) == "error" then
				boardFailed = true
				BoardSchedule.setMenuBusy(false)
				dirty = true
			end
		end
		if shown and screen == "Leaderboards" and not boardArrived and not boardFailed then
			if LeaderboardModel.status(boardAt, os.clock(), false, 0, false) == "error" then
				boardFailed = true
				BoardSchedule.setMenuBusy(false)
				dirty = true
			end
		end
		if not dirty or not shown or os.clock() < nextPaint then
			return
		end
		dirty = false
		nextPaint = os.clock() + 0.5
		paint(false)
	end)
end

return MenuController
