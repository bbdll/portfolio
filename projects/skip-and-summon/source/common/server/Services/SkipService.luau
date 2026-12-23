--!strict

-- Tokens, live taps, the reward clock, and Auto Skip (GDD §2.2, §14.3, §14.5).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Notices = require(script.Parent.Parent.Config.Notices)
local Thresholds = require(script.Parent.Parent.Config.AntiCheat)
local AntiCheat = require(script.Parent.AntiCheat)
local ShopRules = require(script.Parent.Parent.ShopRules)
local DataService = require(script.Parent.DataService)
local OnboardingService = require(script.Parent.OnboardingService)
local PolicyGate = require(script.Parent.PolicyGate)
local RemoteIngress = require(script.Parent.RemoteIngress)
local Assist = require(script.Parent.Parent.Pipeline.Assist)
local CatchToAquarium = require(script.Parent.Parent.Pipeline.CatchToAquarium)
local LiveLuck = require(script.Parent.Parent.Pipeline.LiveLuck)
local Loadout = require(script.Parent.Parent.Pipeline.Loadout)
local MeterThrow = require(script.Parent.Parent.Pipeline.MeterThrow)
local Runner = require(script.Parent.Parent.Pipeline.Runner)
local ThrowDelivery = require(script.Parent.Parent.Pipeline.ThrowDelivery)
local TokenRules = require(script.Parent.Parent.Pipeline.TokenRules)
local Wire = require(script.Parent.Parent.Pipeline.Wire)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Launchers = require(ReplicatedStorage.Shared.Config.Launchers)
local Pipeline = require(ReplicatedStorage.Shared.Config.Pipeline)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Stones = require(ReplicatedStorage.Shared.Config.Stones)
local World = require(ReplicatedStorage.Shared.Config.World)
local Settings = require(script.Parent.Parent.Settings)
local MetricsMap = require(script.Parent.Parent.MetricsMap)
local Meter = require(ReplicatedStorage.Shared.Util.Meter)
local Net = require(ReplicatedStorage.Shared.Net.Server)
local TimeUtil = require(ReplicatedStorage.Shared.Util.TimeUtil)
local WorldClock = require(script.Parent.Parent.WorldClock)
local PetRules = require(script.Parent.Parent.PetRules)
local FunRules = require(script.Parent.Parent.FunRules)
local Night = require(ReplicatedStorage.Shared.Config.Night)
local Roll = require(ReplicatedStorage.Shared.Util.Roll)

local AFK_SEC = Pipeline.Skip.params.afkAutoLockSec
-- How soon Auto Skip looks again after a full bucket. Not a throw cadence.
local AUTO_BUCKET_RETRY_SEC = 1

export type Passes = {
	autoSkip: boolean,
	turbo: boolean,
	bigBucket: boolean,
	extraSlots: boolean,
	doubleOffline: boolean,
	doubleCoins: boolean,
}

export type ThrowNote = {
	chain: number,
	steps: number,
	zone: string,
	tier: string,
	perfect: boolean,
	perfectSteps: number,
	mutated: boolean,
	shiny: boolean,
	huge: boolean,
	creatureId: number,
	oneInXLog: number,
	muts: { number },
	previousChain: number,
	lakeId: number,
	quality: string?,
	throwIndex: number,
	tierIndex: number,
	auto: boolean,
	flightSec: number,
	freshLake: boolean,
	bloodMoon: boolean,
	turned: boolean,
	landingStuds: number,
	uid: number,
	plot: number,
	-- Bounce distances (studs from the dock) and sim times (ms), in order. Fun Pack target hits read these.
	bounceDist: { number }?,
	bounceMs: { number }?,
}

type Outcome = {
	ok: boolean,
	reason: string?,
	wire: Wire.WireThrow?,
	throwIndex: number?,
	tier: string?,
	perfectPower: boolean?,
	perfectAngle: boolean?,
	slowMo: boolean?,
	echo: Wire.WireEcho?,
	note: ThrowNote?,
	waitFor: number?,
	afterClaim: boolean?,
}

