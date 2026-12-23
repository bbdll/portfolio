--!strict

-- Layered toy stickers. Each piece uses a 100-unit square, centered at x,y.
local ink, milk, mint, pink, gold = "#141024", "#FFF9F0", "#5BFFEA", "#FF65AD", "#FFCE45"
local blue, orange, plum = "#40BFFF", "#FF812C", "#8B46E8"

type Piece = { string | number }
local art: { [string]: { Piece } } = {
	Coins = {
		{ gold, 50, 51, 82, 82, 50, 0, 6 },
		{ orange, 50, 51, 61, 61, 50 },
		{ "#FFBF28", 51, 55, 52, 52, 50 },
		{ gold, 50, 51, 36, 36, 5, 45 },
		{ milk, 50, 46, 26, 26, 5, 45 },
		{ milk, 29, 23, 19, 7, 4, -35 },
	},
	Income = {
		{ mint, 50, 50, 80, 80, 50, 0, 6 },
		{ "#079C9E", 50, 50, 60, 60, 50 },
		{ ink, 50, 50, 46, 46, 24 },
		{ milk, 50, 43, 8, 23, 4 },
		{ milk, 57, 55, 8, 22, 4, -52 },
		{ milk, 28, 23, 17, 6, 4, -35 },
	},
	Tide = {
		{ gold, 48, 52, 75, 75, 50, 0, 6 },
		{ ink, 63, 39, 62, 62, 50 },
		{ milk, 54, 42, 8, 18, 5, 9 },
		{ milk, 73, 42, 8, 18, 5, -9 },
		{ mint, 84, 74, 19, 19, 4, 45, 4 },
		{ milk, 21, 36, 13, 6, 4, -58 },
	},
	Aquarium = {
		{ orange, 79, 53, 27, 40, 9, 45, 6 },
		{ orange, 45, 33, 27, 26, 8, 24, 6 },
		{ gold, 42, 54, 64, 52, 32, 0, 6 },
		{ orange, 51, 61, 16, 21, 7, -38 },
		{ ink, 30, 52, 11, 15, 6 },
		{ milk, 32, 48, 4, 4, 2 },
		{ pink, 24, 64, 12, 6, 4 },
		{ milk, 34, 38, 18, 6, 4, -12 },
		{ milk, 74, 20, 13, 13, 7, 0, 4 },
	},
	Shop = {
		{ milk, 50, 60, 66, 56, 8, 0, 6 },
		{ plum, 50, 68, 25, 36, 8, 0, 4 },
		{ gold, 57, 70, 6, 6, 3 },
		{ pink, 50, 31, 80, 32, 10, 0, 6 },
		{ milk, 34, 31, 14, 32, 6, 5 },
		{ milk, 66, 31, 14, 32, 6, -5 },
		{ milk, 50, 21, 67, 5, 3 },
	},
	Lakes = {
		{ gold, 66, 31, 33, 33, 18, 0, 5 },
		{ mint, 33, 52, 39, 39, 7, 45, 5 },
		{ milk, 33, 40, 16, 16, 3, 45 },
		{ blue, 52, 69, 79, 15, 8, 0, 5 },
		{ mint, 50, 82, 49, 9, 5, 0, 4 },
		{ milk, 63, 67, 28, 5, 3 },
	},
	Quests = {
		{ gold, 50, 53, 62, 73, 9, 9, 6 },
		{ milk, 50, 55, 48, 53, 6, 9 },
		{ plum, 55, 19, 29, 15, 6, 9, 4 },
		{ ink, 40, 59, 12, 25, 6, -38 },
		{ ink, 55, 55, 12, 39, 6, 42 },
	},
	Pets = {
		{ milk, 50, 65, 56, 38, 22, 0, 6 },
		{ milk, 18, 40, 18, 23, 11, -26, 5 },
		{ milk, 43, 25, 19, 25, 11, -8, 5 },
		{ milk, 71, 30, 20, 25, 11, 20, 5 },
		{ pink, 45, 65, 13, 22, 7, -42 },
		{ pink, 55, 65, 13, 22, 7, 42 },
	},
	Index = {
		{ milk, 50, 53, 66, 78, 9, -9, 6 },
		{ blue, 49, 47, 68, 70, 8, -9, 5 },
		{ plum, 24, 51, 14, 69, 5, -9, 4 },
		{ gold, 55, 47, 29, 29, 5, 36, 4 },
		{ milk, 56, 44, 10, 10, 2, 36 },
		{ pink, 70, 83, 12, 22, 1, -9, 3 },
	},
	Boosts = {
		{ milk, 50, 61, 64, 57, 19, 0, 6 },
		{ milk, 50, 33, 33, 24, 4, 0, 5 },
		{ milk, 50, 45, 30, 15, 3 },
		{ plum, 50, 66, 53, 35, 13 },
		{ pink, 50, 54, 50, 9, 5 },
		{ gold, 50, 18, 40, 16, 4, 0, 4 },
		{ milk, 37, 62, 10, 17, 4, 23 },
		{ mint, 68, 74, 17, 17, 2, 45, 3 },
	},
	Jobs = {
		{ orange, 50, 39, 80, 31, 14, 0, 5 },
		{ gold, 50, 66, 14, 29, 4, 0, 5 },
		{ gold, 50, 40, 55, 50, 21, 0, 6 },
		{ milk, 50, 37, 20, 20, 4, 45 },
		{ orange, 50, 82, 48, 12, 5, 0, 5 },
	},
	Visit = {
		{ milk, 50, 83, 66, 12, 7, 0, 5 },
		{ pink, 50, 57, 36, 36, 6, 45, 5 },
		{ pink, 50, 38, 60, 60, 31, 0, 5 },
		{ pink, 50, 61, 24, 21, 4, 45 },
		{ milk, 50, 38, 22, 22, 12, 0, 5 },
	},
	Invite = {
		{ milk, 50, 52, 78, 55, 10, -8, 6 },
		{ ink, 32, 44, 49, 6, 3, 30 },
		{ ink, 66, 39, 49, 6, 3, -46 },
		{ pink, 51, 58, 23, 23, 5, 37, 4 },
		{ milk, 47, 54, 8, 5, 3, -30 },
	},
	Skip = {
		{ plum, 24, 26, 23, 31, 6, -18, 5 },
		{ plum, 76, 26, 23, 31, 6, 18, 5 },
		{ mint, 50, 56, 78, 66, 32, 0, 6 },
		{ milk, 50, 52, 76, 57, 30 },
		{ gold, 50, 23, 18, 18, 3, 45, 4 },
		{ milk, 49, 20, 7, 7, 1, 45 },
		{ milk, 27, 80, 23, 21, 11, 0, 5 },
		{ milk, 73, 80, 23, 21, 11, 0, 5 },
		{ milk, 50, 72, 65, 16, 8 },
		{ ink, 32, 52, 14, 21, 8, 10 },
		{ ink, 68, 52, 14, 21, 8, -10 },
		{ mint, 34, 49, 6, 7, 4 },
		{ mint, 66, 49, 6, 7, 4 },
		{ pink, 24, 67, 13, 7, 4 },
		{ pink, 76, 67, 13, 7, 4 },
		{ ink, 50, 70, 22, 13, 7 },
		{ milk, 45, 66, 6, 6, 1, 45 },
		{ milk, 55, 66, 6, 6, 1, 45 },
	},
}

