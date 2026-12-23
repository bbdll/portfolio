--!strict

-- Ripplejaw, turns, predation, and the one-time dock beat. One 4 Hz loop. Timelines use task.delay.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Gore = require(ReplicatedStorage.Shared.Config.Gore)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local GoreRules = require(script.Parent.Parent.GoreRules)
local PlotLayout = require(script.Parent.Parent.PlotLayout)
local Settings = require(script.Parent.Parent.Settings)
local TankRate = require(script.Parent.Parent.TankRate)
local WorldClock = require(script.Parent.Parent.WorldClock)
local AquariumService = require(script.Parent.AquariumService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Metrics = require(script.Parent.Metrics)
local RemoteIngress = require(script.Parent.RemoteIngress)
local SkipService = require(script.Parent.SkipService)

local GROUP = "Players"

type GoreKind = "Turn" | "Prey" | "Telegraph" | "Grab" | "Respawn" | "Fended" | "Predation" | "Yawn"

type HookArm = {
	revealAt: number,
	uid: number,
	placedAt: number?,
	dismissedAt: number?,
	fired: boolean,
	gen: number,
}

type Mem = {
	joinedAt: number,
	lastGrabAt: number,
	grabTimes: { number },
	immuneUntil: number,
	phase: string,
	windowStart: number,
	windowGen: number,
	grabGen: number,
	padGen: number,
	scripted: boolean,
	hits: { boolean },
	nonces: { [number]: boolean },
	seed: number,
	hook: HookArm?,
	toadUid: number,
	toadSpecies: number,
	yawned: boolean,
	root: BasePart?,
	charConn: RBXScriptConnection?,
	descConn: RBXScriptConnection?,
	query: GoreRules.RippleQuery,
	here: GoreRules.Point,
	splash: GoreRules.Point,
}

local GoreService = {}

local rng = Random.new()
local roster: { Player } = {}
local memory: { [Player]: Mem } = {}
local zones: { BasePart } = {}
local nextPred: { number } = {}

local function nextSeed(): number
	local unit = rng:NextNumber(0, 2147483646)
	if unit ~= unit or unit < 0 then
		return 0
	end
	return math.floor(unit)
end

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function ensure(player: Player): Mem
	local mem = memory[player]
	if mem ~= nil then
		return mem
	end
	mem = {
		joinedAt = os.clock(),
		lastGrabAt = 0,
		grabTimes = {},
		immuneUntil = 0,
		phase = "idle",
		windowStart = 0,
		windowGen = 0,
		grabGen = 0,
		padGen = 0,
		scripted = false,
		hits = { false, false, false },
		nonces = {},
		seed = 0,
		hook = nil,
		toadUid = 0,
		toadSpecies = 0,
		yawned = false,
		root = nil,
		charConn = nil,
		descConn = nil,
		query = {
			causeIsSelf = true,
			scripted = false,
			enabled = true,
			ripplejaw = true,
			tokenOpen = false,
			now = 0,
			immuneUntil = 0,
			joinedAt = 0,
			lastGrabAt = 0,
			grabsInWindow = 0,
			bloodMoon = false,
			autoSkip = false,
			onDock = false,
			inSafe = false,
			inZone = false,
		},
		here = { x = 0, y = 0, z = 0 },
		splash = { x = 0, y = 0, z = 0 },
	}
	memory[player] = mem
	return mem
end

local function sendGore(kind: GoreKind, player: Player, creatureId: number, seed: number)
	local plot = SkipService.plotOf(player) or 0
	if plot < 0 then
		plot = 0
	elseif plot > PlotLayout.plots then
		plot = PlotLayout.plots
	end
	local species = math.floor(creatureId)
	if species < 0 then
		species = 0
	elseif species > 65535 then
		species = 65535
	end
	local userId = player.UserId
	if not finite(userId) or userId < 0 then
		return
	end
	local at = Workspace:GetServerTimeNow()
	if not finite(at) or at < 0 then
		at = 0
	end
	Net.GoreEvent.Fire(player, {
		kind = kind,
		userId = userId,
		creatureId = species,
		seed = seed,
		at = at,
		plotId = plot,
	})
end

local function hitCount(mem: Mem): number
	local count = 0
	for index = 1, Gore.fend.rings do
		if mem.hits[index] == true then
			count += 1
		end
	end
	return count
end

local function refreshZones()
	table.clear(zones)
	for _, inst in CollectionService:GetTagged("MurkyWater") do
		-- ViewportFrame copies keep tags; only parts in the world count as zones.
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			table.insert(zones, inst)
		end
	end
end

local function zoneContains(point: GoreRules.Point): boolean
	if #zones > 0 then
		local world = Vector3.new(point.x, point.y, point.z)
		for _, part in zones do
			if part.Parent ~= nil then
				local localPos = part.CFrame:PointToObjectSpace(world)
				local half = part.Size * 0.5
				if
					math.abs(localPos.X) <= half.X
					and math.abs(localPos.Y) <= half.Y
					and math.abs(localPos.Z) <= half.Z
				then
					return true
				end
			end
		end
		return false
	end
	return GoreRules.inMurkyFallback(point)
end

local function livingRoot(player: Player, mem: Mem): BasePart?
	local root = mem.root
	if root ~= nil and root.Parent ~= nil then
		return root
	end
	local character = player.Character
	if character == nil then
		mem.root = nil
		return nil
	end
	local found = character:FindFirstChild("HumanoidRootPart")
	if found ~= nil and found:IsA("BasePart") then
		mem.root = found
		return found
	end
	return nil
end

local function readHere(player: Player, mem: Mem)
	local root = livingRoot(player, mem)
	if root == nil then
		return false
	end
	local pos = root.Position
	mem.here.x = pos.X
	mem.here.y = pos.Y
	mem.here.z = pos.Z
	return true
end

local function fillQuery(player: Player, mem: Mem, blood: boolean)
	local data = DataService.view(player)
	local query = mem.query
	query.causeIsSelf = true
	query.scripted = false
	query.enabled = Gore.flags.enabled
	query.ripplejaw = Gore.flags.ripplejaw
	query.tokenOpen = SkipService.hasOpenToken(player)
	query.now = os.clock()
	query.immuneUntil = mem.immuneUntil
	query.joinedAt = mem.joinedAt
	query.lastGrabAt = mem.lastGrabAt
	query.grabsInWindow = GoreRules.countRecent(mem.grabTimes, query.now, Gore.ripplejaw.grabWindowSec)
	query.bloodMoon = blood
	query.autoSkip = data ~= nil and Settings.read(data.Settings, "AutoSkip") == 1
	query.onDock = GoreRules.onDock(mem.here)
	query.inSafe = GoreRules.inSafe(mem.here)
	query.inZone = true
end

local function zeroAssembly(character: Model)
	for _, inst in character:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.AssemblyLinearVelocity = Vector3.zero
			inst.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function rootPastPad(root: BasePart, x: number, y: number, z: number): boolean
	local dx = root.Position.X - x
	local dy = root.Position.Y - y
	local dz = root.Position.Z - z
	local limit = Gore.safe.dockRadius * Gore.safe.dockRadius
	return dx * dx + dy * dy + dz * dz > limit
end

-- Puts the character on the plot pad for this grab. A newer grab stops the move.
local function moveToPad(player: Player, mem: Mem, gen: number): boolean
	if mem.grabGen ~= gen or player.Parent == nil then
		return true
	end
	local plot = SkipService.plotOf(player)
	local character = player.Character
	if plot == nil or character == nil then
		return false
	end
	local x, y, z = PlotLayout.spawn(plot)
	local pad = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z + 8))
	zeroAssembly(character)
	character:PivotTo(pad)
	zeroAssembly(character)
	local root = livingRoot(player, mem)
	if root == nil or rootPastPad(root, x, y, z) then
		return false
	end
	return true