type Session = {
	clock: TokenRules.Clock,
	rng: Random,
	secretMisses: number,
	afkGen: number,
	autoGen: number,
	aimPaused: boolean,
	aimCycle: number,
	plot: number?,
	freshLake: boolean,
}

local NO_PASSES: Passes = {
	autoSkip = false,
	turbo = false,
	bigBucket = false,
	extraSlots = false,
	doubleOffline = false,
	doubleCoins = false,
}

local entitlementsListener: (Player) -> () = function(_player: Player) end

local sessions: { [Player]: Session } = {}
local entitlements: { [Player]: Passes } = {}
local weatherIdOf: () -> number = function()
	return 0
end
local lakeContext: (number) -> (number?, number?) = function(_lakeId: number)
	return nil, nil
end

local scheduleAuto: (Player) -> ()
local deliver: (Player, Outcome) -> ()
local runAuto: (Player) -> ()
local armAfk: (Player) -> ()

local SkipService = {}

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function passesOf(player: Player): Passes
	return entitlements[player] or NO_PASSES
end

local function sessionFor(player: Player): Session
	local session = sessions[player]
	if session == nil then
		session = {
			clock = TokenRules.newClock(),
			rng = Random.new(),
			secretMisses = 0,
			afkGen = 0,
			autoGen = 0,
			aimPaused = false,
			aimCycle = 0,
			plot = nil,
			freshLake = false,
		}
		sessions[player] = session
	end
	return session
end

type BoostSources = {
	goldenTide: boolean,
	serverLuck: boolean,
	friendMult: number,
	groupMult: number,
	adminServerLuck: number?,
	nightMult: number?,
}

-- BoostService replaces this. Until then a throw has no tide, server luck, friend, or group bonus.
local boostSources: (Player) -> BoostSources = function(_player: Player): BoostSources
	return {
		goldenTide = false,
		serverLuck = false,
		friendMult = 1,
		groupMult = 1,
	}
end

local throwListeners: { (Player, ThrowNote) -> () } = {}

local function weatherById(id: number)
	for _, def in World.weathers do
		if def.id == id then
			return def
		end
	end
	return World.weathers[1]
end

local function releaseOwned(player: Player, session: Session, tokenId: number)
	local token = session.clock.token
	if token ~= nil and token.id == tokenId then
		TokenRules.clear(session.clock)
	end
	DataService.releaseBucket(player, tokenId)
end

-- any: mutate returns the outcome table without a generic.
local function readOutcome(value: any): Outcome?
	if type(value) ~= "table" then
		return nil
	end
	return value :: Outcome
end

