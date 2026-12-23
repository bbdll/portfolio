--!strict

-- Two-tap meters. Locks send only the token id. The server scores the tap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Trove = require(ReplicatedStorage.Packages.trove)

local params = Pipeline.Skip.params

local MeterView = require(script.Parent.Parent.Util.MeterView)
local Presentation = require(script.Parent.Parent.Util.Presentation)
local RevealView = require(script.Parent.Parent.Util.RevealView)
local StonePath = require(script.Parent.Parent.Util.StonePath)
local CameraController = require(script.Parent.CameraController)
local HUDController = require(script.Parent.HUDController)
local RevealController = require(script.Parent.RevealController)
local SoundController = require(script.Parent.SoundController)
local StoneRenderer = require(script.Parent.StoneRenderer)
local VfxController = require(script.Parent.VfxController)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local ThrowRead = require(script.Parent.Parent.Util.ThrowRead)
local SkipHud = require(script.Parent.Parent.UI.SkipHud)

type Token = {
	id: number,
	seed: number,
	powerPeriodMs: number,
	anglePeriodMs: number,
	issuedAt: number,
}

type Catch = {
	uid: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	sold: boolean,
	turned: boolean,
}

type WireItem = {
	lake: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	slot: number,
}

type Session = {
	phase: MeterView.PhaseName,
	token: Token?,
	queued: Token?,
	powerSent: boolean,
	angleSent: boolean,
	angleQueued: boolean,
	powerSentAt: number,
	angleSentAt: number,
	flightStart: number,
	lockedSpeed: number,
	lockedPower: number,
	lockedPowerZone: string,
	lockedAngleZone: string,
	powerAuto: boolean,
	flashText: string,
	flashHex: string,
	flashUntil: number,
	throwsDone: number,
	firstCatch: boolean,
	skipSpeed: number,
	lakeId: number,
	autoSkip: number,
	slots: number,
	showStones: boolean,
	indexIds: { number },
	seenSnapshot: boolean,
	prevThrows: number,
	toastUntil: number,
	nextPoll: number,
	luck: number,
	zoneId: number,
	revealed: boolean,
	playedToken: number,
	catch: Catch?,
	plotId: number,
	bucketCap: number,
	clipCam: number,
	flashes: number,
	shake: number,
	numbers: number,
	slowDuck: boolean,
	passes: {
		autoSkip: boolean,
		turbo: boolean,
		extraSlots: boolean,
		doubleOffline: boolean,
		doubleCoins: boolean,
		bigBucket: boolean,
	},
}

local SkipController = {}

local trove = Trove.new()
local localPlayer: Player? = nil
local hud: SkipHud.Handle? = nil
local state: Session = {
	phase = "Boot",
	token = nil,
	queued = nil,
	powerSent = false,
	angleSent = false,
	angleQueued = false,
	powerSentAt = 0,
	angleSentAt = 0,
	flightStart = 0,
	lockedSpeed = 0,
	lockedPower = 0,
	lockedPowerZone = "Weak",
	lockedAngleZone = "Good",
	powerAuto = false,
	flashText = "",
	flashHex = Presentation.paper,
	flashUntil = 0,
	throwsDone = 0,
	firstCatch = false,
	skipSpeed = 1,
	lakeId = 1,
	autoSkip = 0,
	slots = 6,
	showStones = true,
	indexIds = {},
	seenSnapshot = false,
	prevThrows = 0,
	toastUntil = 0,
	nextPoll = 0,
	luck = 0,
	zoneId = 1,
	revealed = false,
	playedToken = 0,
	catch = nil,
	plotId = 0,
	bucketCap = 50,
	clipCam = 1,
	flashes = 0,
	shake = 60,
	numbers = 1,
	slowDuck = false,
	passes = {
		autoSkip = false,
		turbo = false,
		extraSlots = false,
		doubleOffline = false,
		doubleCoins = false,
		bigBucket = false,
	},
}

local missListener: (() -> ())? = nil

local function noteMiss(zone: string)
	if zone == "Perfect" or zone == "Good" then
		return
	end
	local listener = missListener
	if listener ~= nil then
		listener()
	end
end

local function period(ms: number, fallback: number): number
	if ms ~= ms or ms <= 0 then
		return fallback
	end
	return ms / 1000
end

local function platform(): MeterView.PlatformName
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Mobile"
	end
	if string.find(last.Name, "Gamepad") ~= nil then
		return "Console"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Mobile"
	end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Console"
	end
	return "PC"
