--!strict

-- Tweens for open, close, and press. Reduced motion writes the goal values immediately.

local TweenService = game:GetService("TweenService")

local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)

local Motion = {}

function Motion.play(instance: Instance, props: { [string]: any }, seconds: number, reduced: boolean)
	local span = MotionPlan.seconds(seconds, reduced)
	if span <= 0 then
		for key, value in props do
			(instance :: any)[key] = value
		end
		return
	end
	local tween =
		TweenService:Create(instance, TweenInfo.new(span, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tween:Play()
end

return Motion