local function resolveThrow(
	player: Player,
	session: Session,
	-- any: the mutate callback hands over the live profile table.
	data: any,
	token: TokenRules.Token,
	intent: MeterThrow.Intent,
	goodGood: boolean,
	now: number,
	canPaid: boolean
): Outcome
	local stoneDef = Stones.byId[token.stoneId]
	local launcherDef = Launchers.byId[token.launcherId]
	local lakeDef = Lakes.byId[token.lakeId]
	if stoneDef == nil or launcherDef == nil or lakeDef == nil then
		TokenRules.clear(session.clock)
		DataService.releaseBucket(player, token.id)
		return { ok = false }
	end
	local weatherDef = weatherById(weatherIdOf())
	-- Night event multipliers stack on the weather (all 1, Tidebell 0, by day).
	local nightMods = WorldClock.nightMods(os.time())
	local surgingId, eventId = lakeContext(token.lakeId)
	local passes = passesOf(player)
	local throwIndex = data.Onboarding.ThrowsDone + 1
	local speed =
		TokenRules.flightSpeed(data.Onboarding.ThrowsDone, passes.turbo, Settings.read(data.Settings, "SkipSpeed"))
	local sources = boostSources(player)
	local previousChain = 0
	if type(data.Stats) == "table" and type(data.Stats.BestChain) == "number" then
		previousChain = data.Stats.BestChain
	end
	local result = Runner.run(player, "Skip", {
		meter = {
			seed = token.seed,
			powerPeriodSec = token.powerPeriodSec,
			anglePeriodSec = token.anglePeriodSec,
			issuedAt = token.issuedAt,
			goodGood = goodGood,
		},
		intent = intent,
		stone = {
			retention = stoneDef.retention,
			luck = stoneDef.luck * PetRules.luckMult(data, nightMods.night) * FunRules.luckMult(data),
			grip = stoneDef.grip,
		},
		launcher = {
			power = launcherDef.power * PetRules.powerMult(data),
			luck = launcherDef.luck,
		},
		lake = {
			length = lakeDef.length,
			id = lakeDef.id,
			luckCap = lakeDef.luckCap,
		},
		weather = {
			windMult = (weatherDef.windMult or 1) * nightMods.windMult,
			jitter = true,
		},
		rain = (weatherDef.mutationMult or 1) > 1,
		shinyMult = (weatherDef.shinyMult or 1) * nightMods.shinyMult,
		hugeMult = (weatherDef.hugeMult or 1) * nightMods.hugeMult,
		mutationMult = nightMods.mutationMult,
		nightMutationChance = nightMods.nightMutationChance,
		night = nightMods.night,
		secretPity = session.secretMisses >= Night.secretMisses,
		surgingId = surgingId,
		eventId = eventId,
		boosts = LiveLuck.boostInput(data, canPaid, {
			goldenTide = sources.goldenTide,
			serverLuck = sources.serverLuck,
			friendMult = sources.friendMult,
			groupMult = sources.groupMult,
			eventId = eventId,
			adminServerLuck = sources.adminServerLuck,
			nightMult = sources.nightMult,
		}),
		catch = {
			data = data,
			lakeId = token.lakeId,
			throwIndex = throwIndex,
			chain = { steps = 0, bestChain = 0 },
			weekId = TimeUtil.weekId(os.time()),
			bigBucket = passes.bigBucket,
			now = os.time(),
			eventId = eventId,
			goreSurge = WorldClock.goreSurge(os.time()),
		},
		rng = session.rng,
	})
	if result == nil then
		TokenRules.clear(session.clock)
		DataService.releaseBucket(player, token.id)
		return { ok = false }
	end
	if not result.roll.onboarding then
		local misses =
			Roll.nextSecretMisses(session.secretMisses, token.lakeId, nightMods.night, result.roll.creatureId)
		if (misses >= Night.secretMisses) ~= (session.secretMisses >= Night.secretMisses) then
			player:SetAttribute(Night.pityAttribute, misses >= Night.secretMisses)
		end
		session.secretMisses = misses
	end
	TokenRules.scheduleReward(session.clock, now, result.chain.steps, speed)
	TokenRules.clear(session.clock)
	DataService.releaseBucket(player, token.id)
	local rarity = Rarities.byTier[result.roll.tier]
	local chainView = {
		landingStuds = result.chain.landingStuds,
		zone = result.chain.zone,
		events = result.chain.events,
	}
	local echo: Wire.WireEcho? = nil
	if session.plot ~= nil and rarity ~= nil then
		echo = Wire.echo(session.plot, chainView, result.chain.reachFrac * 100, rarity.index)
	end
	local perfectPower = result.throwState.pQ >= 1
	local perfectAngle = result.throwState.aQ >= 1
	local muts = result.catchInfo.muts
	ShopRules.earnMoon(data, os.time(), result.chain.steps, muts)
	local quality: string? = nil
	local powerOk, powerZone = pcall(function()
		return Meter.powerZone(result.throwState.power)
	end)
	local angleOk, angleZone = pcall(function()
		return Meter.angleZone(result.throwState.angle)
	end)
	if powerOk and angleOk and type(powerZone) == "string" and type(angleZone) == "string" then
		quality = MetricsMap.throwQuality(powerZone, angleZone)
	end
	if not Assist.countsForBoards(throwIndex) then
		previousChain = result.chain.bestChain
	end
	local fresh = session.freshLake == true
	session.freshLake = false
	local flightSec = 0
	if speed > 0 then
		flightSec = TokenRules.flightSec(result.chain.steps) / speed
	end
	local bounceDist: { number } = {}
	local bounceMs: { number } = {}
	for _, event in result.chain.events do
		table.insert(bounceDist, event.distStuds)
		table.insert(bounceMs, event.tMs)
	end
	local owner = ThrowDelivery.owner(
		token.id,
		chainView,
		result.roll.luck,
		result.catchInfo,
		result.roll,
		perfectPower,
		perfectAngle,
		now
	)
	return {
		ok = true,
		wire = owner.wire,
		throwIndex = throwIndex,
		tier = owner.tier,
		perfectPower = owner.perfectPower,
		perfectAngle = owner.perfectAngle,
		slowMo = owner.slowMo,
		echo = echo,
		note = {
			chain = result.chain.bestChain,
			steps = result.chain.steps,
			zone = result.chain.zone,
			tier = result.roll.tier,
			perfect = perfectPower and perfectAngle,
			perfectSteps = result.chain.perfectSteps,
			mutated = #muts > 0,
			shiny = result.catchInfo.shiny,
			huge = result.catchInfo.huge,
			creatureId = result.catchInfo.creatureId,
			oneInXLog = result.catchInfo.oneInXLog,
			muts = muts,
			previousChain = previousChain,
			lakeId = token.lakeId,
			quality = quality,
			throwIndex = throwIndex,
			tierIndex = if rarity ~= nil then rarity.index else 1,
			auto = goodGood,
			flightSec = flightSec,
			freshLake = fresh,
			bloodMoon = eventId == 1,
			turned = result.catchInfo.turned == true,
			landingStuds = result.chain.landingStuds,
			uid = result.catchInfo.uid,
			plot = if session.plot ~= nil then session.plot else 0,
			bounceDist = bounceDist,
			bounceMs = bounceMs,
		},
	}
