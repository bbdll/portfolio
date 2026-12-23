--!strict

-- Draws the stone from server bounce rows and workspace:GetServerTimeNow().
-- Client distance is never sent back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Trove = require(ReplicatedStorage.Packages.trove)

local Presentation = require(script.Parent.Parent.Util.Presentation)
local StonePath = require(script.Parent.Parent.Util.StonePath)
local SoundController = require(script.Parent.SoundController)
local VfxController = require(script.Parent.VfxController)

type Bounce = StonePath.Bounce
type Sample = StonePath.Sample

type Flight = {
	events: { Bounce },
	landing: number,
	startAt: number,
	speed: number,
	slowStartMs: number,
	useSlow: boolean,
	skippedAt: number?,
	origin: Vector3,
	forward: Vector3,
}

type Echo = {
	part: Part,
	reachPct: number,
	bounces: number,
	tier: number,
	startAt: number,
	speed: number,
	dropped: boolean,
}

export type Pose = {
	position: Vector3,
	forward: Vector3,
	landing: Vector3,
	origin: Vector3,
	sample: Sample,
	slowStartMs: number,
	useSlow: boolean,
	skipped: boolean,
}

local StoneRenderer = {}

local trove = Trove.new()
local flight: Flight? = nil
local pose: Pose? = nil
local stone: Part? = nil
local folder: Folder? = nil
local echoes: { [number]: Echo } = {}
local showOthers = true
local lakeLength = Lakes.list[1].length
local lastSkips = 0
local armedPlunk = false
local armedStone = 1
local lastEvents: { Bounce }? = nil
local lastLanding = 0
local lastOrigin = Vector3.zero
local lastForward = Vector3.zAxis

local function fxFolder(): Folder
	local existing = folder
	if existing ~= nil then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "ClientSkip"
	created.Parent = Workspace
	folder = created
	trove:Add(created)
	return created
end

local function ball(name: string, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1.4, 1.4, 1.4)
	part.Material = Enum.Material.Plastic
	part.Color = Color3.fromRGB(88, 96, 112)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

local function ownerStone(): Part
	local existing = stone
	if existing ~= nil then
		return existing
	end
	local created = ball("SkipStone", 0)
	stone = created
	return created
end

-- Water edge in front of DockSpawn, or the hub dock line when the map part is missing.
function StoneRenderer.lane(plot: number): (Vector3, Vector3)
	local plots = Workspace:FindFirstChild("Plots")
	if plots ~= nil then
		local model = plots:FindFirstChild("Plot" .. tostring(plot))
		if model ~= nil then
			local spawn = model:FindFirstChild("DockSpawn")
			if spawn ~= nil and spawn:IsA("BasePart") then
				local look = spawn.CFrame.LookVector
				local edge = spawn.Position + look * 6
				return Vector3.new(edge.X, Presentation.waterY, edge.Z), look
			end
		end
	end
	local x, y, z = StonePath.hubWaterEdge(plot)
	return Vector3.new(x, y, z), Vector3.new(0, 0, 1)
end

function StoneRenderer.ownPlot(position: Vector3): number
	local plots = Workspace:FindFirstChild("Plots")
	if plots ~= nil then
		local best: number? = nil
		local bestDist = math.huge
		for plot = 1, Presentation.plotCount do
			local model = plots:FindFirstChild("Plot" .. tostring(plot))
			local spawn = if model ~= nil then model:FindFirstChild("DockSpawn") else nil
			if spawn ~= nil and spawn:IsA("BasePart") then
				local dist = (spawn.Position - position).Magnitude
				if dist < bestDist then
					bestDist = dist
					best = plot
				end
			end
		end
		if best ~= nil then
			return best
		end
	end
	return StonePath.nearestHubPlot(position.X, position.Z)
end

function StoneRenderer.setContext(lakeId: number, show: boolean, flashesReduced: boolean)
	local lake = Lakes.byId[lakeId]
	if lake ~= nil then
		lakeLength = lake.length
	end
	showOthers = show
	VfxController.setReduced(flashesReduced)
end

function StoneRenderer.arm(plunk: boolean, stoneId: number)
	armedPlunk = plunk
	if stoneId == stoneId and stoneId >= 1 then
		armedStone = math.floor(stoneId)
	end
end

function StoneRenderer.play(
	events: { StonePath.WireBounce },
	landing: number,
	startAt: number,
	speed: number,
	useSlow: boolean,
	origin: Vector3,
	forward: Vector3
)
	local trimmed = StonePath.trim(events)
	lastEvents = trimmed
	lastLanding = landing
	lastOrigin = origin
	lastForward = forward
	lastSkips = 0
	flight = {
		events = trimmed,
		landing = landing,
		startAt = startAt,
		speed = speed,
		slowStartMs = StonePath.slowStartMs(trimmed),
		useSlow = useSlow,
		skippedAt = nil,
		origin = origin,
		forward = forward,
	}
	local part = ownerStone()
	part.Transparency = 0
	VfxController.beginThrow()
	VfxController.bindStone(part, armedStone)
	SoundController.resetChain()
	SoundController.cue("whoosh")
end

