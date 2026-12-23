--!strict

-- Pooled throw and reveal juice. The caught creature rises out of the splash on the 60 Hz hero clock.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Config.Motion)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Trove = require(ReplicatedStorage.Packages.trove)

local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local KlingPlan = require(script.Parent.Parent.Util.KlingPlan)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local SoundController = require(script.Parent.SoundController)
local CreatureStage = require(script.Parent.Parent.UI.CreatureStage)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local GoreVfx = require(script.Parent.GoreVfx)

type CameraApi = {
	beginReveal: (boolean, string?, boolean?) -> (),
	beginTilt: (number, number) -> (),
	skipMotion: () -> (),
	setOwnMoment: (boolean) -> (),
	ping: () -> (),
}

-- CameraController requires StoneRenderer, which requires this module. Load it on first use.
-- Night mutation id (Config/Mutations.nightMutationId).
local TIDEBELL = 10

local function camera(): CameraApi
	return require(script.Parent.CameraController) :: CameraApi
end

type Ring = {
	part: Part,
	active: boolean,
	born: number,
	delayMs: number,
	lifeMs: number,
	startD: number,
	endD: number,
	ease: string,
	at: Vector3,
	spin: boolean,
}

type Host = {
	part: Part,
	emitter: ParticleEmitter,
	busy: boolean,
	slotId: number,
	token: number,
}

type Show = {
	tier: string,
	started: number,
	at: Vector3,
	shiny: boolean,
	huge: boolean,
	mutId: number,
	rainbow: boolean,
	reduced: boolean,
	riseReduced: boolean,
	firstCatch: boolean,
	mist: boolean,
	flecks: boolean,
	pulse: boolean,
	addon: boolean,
	jingle: boolean,
	ducked: boolean,
	turned: boolean,
	creatureId: number,
	turnSeed: number,
	turnOn: boolean,
	turnFinished: boolean,
}

type RiseVisual = {
	model: Model,
	creatureId: number,
	huge: boolean,
	lastMove: number,
}

type PendingCatch = {
	creatureId: number,
	shiny: boolean,
	huge: boolean,
	muts: { number },
}

local VfxController = {}

local trove = Trove.new()
local rings: { Ring } = {}
local hosts: { Host } = {}
local budgetSlots: { Vfx.Slot } = {}
local nextId = 0
local quality: Vfx.TierName = "full"
local reducedFlashes = false
local stonePart: Part? = nil
local squashAt = 0
local squashPlunk = false
local lastChain = 0
local bounceAt = 0
local breakAt = 0
local breakFrom = 1
local show: Show? = nil
local column: Part? = nil
local rimDisc: Part? = nil
local beam: Beam? = nil
local edgeBeam: Beam? = nil
local light: PointLight? = nil
local highlight: Highlight? = nil
local att1: Attachment? = nil
local trail: Trail? = nil
local trailA: Attachment? = nil
local trailB: Attachment? = nil
local flashGui: ScreenGui? = nil
local flashFrame: Frame? = nil
local tintFrame: Frame? = nil
local wipeFrame: Frame? = nil
local remoteUntil = 0
local ready = false
local riseRoot: Model? = nil
local riseActive: RiseVisual? = nil
local risePool: { RiseVisual } = {}
local pendingCatch: PendingCatch? = nil
local riseDue: { boolean } = { false }

local STONE = 1.4

local function motionReduced(): boolean
	return GuiService.ReducedMotionEnabled
end

local function refreshTier()
	local settings = UserSettings():GetService("UserGameSettings")
	quality = Vfx.qualityTier(settings.SavedQualityLevel.Value)
end

local function silenceHost(host: Host)
	host.token += 1
	host.emitter:Clear()
	host.busy = false
	host.slotId = 0
end

local function dropEvicted(ids: { number })
	if #ids == 0 then
		return
	end
	local want: { [number]: boolean } = {}
	for _, id in ids do
		want[id] = true
	end
	for _, host in hosts do
		if want[host.slotId] == true then
			silenceHost(host)
		end
	end
end

local function grant(count: number, priority: number, lifeMs: number): (number, number)
	local cap = Vfx.sharedCap(Vfx.budget(quality).particles, GoreVfx.particleAlive(), GoreVfx.waterAlive())
	nextId += 1
	local id = nextId
	local now = os.clock() * 1000
	local result = Vfx.allocate(budgetSlots, now, count, priority, cap, id, now + lifeMs)
	budgetSlots = result.slots
	dropEvicted(result.evicted)
	return result.granted, id
end

local function claimHost(): Host?
	for _, host in hosts do
		if not host.busy then
			host.busy = true
			return host
		end
	end
	return nil
