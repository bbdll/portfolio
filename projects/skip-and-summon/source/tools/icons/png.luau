--!strict

-- Uncompressed RGBA PNG. Stored deflate blocks, so Lune needs no zlib.

local bit32 = bit32

local function u32be(value: number): string
	return string.char(
		bit32.band(bit32.rshift(value, 24), 255),
		bit32.band(bit32.rshift(value, 16), 255),
		bit32.band(bit32.rshift(value, 8), 255),
		bit32.band(value, 255)
	)
end

local function crcTable(): { number }
	local tableOut: { number } = table.create(256)
	for n = 0, 255 do
		local c = n
		for _ = 1, 8 do
			if bit32.band(c, 1) == 1 then
				c = bit32.bxor(0xEDB88320, bit32.rshift(c, 1))
			else
				c = bit32.rshift(c, 1)
			end
		end
		tableOut[n + 1] = c
	end
	return tableOut
end

local CRC = crcTable()

local function crc32(data: string): number
	local c = 0xFFFFFFFF
	for index = 1, #data do
		local byte = string.byte(data, index)
		local mixed = bit32.bxor(c, byte)
		c = bit32.bxor(CRC[bit32.band(mixed, 255) + 1], bit32.rshift(c, 8))
	end
	return bit32.bxor(c, 0xFFFFFFFF)
end

local function chunk(kind: string, data: string): string
	local body = kind .. data
	return u32be(#data) .. body .. u32be(crc32(body))
end

local function adler32(data: string): number
	local a = 1
	local b = 0
	for index = 1, #data do
		a = (a + string.byte(data, index)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end

local function zlibStore(data: string): string
	local parts = { string.char(0x78, 0x01) }
	local index = 1
	while index <= #data do
		local len = math.min(65535, #data - index + 1)
		local final = if index + len > #data then 1 else 0
		local nlen = bit32.band(bit32.bnot(len), 0xFFFF)
		table.insert(parts, string.char(final))
		table.insert(parts, string.char(bit32.band(len, 255), bit32.rshift(len, 8)))
		table.insert(parts, string.char(bit32.band(nlen, 255), bit32.rshift(nlen, 8)))
		table.insert(parts, string.sub(data, index, index + len - 1))
		index += len
	end
	local sum = adler32(data)
	table.insert(parts, u32be(sum))
	return table.concat(parts)
end

local Png = {}

function Png.encode(width: number, height: number, rgba: string): string
	local ihdr = u32be(width) .. u32be(height) .. string.char(8, 6, 0, 0, 0)
	local raw = {}
	local stride = width * 4
	for row = 0, height - 1 do
		table.insert(raw, string.char(0))
		local start = row * stride + 1
		table.insert(raw, string.sub(rgba, start, start + stride - 1))
	end
	local signature = string.char(137, 80, 78, 71, 13, 10, 26, 10)
	return signature .. chunk("IHDR", ihdr) .. chunk("IDAT", zlibStore(table.concat(raw))) .. chunk("IEND", "")
end

return Png
