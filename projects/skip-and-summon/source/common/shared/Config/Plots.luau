--!strict

-- Hub plot row. Dock X = (index - center) * pitch. Docks at -96, -32, 32, 96.
-- Spawn faces +Z. The tank front is the visit point, looking at TankOrigin.
-- The Lune world build requires this file. common/server/PlotLayout.luau re-exports it in Roblox.

local PLOTS = 4
local PITCH = 64
local CENTER = 2.5

local Plots = {
	plots = PLOTS,
	pitch = PITCH,
	center = CENTER,
}

function Plots.dockX(plot: number): number
	return (plot - CENTER) * PITCH
end

-- DockSpawn (X, 1.1, -6).
function Plots.spawn(plot: number): (number, number, number)
	return Plots.dockX(plot), 1.1, -6
end

-- Visit point, then the tank origin it faces.
function Plots.tank(plot: number): (number, number, number, number, number, number)
	local x = Plots.dockX(plot)
	return x, 1.1, -26, x, 0.5, -38
end

-- Lowest free plot, or nil when the server is full.
function Plots.claim(occupied: { [number]: boolean }): number?
	for plot = 1, PLOTS do
		if occupied[plot] ~= true then
			return plot
		end
	end
	return nil
end

return Plots