end

local function commitClaim(
	player: Player,
	session: Session,
	tokenId: number,
	canPaid: boolean,
	goodGood: boolean
): Outcome?
	local raw = DataService.mutate(player, function(data)
		local now = serverNow()
		local token, reason = TokenRules.revalidateClaim(session.clock, tokenId, now)
		if token == nil or token.powerArrivedAt == nil or token.angleArrivedAt == nil then
			DataService.releaseBucket(player, tokenId)
			return {
				ok = false,
				reason = if reason ~= nil then reason else "Missing",
				afterClaim = true,
			}
		end
		return resolveThrow(player, session, data, token, {
			powerAt = TokenRules.evalTime(token.issuedAt, token.powerArrivedAt),
			angleAt = TokenRules.evalTime(token.issuedAt, token.angleArrivedAt),
			powerAuto = token.powerAuto,
			angleAuto = token.angleAuto,
		}, goodGood, now, canPaid)
	end)
	if raw == nil then
		releaseOwned(player, session, tokenId)
		return nil
	end
	return readOutcome(raw)
end

function deliver(player: Player, outcome: Outcome)
	if player.Parent ~= Players then
		return
	end
	local cheat = if outcome.reason ~= nil
		then TokenRules.cheatReason(outcome.reason, outcome.afterClaim == true)
		else nil
	if cheat ~= nil then
		AntiCheat.flag(player, cheat)
	end
	if outcome.reason == "BucketFull" then
		Net.Notice.Fire(player, { code = Notices.BucketFull })
	end
	if not outcome.ok or outcome.wire == nil then
		return
	end
	Net.ThrowResult.Fire(player, outcome.wire)
	local PlayerSync = require(script.Parent.PlayerSync)
	PlayerSync.push(player)
	if outcome.echo ~= nil then
		Net.ThrowEcho.FireExcept(player, outcome.echo)
	end
	if outcome.note ~= nil then
		for _, listener in throwListeners do
			listener(player, outcome.note)
		end
	end
	if outcome.perfectPower ~= nil and outcome.perfectAngle ~= nil then
		AntiCheat.recordThrow(player, {
			perfectPower = outcome.perfectPower,
			perfectAngle = outcome.perfectAngle,
		})
	end
	if outcome.throwIndex == 1 then
		OnboardingService.step(player, 2)
		OnboardingService.step(player, 3)
		OnboardingService.step(player, 4)
	end
	if outcome.wire ~= nil and outcome.wire.catch.autoPlaced == true then
		OnboardingService.step(player, 5)
	end
	local rarity = if outcome.tier ~= nil then Rarities.byTier[outcome.tier] else nil
	if rarity ~= nil and rarity.index >= Rarities.byTier.Rare.index then
		OnboardingService.step(player, 7)
	end
	if rarity ~= nil and rarity.index >= Rarities.byTier.Epic.index then
		OnboardingService.notePrompt(player)
	end
	if rarity ~= nil and rarity.index >= Rarities.byTier.Legendary.index then
		OnboardingService.step(player, 12)
	end
	if outcome.slowMo == true and outcome.note ~= nil then
		local trigger = "Rarity"
		if outcome.note.steps >= Pipeline.Skip.params.slowMoBounces then
			trigger = "Bounces"
		elseif outcome.note.chain >= Pipeline.Skip.params.slowMoChain then
			trigger = "Chain"
		end
		local Metrics = require(script.Parent.Metrics)
		Metrics.slowMo(player, trigger)
	end
	scheduleAuto(player)
