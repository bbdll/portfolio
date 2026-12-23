--!strict

-- Snapshot and settings into the client store. Paid random stays hidden until policy is known.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Client)
local CameraController = require(script.Parent.CameraController)
local SoundController = require(script.Parent.SoundController)
local StoneRenderer = require(script.Parent.StoneRenderer)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)

local StateController = {}

local function feel(state: ClientStore.State)
	CameraController.setClipMode(state.clipCam)
	CameraController.setShake(state.shake)
	StoneRenderer.setContext(state.lake, state.showStones ~= 0, state.flashes == 1)
	SoundController.setVolumes(state.music, state.sfx, state.uiVolume)
	if not state.ready then
		return
	end
	SoundController.sync(state.lake, state.event, state.weather, state.tideEndsAt, Workspace:GetServerTimeNow())
end

function StateController.init() end

function StateController.start()
	local player = Players.LocalPlayer
	ClientStore.subscribe(feel)
	Net.Snapshot.On(function(snapshot)
		ClientStore.commit(ClientStore.applySnapshot(ClientStore.get(), snapshot))
	end)
	Net.StateDelta.On(function(delta)
		ClientStore.commit(ClientStore.applyDelta(ClientStore.get(), delta))
	end)
	Net.World.On(function(world)
		ClientStore.commit(ClientStore.applyWorld(ClientStore.get(), world))
	end)
	Net.TankUpdate.On(function(tank)
		ClientStore.commit(ClientStore.applyTank(ClientStore.get(), tank))
	end)
	Net.PlotReleased.On(function(payload)
		ClientStore.commit(ClientStore.dropPlot(ClientStore.get(), payload.plot))
	end)
	if player == nil then
		return
	end
	task.spawn(function()
		local ok, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		local restricted = true
		if ok and typeof(policy) == "table" and policy.ArePaidRandomItemsRestricted == false then
			restricted = false
		end
		ClientStore.commit(ClientStore.setRestricted(ClientStore.get(), restricted))
	end)
end

return StateController
