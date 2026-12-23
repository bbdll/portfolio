--!strict

-- Neighbour badges use the server rate. The owner's badge uses the live snapshot rate.

local PlotIncome = {}

function PlotIncome.shown(plotId: number, ownId: number, ownRate: number, reported: number?): number
	if plotId == ownId then
		return ownRate
	end
	if reported == nil or reported ~= reported or reported < 0 or reported == math.huge then
		return 0
	end
	return reported
end

return PlotIncome