end

function armAfk(player: Player)
	local session = sessions[player]
	if session == nil then
		return
	end
	session.afkGen += 1
	local gen = session.afkGen
	local function finish()
		if session.afkGen ~= gen or sessions[player] ~= session or player.Parent ~= Players then
			return
		end
		local claimedId = 0
		local raw = DataService.mutate(player, function(_data)
			local now = serverNow()
			if not TokenRules.hasLive(session.clock, now) then
				return { ok = false, reason = "Expired" }
			end
			local token, _power, angle = TokenRules.tryAutoLock(session.clock, now)
			if token == nil or angle == nil or token.powerArrivedAt == nil then
				local current = session.clock.token
				if current == nil or current.resolving or current.powerArrivedAt == nil then
					return { ok = false }
				end
				local readyAt =
					math.max(session.clock.nextRewardAt, current.powerArrivedAt + Thresholds.lockAngleMinGapSec)
				return {
					ok = false,
					waitFor = math.max(Thresholds.lockAngleMinGapSec, readyAt - now),
				}
			end
			claimedId = token.id
			DataService.holdBucket(player, token.id, math.huge)
			return { ok = true, throwIndex = token.id }
		end)
		if session.afkGen ~= gen or sessions[player] ~= session or player.Parent ~= Players then
			if claimedId ~= 0 then
				releaseOwned(player, session, claimedId)
			end
			return
		end
		local outcome = readOutcome(raw)
		if raw == nil then
			if claimedId ~= 0 then
				releaseOwned(player, session, claimedId)
			end
			return
		end
		if outcome == nil then
			return
		end
		if outcome.waitFor ~= nil and outcome.waitFor > 0 and session.afkGen == gen then
			task.delay(outcome.waitFor, finish)
			return
		end
		if outcome.reason == "Expired" then
			scheduleAuto(player)
			return
		end
		if not outcome.ok or outcome.throwIndex == nil then
			return
		end
		local canPaid = PolicyGate.canReceivePaidLuck(player)
		if session.afkGen ~= gen or sessions[player] ~= session or player.Parent ~= Players then
			releaseOwned(player, session, outcome.throwIndex)
			return
		end
		local committed = commitClaim(player, session, outcome.throwIndex, canPaid, false)
		if committed ~= nil and committed.ok then
			deliver(player, committed)
		elseif committed ~= nil and committed.reason == "Expired" then
			scheduleAuto(player)
		end
	end
	task.delay(AFK_SEC, finish)
end

function scheduleAuto(player: Player)
	local session = sessionFor(player)
	session.autoGen += 1
	local gen = session.autoGen
	local passes = passesOf(player)
	if session.aimPaused or not passes.autoSkip or not DataService.isReady(player) then
		return
	end
	local view = DataService.view(player)
	if view == nil or Settings.read(view.Settings, "AutoSkip") ~= 1 then
		return
	end
	local delaySec = math.max(0, session.clock.nextRewardAt - serverNow())
	task.delay(delaySec, function()
		if session.autoGen ~= gen or sessions[player] ~= session or player.Parent ~= Players then
			return
		end
		runAuto(player)
	end)
end

