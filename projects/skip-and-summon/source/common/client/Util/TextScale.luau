--!strict

-- 150% text. Large accessibility sizes wrap and scroll; the touch floor stays 44 px.

local TextScale = {}

local applied = 1
local listeners: { () -> () } = {}

function TextScale.factor(token: string): number
	if token == "" then
		return 1
	end
	local numeric = tonumber(token)
	if numeric ~= nil then
		if numeric >= 1.5 then
			return 1.5
		end
		return 1
	end
	if string.find(token, "Large", 1, true) ~= nil then
		return 1.5
	end
	return 1
end

-- Last factor the client applied. Menus read this when they size a sheet.
function TextScale.current(): number
	return applied
end

-- Stores the factor and tells open sheets to resize. Same token does not notify again.
function TextScale.apply(token: string): number
	local nextFactor = TextScale.factor(token)
	if nextFactor == applied then
		return applied
	end
	applied = nextFactor
	for _, listener in listeners do
		listener()
	end
	return applied
end

function TextScale.onChanged(listener: () -> ())
	table.insert(listeners, listener)
end

return TextScale