end

local function inputName(input: InputObject): MeterView.InputName?
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.Space then
			return "Space"
		end
		if input.KeyCode == Enum.KeyCode.E then
			return "Place"
		end
		if input.KeyCode == Enum.KeyCode.K then
			return "Keep"
		end
		if input.KeyCode == Enum.KeyCode.X then
			return "Sell"
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		return "Click"
	elseif input.UserInputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(input.UserInputType.Name, "Gamepad") ~= nil then
		if input.KeyCode == Enum.KeyCode.ButtonA then
			return "ButtonA"
		end
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			return "ButtonR2"
		end
		if input.KeyCode == Enum.KeyCode.ButtonX then
			return "Place"
		end
		if input.KeyCode == Enum.KeyCode.ButtonY then
			return "Keep"
		end
		if input.KeyCode == Enum.KeyCode.ButtonB then
			return "Sell"
		end
	end
	return nil
end

-- Ignore a pre-menu reply even if it arrives after the menu closes.
local aimCycle = 0
local paused = false
local function requestToken()
	if HUDController.windowOpen() or os.clock() < state.nextPoll then
		return
	end
	Net.RequestToken.Fire(aimCycle)
	state.nextPoll = os.clock() + 1.5
end

local function applyToken(token: Token)
	state.token = token
	state.queued = nil
	state.phase = "Power"
	state.powerSent = false
	state.angleSent = false
	state.angleQueued = false
	state.flightStart = 0
	state.lockedSpeed = 0
	state.revealed = false
	state.catch = nil
	StoneRenderer.clear()
end

local function remember(creatureId: number)
	for _, id in state.indexIds do
		if id == creatureId then
			return
		end
	end
	table.insert(state.indexIds, creatureId)
end

local function readHeld(items: { WireItem }): { RevealView.Held }
	local held: { RevealView.Held } = {}
	for _, item in items do
		table.insert(held, {
			creatureId = item.creatureId,
			muts = item.muts,
			shiny = item.shiny,
			huge = item.huge,
			slot = item.slot,
			lake = item.lake,
		})
	end
	return held
end

local function lane(): (Vector3, Vector3)
	local player = Players.LocalPlayer
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	local plot = state.plotId
	if plot < 1 or plot > 8 then
		plot = 1
		if root ~= nil and root:IsA("BasePart") then
			plot = StoneRenderer.ownPlot(root.Position)
		end
	end
	return StoneRenderer.lane(plot)
end

local function sendAngle()
	local token = state.token
	if token == nil or state.angleSent then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local frozen = MeterView.afkFrozen(token.issuedAt, now, false)
	local _power, _angle, _powerZone, angleZone = MeterView.read(
		token.seed,
		period(token.powerPeriodMs, params.meterPowerPeriod),
		period(token.anglePeriodMs, params.meterAnglePeriod),
		token.issuedAt,
		now,
		false,
		frozen
	)
	state.flashText = MeterView.zoneLabel("angle", angleZone, frozen)
	state.flashHex = MeterView.zoneHex(angleZone, frozen)
	state.flashUntil = os.clock() + 0.7
	state.flightStart = now
	state.lockedSpeed = MeterView.flightSpeed(state.throwsDone, state.skipSpeed)
	state.angleSent = true
	state.angleQueued = false
	state.angleSentAt = os.clock()
	state.phase = "Await"
	state.lockedAngleZone = angleZone
	noteMiss(angleZone)
	if angleZone == "Perfect" then
		SoundController.cue("tingFifth")
	else
		SoundController.cue("click")
	end
	Net.LockAngle.Fire({
		tokenId = token.id,
	})
end

local function lock()
	local token = state.token
	if token == nil then
		return
	end
	if state.phase == "Power" and not state.powerSent then
		local now = Workspace:GetServerTimeNow()
		local frozen = MeterView.afkFrozen(token.issuedAt, now, false)
		local power, _angle, powerZone, _angleZone = MeterView.read(
			token.seed,
			period(token.powerPeriodMs, params.meterPowerPeriod),
			period(token.anglePeriodMs, params.meterAnglePeriod),
			token.issuedAt,
			now,
			frozen,
			false
		)
		state.lockedPower = power
		state.lockedPowerZone = powerZone
		noteMiss(powerZone)
		state.powerAuto = frozen
		state.flashText = MeterView.zoneLabel("power", powerZone, frozen)
		state.flashHex = MeterView.zoneHex(powerZone, frozen)
		state.flashUntil = os.clock() + 0.7
		state.powerSent = true
		state.powerSentAt = os.clock()
		state.firstCatch = Vfx.isFirstCatch(state.throwsDone)
		state.phase = "Angle"
		if powerZone == "Perfect" then
			CameraController.hitPause()
			SoundController.cue("ting")
		else
			SoundController.cue("click")
		end
		Net.LockPower.Fire({
			tokenId = token.id,
		})
		return
	end
	if state.phase == "Angle" and not state.angleSent then
		if os.clock() - state.powerSentAt < 0.05 then
			return
		end
		if not MeterView.angleReady(state.powerSentAt, os.clock()) then
			state.angleQueued = true
			return
		end
		sendAngle()
	end