function runAuto(player: Player)
	local session = sessions[player]
	if session == nil or player.Parent ~= Players then
		return
	end
	local passes = passesOf(player)
	if not passes.autoSkip then
		return
	end
	local now = serverNow()
	if now < session.clock.nextRewardAt then
		scheduleAuto(player)
		return
	end
	local canPaid = PolicyGate.canReceivePaidLuck(player)
	if player.Parent ~= Players or sessions[player] ~= session then
		return
	end
	local gen = session.autoGen
	local issuedId = 0
	local raw = DataService.mutate(player, function(data)
		local issuedAt = serverNow()
		if session.aimPaused or Settings.read(data.Settings, "AutoSkip") ~= 1 then
			return { ok = false }
		end
		local blocked = TokenRules.blockIssue(session.clock, issuedAt)
		if blocked ~= nil then
			return { ok = false, reason = blocked }
		end
		local held = DataService.bucketReserved(player, issuedAt)
		local ready, _sale = CatchToAquarium.prepareForToken(data, passes.bigBucket, held)
		if not ready then
			return { ok = false, reason = "BucketFull" }
		end
		local throwIndex = data.Onboarding.ThrowsDone + 1
		local stoneDef = Stones.byId[data.Gear.Stone]
		local launcherDef = Launchers.byId[data.Gear.Launcher]
		local lakeDef = Lakes.byId[data.Lakes.Current]
		if stoneDef == nil or launcherDef == nil or lakeDef == nil then
			return { ok = false }
		end
		local powerPeriod, anglePeriod = TokenRules.periods(launcherDef.steadiness, throwIndex)
		local token, reason = TokenRules.tryIssue(session.clock, {
			now = issuedAt,
			bucketFree = true,
			seed = session.rng:NextInteger(0, 65535),
			powerPeriodSec = powerPeriod,
			anglePeriodSec = anglePeriod,
			stoneId = stoneDef.id,
			launcherId = launcherDef.id,
			lakeId = lakeDef.id,
		})
		if token == nil then
			return { ok = false, reason = reason }
		end
		issuedId = token.id
		token.resolving = true
		DataService.holdBucket(player, token.id, token.issuedAt + Thresholds.tokenTtlSec)
		return resolveThrow(player, session, data, token, {
			powerAt = issuedAt,
			angleAt = issuedAt,
			powerAuto = true,
			angleAuto = true,
		}, true, issuedAt, canPaid)
	end)
	if raw == nil and issuedId ~= 0 then
		releaseOwned(player, session, issuedId)
		return
	end
	local outcome = readOutcome(raw)
	if outcome == nil then
		return
	end
	if outcome.reason == "BucketFull" and session.autoGen == gen and sessions[player] == session then
		task.delay(AUTO_BUCKET_RETRY_SEC, function()
			if session.autoGen == gen and sessions[player] == session and player.Parent == Players then
				runAuto(player)
			end
		end)
		return
	end
	deliver(player, outcome)
end

