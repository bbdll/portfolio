--!strict
-- Scans a Creator Store file for scripts, obfuscation, hidden parts, and bad welds.
-- `lune run tools/scan_asset <file> [report.txt]` prints findings and exits 1 when any are present.
-- The optional report path (or `--out`) writes the same report. The scan does not modify the file.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- any: @lune/roblox instances are reflection-backed and are not Studio types.
type Dom = any

export type Finding = {
	kind: string,
	path: string,
	className: string,
	detail: string,
}

export type SoundHit = {
	path: string,
	soundId: string,
}

export type Report = {
	clean: boolean,
	counts: { [string]: number },
	findings: { Finding },
	sounds: { SoundHit },
}

export type Document = {
	format: string,
	xml: boolean,
	roots: { Dom },
	place: Dom?,
}

local TRANSPARENCY_MIN = 0.95
local TRANSPARENCY_SLOP = 1e-4
local MIN_AXIS = 0.05
local AXIS_SLOP = 1e-4
local MAX_DISTANCE = 5000
local DISTANCE_SLOP = 1e-2
local MAX_STRING = 500
local MAX_LINE = 1000
local MIN_ESCAPES = 8
local MIN_BASE64 = 48
local MAX_HITS = 30

local WELD_CLASS: { [string]: boolean } = {
	Weld = true,
	ManualWeld = true,
	Snap = true,
	WeldConstraint = true,
	Motor6D = true,
}

local PLACE_EXT = {
	[".rbxl"] = true,
	[".rbxlx"] = true,
}

local MODEL_EXT = {
	[".rbxm"] = true,
	[".rbxmx"] = true,
}

local XML_EXT = {
	[".rbxmx"] = true,
	[".rbxlx"] = true,
}

local ScanAsset = {}

local function extensionOf(path: string): string
	local ext = string.match(path, "%.([^%./\\]+)$")
	if ext == nil then
		return ""
	end
	return "." .. string.lower(ext)
end

local function oneLine(text: string): string
	local flat = string.gsub(text, "[\r\n\t]", " ")
	if #flat > 180 then
		return string.sub(flat, 1, 177) .. "..."
	end
	return flat
end

local function readProp(inst: Dom, name: string): any
	local ok, value = pcall(function()
		return inst[name]
	end)
	if ok then
		return value
	end
	return nil
end

local function isZero(value: any): boolean
	return typeof(value) == "Vector3" and value.X == 0 and value.Y == 0 and value.Z == 0
end

-- Position and CFrame are stored separately. Use whichever one actually places the part.
local function partPosition(part: Dom): any
	local pos = readProp(part, "Position")
	local cf = readProp(part, "CFrame")
	local cfPos = if typeof(cf) == "CFrame" then cf.Position else nil
	local hasPos = typeof(pos) == "Vector3"
	if hasPos and cfPos ~= nil then
		if isZero(pos) and not isZero(cfPos) then
			return cfPos
		end
		if isZero(cfPos) and not isZero(pos) then
			return pos
		end
		return cfPos
	end
	if hasPos then
		return pos
	end
	if cfPos ~= nil then
		return cfPos
	end
	return roblox.Vector3.zero
end

local function boundingCenter(model: Dom): any
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local count = 0
	local function consider(part: Dom)
		if not part:IsA("BasePart") then
			return
		end
		local pos = partPosition(part)
		local size = readProp(part, "Size")
		local hx, hy, hz = 0, 0, 0
		if typeof(size) == "Vector3" then
			hx = size.X / 2
			hy = size.Y / 2
			hz = size.Z / 2
		end
		minX = math.min(minX, pos.X - hx)
		minY = math.min(minY, pos.Y - hy)
		minZ = math.min(minZ, pos.Z - hz)
		maxX = math.max(maxX, pos.X + hx)
		maxY = math.max(maxY, pos.Y + hy)
		maxZ = math.max(maxZ, pos.Z + hz)
		count += 1
	end
	consider(model)
	for _, desc in model:GetDescendants() do
		consider(desc)
	end
	if count == 0 then
		return roblox.Vector3.zero
	end
	return roblox.Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