end

local function finishRespawn(player: Player, mem: Mem)
	if mem.phase ~= "grab" or player.Parent == nil then
		return
	end
	local gen = mem.grabGen
	local missing = player.Character == nil or SkipService.plotOf(player) == nil
	local placed = false
	if not missing then
		placed = moveToPad(player, mem, gen)
	end
	mem.immuneUntil = os.clock() + Gore.ripplejaw.immunitySec
	mem.phase = "idle"
	sendGore("Respawn", player, 0, mem.seed)
	if placed then
		mem.padGen = 0
		return
	end
	mem.padGen = gen
	task.delay(Gore.pollSec, function()
		if mem.grabGen ~= gen or player.Parent == nil then
			return
		end
		if moveToPad(player, mem, gen) then
			mem.padGen = 0
			return
		end
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		local ready = character ~= nil and SkipService.plotOf(player) ~= nil and root ~= nil and root:IsA("BasePart")
		-- The extra PivotTo already ran. A missing character or root stays pending for CharacterAdded.
		if ready then
			mem.padGen = 0
		end
	end)
end

local function abortWindow(mem: Mem)
	if mem.phase ~= "window" then
		return
	end
	mem.phase = "idle"
	mem.windowGen += 1
end

local function grantFend(player: Player, mem: Mem)
	if mem.phase ~= "window" or mem.scripted then
		return
	end
	if SkipService.hasOpenToken(player) then
		abortWindow(mem)
		return
	end
	local gen = mem.windowGen
	mem.phase = "commit"
	local dayId = math.floor(os.time() / 86400)
	local coinsPass = SkipService.passes(player).doubleCoins
	local paid = DataService.mutate(player, function(data)
		if SkipService.hasOpenToken(player) then
			return "token"
		end
		local gore = data.Gore
		local rate = TankRate.perSec(data, coinsPass, 1)
		local coins, startAt, nextCount = GoreRules.fendCoins(rate, gore.FendRewardsHour, gore.FendHourStart, os.time())
		local granted = 0
		if coins > 0 and EconomyService.creditCoins(data, coins, "Fend", "Ripplejaw") then
			granted = coins
			gore.FendHourStart = startAt
			gore.FendRewardsHour = nextCount
		elseif coins == 0 then
			gore.FendHourStart = startAt
			gore.FendRewardsHour = nextCount
		end
		gore.Fends += 1
		GoreRules.takeJawbeads(gore, Gore.jawbeads.perFend, dayId, Gore.flags.jawbeads)
		return granted
	end)
	if mem.windowGen ~= gen or player.Parent == nil then
		return
	end
	if paid == "token" then
		mem.phase = "idle"
		mem.windowGen += 1
		return
	end
	local saved = paid ~= nil
	mem.phase = GoreRules.phaseAfterFend(saved)
	if not saved then
		task.delay(Gore.pollSec, function()
			if mem.windowGen == gen and mem.phase == "window" and player.Parent ~= nil then
				grantFend(player, mem)
			end
		end)
		return
	end
	mem.windowGen += 1
	sendGore("Fended", player, 0, mem.seed)
	Metrics.gore(player, "RippleFended", 1)
	if type(paid) == "number" and paid > 0 then
		local PlayerSync = require(script.Parent.PlayerSync)
		PlayerSync.push(player)
	end