-- Issues one token when the bucket and the reward clock allow it. Does not move nextRewardAt.
function SkipService.issueToken(player: Player): boolean
	local session = sessionFor(player)
	session.autoGen += 1
	local passes = passesOf(player)
	local issuedId = 0
	local sold = false
	local raw = DataService.mutate(player, function(data)
		session.aimPaused = false
		local now = serverNow()
		local blocked = TokenRules.blockIssue(session.clock, now)
		if blocked ~= nil then
			return { ok = false, reason = blocked }
		end
		local held = DataService.bucketReserved(player, now)
		local ready, sale = CatchToAquarium.prepareForToken(data, passes.bigBucket, held)
		sold = sale ~= nil
		if not ready then
			return { ok = false, reason = "BucketFull" }
		end
		local stoneDef = Stones.byId[data.Gear.Stone]
		local launcherDef = Launchers.byId[data.Gear.Launcher]
		local lakeDef = Lakes.byId[data.Lakes.Current]
		if stoneDef == nil or launcherDef == nil or lakeDef == nil then
			return { ok = false }
		end
		local throwIndex = data.Onboarding.ThrowsDone + 1
		local powerPeriod, anglePeriod = TokenRules.periods(launcherDef.steadiness, throwIndex)
		local token, reason = TokenRules.tryIssue(session.clock, {
			now = now,
			bucketFree = true,
			seed = session.rng:NextInteger(0, 65535),
			powerPeriodSec = powerPeriod,
			anglePeriodSec = anglePeriod,
			stoneId = stoneDef.id,
			launcherId = launcherDef.id,
			lakeId = lakeDef.id,
		})
		if token == nil then
			return { ok = false, reason = reason }
		end
		issuedId = token.id
		DataService.holdBucket(player, token.id, token.issuedAt + Thresholds.tokenTtlSec)
		return {
			ok = true,
			wire = {
				tokenId = token.id,
				landingStuds = 0,
				events = {},
				zone = 1,
				luck = 0,
				catch = {
					uid = 0,
					creatureId = 0,
					muts = {},
					shiny = false,
					huge = false,
					oneInXLog = 0,
					autoPlaced = false,
					sold = false,
					turned = false,
				},
				slowMo = false,
			},
			throwIndex = token.id,
		}
	end)
	if raw == nil and issuedId ~= 0 then
		releaseOwned(player, session, issuedId)
		return false
	end
	if sold and raw ~= nil then
		require(script.Parent.PlayerSync).push(player)
	end
	local outcome = readOutcome(raw)
	if outcome == nil or not outcome.ok or outcome.wire == nil then
		local reason = if outcome ~= nil then outcome.reason else nil
		if reason == "BucketFull" and player.Parent == Players then
			Net.Notice.Fire(player, { code = Notices.BucketFull })
		end
		if reason ~= "LiveToken" then
			scheduleAuto(player)
		end
		return false
	end
	local tokenId = outcome.throwIndex or 0
	local issued = session.clock.token
	if issued == nil or player.Parent ~= Players then
		if issued ~= nil then
			releaseOwned(player, session, issued.id)
		end
		return false
	end
	Net.Token.Fire(player, {
		aimCycle = session.aimCycle,
		id = issued.id,
		seed = issued.seed,
		powerPeriodMs = TokenRules.periodMs(issued.powerPeriodSec),
		anglePeriodMs = TokenRules.periodMs(issued.anglePeriodSec),
		issuedAt = issued.issuedAt,
	})
	armAfk(player)
	return tokenId > 0
end

-- Scores the power bar from the server clock. The client does not send a timestamp.
function SkipService.onLockPower(player: Player, tokenId: number)
	local now = serverNow()
	local session = sessionFor(player)
	local raw = DataService.mutate(player, function(_data)
		local _sample, reason = TokenRules.tryLockPower(session.clock, tokenId, now)
		if reason ~= nil then
			return { ok = false, reason = reason }
		end
		return { ok = true, throwIndex = tokenId }
	end)
	local outcome = readOutcome(raw)
	if outcome == nil then
		return
	end
	if outcome.ok then
		if tokenId == 1 then
			OnboardingService.step(player, 2)
		end
		return
	end
	deliver(player, outcome)
end

-- Claims the token under the lock, reads the cached policy, then commits. No PolicyService yield in between.
function SkipService.onLockAngle(player: Player, tokenId: number)
	local arrived = serverNow()
	local session = sessionFor(player)
	local claimed = false
	local raw = DataService.mutate(player, function(_data)
		local sample, reason = TokenRules.tryLockAngle(session.clock, tokenId, arrived)
		if sample == nil then
			return { ok = false, reason = reason }
		end
		claimed = true
		DataService.holdBucket(player, tokenId, math.huge)
		return { ok = true, throwIndex = tokenId }
	end)
	if player.Parent ~= Players or sessions[player] ~= session then
		if claimed then
			releaseOwned(player, session, tokenId)
		end
		return
	end
	local claim = readOutcome(raw)
	if raw == nil then
		if claimed then
			releaseOwned(player, session, tokenId)
		end
		return
	end
	if claim == nil or not claim.ok then
		if claim ~= nil then
			deliver(player, claim)
		end
		return
	end
	local canPaid = PolicyGate.canReceivePaidLuck(player)
	if player.Parent ~= Players or sessions[player] ~= session then
		releaseOwned(player, session, tokenId)
		return
	end
	local outcome = commitClaim(player, session, tokenId, canPaid, false)
	if outcome ~= nil then
		deliver(player, outcome)
	end
