--!strict

-- Pooled gore emitters, jaws, and true-form pieces. Instances are created on first use and then reused.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Gore = require(ReplicatedStorage.Shared.Config.Gore)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local PondRegions = require(ReplicatedStorage.Shared.Config.PondRegions)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Trove = require(ReplicatedStorage.Packages.trove)

local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local GorePlan = require(script.Parent.Parent.Util.GorePlan)
local KlingPlan = require(script.Parent.Parent.Util.KlingPlan)
local TrueFormParts = require(script.Parent.Parent.Util.TrueFormParts)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local GoreVfx = {}

type Host = {
	part: Part,
	emitter: ParticleEmitter,
	life: number,
	count: number,
}

type Stain = {
	parts: { Part },
	start: number,
}

type Chunk = {
	part: Part,
	velocity: Vector3,
}

type FormSlot = {
	on: boolean,
	done: boolean,
	reveal: boolean,
	trueForm: boolean,
	mild: boolean,
	reduced: boolean,
	model: Model?,
	baseScale: number,
	plan: GorePlan.Turn?,
	start: number,
	seed: number,
	sounded: boolean,
	preyBurst: boolean,
	eyes: { BasePart },
	jaws: { BasePart },
	teeth: { BasePart },
	pupils: { BasePart },
	highlight: Highlight,
	prey: Model,
	preyParts: { BasePart },
}

local trove = Trove.new()
local warmed = false
local folder: Folder? = nil
local hosts: { Host } = {}
local chunks: { Chunk } = {}
local stains: { Stain } = {}
local stainIndex = 0
local _, _, _, _, tankY = Plots.tank(1)
local hitAt = Vector3.zero
local hitStart = -math.huge
local cinematic = false
local gentleBurst = false
local lastPulse = -math.huge
local monochrome = Instance.new("ColorCorrectionEffect")
local lights: { PointLight } = {}
local lightAnchor: Part? = nil
local rings: { Part } = {}
local shadow: Part? = nil
local jawParts: { BasePart } = {}
local jawEyes: { BasePart } = {}
local forms: { FormSlot } = {}
local shimmer: Highlight? = nil
local shimmerUntil = 0
local alive = 0
local waterAlive = 0

type LiveRing = {
	part: Part,
	on: boolean,
	own: boolean,
	start: number,
	life: number,
	at: Vector3,
	startD: number,
	endD: number,
	thin: boolean,
}

local shockRings: { LiveRing } = {}
local sparkPart: Part? = nil
local sparkEmitter: ParticleEmitter? = nil
local circlePart: Part? = nil
local runePart: Part? = nil
local circleLight: PointLight? = nil
local columnParts: { Part } = {}
local sheetPart: Part? = nil
local summonOn = false
local summonStart = 0
local summonAt = Vector3.zero
local summonColor = ""
local summonRise = 0.4
local summonSegments = 0
local summonParticles = 0
local summonLights = 0
local summonParts = 2
local summonSpin = 120
local summonSprayed = false
local waterExpiries: { { untilAt: number, count: number } } = {}
local seeds: { [number]: number } = {}
local jawState = "hidden"
local jawSnap = -math.huge
local jawStart = 0
local jawGoal = Vector3.zero
local jawFrom = Vector3.zero
local tierNow = "full"

local function camera()
	return require(script.Parent.CameraController)
end

local function sound()
	return require(script.Parent.SoundController)
end

local function worldParticles(): number
	return require(script.Parent.VfxController).particleLive()
end