end

local function emitBurst(specName: string, count: number, colorHex: string?, at: Vector3, priority: number)
	if not ready or count <= 0 then
		return
	end
	local spec = Vfx.spec(specName)
	if spec == nil then
		return
	end
	local asked = math.min(count, spec.cap)
	local got, slotId = grant(asked, priority, spec.lifeMaxMs)
	local host = claimHost()
	if host == nil or got <= 0 then
		if host ~= nil then
			host.busy = false
		end
		return
	end
	host.token += 1
	host.slotId = slotId
	local token = host.token
	host.part.Position = at
	local emitter = host.emitter
	emitter.Rate = 0
	emitter.LightInfluence = 0
	emitter.Lifetime = NumberRange.new(spec.lifeMinMs / 1000, spec.lifeMaxMs / 1000)
	emitter.Speed = NumberRange.new(spec.speedMin, spec.speedMax)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, spec.sizeMax),
		NumberSequenceKeypoint.new(1, spec.sizeMin),
	})
	local startFade = if reducedFlashes then 0.55 else 0.2
	emitter.Transparency = NumberSequence.new(startFade, 1)
	local hex = colorHex or spec.color
	local edge = if colorHex == nil then spec.edge else nil
	if edge ~= nil then
		emitter.Color = ColorSequence.new(UIKit.hex(hex), UIKit.hex(edge))
	else
		emitter.Color = ColorSequence.new(UIKit.hex(hex))
	end
	emitter.Enabled = true
	emitter:Emit(got)
	local held = host
	task.delay(spec.lifeMaxMs / 1000, function()
		if held.token ~= token then
			return
		end
		held.busy = false
		held.slotId = 0
	end)
end

local function slotRange(reserved: boolean): (number, number)
	local plan = Vfx.ringPlan(quality)
	if reserved then
		return plan.bounce + 1, plan.total
	end
	return 1, plan.bounce
end

local function claimRing(reserved: boolean): Ring?
	local first, last = slotRange(reserved)
	local oldest: Ring? = nil
	local oldestBorn = math.huge
	for index = first, last do
		local ring = rings[index]
		if ring ~= nil and not ring.active then
			return ring
		end
		if ring ~= nil and ring.born < oldestBorn then
			oldest = ring
			oldestBorn = ring.born
		end
	end
	return oldest
end

local function placeRing(
	ring: Ring,
	at: Vector3,
	delayMs: number,
	lifeMs: number,
	startD: number,
	endD: number,
	ease: string,
	hex: string,
	neon: boolean,
	spin: boolean?
)
	ring.active = true
	ring.born = os.clock()
	ring.delayMs = delayMs
	ring.lifeMs = lifeMs
	ring.startD = startD
	ring.endD = endD
	ring.ease = ease
	ring.at = at
	ring.spin = spin == true
	ring.part.Color = UIKit.hex(hex)
	ring.part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	ring.part.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	ring.part.Transparency = 0.15
	ring.part.Size = Vector3.new(0.12, startD, startD)
end

local function hideBeam()
	local main = beam
	local edge = edgeBeam
	local lamp = light
	local mark = highlight
	if main ~= nil then
		main.Enabled = false
	end
	if edge ~= nil then
		edge.Enabled = false
	end
	if lamp ~= nil then
		lamp.Enabled = false
		lamp.Brightness = 0
	end
	if mark ~= nil then
		mark.Enabled = false
	end
	remoteUntil = 0
end

local function hideScreen()
	local flash = flashFrame
	local tint = tintFrame
	local wipe = wipeFrame
	if flash ~= nil then
		flash.BackgroundTransparency = 1
	end
	if tint ~= nil then
		tint.BackgroundTransparency = 1
	end
	if wipe ~= nil then
		wipe.Visible = false
	end
end

local function tierHex(tier: string): string
	local rarity = Rarities.byTier[tier]
	if rarity == nil then
		return Vfx.water
	end
	if tier == "Mythic" then
		return Vfx.gore.highlight
	end
	if tier == "Secret" and rarity.edgeColor ~= nil then
		return rarity.edgeColor
	end
	return rarity.color
end

-- Block eyes sit on local +Z. lookAt aims -Z, so the model turns around to face the camera.
local function faceCamera(pos: Vector3): CFrame
	local target = pos + Vector3.new(0, 0, 1)
	local cam = Workspace.CurrentCamera
	if cam ~= nil then
		local flat = Vector3.new(cam.CFrame.Position.X, pos.Y, cam.CFrame.Position.Z)
		if (flat - pos).Magnitude > 0.05 then
			target = flat
		end
	end
	return CFrame.lookAt(pos, target) * CFrame.Angles(0, math.pi, 0)
