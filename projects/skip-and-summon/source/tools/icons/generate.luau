--!strict

-- Writes art/icons/*.png from the 16×16 rasters. Nearest-neighbor scale.

local fs = require("@lune/fs")
local process = require("@lune/process")

local IconDraw = require("../../common/shared/Config/IconDraw")
local Png = require("./png")

local ROOT = process.cwd
local OUT = ROOT .. "/art/icons"

local function hexByte(hex: string, offset: number): number
	return tonumber(string.sub(hex, offset, offset + 1), 16) or 0
end

local function rgbaOf(index: number): (number, number, number, number)
	if index == 0 then
		return 0, 0, 0, 0
	end
	local hex = IconDraw.hex(index)
	return hexByte(hex, 1), hexByte(hex, 3), hexByte(hex, 5), 255
end

local function scale(key: string, factor: number): (number, string)
	local grid = IconDraw.grid(key)
	if grid == nil then
		error("missing icon " .. key)
	end
	local size = IconDraw.size * factor
	local bytes = table.create(size * size)
	local cursor = 1
	for y = 1, IconDraw.size do
		local row = grid[y]
		for _ = 1, factor do
			for x = 1, IconDraw.size do
				local r, g, b, a = rgbaOf(row[x])
				local pixel = string.char(r, g, b, a)
				for _ = 1, factor do
					bytes[cursor] = pixel
					cursor += 1
				end
			end
		end
	end
	return size, table.concat(bytes)
end

local function write(key: string, factor: number)
	local size, rgba = scale(key, factor)
	local png = Png.encode(size, size, rgba)
	local path = `{OUT}/{key}_{size}.png`
	fs.writeFile(path, png)
	if string.sub(png, 1, 8) ~= string.char(137, 80, 78, 71, 13, 10, 26, 10) then
		error("png signature missing for " .. key)
	end
end

if process.env.SKIP_AND_SUMMON_ICON_CLI == "1" then
	return
end

if not fs.isDir(OUT) then
	fs.writeDir(OUT)
end

local count = 0
for _, entry in IconDraw.entries() do
	write(entry.key, 2)
	if entry.kind == "badge" or entry.kind == "plaque" then
		write(entry.key, 32)
	end
	count += 1
end

print(`wrote {count} icons under art/icons`)