local function ghost(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function paint(part: BasePart, hex: string, material: Enum.Material)
	part.Color = UIKit.hex(hex)
	part.Material = material
	if material == Enum.Material.Plastic then
		part.MaterialVariant = "Stud_Studs"
	end
end

local function hide(part: BasePart)
	part.Transparency = 1
	part.Parent = folder
end

local function wedge(name: string, size: Vector3, hex: string): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	ghost(part)
	paint(part, hex, Enum.Material.Plastic)
	hide(part)
	return part
end

local function block(name: string, size: Vector3, hex: string, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Shape = shape
	ghost(part)
	paint(part, hex, if shape == Enum.PartType.Ball then Enum.Material.Neon else Enum.Material.Plastic)
	hide(part)
	return part
end

local function sequenceSize(size: number): NumberSequence
	local shrink = Vfx.gore.shrinkStart
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(shrink, size),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function sequenceFade(opacity: number, fade: number): NumberSequence
	local startT = 1 - opacity
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, startT),
		NumberSequenceKeypoint.new(fade, startT),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function makeEmitter(index: number, role: string): Host
	local root = folder
	local part = block(`GoreEmit{index}`, Vector3.new(0.2, 0.2, 0.2), Vfx.gore.core, Enum.PartType.Ball)
	part.Transparency = 1
	if root ~= nil then
		part.Parent = root
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = role
	emitter.Rate = 0
	emitter.Enabled = true
	emitter.LightInfluence = 0
	emitter.LockedToPart = false
	emitter.Texture = if role == "secondary"
		then "rbxasset://textures/particles/bubble_main.dds"
		else "rbxasset://textures/particles/smoke_main.dds"
	if role == "ichor" then
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = NumberSequence.new(-0.65, 0)
	end
	emitter.Parent = part
	return { part = part, emitter = emitter, life = 0, count = 0 }
end

local function makePrey(index: number): (Model, { BasePart })
	local model = Instance.new("Model")
	model.Name = `Spinefry{index}`
	local parts: { BasePart } = {}
	local body = block("Body", Vector3.new(0.35, 0.22, 0.9), Vfx.gore.highlight, Enum.PartType.Ball)
	body.Material = Enum.Material.Neon
	body.Parent = model
	table.insert(parts, body)
	for spike = 1, 4 do
		local tooth = wedge(`Spike{spike}`, Vector3.new(0.16, 0.28, 0.2), Vfx.gore.core)
		tooth.CFrame = CFrame.new(0, 0.18, (spike - 2.5) * 0.17)
		tooth.Parent = model
		table.insert(parts, tooth)
	end
	model.PrimaryPart = body
	model.Parent = folder
	return model, parts
end

local function makeForm(index: number): FormSlot
	local jaws: { BasePart } = {}
	local teeth: { BasePart } = {}
	local pupils: { BasePart } = {}
	local left = wedge(`FormJawL{index}`, Vector3.new(0.9, 0.45, 1.4), Vfx.gore.jaw)
	local right = wedge(`FormJawR{index}`, Vector3.new(0.9, 0.45, 1.4), Vfx.gore.jaw)
	table.insert(jaws, left)
	table.insert(jaws, right)
	for tooth = 1, 6 do
		local piece = wedge(`FormCone{index}_{tooth}`, Vector3.new(0.14, 0.22, 0.18), Vfx.gore.tooth)
		piece.Material = Enum.Material.SmoothPlastic
		table.insert(teeth, piece)
	end
	for eye = 1, 2 do
		local pupil = block(`FormPupil{index}_{eye}`, Vector3.new(0.16, 0.16, 0.16), Vfx.gore.eye, Enum.PartType.Ball)
		table.insert(pupils, pupil)
	end
	local rim = Instance.new("Highlight")
	rim.Name = `FormRim{index}`
	rim.FillTransparency = 1
	rim.OutlineTransparency = 0.15
	rim.OutlineColor = UIKit.hex(Vfx.gore.core)
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Enabled = false
	rim.Parent = folder
	local prey, preyParts = makePrey(index)
	return {
		on = false,
		done = true,
		reveal = false,
		trueForm = false,
		mild = false,
		reduced = false,
		model = nil,
		baseScale = 1,
		plan = nil,
		start = 0,
		seed = 0,
		sounded = false,
		preyBurst = false,
		eyes = {},
		jaws = jaws,
		teeth = teeth,
		pupils = pupils,
		highlight = rim,
		prey = prey,
		preyParts = preyParts,
	}
end

local function refreshTier()
	local settings = UserSettings():GetService("UserGameSettings")
	tierNow = Vfx.qualityTier(settings.SavedQualityLevel.Value)
end

local warmKling: (Folder) -> ()

local function warm()
	if warmed then
		return
	end
	warmed = true
	refreshTier()
	local root = Instance.new("Folder")
	root.Name = "ClientGore"
	root.Parent = Workspace
	folder = root
	trove:Add(root)
	local caps = Vfx.gore.pool
	monochrome.Name = "LocalImpact"
	monochrome.Enabled = false
	monochrome.Parent = Lighting
	trove:Add(monochrome)
	local roles = { "ichor", "secondary", "mist" }
	for index = 1, caps.emitter do
		hosts[index] = makeEmitter(index, roles[index])
	end
	for index = 1, caps.chunk do
		local tint = if index % 3 == 0
			then Vfx.gore.black
			elseif index % 2 == 0 then Vfx.gore.core
			else Vfx.gore.highlight
		local part = block("IchorChunk", Vector3.one, tint, Enum.PartType.Block)
		chunks[index] = { part = part, velocity = Vector3.zero }
	end
	for index = 1, caps.stain do
		local parts: { Part } = {}
		for lobe = 1, 3 do
			local tint = if lobe == 1 then Vfx.gore.core else Vfx.gore.highlight
			local disc = block("WaterStain", Vector3.one, tint, Enum.PartType.Cylinder)
			disc.Material = Enum.Material.SmoothPlastic
			table.insert(parts, disc)
		end
		stains[index] = { parts = parts, start = -math.huge }
	end
	local anchor = block("LightAnchor", Vector3.new(0.2, 0.2, 0.2), Vfx.gore.highlight, Enum.PartType.Ball)
	lightAnchor = anchor
	for index = 1, caps.light do
		local lamp = Instance.new("PointLight")
		lamp.Name = `GoreLight{index}`
		lamp.Brightness = 0
		lamp.Range = 6
		lamp.Shadows = false
		lamp.Enabled = false
		lamp.Color = UIKit.hex(Vfx.gore.highlight)
		lamp.Parent = anchor
		lights[index] = lamp
	end
	for index = 1, caps.ring do
		local ring = block(`Ripple{index}`, Vector3.new(0.08, 3.2, 3.2), Vfx.gore.secondary, Enum.PartType.Cylinder)
		rings[index] = ring
	end
	shadow = block("Shadow", Vector3.new(0.06, 5, 5), Vfx.gore.jaw, Enum.PartType.Cylinder)
	local left = wedge("JawL", Vector3.new(2.2, 0.8, 2.8), Vfx.gore.jaw)
	local right = wedge("JawR", Vector3.new(2.2, 0.8, 2.8), Vfx.gore.jaw)
	table.insert(jawParts, left)
	table.insert(jawParts, right)
	for index = 1, 6 do
		local tooth = wedge(`Cone{index}`, Vector3.new(0.28, 0.45, 0.32), Vfx.gore.tooth)
		tooth.Material = Enum.Material.SmoothPlastic
		table.insert(jawParts, tooth)
	end
	for index = 1, 2 do
		local eye = block(`Eye{index}`, Vector3.new(0.28, 0.28, 0.28), Vfx.gore.eye, Enum.PartType.Ball)
		table.insert(jawEyes, eye)
	end
	for index = 1, caps.form do
		forms[index] = makeForm(index)
	end
	local glow = Instance.new("Highlight")
	glow.Name = "Immunity"
	glow.FillColor = UIKit.hex(Vfx.gore.secondary)
	glow.OutlineColor = UIKit.hex(Vfx.gore.secondary)
	glow.FillTransparency = 0.82
	glow.OutlineTransparency = 0.35
	glow.Enabled = false
	glow.Parent = root
	shimmer = glow
	warmKling(root)
end

local function playVoices(kind: string, seed: number)
	local settings = ClientStore.get()
	if GuiService.ReducedMotionEnabled or settings.flashes == 1 or settings.spooky == 1 or camera().metering() then
		return
	end
	local cap = 5
	local plan = GorePlan.voices(kind, seed, cap, 0)
	local cues: { string } = {}
	local rates: { number } = {}
	for _, voice in plan do
		table.insert(cues, voice.cue)
		table.insert(rates, voice.pitch)
	end
	sound().gore(cues, rates)
end

-- Remember a server seed for the local reveal. `takeSeed` consumes it.
function GoreVfx.noteSeed(creatureId: number, seed: number)
	seeds[creatureId] = seed
end

function GoreVfx.peekSeed(creatureId: number): number
	return seeds[creatureId] or 0
end

function GoreVfx.takeSeed(creatureId: number): number
	local seed = seeds[creatureId]
	seeds[creatureId] = nil
	if seed == nil then
		return 0
	end
	return seed
end

local function viewDistance(at: Vector3): number
	local cam = Workspace.CurrentCamera
	if cam == nil then
		return 0
	end
	return (cam.CFrame.Position - at).Magnitude
end

local function flashesReduced(): boolean
	return ClientStore.get().flashes == 1 or GuiService.ReducedMotionEnabled
end

local function trackWater(count: number, lifeSec: number)
	if count <= 0 then
		return
	end
	waterAlive += count
	table.insert(waterExpiries, { untilAt = os.clock() + lifeSec, count = count })
end

local function retireWater(now: number)
	local index = 1
	while index <= #waterExpiries do
		local row = waterExpiries[index]
		if row.untilAt <= now then
			waterAlive -= row.count
			table.remove(waterExpiries, index)
		else
			index += 1
		end
	end
	if waterAlive < 0 then
		waterAlive = 0
	end
end

local function claimShock(own: boolean): LiveRing?
	local oldest: LiveRing? = nil
	local foreign: LiveRing? = nil
	for _, ring in shockRings do
		if not ring.on then
			return ring
		end
		if not ring.own and foreign == nil then
			foreign = ring
		end
		if oldest == nil or ring.start < oldest.start then
			oldest = ring
		end
	end
	if own and foreign ~= nil then
		return foreign
	end
	return oldest
end

local function hidePart(part: BasePart?)
	if part ~= nil then
		part.Transparency = 1
	end
end

function warmKling(root: Folder)
	local caps = Vfx.kling.pool
	for index = 1, caps.shock do
		local part = block(`Shock{index}`, Vector3.new(0.14, 1, 1), Vfx.kling.ringColor, Enum.PartType.Cylinder)
		part.Material = Enum.Material.Neon
		shockRings[index] = {
			part = part,
			on = false,
			own = true,
			start = 0,
			life = 0,
			at = Vector3.zero,
			startD = 1,
			endD = 6,
			thin = false,
		}
	end
	local spark = block("ShockSpark", Vector3.new(0.2, 0.2, 0.2), Vfx.kling.ringColor, Enum.PartType.Ball)
	spark.Transparency = 1
	spark.Parent = root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Spark"
	emitter.Rate = 0
	emitter.Enabled = true
	emitter.LightInfluence = 0
	emitter.LightEmission = 0.6
	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Lifetime = NumberRange.new(0.2, 0.45)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(UIKit.hex(Vfx.kling.ringColor))
	emitter.Parent = spark
	sparkPart = spark
	sparkEmitter = emitter
	circlePart = block("SummonRing", Vector3.new(0.18, 6, 6), Vfx.kling.lakes[1], Enum.PartType.Cylinder)
	circlePart.Material = Enum.Material.Neon
	runePart = block("SummonRune", Vector3.new(0.1, 7.2, 7.2), Vfx.kling.lakes[1], Enum.PartType.Cylinder)
	runePart.Material = Enum.Material.Neon
	local lamp = Instance.new("PointLight")
	lamp.Name = "SummonLight"
	lamp.Brightness = 0
	lamp.Range = 8
	lamp.Shadows = false
	lamp.Enabled = false
	lamp.Parent = circlePart
	circleLight = lamp
	for index = 1, caps.column do
		local segment = block(`Column{index}`, Vector3.new(0.9, 1.4, 0.9), Vfx.water, Enum.PartType.Cylinder)
		segment.Material = Enum.Material.Neon
		columnParts[index] = segment
	end
	sheetPart = block("WaterSheet", Vector3.new(0.2, 4, 1.4), Vfx.water, Enum.PartType.Cylinder)
	sheetPart.Material = Enum.Material.Neon
end

-- Flat golden ring on a water bounce. Perfect adds the thinner ring and a few sparks.
function GoreVfx.shock(at: Vector3, perfect: boolean, own: boolean?)
	warm()
	local mine = own ~= false
	local dist = if mine then 0 else viewDistance(at)
	local plan = KlingPlan.shock(tierNow, perfect, flashesReduced(), if mine then "local" else "other", dist, 1)
	for index = 1, plan.rings do
		local ring = claimShock(mine)
		if ring == nil then
			break
		end
		local thin = index > 1
		ring.on = true
		ring.own = mine
		ring.start = os.clock()
		ring.life = plan.lifeSec
		ring.at = at
		ring.startD = plan.scaleStart
		ring.endD = if thin then plan.thinEnd else plan.scaleEnd
		ring.thin = thin
		ring.part.Color = UIKit.hex(if thin then plan.thinColor else plan.color)
		ring.part.Material = Enum.Material.Neon
		ring.part.Transparency = 0.12
	end
	local host = sparkEmitter
	local anchor = sparkPart
	if plan.sparks <= 0 or host == nil or anchor == nil then
		return
	end
	local room = Vfx.liveCap - worldParticles() - alive - waterAlive
	local count = math.min(plan.sparks, math.max(room, 0))
	if count <= 0 then
		return
	end
	anchor.Position = at
	host.Color = ColorSequence.new(UIKit.hex(plan.color))
	host.Speed = NumberRange.new(2, 5)
	host.Lifetime = NumberRange.new(0.2, 0.45)
	host:Emit(count)
	trackWater(count, plan.lifeSec)
end

-- Summoning circle and the water column, on the same clock as the reveal rise.
function GoreVfx.beginSummon(at: Vector3, lakeId: number, bloodMoon: boolean, tier: string, riseSec: number)
	warm()
	local plan = KlingPlan.circle(tier, lakeId, bloodMoon, flashesReduced(), lakeId)
	local column = KlingPlan.column(tier, false, "local", 0)
	summonOn = true
	summonStart = os.clock()
	summonAt = at
	summonColor = plan.color
	summonRise = riseSec
	summonSegments = column.segments
	summonParticles = column.particles
	summonLights = plan.lights
	summonParts = plan.parts
	summonSpin = plan.spinDeg
	summonSprayed = false
	local ring = circlePart
	local rune = runePart
	if ring ~= nil then
		ring.Color = UIKit.hex(plan.color)
	end
	if rune ~= nil then
		rune.Color = UIKit.hex(plan.color)
		rune.Transparency = if plan.parts < 2 then 1 else 0.35
	end
end

function GoreVfx.endSummon()
	summonOn = false
	summonSprayed = false
	hidePart(circlePart)
	hidePart(runePart)
	for _, part in columnParts do
		part.Transparency = 1
	end
	local lamp = circleLight
	if lamp ~= nil then
		lamp.Enabled = false
		lamp.Brightness = 0
	end
end

-- One clock for ordinary reveal pulses, grabs and both true-form impacts.
function GoreVfx.claimPulse(now: number): boolean
	if not GorePlan.allowImpact(true, flashesReduced(), camera().metering(), now - lastPulse) then
		return false
	end
	lastPulse = now
	return true
end

local function stain(at: Vector3, now: number, rng: Random)
	stainIndex = stainIndex % #stains + 1
	local mark = stains[stainIndex]
	mark.start = now
	local y = if at.Z >= PondRegions.lakeMinZ then PondRegions.waterTop else tankY
	local center = Vector3.new(at.X, y + 0.05, at.Z)
	local angle = rng:NextNumber(0, math.pi * 2)
	for i, part in mark.parts do
		local radius = if i == 1 then 0 else i * 0.93
		local d = Vfx.gore.stainDiameter / i
		part.Size = Vector3.new(0.035, d * 0.76, d)
		part.CFrame = CFrame.new(center)
			* CFrame.Angles(0, angle + i, 0)
			* CFrame.new(radius, i * 0.01, 0)
			* CFrame.Angles(0, 0, math.pi / 2)
		part.Transparency = 0.32
	end
end

local function clearBurst()
	for _, host in hosts do
		host.emitter:Clear()
		host.count = 0
	end
	for _, chunk in chunks do
		chunk.part.Transparency = 1
	end
	alive = 0
	cinematic = false
	monochrome.Enabled = false
	local lamp = lights[3]
	if lamp ~= nil then
		lamp.Enabled = false
	end
end

local function impact(at: Vector3, seed: number, mild: boolean, reduced: boolean)
	warm()
	local now = os.clock()
	local cam = camera()
	local gentle = GorePlan.gentle(
		mild or ClientStore.get().spooky == 1,
		reduced or GuiService.ReducedMotionEnabled,
		ClientStore.get().flashes == 1,
		cam.metering()
	)
	-- Give a new bite the full budget even if the reveal mist is still alive.
	clearBurst()
	hitAt = at
	hitStart = now
	gentleBurst = gentle
	cinematic = not gentle and GoreVfx.claimPulse(now)
	if cinematic then
		local kick = GorePlan.punch(ClientStore.get().shake, false, false, seed)
		if kick.studs > 0 then
			cam.gorePunch(kick.studs, kick.durationMs, kick.fovDeg, kick.fovMs, Gore.timeline.hitPauseMs)
		end
		monochrome.Saturation = -1
		monochrome.Enabled = true
	end
	local plan = GorePlan.hit(tierNow, seed, gentle, alive, worldParticles() + waterAlive)
	local g = Vfx.gore
	for index, spray in plan.sprays do
		if spray.count <= 0 then
			continue
		end
		local host = hosts[index]
		local emitter = host.emitter
		local mist = spray.role == "mist"
		local speed = if gentle then 1.5 elseif mist then 4 else g.spraySpeed
		local size = if gentle then 0.28 elseif mist then g.mistSize else g.spraySize
		local gravity = if gentle then Vfx.kling.mildGravity elseif mist then 0.4 else Vfx.kling.gooGravity
		host.part.Position = at
		host.count = spray.count
		host.life = spray.lifeSec
		emitter.Color = if spray.role == "ichor"
			then ColorSequence.new(UIKit.hex(g.highlight), UIKit.hex(g.core))
			else ColorSequence.new(UIKit.hex(spray.color))
		emitter.Lifetime = NumberRange.new(spray.lifeSec * 0.85, spray.lifeSec)
		emitter.Transparency = sequenceFade(if gentle then 0.5 else spray.opacity, spray.fadeStart)
		emitter.Size = sequenceSize(size)
		emitter.LightEmission = if gentle then 0 else 0.12
		emitter.Acceleration = Vector3.new(0, gravity, 0)
		emitter.Speed = NumberRange.new(speed * 0.5, speed)
		emitter.SpreadAngle = if gentle then Vector2.new(25, 25) else Vector2.new(145, 145)
		emitter.TimeScale = if cinematic then 0 else 1
		emitter:Emit(spray.count)
		alive += spray.count
	end
	if gentle then
		return
	end
	local rng = Random.new(seed)
	stain(at, now, rng)
	for i, chunk in chunks do
		if tierNow == "low" and i > #chunks / 2 then
			break
		end
		local angle = i * 2 * math.pi / (if tierNow == "low" then #chunks / 2 else #chunks)
			+ rng:NextNumber(-0.25, 0.25)
		local speed = rng:NextNumber(4, 10)
		chunk.velocity = Vector3.new(math.cos(angle) * speed, rng:NextNumber(5, 13), math.sin(angle) * speed)
		chunk.part.CFrame = CFrame.new(at)
		chunk.part.Transparency = 0
	end
	local lamp = lights[3]
	local anchor = lightAnchor
	if cinematic and plan.lights > 0 and lamp ~= nil and anchor ~= nil then
		anchor.Position = at
		lamp.Brightness = 0.65
		lamp.Enabled = true
	end
end

function GoreVfx.grabImpact(at: Vector3, seed: number, mild: boolean, reduced: boolean)
	jawSnap = os.clock()
	impact(at, seed, mild, reduced)
end

local function flat(part: Part, at: Vector3, diameter: number, transparency: number)
	part.Transparency = transparency
	part.Size = Vector3.new(0.08, diameter, diameter)
	part.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
end

-- Telegraph with a dark disc and teal eyes.
function GoreVfx.showJaws(at: Vector3, seed: number, own: boolean)
	if not own then
		return
	end
	warm()
	jawGoal = at
	if jawState == "rise" or jawState == "hold" then
		return
	end
	jawFrom = at - Vector3.new(0, 6, 0)
	jawState = "rise"
	jawStart = os.clock()
	playVoices("telegraph", seed)
	for _, eye in jawEyes do
		eye.Color = UIKit.hex(Vfx.kling.eyeColor)
		eye.Material = Enum.Material.Neon
	end
	for _, ringPart in rings do
		ringPart.Transparency = 0.45
	end
end

function GoreVfx.moveJaws(at: Vector3)
	jawGoal = at
end

function GoreVfx.sinkJaws()
	if jawState == "hidden" then
		return
	end
	jawFrom = jawGoal
	jawState = "sink"
	jawStart = os.clock()
	playVoices("splash", 1)
end

function GoreVfx.hideJaws()
	jawState = "hidden"
	for _, part in jawParts do
		part.Transparency = 1
	end
	for _, eye in jawEyes do
		eye.Transparency = 1
	end
	for _, ring in rings do
		ring.Transparency = 1
	end
	local disc = shadow
	if disc ~= nil then
		disc.Transparency = 1
	end
	hidePart(sheetPart)
	for _, lamp in lights do
		lamp.Enabled = false
		lamp.Brightness = 0
		if lightAnchor ~= nil then
			lamp.Parent = lightAnchor
		end
	end
end

local function claimForm(model: Model): FormSlot?
	for _, slot in forms do
		if slot.model == model and slot.on then
			return slot
		end
	end
	for _, slot in forms do
		if not slot.on then
			return slot
		end
	end
	local fallback = forms[1]
	if fallback ~= nil and fallback.model ~= nil and fallback.model ~= model then
		GoreVfx.releaseForm(fallback.model)
	end
	return fallback
end

-- Start a true-form beat on `model`. A model true-form set wins over the placeholder jaws.
function GoreVfx.beginForm(
	model: Model,
	_creatureId: number,
	seed: number,
	mild: boolean,
	yawn: boolean,
	reduced: boolean,
	reveal: boolean,
	own: boolean
)
	if not own then
		return
	end
	warm()
	local slot = claimForm(model)
	if slot == nil then
		return
	end
	slot.on = true
	slot.done = false
	slot.reveal = reveal
	slot.mild = mild
	slot.reduced = reduced
	slot.model = model
	slot.baseScale = model:GetScale()
	slot.plan = GorePlan.turn(seed, mild, yawn)
	slot.start = os.clock()
	slot.seed = seed
	slot.sounded = false
	slot.preyBurst = false
	slot.trueForm = TrueFormParts.hasSet(model)
	table.clear(slot.eyes)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") and string.sub(desc.Name, 1, 3) == "Eye" then
			table.insert(slot.eyes, desc)
		end
	end
	if slot.trueForm then
		TrueFormParts.prepare(model)
		for _, part in slot.jaws do
			part.Transparency = 1
		end
		for _, part in slot.teeth do
			part.Transparency = 1
		end
	end
	slot.highlight.Adornee = model
	slot.highlight.Enabled = false
	slot.highlight.OutlineColor = UIKit.hex(if mild then Vfx.gore.mild else Vfx.gore.core)
end

function GoreVfx.formDone(model: Model): boolean
	for _, slot in forms do
		if slot.model == model and slot.on then
			return slot.done
		end
	end
	return true
end

function GoreVfx.releaseForm(model: Model)
	for _, slot in forms do
		if slot.model == model then
			slot.on = false
			slot.done = true
			slot.model = nil
			slot.highlight.Adornee = nil
			slot.highlight.Enabled = false
			for _, part in slot.jaws do
				part.Transparency = 1
			end
			for _, part in slot.teeth do
				part.Transparency = 1
			end
			for _, part in slot.pupils do
				part.Transparency = 1
			end
			for _, part in slot.preyParts do
				part.Transparency = 1
			end
			if slot.trueForm then
				TrueFormParts.hide(model)
			end
			if model:GetScale() ~= slot.baseScale then
				model:ScaleTo(slot.baseScale)
			end
		end
	end
end

-- Five-second immunity outline. Not a dynamic light.
function GoreVfx.shimmer(model: Model)
	warm()
	local mark = shimmer
	if mark == nil then
		return
	end
	mark.Adornee = model
	mark.Enabled = true
	shimmerUntil = os.clock() + Vfx.gore.immunitySec
end

local function placeJaws(at: Vector3, openDeg: number, shown: number)
	local left = jawParts[1]
	local right = jawParts[2]
	local open = math.rad(openDeg)
	if left ~= nil then
		left.Transparency = 1 - shown
		left.CFrame = CFrame.new(at + Vector3.new(-0.7, 0.2, 0)) * CFrame.Angles(open, 0, 0)
	end
	if right ~= nil then
		right.Transparency = 1 - shown
		right.CFrame = CFrame.new(at + Vector3.new(0.7, 0.2, 0)) * CFrame.Angles(-open, 0, 0)
	end
	for index = 3, #jawParts do
		local tooth = jawParts[index]
		local angle = (index - 3) / 6 * math.pi * 2
		tooth.Transparency = if openDeg > 8 then 1 - shown else 1
		tooth.CFrame = CFrame.new(at + Vector3.new(math.cos(angle) * 0.55, 0, math.sin(angle) * 0.35))
	end
	for index, eye in jawEyes do
		local side = if index == 1 then -0.35 else 0.35
		eye.Transparency = 1 - shown
		eye.CFrame = CFrame.new(at + Vector3.new(side, 0.55, 0.4))
	end
	local eyeLamps = GorePlan.eyeLights(tierNow, GuiService.ReducedMotionEnabled, flashesReduced(), shown)
	local lampA = lights[1]
	local lampB = lights[2]
	local eyeA = jawEyes[1]
	local eyeB = jawEyes[2]
	if eyeLamps > 0 and lampA ~= nil and eyeA ~= nil then
		lampA.Parent = eyeA
		lampA.Enabled = true
		lampA.Brightness = 0.7
	elseif lampA ~= nil then
		lampA.Enabled = false
		lampA.Brightness = 0
	end
	if eyeLamps > 1 and lampB ~= nil and eyeB ~= nil then
		lampB.Parent = eyeB
		lampB.Enabled = true
		lampB.Brightness = 0.7
	elseif lampB ~= nil then
		lampB.Enabled = false
		lampB.Brightness = 0
	end
end

local function placeEyes(at: Vector3, open: number)
	for index, eye in jawEyes do
		local side = if index == 1 then -0.45 else 0.45
		local size = 0.08 + open * 0.52
		eye.Transparency = 1 - open
		eye.Size = Vector3.new(size, size, size)
		eye.Color = UIKit.hex(Vfx.kling.eyeColor)
		eye.Material = Enum.Material.Neon
		eye.CFrame = CFrame.new(at + Vector3.new(side, -1.15 + open * 0.35, 0.15))
	end
end

local function placeSheet(at: Vector3, alpha: number)
	local part = sheetPart
	if part == nil then
		return
	end
	if alpha <= 0 then
		part.Transparency = 1
		return
	end
	local width = 1.4 + alpha * 6
	part.Transparency = 0.4 + (1 - alpha) * 0.35
	part.Size = Vector3.new(0.22, width, width * 0.4)
	part.Color = UIKit.hex(Vfx.gore.secondary)
	part.Material = Enum.Material.Neon
	part.CFrame = CFrame.new(at + Vector3.new(0, -0.4 + alpha * 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

local function decalTransparency(base: number, now: number): number
	return GorePlan.markTransparency(base, now - jawStart, Vfx.gore.telegraphFadeSec)
end

local function stepJaws(now: number)
	if jawState == "hidden" then
		return
	end
	if flashesReduced() then
		if jawState == "sink" then
			GoreVfx.hideJaws()
			return
		end
		hidePart(sheetPart)
		for _, ring in rings do
			hidePart(ring)
		end
		hidePart(shadow)
		placeJaws(jawGoal, 18, 0.7)
		return
	end
	if jawState == "rise" then
		local age = now - jawStart
		local open = KlingPlan.eyeOpen(age)
		local disc = shadow
		if disc ~= nil then
			local base = 0.72 - open * 0.28
			flat(
				disc,
				Vector3.new(jawGoal.X, jawGoal.Y - 2.6, jawGoal.Z),
				3.2 + open * 3.4,
				decalTransparency(base, now)
			)
		end
		if age < Vfx.kling.eyeOpenSec then
			placeJaws(jawGoal - Vector3.new(0, 4, 0), 6, 0)
			placeEyes(jawGoal, open)
			placeSheet(jawGoal, 0)
			return
		end
		local span = math.max(0.05, Vfx.gore.telegraphSec - Vfx.kling.eyeOpenSec)
		local rise = math.clamp((age - Vfx.kling.eyeOpenSec) / span, 0, 1)
		local at = jawFrom:Lerp(jawGoal, rise)
		placeJaws(at, 18 + 30 * rise, rise)
		placeEyes(jawGoal, 1)
		placeSheet(at, rise)
		for index, ring in rings do
			local wave = (rise + index * 0.2) % 1
			local base = 0.35 + wave * 0.5
			flat(ring, Vector3.new(jawGoal.X, jawGoal.Y - 2.2, jawGoal.Z), 2 + wave * 5, decalTransparency(base, now))
		end
		if rise >= 1 then
			jawState = "hold"
		end
		return
	end
	local duration = if jawState == "sink" then 0.6 else Vfx.gore.telegraphSec
	local alpha = math.clamp((now - jawStart) / duration, 0, 1)
	local shown = 1
	local at = jawGoal
	local openDeg = if now - jawSnap < Gore.timeline.hitPauseMs / 1000 then 0 else 48
	if jawState == "sink" then
		at = jawFrom - Vector3.new(0, 6 * alpha, 0)
		openDeg = 36 * (1 - alpha)
		shown = 1 - alpha
		placeSheet(at, shown)
		if alpha >= 1 then
			GoreVfx.hideJaws()
			return
		end
	end
	placeJaws(at, openDeg, shown)
	local disc = shadow
	if disc ~= nil then
		flat(disc, Vector3.new(jawGoal.X, jawGoal.Y - 2.5, jawGoal.Z), 4 + alpha * 2, decalTransparency(0.55, now))
	end
	for index, ring in rings do
		local wave = (alpha + index * 0.2) % 1
		local base = 0.35 + wave * 0.5
		flat(ring, Vector3.new(jawGoal.X, jawGoal.Y - 2.2, jawGoal.Z), 2 + wave * 5, decalTransparency(base, now))
	end
end

local function stepSummon(now: number)
	if not summonOn then
		return
	end
	local age = now - summonStart
	local alpha = KlingPlan.circleAlpha(age, summonRise, Vfx.kling.flareSec, Vfx.kling.fadeAfterRiseSec)
	local spin = math.rad(summonSpin * age)
	local pulse = 1 + Vfx.kling.pulseAmp * math.sin(age * 7)
	local ring = circlePart
	if ring ~= nil then
		local diameter = 5.5 * pulse
		ring.Transparency = 1 - alpha * 0.82
		ring.Size = Vector3.new(0.18, diameter, diameter)
		ring.CFrame = CFrame.new(summonAt) * CFrame.Angles(0, spin, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	local rune = runePart
	if rune ~= nil then
		if summonParts < 2 then
			rune.Transparency = 1
		else
			local diameter = 6.8 * pulse
			rune.Transparency = 1 - alpha * 0.55
			rune.Size = Vector3.new(0.1, diameter, diameter)
			rune.CFrame = CFrame.new(summonAt) * CFrame.Angles(0, -spin * 1.4, 0) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
	local lamp = circleLight
	if lamp ~= nil then
		local lit = summonLights > 0 and jawState == "hidden" and alpha > 0.15
		lamp.Enabled = lit
		lamp.Brightness = if lit then 0.7 * alpha else 0
		lamp.Color = UIKit.hex(summonColor)
	end
	if age >= summonRise then
		local riseAge = age - summonRise
		local u = math.clamp(riseAge / 0.55, 0, 1)
		local settled = u >= 1 and riseAge > 0.9
		for index, part in columnParts do
			if index > summonSegments or settled then
				part.Transparency = 1
			else
				local twist = spin * 1.6 + index * 1.2
				local radius = 0.55
				local y = u * (1.6 + index * 1.15)
				part.Transparency = 0.2 + (1 - u) * 0.45
				part.Size = Vector3.new(0.85, 1.35, 0.85)
				part.Color = UIKit.hex(Vfx.water)
				part.CFrame = CFrame.new(summonAt + Vector3.new(math.cos(twist) * radius, y, math.sin(twist) * radius))
					* CFrame.Angles(0, twist, math.rad(16))
			end
		end
		if not summonSprayed then
			summonSprayed = true
			local host = sparkEmitter
			local anchor = sparkPart
			local room = Vfx.liveCap - worldParticles() - alive - waterAlive
			local count = math.min(summonParticles, math.max(room, 0))
			if host ~= nil and anchor ~= nil and count > 0 then
				anchor.Position = summonAt
				host.Color = ColorSequence.new(UIKit.hex(Vfx.water))
				host.Speed = NumberRange.new(4, 9)
				host.Lifetime = NumberRange.new(0.35, 0.7)
				host:Emit(count)
				trackWater(count, 0.7)
			end
		end
	end
	if alpha <= 0 and age > summonRise + Vfx.kling.fadeAfterRiseSec + 0.8 then
		GoreVfx.endSummon()
	end
end

local function stepImpact(now: number)
	local calm = flashesReduced() or ClientStore.get().spooky == 1
	for _, mark in stains do
		if mark.start == -math.huge then
			continue
		end
		local fade = if calm then 1 else GorePlan.stainFade(now - mark.start)
		for _, part in mark.parts do
			part.Transparency = 0.32 + 0.68 * fade
		end
		if fade >= 1 then
			mark.start = -math.huge
		end
	end
	if hitStart == -math.huge then
		return
	end
	if (calm and not gentleBurst) or (cinematic and camera().metering()) then
		camera().stopGore()
		clearBurst()
		hitStart = -math.huge
		return
	end
	local elapsed = now - hitStart
	local age, rate = elapsed, 1
	if cinematic then
		age, rate = GorePlan.impactAge(elapsed)
		-- Hold monochrome through contact, then restore colour in a single continuous fade.
		local fade = math.clamp((elapsed * 1000 - Gore.timeline.hitPauseMs) / Vfx.flashMs, 0, 1)
		monochrome.Saturation = fade - 1
		monochrome.Enabled = fade < 1
		if fade >= 1 then
			lights[3].Enabled = false
		end
	end
	for _, host in hosts do
		if host.count == 0 then
			continue
		end
		host.emitter.TimeScale = rate
		if age >= host.life then
			alive -= host.count
			host.count = 0
		end
	end
	local u = math.min(1, age / Vfx.gore.chunkLife)
	for i, chunk in chunks do
		local part = chunk.part
		if part.Transparency == 1 then
			continue
		end
		local pos = hitAt + chunk.velocity * age + Vector3.new(0, Vfx.kling.gooGravity * age * age / 2, 0)
		part.CFrame = CFrame.new(pos) * CFrame.Angles(age * 9, i + age * 6, i * age)
		part.Size = Vector3.new(0.38, 0.26, 0.51) * math.max(0.01, GorePlan.sizeScale(u, Vfx.gore.shrinkStart))
		part.Transparency = GorePlan.fadeAlpha(u, Vfx.gore.fadeStartMin)
	end
	if u >= 1 and alive == 0 then
		hitStart = -math.huge
	end
end

local function stepForm(slot: FormSlot, now: number)
	local model = slot.model
	local plan = slot.plan
	if not slot.on or model == nil or plan == nil then
		return
	end
	if model.Parent == nil then
		GoreVfx.releaseForm(model)
		return
	end
	local age = (now - slot.start) * 1000
	local phase = GorePlan.phase(plan, age)
	local burstOff = plan.prey and age >= GorePlan.biteAt(plan) + Gore.timeline.hitPauseMs
	if slot.trueForm then
		if TrueFormParts.shownForPhase(phase) and not burstOff then
			TrueFormParts.show(model)
		else
			TrueFormParts.hide(model)
		end
	end
	if phase == "done" then
		GoreVfx.releaseForm(model)
		return
	end
	local reduced = slot.reduced or flashesReduced() or camera().metering()
	local pivot = model:GetPivot()
	local jaw = if reduced then 18 else GorePlan.jawDeg(plan, age)
	local pupil = if reduced or burstOff then 1 else GorePlan.pupil(plan, age)
	local open = math.rad(jaw)
	if not slot.trueForm and not burstOff then
		local left = slot.jaws[1]
		local right = slot.jaws[2]
		if left ~= nil then
			left.Transparency = 0
			left.CFrame = pivot * CFrame.new(-0.35, 0.15, 1.05) * CFrame.Angles(open, 0, 0)
		end
		if right ~= nil then
			right.Transparency = 0
			right.CFrame = pivot * CFrame.new(0.35, 0.15, 1.05) * CFrame.Angles(-open, 0, 0)
		end
		for index, tooth in slot.teeth do
			local angle = (index - 1) / #slot.teeth * math.pi * 2
			tooth.Transparency = if jaw > 6 then 0 else 1
			tooth.CFrame = pivot * CFrame.new(math.cos(angle) * 0.28, 0.05, 1.15 + math.sin(angle) * 0.12)
		end
	else
		for _, part in slot.jaws do
			part.Transparency = 1
		end
		for _, part in slot.teeth do
			part.Transparency = 1
		end
	end
	slot.highlight.Enabled = (phase == "morph" or phase == "hold") and not reduced and not burstOff
	local scale = if slot.reveal and not reduced then GorePlan.squash(plan, age) else 1
	if plan.prey and not reduced then
		scale *= 1 + Vfx.gore.snapScale * GorePlan.snap(plan, age)
	end
	if math.abs(model:GetScale() - slot.baseScale * scale) > 0.0001 then
		model:ScaleTo(slot.baseScale * scale)
	end
	for index, dot in slot.pupils do
		local eye = slot.eyes[index]
		local at = if eye ~= nil
			then eye.Position
			else (pivot * CFrame.new(if index == 1 then -0.2 else 0.2, 0.4, 0.8)).Position
		dot.Transparency = if pupil >= 0.99 then 1 else 0
		dot.Size = Vector3.new(0.18, 0.18, 0.18) * math.max(pupil, 0.08)
		dot.CFrame = CFrame.new(at)
	end
	if not plan.prey then
		return
	end
	local mouth = pivot * CFrame.new(0, 0.4, 1.25)
	if not slot.sounded and age >= plan.squashMs and age < GorePlan.biteAt(plan) then
		slot.sounded = true
		playVoices("turn", slot.seed)
		if slot.reveal then
			impact(mouth.Position, slot.seed, slot.mild, reduced)
		end
	end
	local bite = GorePlan.biteAt(plan)
	if not slot.preyBurst and age >= bite then
		slot.preyBurst = true
		for _, part in slot.preyParts do
			part.Transparency = 1
		end
		playVoices("impact", slot.seed)
		impact(mouth.Position, slot.seed + 1, slot.mild, reduced)
	elseif phase == "hold" and not slot.preyBurst and not reduced and not slot.mild then
		local t = (bite - age) / (bite - plan.squashMs - plan.morphMs)
		for _, part in slot.preyParts do
			part.Transparency = 0
		end
		slot.prey:PivotTo(if reduced then mouth else mouth * CFrame.new(0, -2 * t * t, t))
	end
end

local function stepShimmer(now: number)
	local mark = shimmer
	if mark == nil or not mark.Enabled then
		return
	end
	local adornee = mark.Adornee
	if adornee == nil or adornee.Parent == nil then
		mark.Enabled = false
		mark.Adornee = nil
		return
	end
	if now >= shimmerUntil then
		mark.Enabled = false
		mark.Adornee = nil
		return
	end
	local wave = if flashesReduced() then 0.55 else 0.35 + 0.25 * math.sin(now * 8)
	mark.OutlineTransparency = wave
end

local function stepShock(now: number)
	for _, ring in shockRings do
		if not ring.on then
			ring.part.Transparency = 1
			continue
		end
		local age = now - ring.start
		if ring.life <= 0 or age >= ring.life then
			ring.on = false
			ring.part.Transparency = 1
			continue
		end
		local u = age / ring.life
		local eased = 1 - (1 - u) * (1 - u)
		local width = ring.startD + (ring.endD - ring.startD) * eased
		local fade = KlingPlan.ringFade(u)
		ring.part.Size = Vector3.new(if ring.thin then 0.07 else 0.14, width, width)
		ring.part.Transparency = 0.12 + fade * 0.88
		ring.part.CFrame = CFrame.new(ring.at) * CFrame.Angles(0, 0, math.rad(90))
	end
end

local function step(now: number)
	if not warmed then
		return
	end
	retireWater(now)
	stepShock(now)
	stepSummon(now)
	stepImpact(now)
	stepJaws(now)
	for _, slot in forms do
		stepForm(slot, now)
	end
	stepShimmer(now)
end

function GoreVfx.particleAlive(): number
	return alive
end

function GoreVfx.waterAlive(): number
	return waterAlive
end

function GoreVfx.warmed(): boolean
	return warmed
end

function GoreVfx.init() end

function GoreVfx.start()
	trove:BindToRenderStep("GoreVfx", Enum.RenderPriority.Camera.Value + 3, function()
		step(os.clock())
	end)
end

return GoreVfx
