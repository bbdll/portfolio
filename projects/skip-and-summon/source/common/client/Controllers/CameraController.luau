--!strict

-- Dock camera, slow-mo side rig, and the 8 s replay angles.
-- Map v2 throws still leave the hub dock and fly +Z, up to the glacier length.
-- Side, rear, and front rigs keep a fixed offset on the stone, so a long skip stays framed.
-- Clear fog ends at 100000 studs. There is no camera far plane to extend.
-- The hub model streams Persistent, so the corridor and the far-shore landmark stay loaded.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local Trove = require(ReplicatedStorage.Packages.trove)

local CameraPlan = require(script.Parent.Parent.Util.CameraPlan)
local KlingPlan = require(script.Parent.Parent.Util.KlingPlan)
local Presentation = require(script.Parent.Parent.Util.Presentation)
local StoneRenderer = require(script.Parent.StoneRenderer)
local UIKit = require(script.Parent.Parent.UI.UIKit)

local CameraController = {}

local trove = Trove.new()
local clipMode = 1
local shakeSlider = 60
local baseFov = 70
local throwOn = false
local useSlow = false
local revealFront = false
local replaying = false
local replayStart = 0
local shakeAmp = 0
local shakeStart = 0
local shakeDuration = 0
local shakeHz = 8
local framing = 1
local pushStuds = 0
local pushMs = 0
local riseMs = 0
local actionsMs = 0
local pushStart = 0
local pushCancelled = false
local holdUntil = 0
local lastCf: CFrame? = nil
local ownMoment = false
local ownGen = 0
local meterOn = false
local grabRoot: BasePart? = nil
local goreAmp = 0
local goreStart = 0
local goreDur = 0
local goreFovAmp = 0
local goreFovStart = 0
local goreFovDur = 0
local tiltPeak = 0
local tiltStart = 0
local tiltSec = 0
local topBar: Frame? = nil
local bottomBar: Frame? = nil
local mark: TextLabel? = nil

local function dockCFrame(): CFrame?
	local player = Players.LocalPlayer
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local cf = root.CFrame
	local target = grabRoot
	local origin = if target ~= nil and target.Parent ~= nil then target.Position else cf.Position
	local position = origin + cf.RightVector * 2.2 + Vector3.new(0, 2.4, 0) - cf.LookVector * 6
	return CFrame.lookAt(position, origin + cf.LookVector * 30)
end