end

local function beginGrab(player: Player, mem: Mem)
	if mem.phase == "grab" then
		return
	end
	mem.phase = "grab"
	mem.windowGen += 1
	local now = os.clock()
	GoreRules.noteGrab(mem.grabTimes, now, Gore.ripplejaw.grabWindowSec)
	mem.lastGrabAt = now
	DataService.mutate(player, function(data)
		data.Gore.Grabs += 1
		return true
	end)
	sendGore("Grab", player, 0, mem.seed)
	Metrics.gore(player, "RippleGrab", 1)
	mem.grabGen += 1
	local gen = mem.grabGen
	task.delay(Gore.timeline.respawnMs / 1000, function()
		if mem.grabGen ~= gen then
			return
		end
		finishRespawn(player, mem)
	end)
end

local function resolveWindow(player: Player, mem: Mem, gen: number, scripted: boolean)
	if mem.windowGen ~= gen or mem.phase ~= "window" or player.Parent == nil then
		return
	end
	local action = GoreRules.windowAction(scripted, SkipService.hasOpenToken(player), hitCount(mem))
	if action == "hold" then
		task.delay(Gore.pollSec, function()
			resolveWindow(player, mem, gen, scripted)
		end)
		return
	end
	if action == "abort" then
		abortWindow(mem)
		return
	end
	if action == "pay" then
		grantFend(player, mem)
		return
	end
	beginGrab(player, mem)
end

local function openWindow(player: Player, mem: Mem, scripted: boolean, creatureId: number): boolean
	if mem.phase ~= "idle" then
		return false
	end
	mem.phase = "window"
	mem.scripted = scripted
	mem.windowStart = os.clock()
	mem.seed = nextSeed()
	for index = 1, Gore.fend.rings do
		mem.hits[index] = false
	end
	table.clear(mem.nonces)
	mem.windowGen += 1
	local gen = mem.windowGen
	sendGore("Telegraph", player, creatureId, mem.seed)
	Metrics.gore(player, "RippleTelegraph", 1)
	task.delay(Gore.fend.windowSec, function()
		resolveWindow(player, mem, gen, scripted)
	end)
	return true
