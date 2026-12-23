--!strict

-- D-pad and number keys open menus. ButtonB closes the open menu. A and R2 stay on the skip meters.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local SoundController = require(script.Parent.SoundController)
local UserInputService = game:GetService("UserInputService")

local HUDController = require(script.Parent.HUDController)
local PetController = require(script.Parent.PetController)
local FunController = require(script.Parent.FunController)
local MenuController = require(script.Parent.MenuController)
local RevealController = require(script.Parent.RevealController)
local InputMap = require(script.Parent.Parent.Util.InputMap)

local InputController = {}

local DIRECTION = {
	DPadUp = "up",
	DPadDown = "down",
	DPadLeft = "left",
	DPadRight = "right",
}

function InputController.init() end

local function press(button: GuiButton)
	if not button.Active or button.Name == "Outside" then
		return
	end
	SoundController.play("click")
	local state = ClientStore.get()
	if
		button:GetAttribute("HudPop")
		or GuiService.ReducedMotionEnabled
		or MotionPlan.reduced(state.flashes, state.shake)
	then
		return
	end
	local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = button
	scale.Scale = 1
	local pulse = TweenInfo.new(MotionPlan.pressSec / 2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
	TweenService:Create(scale, pulse, { Scale = MotionPlan.pressScale }):Play()
end

function InputController.start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			for _, hit in gui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
				if hit:IsA("GuiButton") then
					press(hit)
					break
				end
				if hit.Active then
					break
				end
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return then
			local selected = GuiService.SelectedObject
			if selected and selected:IsA("GuiButton") then
				press(selected)
			end
		end
		if processed then
			return
		end
		local key = input.KeyCode.Name
		if PetController.isOpen() or FunController.isOpen() then
			if InputMap.closeMenu(key) then
				if PetController.isOpen() then
					PetController.toggle()
				else
					FunController.toggle()
				end
			end
			return
		end
		if InputMap.closeMenu(key) and MenuController.isOpen() then
			MenuController.close()
			return
		end
		if MenuController.isOpen() then
			local direction = DIRECTION[key]
			if direction ~= nil then
				MenuController.nudge(direction)
			end
			return
		end
		if RevealController.isOpen() and InputMap.reveal(key) ~= nil then
			return
		end
		local menu = InputMap.menu(key)
		if menu ~= nil then
			MenuController.open(menu)
			return
		end
		if InputMap.auto(key) then
			HUDController.toggleAuto()
		end
	end)
end

return InputController