function StoneRenderer.replay()
	local events = lastEvents
	if events == nil or #events == 0 then
		return
	end
	local endMs = events[#events].tMs
	local speed = (endMs / 1000) / Presentation.replayPlaySec
	if speed <= 0 then
		speed = 1
	end
	lastSkips = 0
	flight = {
		events = events,
		landing = lastLanding,
		startAt = Workspace:GetServerTimeNow(),
		speed = speed,
		slowStartMs = 0,
		useSlow = false,
		skippedAt = nil,
		origin = lastOrigin,
		forward = lastForward,
	}
	local part = ownerStone()
	part.Transparency = 0
	VfxController.beginThrow()
	VfxController.bindStone(part, armedStone)
	SoundController.resetChain()
	SoundController.cue("whoosh")
end

function StoneRenderer.clear()
	flight = nil
	pose = nil
	lastSkips = 0
	VfxController.clearStone()
	local part = stone
	if part ~= nil then
		part.Transparency = 1
	end
end

function StoneRenderer.skipSlow()
	local current = flight
	if current == nil or current.skippedAt ~= nil or not current.useSlow then
		return
	end
	current.skippedAt = Workspace:GetServerTimeNow() - current.startAt
end

function StoneRenderer.slowing(): boolean
	local current = pose
	if current == nil or not current.useSlow or current.skipped or current.sample.done then
		return false
	end
	return current.sample.simMs >= current.slowStartMs
end

function StoneRenderer.getPose(): Pose?
	return pose
end

local function bounceKind(index: number, distStuds: number, count: number): (string, string)
	local frac = if lakeLength > 0 then distStuds / lakeLength else 0
	local zone = Vfx.zone(frac)
	if zone == "Shore" then
		return zone, "shore"
	end
	if armedPlunk and index >= count then
		return zone, "plunk"
	end
	return zone, "bounce"
end

local function stepFlight(now: number)
	local current = flight
	if current == nil then
		pose = nil
		return
	end
	local wall = now - current.startAt
	local sim = StonePath.simMs(wall, {
		speed = current.speed,
		slowStartMs = current.slowStartMs,
		useSlow = current.useSlow,
		skippedAt = current.skippedAt,
	})
	local sample = StonePath.sample(current.events, sim, current.landing)
	local hop = if sample.done then 0 else StonePath.hopHeight(sample.segmentU)
	local x, y, z = StonePath.offset(
		sample.dist,
		hop,
		current.origin.X,
		current.origin.Y,
		current.origin.Z,
		current.forward.X,
		current.forward.Y,
		current.forward.Z
	)
	local position = Vector3.new(x, y, z)
	ownerStone().CFrame = CFrame.new(position) * CFrame.Angles(sim / 180, 0, 0)
	if sample.skips > lastSkips then
		for index = lastSkips + 1, sample.skips do
			local event = current.events[index]
			if event ~= nil then
				local bx, by, bz = StonePath.offset(
					event.distStuds,
					0,
					current.origin.X,
					current.origin.Y,
					current.origin.Z,
					current.forward.X,
					current.forward.Y,
					current.forward.Z
				)
				local zone, kind = bounceKind(index, event.distStuds, #current.events)
				VfxController.splash(Vector3.new(bx, by, bz), index, event.perfect, zone, kind)
				SoundController.bounce(index, event.perfect, kind)
			end
		end
		VfxController.noteChain(sample.chain)
		SoundController.chain(sample.chain)
		lastSkips = sample.skips
	end
	pose = {
		position = position,
		forward = current.forward,
		landing = current.origin + current.forward * current.landing,
		origin = current.origin,
		sample = sample,
		slowStartMs = current.slowStartMs,
		useSlow = current.useSlow,
		skipped = current.skippedAt ~= nil,
	}
end

local function stepEchoes(now: number)
	for plot, echo in echoes do
		if not showOthers then
			echo.part.Transparency = 1
		else
			local origin, forward = StoneRenderer.lane(plot)
			local elapsed = now - echo.startAt
			if elapsed < 0 or elapsed ~= elapsed then
				elapsed = 0
			end
			local dist, done = StonePath.echoDist(echo.reachPct, lakeLength, echo.bounces, elapsed, echo.speed)
			local x, y, z = StonePath.offset(dist, 0, origin.X, origin.Y, origin.Z, forward.X, forward.Y, forward.Z)
			echo.part.CFrame = CFrame.new(x, y, z)
			echo.part.Transparency = if done then 1 else 0.35
			if done and not echo.dropped then
				echo.dropped = true
				VfxController.remoteDrop(Vector3.new(x, y, z), echo.tier)
			end
		end
	end
end

function StoneRenderer.init() end

function StoneRenderer.start()
	trove:Add(Net.ThrowEcho.On(function(echo)
		if not showOthers then
			return
		end
		local plot = echo.plot
		local existing = echoes[plot]
		local part = if existing ~= nil then existing.part else ball("EchoStone", 0.35)
		echoes[plot] = {
			part = part,
			reachPct = echo.reachPct,
			bounces = echo.bounces,
			tier = echo.tier,
			startAt = Workspace:GetServerTimeNow(),
			speed = 1,
			dropped = false,
		}
	end))
	trove:BindToRenderStep("SkipStone", Enum.RenderPriority.Camera.Value, function()
		local now = Workspace:GetServerTimeNow()
		stepFlight(now)
		stepEchoes(now)
	end)
end

return StoneRenderer
