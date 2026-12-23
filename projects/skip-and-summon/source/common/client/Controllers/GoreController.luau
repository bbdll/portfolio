--!strict

-- Local ragdoll, fend ring, and gore event routing. Only the triggering player receives the event.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Gore = require(ReplicatedStorage.Shared.Config.Gore)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Trove = require(ReplicatedStorage.Packages.trove)

local GorePlan = require(script.Parent.Parent.Util.GorePlan)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local AquariumController = require(script.Parent.AquariumController)
local CameraController = require(script.Parent.CameraController)
local GoreVfx = require(script.Parent.GoreVfx)
local RevealController = require(script.Parent.RevealController)
local SoundController = require(script.Parent.SoundController)
local VfxController = require(script.Parent.VfxController)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local GoreController = {}

type Session = {
	on: boolean,
	userId: number,
	at: number,
	tossed: boolean,
	character: Model?,
	tossDir: Vector3,
	plan: GorePlan.Grab?,
	hidden: { [BasePart]: number },
	proxy: Model?,
	motorInputs: { GorePlan.MotorIn },
	motors: { Motor6D },
	flagIn: GorePlan.FlagIn?,
}

local trove = Trove.new()
local localUser = 0
local windowOn = false
local windowAt = 0
local nonce = 1
local button: TextButton? = nil
local ring: Frame? = nil
local session: Session = {
	on = false,
	userId = 0,
	at = 0,
	tossed = false,
	character = nil,
	tossDir = Vector3.new(0, 0, -1),
	plan = nil,
	hidden = {},
	proxy = nil,
	motorInputs = {},
	motors = {},
	flagIn = nil,
}

local function mildNow(): boolean
	return ClientStore.get().spooky == 1
end

local function reducedNow(): boolean
	return GuiService.ReducedMotionEnabled or ClientStore.get().flashes == 1
end

local function play(kind: string, seed: number)
	if reducedNow() or mildNow() or CameraController.metering() then
		return
	end
	local voices = GorePlan.voices(kind, seed, 5, 0)
	local cues: { string } = {}
	local rates: { number } = {}
	for _, voice in voices do
		table.insert(cues, voice.cue)
		table.insert(rates, voice.pitch)
	end
	SoundController.gore(cues, rates)
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function beside(root: BasePart): Vector3
	return root.Position + root.CFrame.LookVector * 3.5
end

local function nearestDock(pos: Vector3): Vector3
	local best = pos
	local bestD = math.huge
	for _, pivot in Gore.lakePivotX do
		for _, dock in Gore.docks do
			local point = Vector3.new(pivot + dock.x, dock.y, dock.z)
			local dx = point.X - pos.X
			local dy = point.Y - pos.Y
			local dz = point.Z - pos.Z
			local dist = dx * dx + dy * dy + dz * dz
			if dist < bestD then
				bestD = dist
				best = point
			end
		end
	end
	return best
end

local function clearSession()
	CameraController.followGrab(nil)
	if session.proxy ~= nil then
		session.proxy:Destroy()
		session.proxy = nil
	end
	table.clear(session.motors)
	session.flagIn = nil
	table.clear(session.motorInputs)
	for part, previous in session.hidden do
		if part.Parent ~= nil then
			part.LocalTransparencyModifier = previous
		end
	end
	table.clear(session.hidden)
end

local function restore(marker: boolean)
	if not session.on then
		return
	end
	session.on = false
	local character = session.character
	clearSession()
	windowOn = false
	GoreVfx.sinkJaws()
	if marker and character ~= nil then
		GoreVfx.shimmer(character)
	end
	session.character = nil
end