end

local function press(input: MeterView.InputName)
	if HUDController.windowOpen() then
		return
	end
	if input == "SkipButton" then
		require(script.Parent.GoreController).fendFromStone()
	end
	if state.phase == "Boot" and input == "SkipButton" then
		state.nextPoll = 0
		requestToken()
		return
	end
	local intent =
		MeterView.intent(platform(), state.phase, input, RevealController.introPlaying(), StoneRenderer.slowing())
	if intent == "Lock" then
		lock()
	elseif intent == "SkipSlow" then
		StoneRenderer.skipSlow()
	elseif intent ~= nil then
		RevealController.handle(intent)
	end
end

local function showCatch(sample: StonePath.Sample)
	local catch = state.catch
	if catch == nil or state.revealed then
		return
	end
	state.revealed = true
	state.phase = "Reveal"
	local built = RevealController.show(
		catch.creatureId,
		catch.muts,
		catch.shiny,
		catch.huge,
		catch.oneInXLog,
		catch.autoPlaced,
		catch.sold,
		state.lakeId,
		sample.bestChain,
		state.slots,
		readHeld(ClientStore.get().inventory),
		state.indexIds,
		state.bucketCap,
		catch.turned
	)
	RevealController.setUid(catch.uid)
	if built.newIndex ~= nil then
		remember(catch.creatureId)
	end
	local creature = Creatures.byId[catch.creatureId]
	local tier = if creature ~= nil then creature.tier else "Common"
	local landed = StoneRenderer.getPose()
	local at = if landed ~= nil then landed.landing else Vector3.zero
	VfxController.playReveal(tier, at, catch.shiny, catch.huge, catch.muts, state.firstCatch, catch.turned)
end