end

local function releaseActive()
	local visual = riseActive
	if visual == nil then
		return
	end
	riseActive = nil
	visual.lastMove = 0
	visual.model.Parent = nil
	visual.model:PivotTo(CFrame.new())
	table.insert(risePool, visual)
end

local function takeRise(creatureId: number, huge: boolean, shiny: boolean, muts: { number }): RiseVisual?
	for index, visual in risePool do
		if visual.creatureId == creatureId and visual.huge == huge then
			table.remove(risePool, index)
			CreatureStage.paint(visual.model, creatureId, huge, shiny, muts)
			visual.lastMove = 0
			visual.model.Parent = nil
			return visual
		end
	end
	local model = CreatureStage.build(creatureId, huge, shiny, muts)
	if model == nil then
		return nil
	end
	model.Parent = nil
	return {
		model = model,
		creatureId = creatureId,
		huge = huge,
		lastMove = 0,
	}
end

-- One hero. Motion.hz(..., true) is 60. Motion.pick keeps it inside the pivot cap.
local function stepRise(now: number, current: Show, age: number, low: boolean)
	local visual = riseActive
	if visual == nil then
		return
	end
	local cam = Workspace.CurrentCamera
	local dist = 0
	if cam ~= nil then
		dist = (cam.CFrame.Position - current.at).Magnitude
	end
	local sample = Vfx.riseSample(current.tier, age, current.huge, current.riseReduced, false, dist, low)
	local root = riseRoot
	local row = Vfx.reveal(current.tier)
	local cardAt = if row ~= nil then row.cardMs else 0
	if current.turned and not current.turnFinished and age >= cardAt and root ~= nil then
		if not current.turnOn then
			current.turnOn = true
			local mild = ClientStore.get().spooky == 1
			local reduced = current.riseReduced or motionReduced()
			GoreVfx.beginForm(visual.model, current.creatureId, current.turnSeed, mild, false, reduced, true, true)
		end
		if not GoreVfx.formDone(visual.model) then
			local pos = current.at + Vector3.new(0, sample.y, 0)
			visual.model.Parent = root
			visual.model:PivotTo(faceCamera(pos))
			visual.lastMove = now
			return
		end
		current.turnFinished = true
		GoreVfx.releaseForm(visual.model)
	end
	if sample.cleanup then
		if current.turnOn then
			GoreVfx.releaseForm(visual.model)
		end
		releaseActive()
		return
	end
	if not sample.shown then
		visual.model.Parent = nil
		return
	end
	if root == nil then
		return
	end
	riseDue[1] = Motion.due(visual.lastMove, now, sample.hz)
	local chosen = Motion.pick(riseDue, 1, Motion.pivotCap)
	if chosen[1] ~= 1 then
		visual.model.Parent = nil
		return
	end
	local pos = current.at + Vector3.new(0, sample.y, 0)
	visual.model:PivotTo(faceCamera(pos))
	visual.model.Parent = root
	visual.lastMove = now
end

function VfxController.setReduced(flashesReduced: boolean)
	reducedFlashes = flashesReduced
end

function VfxController.beginThrow()
	pendingCatch = nil
	if show ~= nil then
		VfxController.settle()
	else
		releaseActive()
	end
	for _, ring in rings do
		ring.active = false
		ring.part.Transparency = 1
	end
	squashAt = 0
	squashPlunk = false
	lastChain = 0
	breakFrom = 1
	hideBeam()
end

function VfxController.bindStone(part: Part, stoneId: number)
	stonePart = part
	local spec = Vfx.trail(stoneId)
	local ribbon = trail
	local a = trailA
	local b = trailB
	if ribbon == nil or a == nil or b == nil then
		return
	end
	a.Parent = part
	b.Parent = part
	ribbon.Color = if table.find(ClientStore.get().moon.owned, 1)
		then ColorSequence.new(UIKit.hex(Vfx.gore.secondary), UIKit.hex(Vfx.gore.highlight))
		elseif Players.LocalPlayer:GetAttribute("StoneTrail") == "Ripple" then ColorSequence.new(
			UIKit.hex("#2FD6C3"),
			UIKit.hex("#D5F6FF")
		)
		else ColorSequence.new(UIKit.hex(spec.color))
	ribbon.Lifetime = spec.lifeMs / 1000
	ribbon.WidthScale = NumberSequence.new(spec.width)
	ribbon.Enabled = quality ~= "low"
	ribbon.Parent = part
end

