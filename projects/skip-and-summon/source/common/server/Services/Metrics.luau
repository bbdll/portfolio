--!strict

-- AnalyticsService wrapper. Economy rows come from the EconomyService ledger.
-- Onboarding and funnel names are printed so they show up in Studio.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local EconomyService = require(script.Parent.EconomyService)
local MetricsMap = require(script.Parent.Parent.MetricsMap)
local DataService = require(script.Parent.DataService)
local SkipService = require(script.Parent.SkipService)

type EconomyEvent = MetricsMap.EconomyEvent
type Purse = MetricsMap.Purse

local INCOME_SEC = 60
local CUSTOM_GAP = 1

local income: { [Player]: Purse } = {}
local autoSec: { [Player]: Purse } = {}
local lastCustom: { [Player]: { [string]: number } } = {}
local funnelAt: { [Player]: { [string]: number } } = {}
local funnelSession: { [Player]: { [string]: string } } = {}
local lakeStarted: { [Player]: { [number]: boolean } } = {}
local lakeDone: { [Player]: { [number]: boolean } } = {}
local chainDone: { [Player]: { [number]: boolean } } = {}
local sessionLogged: { [Player]: boolean } = {}
local bloodThrow: { [Player]: boolean } = {}

local Metrics = {}

local function printStep(kind: string, detail: string, player: Player)
	print(`[Metrics] {kind} {detail} user {player.UserId}`)
end

local function economyEnum(flow: string): Enum.AnalyticsEconomyFlowType
	if flow == "Sink" then
		return Enum.AnalyticsEconomyFlowType.Sink
	end
	return Enum.AnalyticsEconomyFlowType.Source
end

local function transactionOf(name: string): Enum.AnalyticsEconomyTransactionType | string
	local items = Enum.AnalyticsEconomyTransactionType
	if items[name] ~= nil then
		return items[name]
	end
	return name
end

local function sendEconomy(player: Player, mapped: EconomyEvent, amount: number, balance: number)
	printStep("economy", `{mapped.flow} {mapped.currency} {mapped.sku} {amount}`, player)
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			economyEnum(mapped.flow),
			mapped.currency,
			amount,
			balance,
			transactionOf(mapped.transaction),
			mapped.sku
		)
	end)
end

local function allowCustom(player: Player, name: string): boolean
	local now = os.clock()
	local row = lastCustom[player]
	if row == nil then
		row = {}
		lastCustom[player] = row
	end
	if not MetricsMap.passCustom(name, now, row[name], CUSTOM_GAP) then
		return false
	end
	if name ~= "Catch" then
		row[name] = now
	end
	return true
end