local function renderHud()
	local ui = hud
	if ui == nil then
		return
	end
	local menu = HUDController.windowOpen()
	if menu ~= paused then
		paused = menu
		if menu then
			aimCycle = (aimCycle + 1) % 65536
			Net.CancelAim.Fire()
			state.queued = nil
			state.angleQueued = false
			if state.phase == "Await" then
				state.token = nil
			end
			if state.phase == "Power" or state.phase == "Angle" then
				state.phase = "Boot"
				state.token = nil
			end
		end
		state.nextPoll = 0
	end
	local token = state.token
	local now = Workspace:GetServerTimeNow()
	if
		token ~= nil
		and (state.phase == "Power" or state.phase == "Angle")
		and now - token.issuedAt > Presentation.tokenTtlSec
	then
		state.token = nil
		state.phase = "Boot"
		state.nextPoll = 0
		token = nil
	end
	if state.phase == "Boot" then
		requestToken()
	end
	if state.angleQueued and state.phase == "Angle" and MeterView.angleReady(state.powerSentAt, os.clock()) then
		sendAngle()
	end
	if
		state.phase == "Await"
		and state.angleSent
		and os.clock() - state.angleSentAt > 3
		and StoneRenderer.getPose() == nil
	then
		state.angleSent = false
		state.phase = if menu or state.token == nil then "Boot" else "Angle"
	end

	local aiming = state.phase == "Power" or state.phase == "Angle"
	local slowNow = StoneRenderer.slowing()
	CameraController.setMetering(MeterView.goreBlocked(state.phase))
	ui:step(
		HUDController.reduced(),
		HUDController.windowOpen(),
		RevealController.isOpen(),
		state.phase == "Boot" or aiming or (state.phase == "Flight" and slowNow)
	)
	ui:setAiming(aiming)
	ui:setAuto(if state.autoSkip == 1 then Strings.skip.autoOn else "")
	ui:setToast(if os.clock() < state.toastUntil then Strings.skip.faster else "")
	if slowNow ~= state.slowDuck then
		state.slowDuck = slowNow
		SoundController.duckReason("slow", slowNow)
	end
	if localPlayer ~= nil then
		localPlayer:SetAttribute(
			"SkipBusy",
			state.phase == "Flight" or state.phase == "Await" or state.phase == "Reveal"
		)
	end

	if token ~= nil and aiming then
		local powerFrozen = state.phase == "Angle" or MeterView.afkFrozen(token.issuedAt, now, state.powerSent)
		local angleFrozen = MeterView.afkFrozen(token.issuedAt, now, state.angleSent)
		local power, angle, powerZone, angleZone = MeterView.read(
			token.seed,
			period(token.powerPeriodMs, params.meterPowerPeriod),
			period(token.anglePeriodMs, params.meterAnglePeriod),
			token.issuedAt,
			now,
			powerFrozen,
			angleFrozen
		)
		if state.phase == "Angle" then
			power = state.lockedPower
			powerZone = state.lockedPowerZone
			powerFrozen = state.powerAuto
		end
		ui:setMeters(
			power,
			angle,
			MeterView.zoneHex(powerZone, powerFrozen),
			MeterView.zoneHex(angleZone, angleFrozen),
			MeterView.zoneLabel("angle", angleZone, angleFrozen)
		)
		if state.phase == "Power" then
			ui:setFlash(MeterView.zoneLabel("power", powerZone, powerFrozen), MeterView.zoneHex(powerZone, powerFrozen))
		elseif os.clock() < state.flashUntil then
			ui:setFlash(state.flashText, state.flashHex)
		else
			ui:setFlash("", Presentation.paper)
		end
	elseif os.clock() >= state.flashUntil then
		ui:setFlash("", Presentation.paper)
	end

	local stonePose = StoneRenderer.getPose()
	if state.phase == "Flight" or state.phase == "Reveal" then
		if stonePose ~= nil then
			local slow = StoneRenderer.slowing()
			ui:setFlight(
				MeterView.skipsText(stonePose.sample.skips),
				MeterView.chainText(stonePose.sample.chain),
				MeterView.luckText(state.luck),
				StonePath.zoneBanner(state.zoneId),
				VfxController.chainScale(stonePose.sample.chain, slow),
				stonePose.sample.chain >= Presentation.chainGold
			)
			if stonePose.sample.done and state.phase == "Flight" then
				showCatch(stonePose.sample)
			end
		end
	else
		ui:setFlight("", "", "", "", 1, false)
	end
end

local function onResult(result: {
	tokenId: number,
	landingStuds: number,
	events: { StonePath.WireBounce },
	zone: number,
	luck: number,
	slowMo: boolean,
	flightStart: number,
	catch: Catch,
})
	if state.playedToken == result.tokenId and (state.phase == "Flight" or state.phase == "Reveal") then
		return
	end
	state.playedToken = result.tokenId
	state.catch = result.catch
	local skips, perfects, chain = ThrowRead.tally(StonePath.trim(result.events))
	local store = ClientStore.get()
	ClientStore.commit(ClientStore.noteThrow(store, {
		luck = result.luck,
		skips = skips,
		perfects = perfects,
		chain = chain,
		zone = ThrowRead.zoneName(result.zone),
		lake = state.lakeId,
		surging = store.surging[state.lakeId] or 0,
		weather = store.weather,
	}))
	state.luck = result.luck
	state.zoneId = result.zone
	state.revealed = false
	local speed = state.lockedSpeed
	if speed <= 0 then
		speed = MeterView.flightSpeed(state.throwsDone, state.skipSpeed)
	end
	local startAt = state.flightStart
	if result.flightStart == result.flightStart and result.flightStart > 0 and result.flightStart < math.huge then
		startAt = result.flightStart
	elseif not state.angleSent or startAt <= 0 then
		startAt = Workspace:GetServerTimeNow()
	end
	local origin, forward = lane()
	local caught = Creatures.byId[result.catch.creatureId]
	local caughtTier = if caught ~= nil then caught.tier else "Common"
	if caughtTier == "Mythic" or caughtTier == "Secret" then
		CameraController.setOwnMoment(true)
	end
	StoneRenderer.arm(state.lockedAngleZone == "Plunk", ClientStore.get().stone)
	StoneRenderer.play(
		result.events,
		result.landingStuds,
		startAt,
		speed,
		CameraController.allows(result.slowMo),
		origin,
		forward
	)
	CameraController.beginThrow(result.slowMo)
	state.phase = "Flight"