end

local function tryScripted(player: Player, mem: Mem)
	local hook = mem.hook
	if hook == nil or hook.fired or player.Parent == nil then
		return
	end
	if not DataService.isReady(player) then
		task.delay(Gore.pollSec, function()
			tryScripted(player, mem)
		end)
		return
	end
	local data = DataService.view(player)
	if data == nil or data.Gore.HookSeen == true then
		hook.fired = true
		return
	end
	local block = GoreRules.scriptedBlock(Gore.flags.enabled, Gore.flags.hook, SkipService.hasOpenToken(player))
	if block == "token" or mem.phase ~= "idle" then
		task.delay(Gore.pollSec, function()
			tryScripted(player, mem)
		end)
		return
	end
	if block ~= nil then
		hook.fired = true
		return
	end
	local opened = openWindow(player, mem, true, 0)
	if not GoreRules.saveHookSeen(opened) then
		task.delay(Gore.pollSec, function()
			tryScripted(player, mem)
		end)
		return
	end
	hook.fired = true
	Metrics.gore(player, "HookShown", 1)
	local function saveSeen()
		if player.Parent == nil or mem.hook ~= hook then
			return
		end
		local wrote = DataService.mutate(player, function(profile)
			if profile.Gore.HookSeen == true then
				return false
			end
			profile.Gore.HookSeen = true
			return true
		end)
		if wrote == nil then
			task.delay(Gore.pollSec, function()
				saveSeen()
			end)
		end
	end
	saveSeen()
end

local function armDismiss(player: Player, mem: Mem)
	local hook = mem.hook
	if hook == nil or hook.fired or hook.dismissedAt ~= nil then
		return
	end
	hook.dismissedAt = os.clock()
	hook.gen += 1
	local gen = hook.gen
	task.delay(Gore.hook.afterDismissSec, function()
		if mem.hook ~= hook or hook.gen ~= gen or hook.fired then
			return
		end
		tryScripted(player, mem)
	end)
end

local function armPlace(player: Player, mem: Mem)
	local hook = mem.hook
	if hook == nil or hook.fired or hook.placedAt ~= nil then
		return
	end
	hook.placedAt = os.clock()
	hook.gen += 1
	local gen = hook.gen
	task.delay(Gore.hook.afterDismissSec, function()
		if mem.hook ~= hook or hook.gen ~= gen or hook.fired then
			return
		end
		tryScripted(player, mem)
	end)
end

local function tryZone(player: Player, mem: Mem, blood: boolean)
	if mem.phase ~= "idle" or not Gore.flags.enabled or not Gore.flags.ripplejaw then
		return
	end
	if not readHere(player, mem) then
		return
	end
	if not zoneContains(mem.here) then
		return
	end
	if DataService.view(player) == nil then
		return
	end
	fillQuery(player, mem, blood)
	if GoreRules.rippleBlock(mem.query) ~= nil then
		return
	end
	if rng:NextNumber(0, 1) >= GoreRules.zoneChance(Gore.pollSec, blood) then
		return
	end
	openWindow(player, mem, false, 0)
end

local function onSplash(player: Player, landingStuds: number, lakeId: number, plot: number)
	if plot < 1 or plot > PlotLayout.plots or not finite(landingStuds) or landingStuds < 0 then
		return
	end
	local mem = memory[player]
	if mem == nil or mem.phase ~= "idle" or not Gore.flags.enabled or not Gore.flags.ripplejaw then
		return
	end
	local pivot = Gore.lakePivotX[lakeId]
	if pivot == nil then
		pivot = 0
	end
	GoreRules.placeSplash(mem.splash, PlotLayout.dockX(plot), landingStuds, pivot)
	if not zoneContains(mem.splash) then
		return
	end
	if DataService.view(player) == nil then
		return
	end
	if not readHere(player, mem) then
		return
	end
	local blood = WorldClock.goreSurge(os.time())
	fillQuery(player, mem, blood)
	if GoreRules.rippleBlock(mem.query) ~= nil then
		return
	end
	if rng:NextNumber(0, 1) >= GoreRules.splashChance(blood) then
		return
	end
	openWindow(player, mem, false, 0)
end