-- A network-owned avatar would replicate the toss. Simulate a script-free local copy instead.
local function localRig(character: Model): Model?
	local previous = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = previous
	if copy == nil then
		return nil
	end
	local root = rootOf(copy)
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil then
		copy:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.PlatformStand = true
	humanoid.EvaluateStateMachine = false
	for _, item in copy:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("Tool") or item:IsA("BillboardGui") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		end
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			session.hidden[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
	copy.Parent = Workspace
	CameraController.followGrab(root)
	return copy
end

local function socketFor(motor: Motor6D)
	local part0 = motor.Part0
	local part1 = motor.Part1
	if part0 == nil or part1 == nil or motor.Parent == nil or part0.Parent == nil or part1.Parent == nil then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "GoreSocketA"
	a0.CFrame = motor.C0
	a0.Parent = part0
	local a1 = Instance.new("Attachment")
	a1.Name = "GoreSocketB"
	a1.CFrame = motor.C1
	a1.Parent = part1
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = "GoreSocket"
	socket.Attachment0 = a0
	socket.Attachment1 = a1
	socket.LimitsEnabled = true
	socket.TwistLimitsEnabled = true
	socket.UpperAngle = 50
	socket.TwistLowerAngle = -40
	socket.TwistUpperAngle = 40
	socket.Parent = part0
end

local function beginRagdoll(character: Model, age: number, grab: GorePlan.Grab)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local flags: GorePlan.FlagIn = {
		requiresNeck = true,
		breakJointsOnDeath = true,
		platformStand = false,
		state = "Running",
	}
	local stateEnum: Enum.HumanoidStateType? = nil
	if humanoid ~= nil and humanoid.Parent ~= nil then
		stateEnum = humanoid:GetState()
		flags = {
			requiresNeck = humanoid.RequiresNeck,
			breakJointsOnDeath = humanoid.BreakJointsOnDeath,
			platformStand = humanoid.PlatformStand,
			state = stateEnum.Name,
		}
	end
	local inputs: { GorePlan.MotorIn } = {}
	local motors: { Motor6D } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") and desc.Parent ~= nil and desc.Part0 ~= nil and desc.Part1 ~= nil then
			table.insert(motors, desc)
			table.insert(inputs, {
				name = desc.Name,
				enabled = desc.Enabled,
				alive = true,
			})
		end
	end
	local applied = GorePlan.ragdoll(inputs, flags, age, grab.tossMs, grab.blendMs)
	if humanoid ~= nil and humanoid.Parent ~= nil then
		humanoid.RequiresNeck = applied.requiresNeck
		humanoid.BreakJointsOnDeath = applied.breakJointsOnDeath
		humanoid.PlatformStand = applied.platformStand
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		session.flagIn = flags
	end
	for index, motor in motors do
		local row = applied.motors[index]
		if row ~= nil and motor.Parent ~= nil then
			motor.Enabled = row.enabled
			if row.socket then
				socketFor(motor)
			end
		end
	end
	session.motorInputs = inputs
	session.motors = motors
end

local function stepRagdoll(character: Model, age: number, grab: GorePlan.Grab)
	local flags = session.flagIn
	if flags == nil then
		flags = {
			requiresNeck = true,
			breakJointsOnDeath = true,
			platformStand = false,
			state = "Running",
		}
	end
	local applied = GorePlan.ragdoll(session.motorInputs, flags, age, grab.tossMs, grab.blendMs)
	for index, motor in session.motors do
		local row = applied.motors[index]
		if row ~= nil and motor.Parent ~= nil then
			motor.Enabled = row.enabled
		end
	end
	local root = rootOf(character)
	if root ~= nil and root.Parent ~= nil and age <= grab.settleMs then
		local scale = GorePlan.settleScale(age, grab.tossMs, grab.settleMs)
		local flat, up = GorePlan.impulse(scale)
		root.AssemblyLinearVelocity = session.tossDir * flat + Vector3.new(0, up, 0)
	end
end

local function beginGrab(userId: number, seed: number, at: number)
	restore(false)
	local character = Players.LocalPlayer.Character
	local reduced = reducedNow() or CameraController.metering()
	session.on = true
	session.userId = userId
	session.at = at
	session.tossed = false
	session.character = character
	session.plan = GorePlan.grab(seed)
	session.tossDir = Vector3.new(0, 0, -1)
	if character == nil then
		return
	end
	local root = rootOf(character)
	if root == nil then
		return
	end
	local dock = nearestDock(root.Position)
	local flat = Vector3.new(dock.X - root.Position.X, 0, dock.Z - root.Position.Z)
	if flat.Magnitude > 0.1 then
		session.tossDir = flat.Unit
	end
	GoreVfx.showJaws(beside(root), seed, true)
	GoreVfx.grabImpact(root.Position, seed, mildNow(), reduced)
	play("impact", seed)
	if not reduced then
		session.proxy = localRig(character)
	end
end

local function stepGrab()
	local plan = session.plan
	if not session.on or plan == nil then
		return
	end
	local age = (Workspace:GetServerTimeNow() - session.at) * 1000
	if age >= plan.respawnMs then
		restore(true)
		return
	end
	local character = session.proxy
	if character == nil then
		return
	end
	if reducedNow() or CameraController.metering() or character.Parent == nil then
		clearSession()
		return
	end
	local root = rootOf(character)
	if root == nil then
		clearSession()
		return
	end
	GoreVfx.moveJaws(beside(root))
	if age < plan.tossMs then
		local speed = if age < plan.hitPauseMs then 0 else plan.liftStuds * 1000 / (plan.liftMs - plan.hitPauseMs)
		root.AssemblyLinearVelocity = Vector3.new(0, speed, 0)
		return
	end
	if not session.tossed then
		session.tossed = true
		beginRagdoll(character, age, plan)
	end
	if age >= plan.settleMs then
		root.Anchored = true
	else
		stepRagdoll(character, age, plan)
	end
end

local function stepWindow()
	local face = button
	local mark = ring
	if face == nil or mark == nil then
		return
	end
	if not windowOn then
		face.Visible = false
		return
	end
	local elapsed = Workspace:GetServerTimeNow() - windowAt
	local index, close = GorePlan.fendRing(elapsed)
	face.Visible = index ~= nil
	if index == nil then
		return
	end
	local scale = if reducedNow() then 1 - 0.12 * (index - 1) else 1 - 0.62 * close
	mark.Size = UDim2.fromScale(scale, scale)
end

local function tap()
	if not windowOn then
		return
	end
	Net.FendTap.Fire({
		nonce = nonce,
	})
	nonce += 1
	if nonce > 4000000000 then
		nonce = 1
	end
end

function GoreController.fendFromStone()
	tap()
end

local function onEvent(event: {
	kind: string,
	userId: number,
	creatureId: number,
	seed: number,
	at: number,
	plotId: number,
})
	if not GorePlan.isLocal(localUser, event.userId) then
		return
	end
	local kind = event.kind
	if kind == "Turn" then
		VfxController.noteTurn(event.creatureId, event.seed)
		RevealController.noteTurn(event.seed)
		return
	end
	if kind == "Prey" then
		return
	end
	if kind == "Predation" or kind == "Yawn" then
		AquariumController.playAmbient(event.plotId, event.creatureId, event.seed, kind == "Yawn")
		return
	end
	if kind == "Telegraph" then
		local character = Players.LocalPlayer.Character
		local root = if character ~= nil then rootOf(character) else nil
		if root ~= nil then
			GoreVfx.showJaws(beside(root), event.seed, true)
		end
		windowOn = true
		windowAt = event.at
	elseif kind == "Fended" then
		GoreVfx.sinkJaws()
		windowOn = false
		play("splash", event.seed)
	elseif kind == "Grab" then
		windowOn = false
		beginGrab(event.userId, event.seed, event.at)
	elseif kind == "Respawn" and event.userId == session.userId then
		restore(true)
	end
end

local function buildFend(parent: Instance)
	local px = math.max(GorePlan.buttonPx(), 44)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Fend"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = parent
	trove:Add(gui)
	local face = Instance.new("TextButton")
	face.Name = "Fend"
	face.AnchorPoint = Vector2.new(0.5, 1)
	face.Position = UDim2.new(0.5, 0, 1, -28)
	face.Size = UDim2.fromOffset(px, px)
	face.BackgroundColor3 = UIKit.hex(Vfx.gore.jaw)
	face.TextColor3 = UIKit.hex(Vfx.gore.highlight)
	face.FontFace = UIKit.font("label")
	face.TextSize = 16
	face.Text = Strings.gore.fend
	face.AutoButtonColor = true
	face.Modal = false
	face.Visible = false
	face.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = face
	local mark = Instance.new("Frame")
	mark.Name = "Ring"
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.Active = false
	mark.Parent = face
	local stroke = Instance.new("UIStroke")
	stroke.Color = UIKit.hex(Vfx.gore.secondary)
	stroke.Thickness = 3
	stroke.Parent = mark
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = mark
	face.Activated:Connect(tap)
	button = face
	ring = mark
end

function GoreController.init() end

function GoreController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	localUser = player.UserId
	buildFend(player:WaitForChild("PlayerGui"))
	trove:Add(Net.GoreEvent.On(onEvent))
	trove:Connect(player.CharacterRemoving, function()
		restore(false)
		GoreVfx.hideJaws()
		windowOn = false
	end)
	trove:Connect(RunService.Heartbeat, function()
		stepWindow()
		stepGrab()
	end)
end

return GoreController