end

function SkipController.phase(): string
	return state.phase
end

function SkipController.bindMiss(listener: () -> ())
	missListener = listener
end

function SkipController.applyCue(text: string, pulse: number, outline: boolean)
	local ui = hud
	if ui == nil then
		return
	end
	ui:setHint(text)
	ui:setPulse(pulse)
	ui:setOutline(outline)
end

function SkipController.init() end

function SkipController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	localPlayer = player
	ClientStore.subscribe(function(store)
		state.autoSkip = store.autoSkip
		state.skipSpeed = store.skipSpeed
		state.showStones = store.showStones ~= 0
		state.flashes = store.flashes
		state.shake = store.shake
		state.throwsDone = store.throwsDone
		state.lakeId = store.lake
		state.slots = store.slots
	end)
	local parent = player:WaitForChild("PlayerGui")
	hud = SkipHud.mount(parent, function()
		press("SkipButton")
	end)
	RevealController.onClosed(function()
		VfxController.settle()
		CameraController.endReveal()
		StoneRenderer.clear()
		local queued = state.queued
		state.queued = nil
		state.token = nil
		state.catch = nil
		if queued ~= nil then
			applyToken(queued)
		else
			state.phase = "Boot"
			state.nextPoll = 0
		end
	end)
	RevealController.onReplay(function()
		local lake = state.lakeId
		if lake < 1 or lake > 3 then
			lake = 1
		end
		Net.ClientMarker.Fire({ lake = lake })
		StoneRenderer.replay()
		CameraController.replay()
	end)
	trove:Add(Net.Token.On(function(token)
		if token.aimCycle ~= aimCycle or paused or HUDController.windowOpen() then
			return
		end
		local nextToken: Token = {
			id = token.id,
			seed = token.seed,
			powerPeriodMs = token.powerPeriodMs,
			anglePeriodMs = token.anglePeriodMs,
			issuedAt = token.issuedAt,
		}
		if state.phase == "Flight" or state.phase == "Reveal" or state.phase == "Await" then
			state.queued = nextToken
			return
		end
		applyToken(nextToken)
	end))
	trove:Add(Net.ThrowResult.On(function(result)
		onResult(result)
	end))
	trove:Add(Net.Snapshot.On(function(snapshot)
		local data = snapshot.data
		state.slots = data.slots
		state.lakeId = data.lake
		state.skipSpeed = data.skipSpeed
		state.autoSkip = data.autoSkip
		state.showStones = data.showStones ~= 0
		if not state.seenSnapshot then
			state.seenSnapshot = true
			state.prevThrows = data.throwsDone
		else
			if state.prevThrows < 10 and data.throwsDone >= 10 then
				state.toastUntil = os.clock() + 4
			end
			state.prevThrows = data.throwsDone
		end
		state.throwsDone = data.throwsDone
		if state.phase ~= "Await" and state.phase ~= "Flight" then
			local ids: { number } = {}
			for _, row in snapshot.index do
				table.insert(ids, row.creatureId)
			end
			state.indexIds = ids
		end
		state.plotId = snapshot.plotId
		state.bucketCap = snapshot.bucketCap
		state.clipCam = snapshot.clipCam
		state.flashes = snapshot.flashes
		state.shake = snapshot.shake
		state.numbers = snapshot.numbers
		state.passes = {
			autoSkip = snapshot.autoSkipPass,
			turbo = snapshot.turboPass,
			extraSlots = snapshot.extraSlotsPass,
			doubleOffline = snapshot.doubleOfflinePass,
			doubleCoins = snapshot.doubleCoinsPass,
			bigBucket = snapshot.bigBucketPass,
		}
		StoneRenderer.setContext(state.lakeId, state.showStones, state.flashes == 1)
	end))
	trove:Connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or HUDController.windowOpen() then
			return
		end
		local name = inputName(input)
		if name ~= nil then
			press(name)
		end
	end)
	trove:BindToRenderStep("SkipHud", Enum.RenderPriority.Camera.Value + 2, renderHud)
	Net.RequestSnapshot.Fire()
	local last = UserInputService:GetLastInputType()
	local device = "KBM"
	if last == Enum.UserInputType.Touch then
		device = "Touch"
	elseif string.find(last.Name, "Gamepad") ~= nil then
		device = "Gamepad"
	end
	Net.SessionHello.Fire({ platform = device })
	requestToken()
end

return SkipController
