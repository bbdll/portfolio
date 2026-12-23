--!strict

-- HUD presentation: rolling numbers, chips, toasts, and the nine menu buttons.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local AnnouncementController = require(script.Parent.AnnouncementController)
local PetController = require(script.Parent.PetController)
local FunController = require(script.Parent.FunController)
local QuoteController = require(script.Parent.QuoteController)
local RevealController = require(script.Parent.RevealController)
local MenuController = require(script.Parent.MenuController)
local SoundController = require(script.Parent.SoundController)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local HudModel = require(script.Parent.Parent.Util.HudModel)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local NoticeMap = require(script.Parent.Parent.Util.NoticeMap)
local SettingsModel = require(script.Parent.Parent.Util.SettingsModel)
local HudScreen = require(script.Parent.Parent.UI.HudScreen)

local HUDController = {}

local screen: HudScreen.Handle? = nil
local toasts: { NoticeMap.Item } = {}
local toastId = 1
local toastUntil = 0
local seenGear = false
local gearStone = 0
local gearLauncher = 0
local tintUntil = 0
local tintBanner = ""
local gain = ""
local gainAt = -math.huge
local coinFrom = 0
local coinTo = 0
local coinAt = 0
local shownCoins = 0
local incomeFrom = 0
local incomeTo = 0
local incomeAt = 0
local shownIncome = 0
local boostAt = 0
local baseBait = 0
local baseEarnedPotion = 0
local basePaidPotion = 0
local baseEarnedSuper = 0
local basePaidSuper = 0
local chipAt = 0

function HUDController.reduced(): boolean
	local state = ClientStore.get()
	return GuiService.ReducedMotionEnabled or MotionPlan.reduced(state.flashes, state.shake)
end

function HUDController.windowOpen(): boolean
	return MenuController.isOpen() or PetController.isOpen() or FunController.isOpen() or QuoteController.isOpen()
end

local function rolled(from: number, to: number, started: number, now: number): number
	local span = MotionPlan.seconds(MotionPlan.rollSec, HUDController.reduced())
	if span <= 0 then
		return to
	end
	return MotionPlan.roll(from, to, math.clamp((now - started) / span, 0, 1))
end

function HUDController.setShopScale(scale: number, card: boolean)
	local ui = screen
	if ui == nil then
		return
	end
	ui:setShopScale(scale, card)
end

function HUDController.toggleAuto()
	local state = ClientStore.get()
	if not HudModel.autoVisible(state) then
		SoundController.play("buzz")
		return
	end
	local nextValue = if state.autoSkip == 1 then 0 else 1
	if SettingsModel.accept("AutoSkip", nextValue, state.turboPass, state.autoSkipPass) == nil then
		SoundController.play("buzz")
		return
	end
	Net.SetSetting.Fire({
		key = "AutoSkip",
		value = nextValue,
	})
	ClientStore.commit(ClientStore.applySetting(state, "AutoSkip", nextValue))
	SoundController.play("click")
end

local function inviteFailed()
	toasts, toastId = NoticeMap.line(toasts, Strings.hud.inviteFailed, os.clock(), toastId, NoticeMap.holdSec)
end

local function invite()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	task.spawn(function()
		local ok, canSend = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not ok or canSend ~= true then
			inviteFailed()
			SoundController.play("buzz")
			return
		end
		local prompted = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if prompted then
			SoundController.play("click")
		else
			inviteFailed()
			SoundController.play("buzz")
		end
	end)
end

function HUDController.openRail(name: string)
	if name == "Pets" then
		PetController.toggle()
	elseif name == "Jobs" then
		FunController.toggle()
	elseif name == "Invite" then
		invite()
	end
end

local stalls = { Shop_Stones = "Stones", Shop_Launchers = "Launchers", Shop_TankDecor = "Tank" }
local function bindPad(pad: Instance)
	if pad.Name ~= "Pad" or not pad:IsA("BasePart") or not pad.Parent then
		return
	end
	local tab = stalls[pad.Parent.Name]
	if not tab or pad:FindFirstChild("Browse") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Browse"
	prompt.ObjectText = tab
	prompt.ActionText = Strings.shop.open
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(function()
		if
			not HUDController.windowOpen()
			and not RevealController.isOpen()
			and not Players.LocalPlayer:GetAttribute("SkipBusy")
		then
			MenuController.open("Shop", tab)
		end
	end)
	prompt.Parent = pad
end

function HUDController.init() end

