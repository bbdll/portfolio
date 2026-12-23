--!strict

-- Short decimal text for luck multipliers. Trailing zeros are dropped.

local TextNum = {}

function TextNum.trim(value: number, decimals: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "0"
	end
	local text = string.format(`%.{decimals}f`, value)
	text = string.gsub(text, "(%..-)0+$", "%1")
	text = string.gsub(text, "%.$", "")
	return text
end

function TextNum.mult(value: number): string
	return TextNum.trim(value, 2)
end

return TextNum