end

local function pivotOf(model: Dom, cache: { [Dom]: any }): any
	local cached = cache[model]
	if cached ~= nil then
		return cached
	end
	local pivot
	local wp = readProp(model, "WorldPivot")
	if typeof(wp) == "CFrame" then
		pivot = wp.Position
	else
		local primary = readProp(model, "PrimaryPart")
		if primary ~= nil then
			pivot = partPosition(primary)
		else
			pivot = boundingCenter(model)
		end
	end
	cache[model] = pivot
	return pivot
end

local function isIdentByte(byte: number?): boolean
	if byte == nil then
		return false
	end
	return (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or (byte >= 48 and byte <= 57) or byte == 95
end

local function isSpaceByte(byte: number?): boolean
	return byte == 32 or byte == 9 or byte == 10 or byte == 13 or byte == 11 or byte == 12
end

local function isWordAt(source: string, startIndex: number, finishIndex: number): boolean
	local before = if startIndex > 1 then string.byte(source, startIndex - 1) else nil
	local after = string.byte(source, finishIndex + 1)
	return not isIdentByte(before) and not isIdentByte(after)
end

-- Opening `[` `=`* `[`. Returns the equals count and the index of the second `[`.
local function openLong(source: string, index: number): (number?, number?)
	if string.sub(source, index, index) ~= "[" then
		return nil, nil
	end
	local cursor = index + 1
	local equals = 0
	while string.sub(source, cursor, cursor) == "=" do
		equals += 1
		cursor += 1
	end
	if string.sub(source, cursor, cursor) ~= "[" then
		return nil, nil
	end
	return equals, cursor
end

local function readQuoted(source: string, index: number): (string, number)
	local quote = string.sub(source, index, index)
	local chunks = {}
	local cursor = index + 1
	while cursor <= #source do
		local char = string.sub(source, cursor, cursor)
		if char == "\\" then
			table.insert(chunks, "\\")
			local escaped = string.sub(source, cursor + 1, cursor + 1)
			if escaped ~= "" then
				table.insert(chunks, escaped)
				cursor += 2
			else
				cursor += 1
			end
		elseif char == quote then
			return table.concat(chunks), cursor + 1
		elseif char == "\n" then
			return table.concat(chunks), cursor
		else
			table.insert(chunks, char)
			cursor += 1
		end
	end
	return table.concat(chunks), cursor
end

local function readLong(source: string, index: number): (string?, number)
	local equals, bracketAt = openLong(source, index)
	if equals == nil or bracketAt == nil then
		return nil, index
	end
	local contentStart = bracketAt + 1
	local closer = "]" .. string.rep("=", equals) .. "]"
	local closeAt = string.find(source, closer, contentStart, true)
	if closeAt == nil then
		return string.sub(source, contentStart), #source + 1
	end
	return string.sub(source, contentStart, closeAt - 1), closeAt + #closer
end

-- Skips a comment or string starting at `index`. Returns the index after it, or nil.
local function skipTrivia(source: string, index: number): number?
	if string.sub(source, index, index + 1) == "--" then
		local _, bracketAt = openLong(source, index + 2)
		if bracketAt ~= nil then
			local _, nextIndex = readLong(source, index + 2)
			return nextIndex
		end
		local newline = string.find(source, "\n", index, true)
		if newline == nil then
			return #source + 1
		end
		return newline + 1
	end
	local char = string.sub(source, index, index)
	if char == '"' or char == "'" then
		local _, nextIndex = readQuoted(source, index)
		return nextIndex
	end
	if char == "[" then
		local content, nextIndex = readLong(source, index)
		if content ~= nil then
			return nextIndex
		end
	end
	return nil
end

-- Comments become spaces. String text stays so service names inside strings still count.
local function maskComments(source: string): (string, { string })
	local chunks = {}
	local literals: { string } = {}
	local runStart = 1
	local function flushUntil(index: number)
		if index > runStart then
			table.insert(chunks, string.sub(source, runStart, index - 1))
		end
		runStart = index
	end

	local cursor = 1
	local n = #source
	while cursor <= n do
		if string.sub(source, cursor, cursor + 1) == "--" then
			flushUntil(cursor)
			local nextIndex = skipTrivia(source, cursor)
			local stop = nextIndex or (cursor + 1)
			table.insert(chunks, string.rep(" ", stop - cursor))
			cursor = stop
			runStart = cursor
		else
			local char = string.sub(source, cursor, cursor)
			if char == '"' or char == "'" then
				local text, nextIndex = readQuoted(source, cursor)
				table.insert(literals, text)
				cursor = nextIndex
			elseif char == "[" then
				local text, nextIndex = readLong(source, cursor)
				if text ~= nil then
					table.insert(literals, text)
					cursor = nextIndex
				else
					cursor += 1
				end
			else
				cursor += 1
			end
		end
	end
	flushUntil(n + 1)
	return table.concat(chunks), literals
end

local function containsWord(source: string, word: string): boolean
	local cursor = 1
	local last = #word
	while cursor <= #source do
		local found = string.find(source, word, cursor, true)
		if found == nil then
			return false
		end
		if isWordAt(source, found, found + last - 1) then
			return true
		end
		cursor = found + 1
	end
	return false
end

local function containsIdentPrefix(source: string, word: string): boolean
	local cursor = 1
	while cursor <= #source do
		local found = string.find(source, word, cursor, true)
		if found == nil then
			return false
		end
		local before = if found > 1 then string.byte(source, found - 1) else nil
		if not isIdentByte(before) then
			return true
		end
		cursor = found + 1
	end
	return false
end

local function hasStringChar(source: string): boolean
	local cursor = 1
	while cursor <= #source do
		local found = string.find(source, "string", cursor, true)
		if found == nil then
			return false
		end
		local finish = found + 5
		if isWordAt(source, found, finish) then
			local look = finish + 1
			while isSpaceByte(string.byte(source, look)) do
				look += 1
			end
			local char = string.sub(source, look, look)
			if char == "." then
				look += 1
				while isSpaceByte(string.byte(source, look)) do
					look += 1
				end
				if string.sub(source, look, look + 3) == "char" and not isIdentByte(string.byte(source, look + 4)) then
					return true
				end
			elseif char == "[" then
				look += 1
				while isSpaceByte(string.byte(source, look)) do
					look += 1
				end
				local quote = string.sub(source, look, look)
				if
					(quote == '"' or quote == "'")
					and string.sub(source, look + 1, look + 4) == "char"
					and string.sub(source, look + 5, look + 5) == quote
				then
					return true
				end
			end
		end
		cursor = found + 1
	end
	return false
end

local function countNumericEscapes(source: string): number
	local count = 0
	local cursor = 1
	while cursor <= #source do
		if string.byte(source, cursor) == 92 then
			local nextByte = string.byte(source, cursor + 1)
			if nextByte == nil then
				break
			end
			if nextByte == 120 then
				count += 1
				cursor += 2
			elseif nextByte >= 48 and nextByte <= 57 then
				count += 1
				cursor += 2
				local extra = 0
				while extra < 2 and cursor <= #source do
					local digit = string.byte(source, cursor)
					if digit ~= nil and digit >= 48 and digit <= 57 then
						cursor += 1
						extra += 1
					else
						break
					end
				end
			else
				cursor += 2
			end
		else
			cursor += 1
		end
	end
	return count
end

local function readNumber(text: string, index: number): number?
	local rest = string.sub(text, index)
	local hex = string.match(rest, "^0[xX]%x[%x_]*")
	if hex ~= nil then
		return index + #hex
	end
	local binary = string.match(rest, "^0[bB][01][01_]*")
	if binary ~= nil then
		return index + #binary
	end
	local decimal = string.match(rest, "^%d[%d_]*%.?[%d_]*[eE][%+%-]?%d[%d_]*")
		or string.match(rest, "^%d[%d_]*%.?[%d_]*")
		or string.match(rest, "^%.%d[%d_]*[eE][%+%-]?%d[%d_]*")
		or string.match(rest, "^%.%d[%d_]*")
	if decimal ~= nil then
		return index + #decimal
	end
	return nil
end

local function mentionsTonumber(text: string): boolean
	local cursor = 1
	while cursor <= #text do
		local skipped = skipTrivia(text, cursor)
		if skipped ~= nil then
			cursor = skipped
		elseif string.sub(text, cursor, cursor + 7) == "tonumber" and isWordAt(text, cursor, cursor + 7) then
			return true
		else
			cursor += 1
		end
	end
	return false
end

local function isArithmeticExpr(text: string): boolean
	local cursor = 1
	local n = #text
	local sawValue = false

	local function skipSpace()
		while cursor <= n and isSpaceByte(string.byte(text, cursor)) do
			cursor += 1
		end
	end

	local parseValue: () -> boolean
	local parseExpr: () -> boolean

	parseValue = function(): boolean
		skipSpace()
		if string.sub(text, cursor, cursor) == "(" then
			cursor += 1
			if not parseExpr() then
				return false
			end
			skipSpace()
			if string.sub(text, cursor, cursor) ~= ")" then
				return false
			end
			cursor += 1
			sawValue = true
			return true
		end
		local nextIndex = readNumber(text, cursor)
		if nextIndex == nil then
			return false
		end
		cursor = nextIndex
		sawValue = true
		return true
	end

	parseExpr = function(): boolean
		skipSpace()
		local sign = string.sub(text, cursor, cursor)
		if sign == "+" or sign == "-" then
			cursor += 1
		end
		if not parseValue() then
			return false
		end
		while true do
			skipSpace()
			local op = string.sub(text, cursor, cursor)
			if op == "+" or op == "-" or op == "*" or op == "/" or op == "%" or op == "^" then
				cursor += 1
				skipSpace()
				local unary = string.sub(text, cursor, cursor)
				if unary == "+" or unary == "-" then
					cursor += 1
				end
				if not parseValue() then
					return false
				end
			else
				break
			end
		end
		return true
	end

	if not parseExpr() then
		return false
	end
	skipSpace()
	return sawValue and cursor > n
end

local function isNumericRequireArg(argument: string): boolean
	if mentionsTonumber(argument) then
		return true
	end
	return isArithmeticExpr(argument)
end

local function readBalanced(source: string, openIndex: number): (string?, number)
	local depth = 0
	local cursor = openIndex
	while cursor <= #source do
		local skipped = skipTrivia(source, cursor)
		if skipped ~= nil then
			cursor = skipped
		else
			local char = string.sub(source, cursor, cursor)
			if char == "(" then
				depth += 1
				cursor += 1
			elseif char == ")" then
				depth -= 1
				cursor += 1
				if depth == 0 then
					return string.sub(source, openIndex + 1, cursor - 2), cursor
				end
			else
				cursor += 1
			end
		end
	end
	return nil, cursor
end

local function numericRequires(source: string): { string }
	local found: { string } = {}
	local cursor = 1
	while cursor <= #source and #found < MAX_HITS do
		local at = string.find(source, "require", cursor, true)
		if at == nil then
			break
		end
		local finish = at + 6
		if isWordAt(source, at, finish) then
			local look = finish + 1
			while isSpaceByte(string.byte(source, look)) do
				look += 1
			end
			if string.sub(source, look, look) == "(" then
				local inner, nextIndex = readBalanced(source, look)
				if inner ~= nil and isNumericRequireArg(inner) then
					local snippet = oneLine(inner)
					if #snippet > 80 then
						snippet = string.sub(snippet, 1, 77) .. "..."
					end
					table.insert(found, snippet)
				end
				cursor = math.max(nextIndex, finish + 1)
			else
				cursor = finish + 1
			end
		else
			cursor = at + 1
		end
	end
	return found
end

local function isBase64Like(literal: string): boolean
	if #literal < MIN_BASE64 or #literal % 4 ~= 0 then
		return false
	end
	local body = literal
	if string.sub(body, -2) == "==" then
		body = string.sub(body, 1, -3)
	elseif string.sub(body, -1) == "=" then
		body = string.sub(body, 1, -2)
	end
	if body == "" or string.match(body, "^[A-Za-z0-9+/]+$") == nil then
		return false
	end
	local mixedCase = string.find(body, "%l") ~= nil and string.find(body, "%u") ~= nil
	local hasDigitOrSymbol = string.find(body, "[%d+/]") ~= nil
	return mixedCase or hasDigitOrSymbol
end

local function scanSource(path: string, className: string, source: string, findings: { Finding })
	local function add(kind: string, detail: string)
		table.insert(findings, {
			kind = kind,
			path = path,
			className = className,
			detail = oneLine(detail),
		})
	end

	local longLines = 0
	local lineNo = 1
	local start = 1
	local n = #source
	while start <= n and longLines < MAX_HITS do
		local newline = string.find(source, "\n", start, true)
		local stop = if newline then newline - 1 else n
		local line = string.sub(source, start, stop)
		if string.sub(line, -1) == "\r" then
			line = string.sub(line, 1, -2)
		end
		if #line > MAX_LINE then
			longLines += 1
			add("long_line", string.format("line %d is %d chars", lineNo, #line))
		end
		if newline == nil then
			break
		end
		lineNo += 1
		start = newline + 1
	end

	local masked, literals = maskComments(source)
	for _, argument in numericRequires(masked) do
		add("require", "require(" .. argument .. ")")
	end

	local keywords = {
		{ "getfenv", "getfenv" },
		{ "setfenv", "setfenv" },
		{ "loadstring", "loadstring" },
		{ "HttpService", "http_service" },
		{ "MarketplaceService", "marketplace_service" },
		{ "TeleportService", "teleport_service" },
		{ "InsertService", "insert_service" },
		{ "AssetService", "asset_service" },
	}
	for _, pair in keywords do
		if containsWord(masked, pair[1]) then
			add(pair[2], pair[1])
		end
	end

	local prompts = {}
	if containsIdentPrefix(masked, "PromptPurchase") then
		table.insert(prompts, "PromptPurchase")
	end
	if containsIdentPrefix(masked, "PromptGamePass") then
		table.insert(prompts, "PromptGamePass")
	end
	if containsIdentPrefix(masked, "PromptProduct") then
		table.insert(prompts, "PromptProduct")
	end
	if #prompts > 0 then
		add("prompt_purchase", table.concat(prompts, ", "))
	end

	if hasStringChar(masked) then
		add("string_char", "string.char")
	end

	local escapes = countNumericEscapes(masked)
	if escapes >= MIN_ESCAPES then
		add("escape", string.format("%d numeric escapes", escapes))
	end

	local longStrings = 0
	local base64Hits = 0
	for _, literal in literals do
		if #literal > MAX_STRING and longStrings < MAX_HITS then
			longStrings += 1
			add("long_string", string.format("string literal is %d chars", #literal))
		end
		if isBase64Like(literal) and base64Hits < MAX_HITS then
			base64Hits += 1
			add("base64", string.format("base64-like string is %d chars", #literal))
		end
	end
end

local function contained(inst: Dom, roots: { Dom }): boolean
	for _, root in roots do
		if inst == root then
			return true
		end
		local ok, inside = pcall(function()
			return inst:IsDescendantOf(root)
		end)
		if ok and inside == true then
			return true
		end
	end
	return false
end

local function eachInstance(roots: { Dom }, visit: (Dom) -> ())
	for _, root in roots do
		visit(root)
		for _, desc in root:GetDescendants() do
			visit(desc)
		end
	end
end

-- Scans every instance under `roots`. Sounds are reported and do not fail the scan.
function ScanAsset.scanRoots(roots: { Dom }): Report
	local findings: { Finding } = {}
	local sounds: { SoundHit } = {}
	local counts: { [string]: number } = {}
	local pivots: { [Dom]: any } = {}

	local function add(kind: string, inst: Dom, detail: string)
		table.insert(findings, {
			kind = kind,
			path = inst:GetFullName(),
			className = inst.ClassName,
			detail = oneLine(detail),
		})
	end

	eachInstance(roots, function(inst: Dom)
		local className = inst.ClassName
		counts[className] = (counts[className] or 0) + 1

		if inst:IsA("LuaSourceContainer") then
			add("script", inst, className)
			local holder = inst:FindFirstAncestorWhichIsA("BasePart")
			if holder ~= nil then
				add("script_in_part", inst, "nested in " .. holder.ClassName .. " " .. holder.Name)
			end
			local source = readProp(inst, "Source")
			if type(source) == "string" and source ~= "" then
				scanSource(inst:GetFullName(), className, source, findings)
			end
		end

		if className == "InsertService" then
			add("insert_service", inst, "InsertService instance")
		elseif className == "AssetService" then
			add("asset_service", inst, "AssetService instance")
		end

		if inst:IsA("BasePart") then
			local transparency = readProp(inst, "Transparency")
			if type(transparency) == "number" and transparency + TRANSPARENCY_SLOP >= TRANSPARENCY_MIN then
				add("hidden_part", inst, string.format("Transparency %.3f >= 0.95", transparency))
			end
			local size = readProp(inst, "Size")
			if typeof(size) == "Vector3" then
				local axes = { size.X, size.Y, size.Z }
				for _, axis in axes do
					if axis < MIN_AXIS - AXIS_SLOP then
						add("hidden_part", inst, string.format("size axis %.4f < 0.05", axis))
						break
					end
				end
			end
			local model = inst:FindFirstAncestorWhichIsA("Model")
			local pivot = if model ~= nil then pivotOf(model, pivots) else roblox.Vector3.zero
			local delta = partPosition(inst) - pivot
			if delta.Magnitude > MAX_DISTANCE + DISTANCE_SLOP then
				add("hidden_part", inst, string.format("%.1f studs from the model pivot", delta.Magnitude))
			end
		end

		if WELD_CLASS[className] == true then
			local problems = {}
			local function checkEnd(label: string, other: any)
				if other == nil then
					table.insert(problems, label .. " is nil")
					return
				end
				if not contained(other, roots) then
					local otherName = readProp(other, "Name")
					local shown = if type(otherName) == "string" then otherName else "?"
					table.insert(problems, label .. " points outside the model (" .. shown .. ")")
				end
			end
			checkEnd("Part0", readProp(inst, "Part0"))
			checkEnd("Part1", readProp(inst, "Part1"))
			if #problems > 0 then
				add("weld", inst, table.concat(problems, "; "))
			end
		end

		if inst:IsA("Sound") then
			local soundId = readProp(inst, "SoundId")
			table.insert(sounds, {
				path = inst:GetFullName(),
				soundId = if type(soundId) == "string" then soundId else "",
			})
		end
	end)

	return {
		clean = #findings == 0,
		counts = counts,
		findings = findings,
		sounds = sounds,
	}
end

-- Scans a model document or a whole place.
function ScanAsset.scan(doc: Document): Report
	if doc.format == "place" and doc.place ~= nil then
		return ScanAsset.scanRoots({ doc.place })
	end
	return ScanAsset.scanRoots(doc.roots)
end

-- Reads an rbxm, rbxmx, rbxl, or rbxlx file.
function ScanAsset.loadPath(path: string): Document
	local ext = extensionOf(path)
	if PLACE_EXT[ext] ~= true and MODEL_EXT[ext] ~= true then
		error("unsupported file type: " .. path)
	end
	local blob = fs.readFile(path)
	local xml = XML_EXT[ext] == true
	if PLACE_EXT[ext] == true then
		return {
			format = "place",
			xml = xml,
			roots = {},
			place = roblox.deserializePlace(blob),
		}
	end
	return {
		format = "model",
		xml = xml,
		roots = roblox.deserializeModel(blob),
		place = nil,
	}
end

-- Writes `doc` using the format implied by `path`'s extension.
function ScanAsset.savePath(doc: Document, path: string)
	local ext = extensionOf(path)
	local xml = XML_EXT[ext] == true
	if PLACE_EXT[ext] == true then
		if doc.place == nil then
			error("place file requires a DataModel")
		end
		fs.writeFile(path, roblox.serializePlace(doc.place, xml))
		return
	end
	if MODEL_EXT[ext] == true then
		fs.writeFile(path, roblox.serializeModel(doc.roots, xml))
		return
	end
	error("unsupported file type: " .. path)
end

-- Lune's JSON encoder writes an empty table as `{}`. The summary lists must stay arrays.
local EMPTY_LIST = "__empty_list__"

local function encodeSummary(report: Report): string
	local encoded = serde.encode("json", {
		clean = report.clean,
		counts = report.counts,
		findingCount = #report.findings,
		findings = if #report.findings == 0 then { EMPTY_LIST } else report.findings,
		sounds = if #report.sounds == 0 then { EMPTY_LIST } else report.sounds,
	})
	local marker = serde.encode("json", EMPTY_LIST)
	encoded = string.gsub(encoded, '"findings":%[' .. marker .. "%]", '"findings":[]', 1)
	encoded = string.gsub(encoded, '"sounds":%[' .. marker .. "%]", '"sounds":[]', 1)
	return encoded
end

-- Human-readable findings, then the sound list, then one JSON summary line.
function ScanAsset.formatReport(report: Report): string
	local lines = {}
	for _, finding in report.findings do
		table.insert(
			lines,
			string.format("finding\t%s\t%s\t%s\t%s", finding.kind, finding.path, finding.className, finding.detail)
		)
	end
	for _, sound in report.sounds do
		table.insert(lines, string.format("sound\t%s\t%s", sound.path, sound.soundId))
	end
	table.insert(lines, encodeSummary(report))
	return table.concat(lines, "\n")
end

-- Writes the report to `path`, creating the parent directory when it is missing.
function ScanAsset.writeReport(path: string, report: Report)
	local parent = string.match(path, "^(.*)[/\\][^/\\]+$")
	if parent ~= nil and parent ~= "" and not fs.isDir(parent) then
		fs.writeDir(parent)
	end
	local text = ScanAsset.formatReport(report)
	if string.sub(text, -1) ~= "\n" then
		text ..= "\n"
	end
	fs.writeFile(path, text)
end

local function usage(): number
	print("usage: lune run tools/scan_asset <file.rbxm|.rbxmx|.rbxl|.rbxlx> [report.txt]")
	print("       lune run tools/scan_asset <file> --out <report.txt>")
	return 1
end

local function cli(args: { string }): number
	local filePath: string? = nil
	local reportPath: string? = nil
	local index = 1
	while index <= #args do
		local arg = args[index]
		if arg == "--out" or arg == "--report" then
			local nextArg = args[index + 1]
			if nextArg == nil then
				return usage()
			end
			reportPath = nextArg
			index += 2
		elseif string.sub(arg, 1, 1) == "-" then
			return usage()
		elseif filePath == nil then
			filePath = arg
			index += 1
		elseif reportPath == nil then
			reportPath = arg
			index += 1
		else
			return usage()
		end
	end
	if filePath == nil then
		return usage()
	end
	local path = filePath
	local ext = extensionOf(path)
	if PLACE_EXT[ext] ~= true and MODEL_EXT[ext] ~= true then
		print("unsupported file type: " .. path)
		return 1
	end
	local ok, loaded = pcall(ScanAsset.loadPath, path)
	if not ok then
		print("failed to read " .. path .. ": " .. tostring(loaded))
		return 1
	end
	local report = ScanAsset.scan(loaded :: Document)
	local text = ScanAsset.formatReport(report)
	print(text)
	if reportPath ~= nil then
		local wrote, writeErr = pcall(ScanAsset.writeReport, reportPath, report)
		if not wrote then
			print("failed to write report: " .. tostring(writeErr))
			return 1
		end
	end
	if report.clean then
		return 0
	end
	return 1
end

if process.env.SKIP_AND_SUMMON_SCAN_CLI ~= "1" then
	process.exit(cli(process.args))
end

return ScanAsset
