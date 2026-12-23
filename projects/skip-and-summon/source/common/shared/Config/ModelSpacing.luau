--!strict

-- The horizontal diagonal bounds the footprint at every yaw, including turns.
local Spacing = {
	normal = { diameter = 3.0, height = 1.65 },
	huge = { diameter = 3.5, height = 1.85 },
	pet = { diameter = 2.6, height = 2 },
	swim = 0.22,
	bob = 0.12,
	tilt = math.rad(4),
	ring = 5.25,
	hoverY = -1.2,
	equipSec = 0.65,
	equipHop = 1.35,
	angle = math.rad(55),
}

export type Target = { diameter: number, height: number }

function Spacing.fit(x: number, y: number, z: number, target: Target): number
	return math.min(target.diameter / math.sqrt(x * x + z * z), target.height / y)
end

function Spacing.petOffset(slot: number, count: number): (number, number)
	local theta = (slot - (count + 1) / 2) * Spacing.angle
	return math.sin(theta) * Spacing.ring, math.cos(theta) * Spacing.ring
end

return Spacing
