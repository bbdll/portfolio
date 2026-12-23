--!strict

-- One cached image per icon key. Shop paints clone that host instead of a frame per pixel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IconDraw = require(ReplicatedStorage.Shared.Config.IconDraw)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Silhouette = require(script.Parent.Parent.Util.Silhouette)
local UIKit = require(script.Parent.UIKit)

local PixelIcon = {}

-- any: a baked host is a Content, an image uri, false when rasterising failed, or true while a test only counts the key.
local baked: { [string]: any } = {}

local function clear(parent: Instance)
	local old = parent:FindFirstChild("PixelIcon")
	if old ~= nil then
		old:Destroy()
	end
end

local function holder(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = "PixelIcon"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Active = false
	frame.Parent = parent
	return frame
end

local function runs(parent: Frame, paint: (number, number) -> string?)
	local cell = 1 / IconDraw.size
	for y = 1, IconDraw.size do
		local x = 1
		while x <= IconDraw.size do
			local color = paint(x, y)
			if color == nil or color == "" then
				x += 1
			else
				local x1 = x
				while x <= IconDraw.size and paint(x, y) == color do
					x += 1
				end
				local pixel = Instance.new("Frame")
				pixel.BorderSizePixel = 0
				pixel.BackgroundColor3 = UIKit.hex(color)
				pixel.Position = UDim2.fromScale((x1 - 1) * cell, (y - 1) * cell)
				pixel.Size = UDim2.fromScale((x - x1) * cell, cell)
				pixel.Active = false
				pixel.Parent = parent
			end
		end
	end
end

-- True the first time this key is rasterised.
function PixelIcon.retain(key: string): boolean
	if baked[key] ~= nil then
		return false
	end
	baked[key] = true
	return true
end

function PixelIcon.hosts(): number
	local count = 0
	for _ in baked do
		count += 1
	end
	return count
end

function PixelIcon.reset()
	table.clear(baked)
end

local function raster(key: string): any
	local image = Icons.image(key)
	if image ~= "" then
		return image
	end
	local grid = IconDraw.grid(key)
	if grid == nil then
		return false
	end
	local size = IconDraw.size
	local pixels = buffer.create(size * size * 4)
	for y = 1, size do
		local row = grid[y]
		for x = 1, size do
			local index = row[x]
			if index ~= 0 then
				local color = UIKit.hex(IconDraw.hex(index))
				local offset = ((y - 1) * size + (x - 1)) * 4
				buffer.writeu8(pixels, offset, math.floor(color.R * 255 + 0.5))
				buffer.writeu8(pixels, offset + 1, math.floor(color.G * 255 + 0.5))
				buffer.writeu8(pixels, offset + 2, math.floor(color.B * 255 + 0.5))
				buffer.writeu8(pixels, offset + 3, 255)
			end
		end
	end
	-- any: CreateEditableImage is nil when the mesh/image API or the memory budget is closed.
	local created, result = pcall(function(): any
		return game:GetService("AssetService"):CreateEditableImage({
			Size = Vector2.new(size, size),
		})
	end)
	local editable: any = result
	if not created or editable == nil then
		return false
	end
	local wrote = pcall(function()
		editable:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), pixels)
	end)
	if not wrote then
		return false
	end
	local packed, content = pcall(function(): any
		return Content.fromObject(editable)
	end)
	if not packed or content == nil then
		return false
	end
	return content
end

function PixelIcon.draw(parent: Instance, key: string, _px: number)
	clear(parent)
	local host = holder(parent)
	if PixelIcon.retain(key) or baked[key] == true then
		baked[key] = raster(key)
	end
	local value = baked[key]
	if typeof(value) ~= "string" and typeof(value) ~= "Content" then
		-- No uploaded id and no EditableImage (API off or memory budget closed): draw frame runs so the icon never goes blank.
		local grid = IconDraw.grid(key)
		if grid ~= nil then
			runs(host, function(x: number, y: number): string?
				local index = grid[y][x]
				if index == 0 then
					return nil
				end
				return IconDraw.hex(index)
			end)
		end
		return
	end
	local label = Instance.new("ImageLabel")
	label.Name = "Host"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.ScaleType = Enum.ScaleType.Fit
	label.ResampleMode = Enum.ResamplerMode.Pixelated
	label.Active = false
	if typeof(value) == "string" then
		label.Image = value
	elseif typeof(value) == "Content" then
		label.ImageContent = value
	end
	label.Parent = host
end

function PixelIcon.silhouette(parent: Instance, creatureId: number)
	clear(parent)
	local host = holder(parent)
	local mask = Silhouette.mask(creatureId)
	runs(host, function(x: number, y: number): string?
		if mask[y][x] then
			return Silhouette.ink
		end
		return nil
	end)
end

return PixelIcon