local function predatorIds(player: Player): { number }
	local ids: { number } = {}
	local data = DataService.view(player)
	if data == nil then
		return ids
	end
	for _, uid in data.Aquarium.Placed do
		if uid > 0 then
			local rec = data.Creatures[tostring(uid)]
			if rec ~= nil then
				local def = Creatures.byId[rec.id]
				local rarity = if def ~= nil then Rarities.byTier[def.tier] else nil
				if rarity ~= nil and GoreRules.canTurn(rarity.index) then
					table.insert(ids, rec.id)
				end
			end
		end
	end
	return ids
end

local function ownerOf(plot: number): Player?
	for _, player in roster do
		if SkipService.plotOf(player) == plot then
			return player
		end
	end
	return nil
end

local function stepPredation(now: number)
	if not Gore.flags.enabled or not Gore.flags.predationAmbient then
		return
	end
	for plot = 1, PlotLayout.plots do
		local due = nextPred[plot]
		if due == nil then
			nextPred[plot] = now + GoreRules.predationDelay(rng)
			continue
		end
		if now < due then
			continue
		end
		nextPred[plot] = now + GoreRules.predationDelay(rng)
		local owner = ownerOf(plot)
		if owner == nil then
			continue
		end
		local picked = GoreRules.pickCreature(predatorIds(owner), rng)
		if picked == nil then
			continue
		end
		local dayId = math.floor(os.time() / 86400)
		DataService.mutate(owner, function(data)
			GoreRules.takeJawbeads(data.Gore, Gore.jawbeads.perPredation, dayId, Gore.flags.jawbeads)
			return true
		end)
		sendGore("Predation", owner, picked, nextSeed())
	end
end

local function paint(character: Model)
	for _, inst in character:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.CollisionGroup = GROUP
		end
	end
end