end

-- Pass cache. GamepassService fills this in. Missing callers must pass every flag.
function SkipService.setEntitlements(player: Player, passes: Passes)
	entitlements[player] = {
		autoSkip = passes.autoSkip,
		turbo = passes.turbo,
		bigBucket = passes.bigBucket,
		extraSlots = passes.extraSlots == true,
		doubleOffline = passes.doubleOffline == true,
		doubleCoins = passes.doubleCoins == true,
	}
	if DataService.isReady(player) then
		scheduleAuto(player)
	end
	entitlementsListener(player)
end

-- True after setEntitlements. Until then, logout snapshots stand in for the 2× Coins pass.
function SkipService.hasEntitlements(player: Player): boolean
	return entitlements[player] ~= nil
end

-- Cached passes, or all false when GamepassService has not reported yet.
function SkipService.passes(player: Player): Passes
	return passesOf(player)
end

-- AquariumService grants the +6 slots when the cache updates.
function SkipService.onEntitlements(listener: (Player) -> ())
	entitlementsListener = listener
end

-- Plot assigned by PlotService. Nil until then, so tank updates wait.
function SkipService.plotOf(player: Player): number?
	local session = sessions[player]
	if session == nil then
		return nil
	end
	return session.plot
end

-- True while a throw token is open, from issue until the result is committed.
function SkipService.hasOpenToken(player: Player): boolean
	local session = sessions[player]
	if session == nil then
		return false
	end
	return TokenRules.hasLive(session.clock, serverNow())
end

-- True from the commit until nextRewardAt, and while a token is still live.
function SkipService.isFlying(player: Player): boolean
	local session = sessions[player]
	if session == nil then
		return false
	end
	return Loadout.midFlight(session.clock, serverNow())
end

function SkipService.noteLake(player: Player)
	local session = sessions[player]
	if session ~= nil then
		session.freshLake = true
	end
end

function SkipService.setPlot(player: Player, plot: number)
	sessionFor(player).plot = plot
end

function SkipService.setWeatherId(fn: () -> number)
	weatherIdOf = fn
end

function SkipService.setLakeContext(fn: (number) -> (number?, number?))
	lakeContext = fn
end

-- Golden Tide, Server Luck, friend luck, and the group perk for the next throw.
function SkipService.setBoostSources(fn: (Player) -> BoostSources)
	boostSources = fn
end

-- Quest, tide, banners, and boards subscribe here. The throw is already committed.
function SkipService.onThrow(listener: (Player, ThrowNote) -> ())
	table.insert(throwListeners, listener)
end

-- Starts or stops the Good/Good scheduler from the current setting and pass.
function SkipService.scheduleAuto(player: Player)
	scheduleAuto(player)
end

function SkipService.init()
	RemoteIngress.bind("CancelAim", function(player: Player)
		local session = sessionFor(player)
		DataService.mutate(player, function()
			session.aimPaused = true
			session.autoGen += 1
			local id = TokenRules.cancelAim(session.clock)
			if id then
				session.afkGen += 1
				DataService.releaseBucket(player, id)
			end
		end)
	end)
	RemoteIngress.bind("RequestToken", function(player: Player, cycle: number)
		sessionFor(player).aimCycle = cycle
		SkipService.issueToken(player)
	end)
	RemoteIngress.bind("LockPower", function(player: Player, value: any)
		SkipService.onLockPower(player, value.tokenId)
	end)
	RemoteIngress.bind("LockAngle", function(player: Player, value: any)
		SkipService.onLockAngle(player, value.tokenId)
	end)
	RemoteIngress.bind("LockCreature", function(player: Player, value: any)
		if DataService.lockCreature(player, value.uid, value.locked) then
			require(script.Parent.PlayerSync).push(player)
		end
	end)
end

function SkipService.start()
	DataService.onReady(function(player)
		scheduleAuto(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session ~= nil then
			session.afkGen += 1
			session.autoGen += 1
		end
		sessions[player] = nil
		entitlements[player] = nil
		DataService.releaseBucket(player)
	end)
end

return SkipService