function VfxController.clearStone()
	local ribbon = trail
	if ribbon ~= nil then
		ribbon.Enabled = false
	end
	local part = stonePart
	if part ~= nil then
		part.Size = Vector3.new(STONE, STONE, STONE)
	end
	stonePart = nil
end

function VfxController.noteChain(chain: number)
	local now = os.clock()
	if chain <= 0 and lastChain > 0 then
		breakFrom = Vfx.chainScale(lastChain, false)
		breakAt = now
	elseif chain > lastChain then
		bounceAt = now
	end
	lastChain = chain
end

function VfxController.chainScale(chain: number, slow: boolean): number
	if chain <= 0 then
		return Vfx.breakScale(breakFrom, (os.clock() - breakAt) * 1000)
	end
	return Vfx.chainShown(chain, (os.clock() - bounceAt) * 1000, slow)
end

function VfxController.splash(at: Vector3, index: number, perfect: boolean, zone: string, kind: string)
	if not ready then
		return
	end
	local low = quality == "low"
	local startD, endD, lifeMs = Vfx.splashSpan(index, perfect)
	local contact = claimRing(false)
	if contact ~= nil then
		local hex = if perfect and reducedFlashes then Vfx.gold else Vfx.zoneColor(zone)
		placeRing(contact, at, 0, lifeMs, startD, endD, "quadOut", hex, false)
	end
	local ripple = claimRing(false)
	if ripple ~= nil and ripple ~= contact then
		local tint = if table.find(ClientStore.get().moon.owned, 4) then Vfx.gore.highlight else Vfx.zoneColor(zone)
		placeRing(ripple, at, 0, Vfx.rippleMs, 2, 7, "sineOut", tint, false)
	end
	local delayMs, whiteLife, whiteStart, whiteEnd = Vfx.perfectRing(reducedFlashes or motionReduced())
	if perfect and whiteLife > 0 then
		local white = claimRing(false)
		if white ~= nil and white ~= contact and white ~= ripple then
			placeRing(white, at, delayMs, whiteLife, whiteStart, whiteEnd, "quadOut", Vfx.white, true)
		end
	end
	squashAt = os.clock()
	squashPlunk = kind == "plunk"
	if kind == "shore" then
		emitBurst(
			"shore",
			Vfx.shoreCount(low),
			if reducedFlashes then Vfx.gore.secondary else nil,
			at,
			Vfx.priority.bounce
		)
		return
	end
	emitBurst("droplets", Vfx.droplets(index, low), nil, at, Vfx.priority.bounce)
	-- The golden ring owns the perfect sparkle so a bounce stays at or under 8 sparks.
	GoreVfx.shock(at, perfect, true)
end

-- Creature id for the splash-out. The reveal call that follows consumes it.
function VfxController.bindCatch(creatureId: number, shiny: boolean, huge: boolean, muts: { number })
	local copy: { number } = {}
	for _, id in muts do
		table.insert(copy, id)
	end
	pendingCatch = {
		creatureId = creatureId,
		shiny = shiny,
		huge = huge,
		muts = copy,
	}
end

function VfxController.particleLive(): number
	local now = os.clock() * 1000
	local total = 0
	for _, slot in budgetSlots do
		if slot.untilMs > now then
			total += slot.count
		end
	end
	return total
end

function VfxController.noteTurn(creatureId: number, seed: number)
	GoreVfx.noteSeed(creatureId, seed)
	local current = show
	if current ~= nil and current.creatureId == creatureId then
		current.turned = true
		current.turnSeed = seed
	end
end

