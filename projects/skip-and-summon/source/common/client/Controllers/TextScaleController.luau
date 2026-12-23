--!strict

-- Listens for the 150% text size and grows wrapped labels. Scrolling frames already scroll.

local Players = game:GetService("Players")

local UIKit = require(script.Parent.Parent.UI.UIKit)
local TextScale = require(script.Parent.Parent.Util.TextScale)

local TextScaleController = {}

local factor = 1

local function token(): string
	local settings = UserSettings():GetService("UserGameSettings")
	local ok, value = pcall(function()
		-- any: PreferredTextSize is newer than the checked-in Roblox types.
		return (settings :: any).PreferredTextSize
	end)
	if not ok or value == nil then
		return ""
	end
	return tostring(value)
end

local function applyOne(inst: Instance, scale: number)
	if not (inst:IsA("TextLabel") or inst:IsA("TextButton")) then
		return
	end
	if inst.Name == "HitTarget" and inst.Text == "" then
		return
	end
	UIKit.outline(inst)
	if inst.TextScaled and inst:GetAttribute("BaseTextSize") == nil then
		return
	end
	local base = inst:GetAttribute("BaseTextSize")
	if typeof(base) ~= "number" then
		base = inst.TextSize
		inst:SetAttribute("BaseTextSize", base)
	end
	local size = math.floor((base :: number) * scale + 0.5)
	if size < 14 then
		size = 14
	end
	inst.TextWrapped = true
	inst.TextSize = size
	-- Scrolling copy grows vertically. Fixed chips shrink only when their text would clip.
	if inst.AutomaticSize == Enum.AutomaticSize.None then
		local limit = inst:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.Parent = inst
		inst.TextScaled = true
	end
end

function TextScaleController.init() end

function TextScaleController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local gui = player:WaitForChild("PlayerGui")
	local function refresh()
		factor = TextScale.factor(token())
		TextScale.apply(token())
		for _, inst in gui:GetDescendants() do
			applyOne(inst, factor)
		end
	end
	refresh()
	gui.DescendantAdded:Connect(function(inst)
		task.defer(function()
			if inst.Parent ~= nil then
				applyOne(inst, factor)
			end
		end)
	end)
	local settings = UserSettings():GetService("UserGameSettings")
	pcall(function()
		settings:GetPropertyChangedSignal("PreferredTextSize"):Connect(refresh)
	end)
end

return TextScaleController