local function custom(player: Player, name: string, value: number, first: string?, second: string?, third: string?)
	if not allowCustom(player, name) then
		return
	end
	printStep("custom", `{name} {value}`, player)
	pcall(function()
		local fields: { [string]: string } = {}
		if first ~= nil then
			fields[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = first
		end
		if second ~= nil then
			fields[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = second
		end
		if third ~= nil then
			fields[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = third
		end
		AnalyticsService:LogCustomEvent(player, name, value, fields)
	end)
end

local function progression(player: Player, path: string, level: number, phase: string)
	if not MetricsMap.progression(path, level, phase) then
		return
	end
	printStep("progression", `{phase} {path} {level}`, player)
	pcall(function()
		local label = `{path}{level}`
		if phase == "start" then
			AnalyticsService:LogProgressionStartEvent(player, path, level, label)
		elseif phase == "fail" then
			AnalyticsService:LogProgressionFailEvent(player, path, level, label)
		else
			AnalyticsService:LogProgressionCompleteEvent(player, path, level, label)
		end
	end)
end

function Metrics.onboarding(player: Player, step: number)
	local name = MetricsMap.onboardingName(step)
	if name == nil then
		return
	end
	printStep("onboarding", `{step} {name}`, player)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Metrics.funnel(player: Player, funnel: string, step: number, force: boolean?)
	local at = funnelAt[player]
	if at == nil then
		at = {}
		funnelAt[player] = at
	end
	local previous = at[funnel] or 0
	local nextStep, name = MetricsMap.recordFunnel(previous, funnel, step, force == true)
	if nextStep == nil or name == nil then
		return
	end
	at[funnel] = nextStep
	local sessions = funnelSession[player]
	if sessions == nil then
		sessions = {}
		funnelSession[player] = sessions
	end
	if step == 1 or sessions[funnel] == nil then
		sessions[funnel] = tostring(os.time()) .. ":" .. funnel
	end
	local sessionId = sessions[funnel] :: string
	printStep("funnel", `{funnel} {step} {name}`, player)
	pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, funnel, sessionId, step, name)
	end)
end

function Metrics.progression(player: Player, path: string, level: number, phase: string)
	progression(player, path, level, phase)
end

function Metrics.setting(player: Player, key: string, value: number)
	local name = MetricsMap.settingName(key)
	if name == nil or value < 0 or value > 100 then
		return
	end
	custom(player, "SettingChanged", value, name, nil, nil)
end

function Metrics.session(player: Player, platform: string, friendPresent: boolean)
	if sessionLogged[player] == true then
		return
	end
	sessionLogged[player] = true
	local days = 0
	local data = DataService.view(player)
	if data ~= nil and data.FirstJoin > 0 then
		days = math.floor((os.time() - data.FirstJoin) / 86400)
	end
	local bucket = MetricsMap.installBucket(days)
	local friends = if friendPresent then "Yes" else "No"
	local device = if platform == "Touch" or platform == "Gamepad" then platform else "KBM"
	custom(player, "SessionStart", 1, bucket, friends, device)
end

function Metrics.replay(player: Player, lakeId: number)
	local lake = MetricsMap.lakeName(lakeId)
	if lake == nil then
		return
	end
	custom(player, "Replay", 1, lake, nil, nil)
end

function Metrics.slowMo(player: Player, trigger: string)
	if trigger ~= "Chain" and trigger ~= "Bounces" and trigger ~= "Rarity" then
		return
	end
	custom(player, "SlowMo", 1, trigger, nil, nil)
end

function Metrics.boostUsed(player: Player, minutes: number, boost: string, source: string)
	custom(player, "BoostUsed", minutes, boost, source, nil)
end

function Metrics.goldenTide(player: Player, participants: number)
	custom(player, "GoldenTide", participants, nil, nil, nil)
end

function Metrics.gore(player: Player, name: string, value: number)
	if
		name ~= "GoreTurn"
		and name ~= "RippleTelegraph"
		and name ~= "RippleGrab"
		and name ~= "RippleFended"
		and name ~= "HookShown"
	then
		return
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return
	end
	custom(player, name, value, nil, nil, nil)
end

local function onLedger(player: Player, entry: EconomyService.LedgerEntry)
	local mapped = MetricsMap.economy(entry.op, entry.key, entry.reason, entry.sku)
	if mapped.aggregateSec == INCOME_SEC then
		local purse, flushed = MetricsMap.fold(income[player], os.clock(), entry.amount, entry.balance, INCOME_SEC)
		income[player] = purse
		if flushed ~= nil then
			sendEconomy(player, mapped, flushed.amount, flushed.balance)
		end
		return
	end
	sendEconomy(player, mapped, entry.amount, entry.balance)
end

local function indexFull(player: Player, lakeId: number): boolean
	local data = DataService.view(player)
	if data == nil then
		return false
	end
	local caught = 0
	for offset = 1, 10 do
		local count = data.Index[tostring(lakeId * 100 + offset)]
		if type(count) == "number" and count > 0 then
			caught += 1
		end
	end
	return caught >= 10
end

function Metrics.onThrow(player: Player, note: SkipService.ThrowNote)
	local lake = MetricsMap.lakeName(note.lakeId)
	local zone = MetricsMap.zoneName(note.zone)
	if lake ~= nil and zone ~= nil and note.quality ~= nil and MetricsMap.takeThrow(note.throwIndex) then
		custom(player, "Throw", note.steps, note.quality, lake, zone)
	end
	if lake ~= nil then
		local muts = #note.muts
		if muts > 2 then
			muts = 2
		end
		custom(player, "Catch", note.tierIndex, lake, tostring(muts), MetricsMap.variantName(note.shiny, note.huge))
	end
	local started = lakeStarted[player]
	if started == nil then
		started = {}
		lakeStarted[player] = started
	end
	if note.lakeId >= 1 and note.lakeId <= 3 and started[note.lakeId] ~= true then
		started[note.lakeId] = true
		progression(player, "Lake", note.lakeId, "start")
	end
	local done = lakeDone[player]
	if done == nil then
		done = {}
		lakeDone[player] = done
	end
	if done[note.lakeId] ~= true and indexFull(player, note.lakeId) then
		done[note.lakeId] = true
		progression(player, "Lake", note.lakeId, "complete")
	end
	local chains = chainDone[player]
	if chains == nil then
		chains = {}
		chainDone[player] = chains
	end
	for _, level in MetricsMap.chainCrossed(note.previousChain, note.chain) do
		if chains[level] ~= true then
			chains[level] = true
			progression(player, "Chain", level, "complete")
		end
	end
	if note.auto == true and note.flightSec > 0 then
		local purse, flushed = MetricsMap.fold(autoSec[player], os.clock(), note.flightSec, 0, INCOME_SEC)
		autoSec[player] = purse
		if flushed ~= nil then
			custom(player, "AutoSkip", flushed.amount / 60, nil, nil, nil)
		end
	end
	if note.freshLake == true then
		Metrics.funnel(player, "LakeUnlock", 4, true)
	end
	if note.bloodMoon == true and bloodThrow[player] ~= true then
		bloodThrow[player] = true
		Metrics.funnel(player, "BloodMoon", 2, true)
	end
end

local function flushPlayer(player: Player)
	local purse = income[player]
	if purse ~= nil and purse.amount > 0 then
		local mapped = MetricsMap.economy("grant", "Coins", "Aquarium", "tick")
		sendEconomy(player, mapped, purse.amount, purse.balance)
	end
	income[player] = nil
	local auto = autoSec[player]
	if auto ~= nil and auto.amount > 0 then
		custom(player, "AutoSkip", auto.amount / 60, nil, nil, nil)
	end
	autoSec[player] = nil
end

function Metrics.init()
	EconomyService.setLedger(function(entry)
		local player = EconomyService.boundPlayer()
		if player == nil then
			return
		end
		onLedger(player, entry)
	end)
	local RemoteIngress = require(script.Parent.RemoteIngress)
	local BoostService = require(script.Parent.BoostService)
	RemoteIngress.bind("FunnelStep", function(player: Player, value: { funnel: string, step: number })
		if not MetricsMap.clientOpen(value.funnel, value.step) then
			return
		end
		Metrics.funnel(player, value.funnel, value.step, false)
	end)
	RemoteIngress.bind("SessionHello", function(player: Player, value: { platform: string })
		Metrics.session(player, value.platform, BoostService.friendsPresent(player))
	end)
	RemoteIngress.bind("ClientMarker", function(player: Player, value: { lake: number })
		Metrics.replay(player, value.lake)
	end)
end

function Metrics.start()
	SkipService.onThrow(function(player, note)
		Metrics.onThrow(player, note)
	end)
	Players.PlayerRemoving:Connect(function(player)
		flushPlayer(player)
		lastCustom[player] = nil
		funnelAt[player] = nil
		funnelSession[player] = nil
		lakeStarted[player] = nil
		lakeDone[player] = nil
		chainDone[player] = nil
		sessionLogged[player] = nil
		bloodThrow[player] = nil
	end)
end

return Metrics