function VfxController.playReveal(
	tier: string,
	at: Vector3,
	shiny: boolean,
	huge: boolean,
	muts: { number },
	firstCatch: boolean,
	turned: boolean?
)
	local armed = pendingCatch
	pendingCatch = nil
	if show ~= nil then
		VfxController.settle()
	else
		releaseActive()
	end
	local row = Vfx.reveal(tier)
	if row == nil then
		return
	end
	local mutId = 0
	local rainbow = false
	for _, id in muts do
		if mutId == 0 and Vfx.mutationColor(id) ~= nil then
			mutId = id
		end
		if id == 5 then
			rainbow = true
		end
	end
	local caughtHuge = huge
	local creatureId = 0
	if armed ~= nil then
		caughtHuge = armed.huge
		creatureId = armed.creatureId
		riseActive = takeRise(armed.creatureId, armed.huge, armed.shiny, armed.muts)
	end
	local seeded = if creatureId > 0 then GoreVfx.takeSeed(creatureId) else 0
	local doTurn = turned == true or seeded > 0
	local turnSeed = if seeded > 0 then seeded else 1
	local flashes = if reducedFlashes then 1 else 0
	show = {
		tier = tier,
		started = os.clock(),
		at = at,
		shiny = shiny,
		huge = caughtHuge,
		mutId = mutId,
		rainbow = rainbow,
		reduced = reducedFlashes,
		riseReduced = MotionPlan.reduced(flashes, ClientStore.get().shake) or motionReduced(),
		firstCatch = firstCatch,
		mist = false,
		flecks = false,
		pulse = false,
		addon = false,
		jingle = false,
		ducked = false,
		turned = doTurn,
		creatureId = creatureId,
		turnSeed = turnSeed,
		turnOn = false,
		turnFinished = false,
	}
	local body = column
	local main = beam
	local edge = edgeBeam
	local mark = highlight
	local hex = tierHex(tier)
	if body ~= nil then
		body.CFrame = CFrame.new(at)
	end
	if main ~= nil then
		main.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, UIKit.hex(Vfx.water)),
			ColorSequenceKeypoint.new(0.5, UIKit.hex(hex)),
			ColorSequenceKeypoint.new(1, UIKit.hex(Vfx.water)),
		})
		main.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.28),
			NumberSequenceKeypoint.new(1, 0.80),
		})
		main.Width0 = row.columnW
		main.Width1 = row.columnW * 0.6
		main.Enabled = false
	end
	if edge ~= nil then
		edge.Color = ColorSequence.new(UIKit.hex(hex))
		edge.Width0 = row.columnW * 1.35
		edge.Width1 = row.columnW * 0.8
		edge.Enabled = false
	end
	if mark ~= nil then
		local outlineHex = hex
		if doTurn then
			outlineHex = Vfx.gore.highlight
		elseif rainbow and reducedFlashes then
			outlineHex = Vfx.hsvHex(0, 0.85, 1)
		elseif mutId > 0 and not rainbow then
			local tint = Vfx.mutationColor(mutId)
			if tint ~= nil then
				outlineHex = tint
			end
		end
		mark.OutlineColor = UIKit.hex(outlineHex)
		mark.OutlineTransparency = row.outline
		mark.Enabled = false
	end
	if light ~= nil then
		light.Color = UIKit.hex(hex)
	end
	local motion = motionReduced()
	camera().beginReveal(row.shake, tier, caughtHuge)
	camera().beginTilt(KlingPlan.tiltPeak(turnSeed, motion, false), Vfx.kling.tiltSec)
	local store = ClientStore.get()
	GoreVfx.beginSummon(at, store.lake, store.event == 1, quality, row.riseMs / 1000)
end

function VfxController.settle()
	local current = show
	show = nil
	pendingCatch = nil
	local rising = riseActive
	if rising ~= nil then
		GoreVfx.releaseForm(rising.model)
	end
	releaseActive()
	for _, host in hosts do
		silenceHost(host)
	end
	table.clear(budgetSlots)
	for _, ring in rings do
		ring.active = false
		ring.spin = false
		ring.part.Transparency = 1
	end
	if current ~= nil and current.ducked then
		SoundController.duck(false)
	end
	SoundController.stopTransient()
	hideBeam()
	hideScreen()
	GoreVfx.endSummon()
	if highlight ~= nil then
		highlight.Enabled = false
	end
	camera().skipMotion()
end

function VfxController.remoteMoment(kind: string)
	if kind == "Global" or kind == "Secret" or kind == "Divine" then
		camera().ping()
		SoundController.cue("gong")
		return
	end
	if kind == "Rare" then
		SoundController.cue("horn")
	end
end

function VfxController.remoteDrop(at: Vector3, tierIndex: number)
	if not ready or show ~= nil or tierIndex < 4 then
		return
	end
	local view = Workspace.CurrentCamera
	local distance = 0
	if view ~= nil then
		local offset = at - view.CFrame.Position
		distance = offset.Magnitude
		if distance > Vfx.kling.cullStuds then
			return
		end
		if distance > 1 and view.CFrame.LookVector:Dot(offset.Unit) <= 0 then
			return
		end
	end
	local low = quality == "low"
	local drops =
		KlingPlan.applyScale(Vfx.scaledCount(Vfx.remoteDrops, low), KlingPlan.audienceScale("other", distance))
	emitBurst("droplets", drops, Vfx.water, at, Vfx.priority.remote)
	local body = column
	local main = beam
	if body ~= nil and main ~= nil then
		body.CFrame = CFrame.new(at)
		main.Width0 = Vfx.remoteColumnW
		main.Width1 = Vfx.remoteColumnW * 0.6
		main.Color = ColorSequence.new(UIKit.hex(Vfx.water))
		main.Enabled = true
		local top = att1
		if top ~= nil then
			top.Position = Vector3.new(0, Vfx.remoteColumnH, 0)
		end
		remoteUntil = os.clock() + Vfx.remoteColumnMs / 1000
	end