local function watchCharacter(player: Player, mem: Mem)
	if mem.descConn ~= nil then
		mem.descConn:Disconnect()
		mem.descConn = nil
	end
	local character = player.Character
	if character == nil then
		mem.root = nil
		return
	end
	paint(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		mem.root = root
	end
	mem.descConn = character.DescendantAdded:Connect(function(inst)
		if inst:IsA("BasePart") then
			inst.CollisionGroup = GROUP
		end
		if inst.Name == "HumanoidRootPart" and inst:IsA("BasePart") then
			mem.root = inst
			if mem.padGen ~= 0 and mem.padGen == mem.grabGen and moveToPad(player, mem, mem.padGen) then
				mem.padGen = 0
			end
		end
	end)
	if mem.padGen ~= 0 and mem.padGen == mem.grabGen then
		if moveToPad(player, mem, mem.padGen) then
			mem.padGen = 0
		end
	end
end

local function onAdded(player: Player)
	local known = false
	for _, existing in roster do
		if existing == player then
			known = true
			break
		end
	end
	if not known then
		table.insert(roster, player)
	end
	local created = memory[player] == nil
	local mem = ensure(player)
	if created then
		mem.joinedAt = os.clock()
	end
	watchCharacter(player, mem)
	if mem.charConn == nil then
		mem.charConn = player.CharacterAdded:Connect(function()
			local current = memory[player]
			if current ~= nil then
				watchCharacter(player, current)
			end
		end)
	end
end

local function onRemoving(player: Player)
	local mem = memory[player]
	if mem ~= nil then
		mem.grabGen += 1
		mem.windowGen += 1
		if mem.charConn ~= nil then
			mem.charConn:Disconnect()
		end
		if mem.descConn ~= nil then
			mem.descConn:Disconnect()
		end
		if mem.hook ~= nil then
			mem.hook.fired = true
		end
	end
	memory[player] = nil
	local write = 1
	for index = 1, #roster do
		if roster[index] ~= player then
			roster[write] = roster[index]
			write += 1
		end
	end
	for index = write, #roster do
		roster[index] = nil
	end
end

function GoreService.onFend(player: Player, nonce: number)
	local mem = memory[player]
	if mem == nil or mem.phase ~= "window" then
		return
	end
	if not mem.scripted and SkipService.hasOpenToken(player) and GoreRules.tokenWindow(mem.phase, false) == "abort" then
		abortWindow(mem)
		return
	end
	if mem.nonces[nonce] == true then
		return
	end
	mem.nonces[nonce] = true
	local ring = GoreRules.ringAt(mem.windowStart, os.clock())
	if ring == nil then
		return
	end
	mem.hits[ring] = true
	if not mem.scripted and hitCount(mem) >= Gore.fend.hitsNeeded then
		grantFend(player, mem)
	end
end

function GoreService.onHookDone(player: Player)
	local mem = memory[player]
	if mem == nil then
		return
	end
	local data = DataService.view(player)
	if data == nil or data.Gore.HookSeen == true then
		return
	end
	local hook = mem.hook
	if hook == nil or hook.fired then
		return
	end
	armDismiss(player, mem)
end

local function noteToken(player: Player)
	local mem = memory[player]
	if mem == nil or not SkipService.hasOpenToken(player) then
		return
	end
	if GoreRules.tokenWindow(mem.phase, mem.scripted) == "abort" then
		abortWindow(mem)
	end
end

function GoreService.init()
	local issueToken = SkipService.issueToken
	function SkipService.issueToken(player: Player): boolean
		local issued = issueToken(player)
		if issued then
			noteToken(player)
		end
		return issued
	end

	SkipService.onThrow(function(player: Player, note: SkipService.ThrowNote)
		local mem = ensure(player)
		if note.throwIndex == 1 then
			mem.toadUid = note.uid
			mem.toadSpecies = note.creatureId
		end
		if note.turned == true and Gore.flags.enabled and Gore.flags.turns then
			local seed = nextSeed()
			sendGore("Turn", player, note.creatureId, seed)
			sendGore("Prey", player, note.creatureId, seed)
			Metrics.gore(player, "GoreTurn", 1)
		end
		if note.throwIndex == 3 and Gore.flags.enabled and Gore.flags.hook and mem.hook == nil then
			local data = DataService.view(player)
			if data ~= nil and data.Gore.HookSeen ~= true then
				local hook: HookArm = {
					revealAt = os.clock(),
					uid = note.uid,
					fired = false,
					gen = 0,
				}
				mem.hook = hook
				local idleGen = hook.gen
				task.delay(Gore.hook.idleSec, function()
					if mem.hook ~= hook or hook.gen ~= idleGen or hook.fired then
						return
					end
					tryScripted(player, mem)
				end)
			end
		end
		onSplash(player, note.landingStuds, note.lakeId, note.plot)
	end)

	AquariumService.onPlaced(function(player: Player, uid: number)
		local mem = memory[player]
		if mem == nil then
			return
		end
		if mem.toadUid == uid and not mem.yawned and Gore.flags.enabled and Gore.flags.hook then
			local data = DataService.view(player)
			if data ~= nil and data.Gore.HookSeen ~= true then
				mem.yawned = true
				sendGore("Yawn", player, mem.toadSpecies, nextSeed())
			end
		end
		local hook = mem.hook
		if hook ~= nil and hook.uid == uid then
			armPlace(player, mem)
		end
	end)

	RemoteIngress.bind("FendTap", function(player: Player, nonce: number)
		GoreService.onFend(player, nonce)
	end)
	RemoteIngress.bind("GoreHookDone", function(player: Player)
		GoreService.onHookDone(player)
	end)
end

local function playersDontCollide(): boolean
	pcall(function()
		PhysicsService:RegisterCollisionGroup(GROUP)
	end)
	local setOk, setErr = pcall(function()
		PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	end)
	if not setOk then
		warn(`Players collision group failed: {setErr}`)
		return false
	end
	local readOk, collides = pcall(function()
		return PhysicsService:CollisionGroupsAreCollidable(GROUP, GROUP)
	end)
	if readOk and collides == true then
		warn("Players collision group did not stick")
		return false
	end
	return true
end

function GoreService.start()
	task.spawn(function()
		while not playersDontCollide() do
			task.wait(Gore.pollSec)
		end
	end)
	refreshZones()
	CollectionService:GetInstanceAddedSignal("MurkyWater"):Connect(refreshZones)
	CollectionService:GetInstanceRemovedSignal("MurkyWater"):Connect(refreshZones)
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(onRemoving)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
	task.spawn(function()
		while true do
			task.wait(Gore.pollSec)
			local blood = WorldClock.goreSurge(os.time())
			local now = os.clock()
			local count = #roster
			for index = 1, count do
				local player = roster[index]
				local mem = if player ~= nil then memory[player] else nil
				if player ~= nil and mem ~= nil and player.Parent ~= nil then
					noteToken(player)
					tryZone(player, mem, blood)
				end
			end
			stepPredation(now)
		end
	end)
end

return GoreService