-- Scale ink by detail so the small counters stay open.
local HudArt = { pieces = art }

function HudArt.draw(parent: Frame, name: string): Frame
	local icon = Instance.new("Frame")
	icon.Name = name .. "Art"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	local size = if name == "Skip"
		then 0.84
		elseif name == "Tide" or name == "Boosts" then 0.83
		elseif name == "Coins" or name == "Income" then 1.02
		else 0.8
	icon.Size = UDim2.fromScale(size, size)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	icon.ZIndex = 2
	icon.Parent = parent
	for i, piece in art[name] do
		local shape = Instance.new("Frame")
		shape.AnchorPoint = icon.AnchorPoint
		shape.Position = UDim2.fromScale((piece[2] :: number) / 100, (piece[3] :: number) / 100)
		shape.Size = UDim2.fromScale((piece[4] :: number) / 100, (piece[5] :: number) / 100)
		shape.BackgroundColor3 = Color3.fromHex(piece[1] :: string)
		shape.Rotation = (piece[7] or 0) :: number
		shape.BorderSizePixel = 0
		shape.ZIndex = i
		shape.Parent = icon
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new((piece[6] :: number) / math.min(piece[4] :: number, piece[5] :: number), 0)
		corner.Parent = shape
		if piece[8] then
			local shade = Instance.new("UIGradient")
			shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#C9BCF4"))
			shade.Rotation = 68
			shade.Parent = shape
			local line = Instance.new("UIStroke")
			line.Color = Color3.fromHex(ink)
			line.Thickness = if name == "Skip" then 3 else (piece[8] :: number) * 0.4
			line.Parent = shape
		end
	end
	return icon
end

return HudArt