end

local function stepRings(now: number)
	local plan = Vfx.ringPlan(quality)
	for index, ring in rings do
		if not ring.active or index > plan.total then
			ring.part.Transparency = 1
			if index > plan.total then
				ring.active = false
			end
		else
			local ageMs = (now - ring.born) * 1000
			if ageMs < ring.delayMs then
				ring.part.Transparency = 1
			elseif ageMs > ring.delayMs + ring.lifeMs then
				ring.active = false
				ring.part.Transparency = 1
			else
				local localAge = ageMs - ring.delayMs
				local width = Vfx.diameter(ring.startD, ring.endD, localAge, ring.lifeMs, ring.ease)
				ring.part.Size = Vector3.new(0.12, width, width)
				local yaw = if ring.spin then Vfx.swirlYaw(localAge) else 0
				ring.part.CFrame = CFrame.new(ring.at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.rad(90))
				local fade = if ring.lifeMs <= 0 then 1 else localAge / ring.lifeMs
				ring.part.Transparency = 0.15 + math.clamp(fade, 0, 1) * 0.8
			end
		end
	end
end

local function stepSquash()
	local part = stonePart
	if part == nil then
		return
	end
	local age = (os.clock() - squashAt) * 1000
	if squashPlunk and age <= 120 then
		part.Size = Vector3.new(STONE, STONE * Vfx.plunkSquash(age), STONE)
		return
	end
	if not squashPlunk and age < 95 then
		local xz, y = Vfx.bounceSquash(age)
		part.Size = Vector3.new(STONE * xz, STONE * y, STONE * xz)
		return
	end
	part.Size = Vector3.new(STONE, STONE, STONE)
end