function HUDController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local parent = player:WaitForChild("PlayerGui")
	Workspace.DescendantAdded:Connect(bindPad)
	local map = Workspace:FindFirstChild("Map")
	local hub = map and map:FindFirstChild("Hub")
	local shops = hub and hub:FindFirstChild("Shops")
	if shops then
		for _, node in shops:GetDescendants() do
			bindPad(node)
		end
	end
	screen = HudScreen.mount(parent, {
		settings = function()
			MenuController.open("Settings")
		end,
		aquarium = function()
			MenuController.open("Aquarium")
		end,
		shop = function()
			MenuController.open("Shop")
		end,
		lakes = function()
			MenuController.open("Lakes")
		end,
		quests = function()
			MenuController.open("Quests")
		end,
		index = function()
			MenuController.open("Index")
		end,
		visit = function()
			MenuController.open("Visit")
		end,
		invite = invite,
		jobs = FunController.toggle,
		pets = PetController.toggle,
		auto = HUDController.toggleAuto,
	})
	local function say(text: string, hold: number)
		local nextQueue, nextId = NoticeMap.line(toasts, text, os.clock(), toastId, hold)
		toasts = nextQueue
		toastId = nextId
	end
	Net.Notice.On(function(notice)
		local nextQueue, nextId = NoticeMap.push(toasts, notice.code, os.clock(), toastId)
		toasts = nextQueue
		toastId = nextId
	end)

	ClientStore.subscribe(function(state)
		local now = os.clock()
		if state.coins ~= coinTo then
			if seenGear and state.ready and state.coins > coinTo and state.numbers ~= 0 then
				gain = "+" .. Format.short(state.coins - coinTo)
				gainAt = now
				SoundController.play("coin")
			end
			coinFrom = shownCoins
			coinTo = state.coins
			coinAt = now
		end
		if state.incomePerSec ~= incomeTo then
			incomeFrom = shownIncome
			incomeTo = state.incomePerSec
			incomeAt = now
		end
		if
			state.baitSec ~= baseBait
			or state.earnedPotionSec ~= baseEarnedPotion
			or state.paidPotionSec ~= basePaidPotion
			or state.earnedSuperSec ~= baseEarnedSuper
			or state.paidSuperSec ~= basePaidSuper
		then
			baseBait = state.baitSec
			baseEarnedPotion = state.earnedPotionSec
			basePaidPotion = state.paidPotionSec
			baseEarnedSuper = state.earnedSuperSec
			basePaidSuper = state.paidSuperSec
			boostAt = now
		end
		local ui = screen
		if ui ~= nil then
			ui:setAuto(HudModel.autoVisible(state), HudModel.autoOn(state))
		end
		if state.ready then
			if not seenGear then
				seenGear = true
				gearStone = state.stone
				gearLauncher = state.launcher
			else
				if state.stone ~= gearStone then
					gearStone = state.stone
					local stone = Stones.byId[state.stone]
					if stone ~= nil then
						say(string.format(Strings.shop.equippedLine, stone.name), 1.2)
					end
				end
				if state.launcher ~= gearLauncher then
					gearLauncher = state.launcher
					local launcher = Launchers.byId[state.launcher]
					if launcher ~= nil then
						say(string.format(Strings.shop.equippedLine, launcher.name), 1.2)
					end
				end
			end
		end
	end)
end

function HUDController.step()
	local ui = screen
	if ui == nil then
		return
	end
	local now = os.clock()
	local state = ClientStore.get()
	ui:step(now, HUDController.reduced(), HUDController.windowOpen() or RevealController.isOpen())
	ui:showGain(if state.numbers == 0 then "" else gain, (now - gainAt) / 0.8)
	shownCoins = rolled(coinFrom, coinTo, coinAt, now)
	shownIncome = rolled(incomeFrom, incomeTo, incomeAt, now)
	local goal = HudModel.goal(state)
	ui:setBalances(
		HudModel.coins(shownCoins, state.ready),
		HudModel.income(shownIncome, state.ready),
		goal.text,
		goal.progress
	)
	ui:setAuto(HudModel.autoVisible(state), HudModel.autoOn(state))
	if now - chipAt >= 1 then
		chipAt = now
		local elapsed = now - boostAt
		local view = table.clone(state)
		view.baitSec = math.max(0, baseBait - elapsed)
		view.earnedPotionSec = math.max(0, baseEarnedPotion - elapsed)
		view.paidPotionSec = math.max(0, basePaidPotion - elapsed)
		view.earnedSuperSec = math.max(0, baseEarnedSuper - elapsed)
		view.paidSuperSec = math.max(0, basePaidSuper - elapsed)
		view.potionSec = 0
		view.superSec = 0
		local serverNow = Workspace:GetServerTimeNow()
		ui:setChips(
			HudModel.tide(state, serverNow),
			HudModel.weather(state, serverNow),
			HudModel.surging(state, serverNow),
			HudModel.boosts(view, serverNow),
			HudModel.night(state, serverNow)
		)
	end
	AnnouncementController.tick(now)
	local banner, secret = AnnouncementController.current()
	if secret and banner ~= "" and banner ~= tintBanner then
		tintBanner = banner
		tintUntil = now + 2
	end
	if banner == "" then
		tintBanner = ""
		tintUntil = 0
	end
	local showTint = secret and now < tintUntil and not HUDController.reduced()
	ui:setBanner(banner, showTint)
	if #toasts > 0 and toastUntil == 0 then
		toastUntil = now + NoticeMap.holdOf(toasts[1])
	end
	if toastUntil > 0 and now >= toastUntil then
		table.remove(toasts, 1)
		toastUntil = if #toasts > 0 then now + NoticeMap.holdOf(toasts[1]) else 0
	end
	ui:setToast(NoticeMap.head(toasts))
end

return HUDController
