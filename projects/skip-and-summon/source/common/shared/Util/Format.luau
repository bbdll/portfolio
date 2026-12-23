--!strict

-- Number and time formatting for the HUD. Suffixes are K / M / B / T / Qa (GDD §11.1).

local Format = {}

type Suffix = {
	scale: number,
	suffix: string,
}

local SUFFIXES: { Suffix } = {
	{ scale = 1e15, suffix = "Qa" },
	{ scale = 1e12, suffix = "T" },
	{ scale = 1e9, suffix = "B" },
	{ scale = 1e6, suffix = "M" },
	{ scale = 1e3, suffix = "K" },
}

local function withCommas(n: number): string
	local text = tostring(n)
	local formatted = text
	while true do
		local replaced, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = replaced
		if count == 0 then
			break
		end
	end
	return formatted
end

local function trimDecimal(text: string): string
	local stripped = string.gsub(text, "%.0$", "")
	return stripped
end

function Format.short(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "0"
	end
	local sign = ""
	local abs = value
	if value < 0 then
		sign = "-"
		abs = -value
	end
	if abs < 10000 then
		return sign .. withCommas(math.floor(abs + 0.5))
	end
	for _, entry in SUFFIXES do
		local scale = entry.scale
		local suffix = entry.suffix
		if abs >= scale then
			local scaled = abs / scale
			return sign .. trimDecimal(string.format("%.1f", scaled)) .. suffix
		end
	end
	return sign .. withCommas(math.floor(abs + 0.5))
end

function Format.compactNumber(value: number): string
	return Format.short(value)
end

function Format.oneInX(n: number): string
	local rounded = math.floor(math.abs(n) + 0.5)
	return "1 in " .. withCommas(rounded)
end

function Format.clock(sec: number): string
	local whole = math.max(0, math.floor(sec))
	local hours = math.floor(whole / 3600)
	local minutes = math.floor((whole % 3600) / 60)
	local seconds = whole % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, seconds)
	end
	return string.format("%d:%02d", minutes, seconds)
end

function Format.percent(ratio: number, decimals: number?): string
	local places = decimals or 2
	local fmt = "%." .. tostring(places) .. "f"
	return string.format("%s%%", string.format(fmt, ratio * 100))
end

return Format
