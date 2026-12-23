--!strict

-- Which names the test runner loads. AppleDouble `._*` files are not tests.

local Include = {}

function Include.appleDouble(name: string): boolean
	return string.sub(name, 1, 2) == "._"
end

-- `report.luau` is the econ CLI, not a test.
function Include.file(name: string): boolean
	if Include.appleDouble(name) then
		return false
	end
	if name == "report.luau" then
		return false
	end
	return string.sub(name, -5) == ".luau"
end

return Include