local function stepReveal(now: number)
	local current = show
	local main = beam
	local edge = edgeBeam
	local lamp = light
	local mark = highlight
	local body = column
	if current == nil then
		if mark ~= nil then
			mark.Enabled = false
		end
		if remoteUntil > 0 and now >= remoteUntil and main ~= nil then
			main.Enabled = false
			remoteUntil = 0
		end
		return
	end
	local row = Vfx.reveal(current.tier)
	if row == nil then
		return
	end
	local age = (now - current.started) * 1000
	local low = quality == "low"
	local calm = current.reduced or reducedFlashes or ClientStore.get().flashes == 1 or motionReduced()
	stepRise(now, current, age, low)
	if body == nil or main == nil then
		return
	end
	if not current.mist and not calm then
		current.mist = true
		local mist = Vfx.revealCounts(current.tier, false, low)
		emitBurst("mist", mist, nil, current.at, Vfx.priority.reveal)
		SoundController.cue("bubble", row.steps)
		local swirl = claimRing(true)
		if swirl ~= nil then
			placeRing(swirl, current.at, 0, Vfx.swirlMs, 2, 6, "quadOut", Vfx.waterEdge, false, true)
		end
	end
	if age >= row.riseMs and not current.flecks then
		current.flecks = true
		local _mist, flecks = Vfx.revealCounts(current.tier, false, low)
		if not calm then
			emitBurst(
				"flecks",
				flecks,
				if current.turned then Vfx.gore.secondary else tierHex(current.tier),
				current.at,
				Vfx.priority.reveal
			)
			if not current.turned and age <= row.riseMs + Vfx.flashMs and GoreVfx.claimPulse(now) then
				current.pulse = true
				if flashFrame then
					flashFrame.BackgroundColor3 = UIKit.hex(tierHex(current.tier))
				end
			end
		end
	end
	if age >= Vfx.addonMs(current.tier) and not current.addon and not calm then
		current.addon = true
		local _mist, _flecks, sparks = Vfx.revealCounts(current.tier, current.shiny, low)
		if sparks > 0 then
			emitBurst("addon", sparks, "#FFF6C8", current.at, Vfx.priority.addon)
		elseif current.mutId == 3 or current.mutId == 7 then
			local tint = Vfx.mutationColor(current.mutId)
			if tint ~= nil then
				emitBurst("addon", Vfx.scaledCount(4, low), tint, current.at, Vfx.priority.addon)
			end
		elseif current.mutId == TIDEBELL then
			-- Tidebell: two flat teal rings spread from the waterline like bell echoes.
			local tint = Vfx.mutationColor(TIDEBELL) or "#2FD6C3"
			for echo = 0, 1 do
				local ring = claimRing(true)
				if ring ~= nil then
					placeRing(ring, current.at, echo * 260, 900, 3, 11 + echo * 3, "sineOut", tint, true)
				end
			end
			emitBurst("addon", Vfx.scaledCount(3, low), tint, current.at, Vfx.priority.addon)
		end
	end
	if age >= row.cardMs and not current.jingle then
		current.jingle = true
		SoundController.cue(row.cue, row.steps)
		SoundController.duck(true)
		current.ducked = true
	end
	local growing = age >= row.riseMs and age <= row.cardMs + 100
	local allowBeam = quality ~= "low"
	if growing then
		local height = Vfx.columnHeight(current.tier, age - row.riseMs)
		body.CFrame = CFrame.new(current.at)
		local top = att1
		if top ~= nil then
			top.Position = Vector3.new(0, height, 0)
		end
		main.Enabled = allowBeam
		if edge ~= nil then
			edge.Enabled = allowBeam and row.index >= 4 and not calm
		end
		if mark ~= nil then
			mark.Enabled = true
			if current.rainbow and not current.turned and not calm then
				mark.OutlineColor = UIKit.hex(Vfx.rainbowHex(now))
			end
		end
		local disc = rimDisc
		if disc ~= nil then
			disc.CFrame = CFrame.new(current.at) * CFrame.Angles(0, 0, math.rad(90))
		end
	else
		main.Enabled = false
		if edge ~= nil then
			edge.Enabled = false
		end
		if mark ~= nil then
			mark.Enabled = false
		end
	end
	if lamp ~= nil then
		local unit = 0
		local lightsOn = Vfx.budget(quality).lights > 0 and row.light and not calm
		if lightsOn and age >= row.riseMs and age < row.cardMs then
			unit = 1
		elseif lightsOn and age >= row.cardMs then
			local fade = (age - row.cardMs) / Vfx.lightFadeMs
			unit = if fade >= 1 then 0 else 1 - fade
		end
		lamp.Brightness = Vfx.lightBrightness * unit
		lamp.Enabled = unit > 0
		lamp.Range = Vfx.lightRange
	end
	local flash = flashFrame
	if flash ~= nil then
		local opacity = Vfx.flashOpacity(current.tier, calm, false)
		local localAge = age - row.riseMs
		local alpha = 1
		if current.pulse and opacity > 0 and localAge >= 0 and localAge <= Vfx.flashMs then
			local u = localAge / Vfx.flashMs
			local bell = 1 - math.abs(u * 2 - 1)
			alpha = 1 - opacity * bell
		end
		flash.BackgroundTransparency = alpha
	end
	local tint = tintFrame
	if tint ~= nil then
		local localAge = age - row.riseMs
		if not calm and current.pulse and row.tint ~= nil and localAge >= 0 and localAge < row.tintMs then
			tint.BackgroundColor3 = UIKit.hex(row.tint)
			tint.BackgroundTransparency = 1 - row.tintOpacity
		else
			tint.BackgroundTransparency = 1
		end
	end
	local wipe = wipeFrame
	if wipe ~= nil then
		local localAge = age - row.riseMs
		local wipeMs = row.wipeMs
		local showWipe = wipeMs > 0 and current.pulse and not calm and localAge >= 0 and localAge < wipeMs
		wipe.Visible = showWipe
		if showWipe then
			wipe.Position = UDim2.fromScale(localAge / wipeMs, 0)
		end
	end
	-- Short tiers finish their rise before the Spinefry bite. Keep the world model until the turn ends.
	if age >= Vfx.endMs(current.tier, current.firstCatch) and (not current.turnOn or current.turnFinished) then
		VfxController.settle()
	end
end

local function step(now: number)
	stepRings(now)
	stepSquash()
	stepReveal(now)
end

