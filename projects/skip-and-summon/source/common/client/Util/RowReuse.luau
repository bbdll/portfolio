--!strict

-- A shop row whose id and text did not change keeps its icon host.

local RowReuse = {}

function RowReuse.keep(previous: string?, text: string): boolean
	return previous ~= nil and previous == text
end

return RowReuse