local function look(position: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(position, target)
end

function CameraController.setClipMode(mode: number)
	if mode == 0 or mode == 1 or mode == 2 then
		clipMode = mode
	end
end

function CameraController.setShake(slider: number)
	shakeSlider = slider
end

function CameraController.allows(serverSlow: boolean): boolean
	return CameraPlan.allow(serverSlow, clipMode)
end

function CameraController.beginThrow(serverSlow: boolean)
	throwOn = true
	useSlow = CameraPlan.allow(serverSlow, clipMode)
	revealFront = false
	replaying = false
end

function CameraController.beginReveal(doShake: boolean, tier: string?, huge: boolean?)
	revealFront = true
	local reduced = GuiService.ReducedMotionEnabled
	framing = if huge and not reduced then Vfx.hugeFrame else 1
	pushCancelled = false
	local row = if tier ~= nil then Vfx.reveal(tier) else nil
	if row ~= nil and not reduced then
		pushStuds = row.pushStuds
		pushMs = row.pushMs
		riseMs = row.riseMs
		actionsMs = row.actionsMs
	else
		pushStuds = 0
		pushMs = 0
		riseMs = 0
		actionsMs = 0
	end
	pushStart = os.clock()
	local shakeOn = doShake and row ~= nil and row.shake and row.shakeMs > 0
	if shakeOn and row ~= nil and Vfx.allowShake(shakeSlider, GuiService.ReducedMotionEnabled) then
		shakeAmp = CameraPlan.shakeStuds(shakeSlider)
		shakeStart = os.clock() + row.riseMs / 1000
		shakeDuration = row.shakeMs / 1000
		shakeHz = row.shakeHz
	else
		shakeAmp = 0
	end
end

function CameraController.endReveal()
	throwOn = false
	revealFront = false
	replaying = false
	shakeAmp = 0
	framing = 1
	pushStuds = 0
	pushMs = 0
	riseMs = 0
	actionsMs = 0
	pushCancelled = false
	tiltPeak = 0
end

-- Look up with the summon rise. The caller passes a peak already halved for reduced motion.
function CameraController.beginTilt(deg: number, seconds: number)
	if meterOn then
		return
	end
	tiltPeak = deg
	tiltSec = seconds
	tiltStart = os.clock()
end

-- Zero the dolly and drop the shake. The dock camera stays until the card closes.
function CameraController.skipMotion()
	pushCancelled = true
	pushStuds = 0
	pushMs = 0
	shakeAmp = 0
	tiltPeak = 0
end

function CameraController.hitPause()
	if GuiService.ReducedMotionEnabled or meterOn then
		return
	end
	holdUntil = os.clock() + Vfx.hitPauseMs / 1000
end

function CameraController.setMetering(on: boolean)
	local nextState = CameraPlan.onMeter({
		meterOn = meterOn,
		goreAmp = goreAmp,
		goreFovAmp = goreFovAmp,
		tiltPeak = tiltPeak,
	}, on)
	meterOn = nextState.meterOn
	if on then
		holdUntil = 0
	end
	goreAmp = nextState.goreAmp
	goreFovAmp = nextState.goreFovAmp
	tiltPeak = nextState.tiltPeak
end

function CameraController.metering(): boolean
	return meterOn
end

function CameraController.stopGore()
	if goreStart == holdUntil then
		holdUntil = 0
	end
	goreAmp = 0
	goreFovAmp = 0
end

function CameraController.followGrab(root: BasePart?)
	grabRoot = root
end

-- Side offset plus a short FOV kick. Meter timing, Shake 0, and reduced motion leave the camera alone.
function CameraController.gorePunch(studs: number, durationMs: number, fovDeg: number, fovMs: number, pauseMs: number)
	if meterOn or not Vfx.allowShake(shakeSlider, GuiService.ReducedMotionEnabled) then
		return
	end
	holdUntil = os.clock() + pauseMs / 1000
	goreAmp = studs
	goreStart = holdUntil
	goreDur = durationMs / 1000
	goreFovAmp = fovDeg
	goreFovStart = holdUntil
	goreFovDur = fovMs / 1000
end

local function goreShift(now: number): (number, number)
	local studs = 0
	if goreAmp > 0 and goreDur > 0 and not GuiService.ReducedMotionEnabled then
		studs = Vfx.shakeOffset(goreAmp, now - goreStart, goreDur, 8)
	end
	local fov = 0
	if goreFovAmp > 0 and goreFovDur > 0 and not GuiService.ReducedMotionEnabled then
		local elapsed = now - goreFovStart
		if elapsed >= 0 and elapsed < goreFovDur then
			local t = elapsed / goreFovDur
			local decay = (1 - t) * (1 - t)
			fov = goreFovAmp * decay
		end
	end
	return studs, fov
end

function CameraController.setOwnMoment(on: boolean)
	ownMoment = on
	if on then
		ownGen += 1
	end
end

-- Generation of the local Mythic/Secret catch, or 0 when that catch is not active.
function CameraController.ownGen(): number
	if not ownMoment then
		return 0
	end
	return ownGen
end

-- Drop the own-catch flag when the banner that started during it finishes its hold.
function CameraController.clearOwn(gen: number)
	if ownMoment and gen == ownGen then
		ownMoment = false
	end
end

-- Other players' Mythic/Secret banner. Skipped during the local throw and the local catch.
function CameraController.ping()
	if ownMoment or throwOn or revealFront or GuiService.ReducedMotionEnabled then
		return
	end
	local amp = Vfx.remoteStuds(shakeSlider)
	if amp <= 0 then
		return
	end
	shakeAmp = amp
	shakeStart = os.clock()
	shakeDuration = Vfx.remoteMs / 1000
	shakeHz = Vfx.remoteHz
end

function CameraController.replay()
	replaying = true
	replayStart = os.clock()
end

local function bars(on: boolean, showMark: boolean)
	local top = topBar
	local bottom = bottomBar
	local label = mark
	if top ~= nil then
		top.Visible = on
	end
	if bottom ~= nil then
		bottom.Visible = on
	end
	if label ~= nil then
		label.Visible = showMark
	end
end

local function frame(pose: StoneRenderer.Pose, kind: string, scale: number): CFrame
	local stonePos = pose.position
	local forward = pose.forward
	if kind == "side" then
		local sx, sz = CameraPlan.side(forward.X, forward.Z)
		local position = stonePos + Vector3.new(sx * 16 * scale, 5 * scale, sz * 16 * scale)
		return look(position, stonePos + Vector3.new(0, 1, 0))
	end
	if kind == "rear" then
		local position = stonePos - forward * 18 * scale + Vector3.new(0, 12 * scale, 0)
		return look(position, stonePos)
	end
	local landing = pose.landing
	local position = landing + forward * 12 * scale + Vector3.new(0, 3 * scale, 0)
	return look(position, landing + Vector3.new(0, 1.5, 0))
end

function CameraController.init() end

function CameraController.start()
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		baseFov = camera.FieldOfView
	end
	local player = Players.LocalPlayer
	local guiParent = if player ~= nil then player:WaitForChild("PlayerGui") else nil
	if guiParent ~= nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = "ClipBars"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 10
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		gui.Parent = guiParent
		trove:Add(gui)
		local top = Instance.new("Frame")
		top.Size = UDim2.fromScale(1, Presentation.letterbox)
		top.BackgroundColor3 = UIKit.hex(Presentation.ink)
		top.BorderSizePixel = 0
		top.Visible = false
		top.Parent = gui
		topBar = top
		local bottom = Instance.new("Frame")
		bottom.AnchorPoint = Vector2.new(0, 1)
		bottom.Position = UDim2.fromScale(0, 1)
		bottom.Size = UDim2.fromScale(1, Presentation.letterbox)
		bottom.BackgroundColor3 = UIKit.hex(Presentation.ink)
		bottom.BorderSizePixel = 0
		bottom.Visible = false
		bottom.Parent = gui
		bottomBar = bottom
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0, 1)
		label.Position = UDim2.new(0, 12, 1, -12)
		label.Size = UDim2.fromOffset(220, 18)
		label.FontFace = UIKit.font("label")
		label.TextSize = 14
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = UIKit.hex(Presentation.paper)
		label.Text = Strings.reveal.mark
		label.Visible = false
		label.Parent = gui
		mark = label
	end

	trove:BindToRenderStep("SkipCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local current = Workspace.CurrentCamera
		if current == nil then
			return
		end
		if os.clock() < holdUntil and lastCf ~= nil and not GuiService.ReducedMotionEnabled then
			current.CFrame = lastCf
			return
		end
		local stonePose = StoneRenderer.getPose()
		local chain = if stonePose ~= nil then stonePose.sample.chain else 0
		local playingReplay = replaying and os.clock() - replayStart < Presentation.replayPlaySec
		if replaying and not playingReplay then
			replaying = false
		end
		local kind = "dock"
		if playingReplay and stonePose ~= nil then
			local index = CameraPlan.replayIndex(os.clock() - replayStart)
			kind = if index == 1 then "side" elseif index == 2 then "rear" else "front"
		elseif revealFront and stonePose ~= nil then
			kind = "front"
		elseif throwOn and stonePose ~= nil then
			local rig = CameraPlan.rig(
				useSlow,
				stonePose.sample.simMs,
				stonePose.slowStartMs,
				stonePose.skipped,
				stonePose.sample.done
			)
			kind = if rig == "side" then "side" elseif rig == "front" then "front" else "dock"
		end
		local reducedNow = GuiService.ReducedMotionEnabled
		local scale = if revealFront and not playingReplay and not reducedNow then framing else 1
		local cf = if kind == "dock"
			then dockCFrame()
			else if stonePose ~= nil then frame(stonePose, kind, scale) else nil
		if cf == nil then
			bars(false, false)
			return
		end
		local push = 0
		if not pushCancelled then
			local ageMs = (os.clock() - pushStart) * 1000
			push = Vfx.cameraPush(pushStuds, ageMs, riseMs, pushMs, actionsMs, reducedNow)
		end
		if push > 0 then
			cf = cf + cf.LookVector * push
		end
		if shakeAmp > 0 and not GuiService.ReducedMotionEnabled then
			local offset = Vfx.shakeOffset(shakeAmp, os.clock() - shakeStart, shakeDuration, shakeHz)
			cf = cf + cf.RightVector * offset
		end
		local goreStuds, goreFov = goreShift(os.clock())
		if goreStuds ~= 0 then
			cf = cf + cf.RightVector * goreStuds
		end
		if tiltPeak ~= 0 and tiltSec > 0 then
			local deg = KlingPlan.tiltAt(os.clock() - tiltStart, tiltPeak, tiltSec)
			if deg ~= 0 then
				cf = cf * CFrame.Angles(math.rad(-deg), 0, 0)
			end
		end
		current.CameraType = Enum.CameraType.Scriptable
		current.FieldOfView = CameraPlan.fov(baseFov, chain) + goreFov
		lastCf = cf
		current.CFrame = cf
		local rigName = if kind == "side" then "side" elseif kind == "front" then "front" else "dock"
		bars(CameraPlan.letterbox(rigName :: CameraPlan.Rig, playingReplay), playingReplay)
	end)
end

return CameraController