local function makeHost(parent: Instance, index: number): Host
	local part = Instance.new("Part")
	part.Name = `Burst{index}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.4, 0.4, 0.4)
	part.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Burst"
	emitter.Rate = 0
	emitter.LightInfluence = 0
	emitter.Enabled = true
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = part
	return {
		part = part,
		emitter = emitter,
		busy = false,
		slotId = 0,
		token = 0,
	}
end

local function makeRing(parent: Instance, index: number): Ring
	local part = Instance.new("Part")
	part.Name = `Ring{index}`
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.12, 1, 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return {
		part = part,
		active = false,
		born = 0,
		delayMs = 0,
		lifeMs = 1,
		startD = 1,
		endD = 1,
		ease = "quadOut",
		at = Vector3.zero,
		spin = false,
	}
end

local function screen()
	local player = Players.LocalPlayer
	local parent = if player ~= nil then player:FindFirstChild("PlayerGui") else nil
	if parent == nil or flashGui ~= nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "VfxOverlay"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 25
	gui.Parent = parent
	trove:Add(gui)
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = UIKit.hex(Vfx.water)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.Parent = gui
	local tint = Instance.new("Frame")
	tint.Name = "Tint"
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundTransparency = 1
	tint.BorderSizePixel = 0
	tint.Active = false
	tint.Parent = gui
	local wipe = Instance.new("Frame")
	wipe.Name = "EdgeWipe"
	wipe.Size = UDim2.fromScale(0.04, 1)
	wipe.BackgroundColor3 = UIKit.hex("#4FD1C5")
	wipe.BackgroundTransparency = 0.35
	wipe.BorderSizePixel = 0
	wipe.Visible = false
	wipe.Active = false
	wipe.Parent = gui
	flashGui = gui
	flashFrame = flash
	tintFrame = tint
	wipeFrame = wipe
end

function VfxController.init()
	refreshTier()
	local model = Instance.new("Model")
	model.Name = "ClientVfx"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = Workspace
	trove:Add(model)
	riseRoot = model

	for index = 1, Vfx.ringCap do
		rings[index] = makeRing(model, index)
	end
	for index = 1, Vfx.emitterCap do
		hosts[index] = makeHost(model, index)
	end

	local body = Instance.new("Part")
	body.Name = "Column"
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CastShadow = false
	body.Transparency = 1
	body.Size = Vector3.new(0.4, 0.4, 0.4)
	body.Parent = model
	column = body
	local bottom = Instance.new("Attachment")
	bottom.Name = "Bottom"
	bottom.Parent = body
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Position = Vector3.new(0, 3, 0)
	top.Parent = body
	att1 = top
	local main = Instance.new("Beam")
	main.Name = "ColumnBeam"
	main.Attachment0 = bottom
	main.Attachment1 = top
	main.FaceCamera = true
	main.LightInfluence = 0
	main.Segments = 8
	main.Enabled = false
	main.Parent = body
	beam = main
	local edge = Instance.new("Beam")
	edge.Name = "EdgeBeam"
	edge.Attachment0 = bottom
	edge.Attachment1 = top
	edge.FaceCamera = true
	edge.LightInfluence = 0
	edge.Transparency = NumberSequence.new(0.72)
	edge.Enabled = false
	edge.Parent = body
	edgeBeam = edge
	local lamp = Instance.new("PointLight")
	lamp.Name = "RevealLight"
	lamp.Brightness = 0
	lamp.Range = Vfx.lightRange
	lamp.Shadows = false
	lamp.Enabled = false
	lamp.Parent = body
	light = lamp
	local disc = Instance.new("Part")
	disc.Name = "RevealDisc"
	disc.Shape = Enum.PartType.Cylinder
	disc.Size = Vector3.new(0.08, 6, 6)
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.Transparency = 1
	disc.Parent = model
	rimDisc = disc
	local mark = Instance.new("Highlight")
	mark.Name = "RevealRim"
	mark.Adornee = disc
	mark.DepthMode = Enum.HighlightDepthMode.Occluded
	mark.FillTransparency = 1
	mark.OutlineTransparency = 0.65
	mark.Enabled = false
	mark.Parent = model
	highlight = mark

	local a = Instance.new("Attachment")
	a.Name = "TrailA"
	a.Position = Vector3.new(0, 0, -0.35)
	a.Parent = body
	local b = Instance.new("Attachment")
	b.Name = "TrailB"
	b.Position = Vector3.new(0, 0, 0.35)
	b.Parent = body
	local ribbon = Instance.new("Trail")
	ribbon.Name = "StoneTrail"
	ribbon.Attachment0 = a
	ribbon.Attachment1 = b
	ribbon.FaceCamera = true
	ribbon.LightInfluence = 0
	ribbon.Lifetime = 0.11
	ribbon.Enabled = false
	ribbon.Parent = body
	trailA = a
	trailB = b
	trail = ribbon

	ready = true
end

function VfxController.start()
	local player = Players.LocalPlayer
	if player ~= nil then
		local function onRespawn()
			if show ~= nil then
				VfxController.settle()
				return
			end
			pendingCatch = nil
			releaseActive()
		end
		trove:Connect(player.CharacterAdded, onRespawn)
		trove:Connect(player.CharacterRemoving, onRespawn)
		player:WaitForChild("PlayerGui")
	end
	screen()
	local settings = UserSettings():GetService("UserGameSettings")
	trove:Connect(settings:GetPropertyChangedSignal("SavedQualityLevel"), refreshTier)
	trove:BindToRenderStep("SkipVfx", Enum.RenderPriority.Camera.Value + 2, function()
		step(os.clock())
	end)
end

return VfxController
