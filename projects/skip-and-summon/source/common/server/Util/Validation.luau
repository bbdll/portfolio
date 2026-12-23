--!strict

local Validation = {}

function Validation.isFiniteNumber(n: number): boolean
	return typeof(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

function Validation.int(n: number, lo: number, hi: number): boolean
	return Validation.isFiniteNumber(n) and n % 1 == 0 and n >= lo and n <= hi
end

function Validation.isUIntInRange(n: number, min: number, max: number): boolean
	return Validation.int(n, min, max)
end

function Validation.enum<T>(value: T, allowed: { T }): boolean
	for _, option in allowed do
		if value == option then
			return true
		end
	end
	return false
end

function Validation.isEnum<T>(value: T, allowed: { T }): boolean
	return Validation.enum(value, allowed)
end

function Validation.boundedString(s: string, maxLen: number): boolean
	return typeof(s) == "string" and utf8.len(s) ~= nil and #s <= maxLen
end

return Validation
