--!strict

-- 16×16 icon rasters. Category frames are drawn here. Upload ids live in Config/Icons.luau.

export type Swatch = {
	hex: string,
	family: string,
	vivid: boolean,
}

export type Entry = {
	key: string,
	kind: string,
}

local SIZE = 16

local PALETTE: { Swatch } = {
	{ hex = "1A1423", family = "neutral", vivid = false },
	{ hex = "E8F1F8", family = "neutral", vivid = false },
	{ hex = "6CCB4A", family = "green", vivid = false },
	{ hex = "3F6B4A", family = "green", vivid = false },
	{ hex = "3FB6D9", family = "cyan", vivid = false },
	{ hex = "6FC3E6", family = "cyan", vivid = false },
	{ hex = "9FD3EE", family = "cyan", vivid = false },
	{ hex = "C9A06A", family = "gold", vivid = false },
	{ hex = "FFD27A", family = "gold", vivid = true },
	{ hex = "F1E3C4", family = "gold", vivid = false },
	{ hex = "B07A45", family = "gold", vivid = false },
	{ hex = "A45DE0", family = "purple", vivid = false },
	{ hex = "C9D9EA", family = "neutral", vivid = false },
	{ hex = "647685", family = "neutral", vivid = false },
	{ hex = "1F4A55", family = "cyan", vivid = false },
	{ hex = "6CF0C2", family = "cyan", vivid = false },
	{ hex = "6EE07A", family = "green", vivid = false },
	{ hex = "E8D08C", family = "gold", vivid = false },
	{ hex = "D8654A", family = "red", vivid = false },
	{ hex = "8C7A6B", family = "gold", vivid = false },
	{ hex = "241E33", family = "neutral", vivid = false },
	{ hex = "FFF2C6", family = "gold", vivid = true },
}

local O = 1
local W = 2
local A = 3
local B = 4
local U = 5
local K = 6
local I = 7
local G = 8
local Y = 9
local C = 10
local T = 11
local P = 12
local N = 13
local S = 14
local Q = 15
local M = 16
local E = 17
local H = 18
local R = 19
local Z = 20
local F = 22

type Grid = { { number } }

local function blank(): Grid
	local grid: Grid = table.create(SIZE)
	for y = 1, SIZE do
		grid[y] = table.create(SIZE, 0)
	end
	return grid
end

local function plot(grid: Grid, x: number, y: number, color: number)
	if color == 0 or x < 2 or y < 2 or x > 15 or y > 15 then
		return
	end
	grid[y][x] = color
end

local function rect(grid: Grid, x: number, y: number, w: number, h: number, color: number)
	for row = y, y + h - 1 do
		for col = x, x + w - 1 do
			plot(grid, col, row, color)
		end
	end
end

local function disc(grid: Grid, cx: number, cy: number, radius: number, fill: number, edge: number)
	local limit = radius * radius
	local inner = (radius - 1) * (radius - 1)
	for y = cy - radius, cy + radius do
		for x = cx - radius, cx + radius do
			local dx = x - cx
			local dy = y - cy
			local dist = dx * dx + dy * dy
			if dist <= limit then
				plot(grid, x, y, if dist >= inner then edge else fill)
			end
		end
	end
end

local function shield(grid: Grid, fill: number)
	for y = 2, 15 do
		for x = 2, 15 do
			local cut = (x <= 3 or x >= 14) and (y <= 3 or y >= 14)
			if not cut then
				local frame = x == 2 or x == 15 or y == 2 or y == 15
				plot(grid, x, y, if frame then O else fill)
			end
		end
	end
end

local function itemFrame(grid: Grid, fill: number)
	for y = 2, 15 do
		for x = 2, 15 do
			local cut = (x == 2 or x == 15) and (y == 2 or y == 15)
			if not cut then
				local frame = x == 2 or x == 15 or y == 2 or y == 15
				plot(grid, x, y, if frame then O else fill)
			end
		end
	end
end

local function brackets(grid: Grid)
	local function arm(x: number, y: number, dx: number, dy: number)
		plot(grid, x, y, O)
		plot(grid, x + dx, y, O)
		plot(grid, x + dx * 2, y, O)
		plot(grid, x, y + dy, O)
		plot(grid, x, y + dy * 2, O)
	end
	arm(2, 2, 1, 1)
	arm(15, 2, -1, 1)
	arm(2, 15, 1, -1)
	arm(15, 15, -1, -1)
end

local function plaque(grid: Grid, fill: number)
	for y = 4, 13 do
		for x = 2, 15 do
			local edge = x == 2 or x == 15 or y == 4 or y == 13
			plot(grid, x, y, if edge then O else fill)
		end
	end
end

local function stamp(grid: Grid, rows: { string }, ox: number, oy: number)
	for row, line in rows do
		for col = 1, #line do
			local ch = string.sub(line, col, col)
			local color = 0
			if ch == "o" then
				color = O
			elseif ch == "w" then
				color = W
			elseif ch == "a" then
				color = A
			elseif ch == "b" then
				color = B
			elseif ch == "u" then
				color = U
			elseif ch == "k" then
				color = K
			elseif ch == "i" then
				color = I
			elseif ch == "g" then
				color = G
			elseif ch == "y" then
				color = Y
			elseif ch == "c" then
				color = C
			elseif ch == "t" then
				color = T
			elseif ch == "p" then
				color = P
			elseif ch == "n" then
				color = N
			elseif ch == "s" then
				color = S
			elseif ch == "q" then
				color = Q
			elseif ch == "m" then
				color = M
			elseif ch == "e" then
				color = E
			elseif ch == "h" then
				color = H
			elseif ch == "r" then
				color = R
			elseif ch == "z" then
				color = Z
			elseif ch == "f" then
				color = F
			end
			if color ~= 0 then
				plot(grid, ox + col - 1, oy + row - 1, color)
			end
		end
	end
end

local function leaf(grid: Grid)
	stamp(grid, {
		"..aaa...",
		".aabaa..",
		"aabaaa..",
		".aaa....",
		"..uuu...",
		".uuuuu..",
		"........",
	}, 4, 4)
end

local function reeds(grid: Grid)
	stamp(grid, {
		"..b..b..",
		"..b..b..",
		".bb..bb.",
		"..b..b..",
		".nnnnnn.",
		"nnnnnnnn",
	}, 4, 5)
end

local function iceCrest(grid: Grid)
	stamp(grid, {
		"..ii.ii.",
		".iiiiiii",
		"iiiwwiii",
		".iiiiiii",
		"..iiiii.",
	}, 4, 6)
end

local function shellCuts(grid: Grid, cuts: number, pearl: boolean)
	stamp(grid, {
		".oooooo.",
		"o......o",
		"o......o",
		".oooooo.",
	}, 4, 6)
	for index = 1, cuts do
		plot(grid, 6 + index, 8, O)
	end
	if pearl then
		plot(grid, 8, 7, W)
		plot(grid, 9, 7, W)
	end
end

local function coin(grid: Grid)
	disc(grid, 8, 8, 4, G, O)
	plot(grid, 6, 6, Y)
end

local function shard(grid: Grid)
	stamp(grid, {
		"...pp...",
		"..pppp..",
		"..pppp..",
		".pppppp.",
		".ppoppp.",
		"..pppp..",
		"...pp...",
		"....p...",
	}, 4, 3)
end

local function shell(grid: Grid)
	stamp(grid, {
		"..oooooo..",
		".o......o.",
		"o........o",
		"o........o",
		"o........o",
		".o......o.",
		"..o....o..",
		"...oooo...",
	}, 3, 4)
	stamp(grid, {
		".cccccc.",
		"cccccccc",
		"ccgccgcc",
		".cccccc.",
		"..cccc..",
		"...gg...",
	}, 4, 5)
end

local function grub(grid: Grid)
	stamp(grid, {
		"....aa..",
		"..aaaa..",
		".aaccaa.",
		"aaaaaaa.",
		".aaaaa..",
	}, 4, 6)
end

local function flask(grid: Grid, body: number, neck: number)
	local function pix(x: number, y: number, color: number)
		plot(grid, x, y, color)
	end
	for y = 4, 6 do
		pix(7, y, O)
		pix(8, y, neck)
		pix(9, y, O)
	end
	disc(grid, 8, 10, 3, body, O)
end

local function serverFlask(grid: Grid)
	flask(grid, K, C)
	plot(grid, 6, 12, C)
	plot(grid, 8, 12, C)
	plot(grid, 10, 12, C)
end

local function tide(grid: Grid)
	stamp(grid, {
		"hh...hh.",
		"hhhhhhhh",
		".ff......",
		"hh...hh.",
		"hhhhhhhh",
	}, 4, 6)
end

local function heads(grid: Grid, count: number)
	local x0 = if count == 2 then 5 else 4
	for index = 0, count - 1 do
		disc(grid, x0 + index * 3, 7, 2, K, O)
	end
	rect(grid, 4, 11, 8, 2, C)
	rect(grid, 4, 11, 8, 1, O)
end

local function blockStone(grid: Grid, fill: number)
	rect(grid, 5, 6, 6, 5, fill)
	rect(grid, 5, 6, 6, 1, O)
	rect(grid, 5, 10, 6, 1, O)
	rect(grid, 5, 6, 1, 5, O)
	rect(grid, 10, 6, 1, 5, O)
end

local function plate(grid: Grid)
	rect(grid, 4, 7, 9, 3, S)
	rect(grid, 4, 7, 9, 1, O)
	rect(grid, 4, 9, 9, 1, O)
end

local function oval(grid: Grid)
	disc(grid, 8, 8, 4, U, O)
	plot(grid, 7, 8, O)
	plot(grid, 8, 8, O)
	plot(grid, 9, 8, O)
end

local function wedge(grid: Grid)
	stamp(grid, {
		".....ss.",
		"....sss.",
		"...ssss.",
		"..ssssss",
		".ssossss",
		"ssssssss",
	}, 4, 5)
end

local function lozenge(grid: Grid)
	stamp(grid, {
		"...bb...",
		"..bbbb..",
		".bbbbbb.",
		"bbbbbbbb",
		".bbbbbb.",
		"..bbb...",
	}, 4, 5)
end

local function trap(grid: Grid)
	stamp(grid, {
		"..qqqq..",
		".qqqqqq.",
		"qqqqqqqq",
		"qqqqqqq.",
		".qqqqq..",
	}, 4, 6)
end

local function prism(grid: Grid)
	stamp(grid, {
		"....ii..",
		"...iiii.",
		"..iiiiii",
		".iiiiiii",
		"iiiiiiii",
	}, 4, 6)
end

local function aurora(grid: Grid)
	stamp(grid, {
		"....mm..",
		"...mmmm.",
		"..mmmmmm",
		".mmmmmmm",
		"mmmmmm..",
		".mmmm...",
	}, 4, 5)
end

local function comet(grid: Grid)
	rect(grid, 6, 6, 4, 4, R)
	rect(grid, 6, 6, 4, 1, O)
	plot(grid, 10, 8, C)
	plot(grid, 11, 9, C)
	plot(grid, 12, 10, O)
end

local function mitten(grid: Grid)
	stamp(grid, {
		".ccc.c..",
		"cccccc..",
		"cccccc..",
		".ccccc..",
		"..ccc...",
	}, 4, 6)
end

local function pointer(grid: Grid)
	stamp(grid, {
		".....c..",
		"....cc..",
		"...ccc..",
		"..ccccc.",
		".cccccc.",
		"ccccccc.",
		".oooooo.",
	}, 4, 4)
end

local function arrow(grid: Grid)
	stamp(grid, {
		"...oo...",
		"..ocoo..",
		".occcco.",
		"occcccco",
		".occcco.",
		"..ocoo..",
		"...oo...",
	}, 4, 5)
end

local function fork(grid: Grid)
	stamp(grid, {
		"tt....tt",
		".tt..tt.",
		"..tttt..",
		"...tt...",
		"...tt...",
		"...tt...",
	}, 4, 4)
end

local function rod(grid: Grid)
	stamp(grid, {
		"......bb",
		".....bb.",
		"....bb..",
		"...bb...",
		"..bb....",
		".bbbb...",
	}, 4, 5)
end

local function catapult(grid: Grid)
	stamp(grid, {
		"......tt",
		".....ttt",
		"....ttt.",
		"tttttt..",
		".tttt...",
		"..tt....",
	}, 4, 5)
end

local function cannon(grid: Grid)
	stamp(grid, {
		".kkkkkk.",
		"kkkkkkkk",
		"kttttttk",
		".kkkkkk.",
		"..tttt..",
	}, 4, 6)
end

local function trebuchet(grid: Grid)
	stamp(grid, {
		"z......w",
		"zz....w.",
		".zz..w..",
		"..zzw...",
		"...z....",
		"..zzz...",
		".zzzzz..",
	}, 4, 4)
end

local function splashes(grid: Grid)
	disc(grid, 8, 8, 3, N, O)
	plot(grid, 5, 5, U)
	plot(grid, 11, 5, U)
	plot(grid, 5, 6, U)
	plot(grid, 11, 6, U)
end

local function dashes(grid: Grid)
	disc(grid, 8, 9, 3, N, O)
	plot(grid, 4, 7, K)
	plot(grid, 5, 7, K)
	plot(grid, 11, 6, K)
	plot(grid, 12, 6, K)
end

local function tankPlus(grid: Grid)
	rect(grid, 4, 7, 8, 5, C)
	rect(grid, 4, 7, 8, 1, O)
	rect(grid, 4, 11, 8, 1, O)
	plot(grid, 8, 5, K)
	plot(grid, 7, 6, K)
	plot(grid, 8, 6, K)
	plot(grid, 9, 6, K)
end

local function clockTank(grid: Grid)
	rect(grid, 5, 8, 7, 4, C)
	rect(grid, 5, 8, 7, 1, O)
	disc(grid, 8, 6, 2, K, O)
	plot(grid, 8, 5, O)
	plot(grid, 8, 6, O)
end

local function coinTank(grid: Grid)
	rect(grid, 3, 8, 6, 4, C)
	rect(grid, 3, 8, 6, 1, O)
	disc(grid, 11, 7, 2, G, O)
end

local function bucket(grid: Grid)
	stamp(grid, {
		"c......c",
		"cccccccc",
		"cttttttc",
		"cttttttc",
		".cccccc.",
		"..cccc..",
	}, 4, 5)
end

local function rippleLines(grid: Grid)
	stamp(grid, {
		"uu....uu",
		".uu..uu.",
		"..uuuu..",
		"uu....uu",
		".uu..uu.",
		"..uuuu..",
	}, 4, 5)
end

local function tapered(grid: Grid)
	stamp(grid, {
		"kk......",
		".kkk....",
		"..kkkk..",
		"...kkkk.",
		"....kk..",
	}, 4, 6)
end

local function bubbles(grid: Grid)
	disc(grid, 6, 7, 2, W, U)
	disc(grid, 10, 10, 2, W, U)
end

local function fleck(grid: Grid)
	stamp(grid, {
		"...h....",
		"..hhh...",
		".hhhhh..",
		"..hhh...",
		"...f....",
	}, 4, 6)
end

local function burst(grid: Grid)
	stamp(grid, {
		"k..k..k.",
		".k.k.k..",
		"..kkk...",
		"kkkkkkk.",
		"..kkk...",
		".k.k.k..",
		"k..k..k.",
	}, 4, 4)
end

local function petal(grid: Grid)
	stamp(grid, {
		"..aa.aa.",
		".aaaaaaa",
		"aaaaaaaa",
		".aaaaaa.",
		"..aaaa..",
	}, 4, 6)
end

local function blot(grid: Grid)
	stamp(grid, {
		"..ooo...",
		".ooooo..",
		"ooooooo.",
		".ooooo..",
		"..ooo...",
	}, 4, 6)
end

local function tankTrim(grid: Grid, trim: number, water: number)
	rect(grid, 4, 6, 8, 6, water)
	rect(grid, 4, 6, 8, 1, trim)
	rect(grid, 4, 11, 8, 1, trim)
	rect(grid, 4, 6, 1, 6, trim)
	rect(grid, 11, 6, 1, 6, trim)
end

local function door(grid: Grid)
	rect(grid, 6, 5, 4, 7, C)
	rect(grid, 6, 5, 4, 1, O)
	rect(grid, 6, 11, 4, 1, O)
	rect(grid, 6, 5, 1, 7, O)
	rect(grid, 9, 5, 1, 7, O)
	plot(grid, 8, 8, K)
end

local function facet(grid: Grid)
	stamp(grid, {
		"....oo..",
		"...o..o.",
		"..g..g..",
		".o....o.",
		"o......o",
	}, 4, 6)
end

local function steps(grid: Grid)
	stamp(grid, {
		"oo......",
		"ookk....",
		"....oo..",
		"....ookk",
	}, 4, 6)
end

type Recipe = {
	key: string,
	kind: string,
	draw: (Grid) -> (),
}

local function framed(kind: string, fill: number, draw: (Grid) -> ()): (Grid) -> ()
	return function(grid: Grid)
		if kind == "badge" then
			shield(grid, fill)
		elseif kind == "item" then
			itemFrame(grid, fill)
		elseif kind == "plaque" then
			plaque(grid, fill)
		elseif kind == "stone" or kind == "launcher" then
			brackets(grid)
		end
		draw(grid)
	end
end

local RECIPES: { Recipe } = {
	{ key = "badge_pebble_pond", kind = "badge", draw = framed("badge", U, leaf) },
	{ key = "badge_mistwood", kind = "badge", draw = framed("badge", N, reeds) },
	{ key = "badge_glacier", kind = "badge", draw = framed("badge", I, iceCrest) },
	{
		key = "plaque_bronze",
		kind = "plaque",
		draw = function(grid)
			plaque(grid, T)
			shellCuts(grid, 1, false)
		end,
	},
	{
		key = "plaque_silver",
		kind = "plaque",
		draw = function(grid)
			plaque(grid, N)
			shellCuts(grid, 2, false)
		end,
	},
	{
		key = "plaque_gold",
		kind = "plaque",
		draw = function(grid)
			plaque(grid, G)
			shellCuts(grid, 3, false)
			plot(grid, 8, 6, Y)
		end,
	},
	{
		key = "plaque_pearl",
		kind = "plaque",
		draw = function(grid)
			plaque(grid, C)
			shellCuts(grid, 3, true)
		end,
	},
	{ key = "tag_golden", kind = "mark", draw = facet },
	{ key = "tag_huge", kind = "mark", draw = steps },
	{ key = "currency_coins", kind = "currency", draw = coin },
	{ key = "currency_shards", kind = "currency", draw = shard },
	{ key = "currency_shells", kind = "currency", draw = shell },
	{ key = "item_lucky_bait", kind = "item", draw = framed("item", C, grub) },
	{ key = "item_luck_potion", kind = "item", draw = framed("item", W, function(grid)
		flask(grid, A, W)
	end) },
	{
		key = "item_super_luck",
		kind = "item",
		draw = framed("item", M, function(grid)
			flask(grid, E, M)
			rect(grid, 6, 4, 4, 1, O)
		end),
	},
	{ key = "item_server_luck", kind = "item", draw = framed("item", C, serverFlask) },
	{ key = "item_golden_tide", kind = "item", draw = framed("item", H, tide) },
	{ key = "item_friend_luck", kind = "item", draw = framed("item", W, function(grid)
		heads(grid, 2)
	end) },
	{ key = "item_group", kind = "item", draw = framed("item", C, function(grid)
		heads(grid, 3)
	end) },
	{ key = "item_pass_auto", kind = "item", draw = framed("item", N, splashes) },
	{ key = "item_pass_turbo", kind = "item", draw = framed("item", N, dashes) },
	{ key = "item_pass_slots", kind = "item", draw = framed("item", C, tankPlus) },
	{ key = "item_pass_offline", kind = "item", draw = framed("item", C, clockTank) },
	{ key = "item_pass_coins", kind = "item", draw = framed("item", C, coinTank) },
	{ key = "item_pass_bucket", kind = "item", draw = framed("item", C, bucket) },
	{ key = "item_trail_ripple", kind = "item", draw = framed("item", U, rippleLines) },
	{ key = "item_trail_comet", kind = "item", draw = framed("item", K, tapered) },
	{ key = "item_trail_bubble", kind = "item", draw = framed("item", W, bubbles) },
	{ key = "item_trail_ember", kind = "item", draw = framed("item", H, fleck) },
	{ key = "item_splash_starburst", kind = "item", draw = framed("item", K, burst) },
	{ key = "item_splash_petal", kind = "item", draw = framed("item", A, petal) },
	{ key = "item_splash_ink", kind = "item", draw = framed("item", O, blot) },
	{ key = "item_theme_sunset", kind = "item", draw = framed("item", T, function(grid)
		tankTrim(grid, T, H)
	end) },
	{
		key = "item_theme_midnight",
		kind = "item",
		draw = framed("item", P, function(grid)
			tankTrim(grid, P, K)
		end),
	},
	{ key = "item_theme_cabin", kind = "item", draw = framed("item", T, function(grid)
		tankTrim(grid, T, C)
	end) },
	{ key = "item_private", kind = "item", draw = framed("item", C, door) },
	{ key = "item_pointer", kind = "mark", draw = pointer },
	{ key = "item_arrow", kind = "mark", draw = arrow },
	{ key = "stone_pebble", kind = "stone", draw = framed("stone", N, function(grid)
		blockStone(grid, N)
	end) },
	{ key = "stone_flat_slate", kind = "stone", draw = framed("stone", S, plate) },
	{ key = "stone_river_disc", kind = "stone", draw = framed("stone", U, oval) },
	{ key = "stone_moonskipper", kind = "stone", draw = framed("stone", S, wedge) },
	{ key = "stone_mist_agate", kind = "stone", draw = framed("stone", B, lozenge) },
	{ key = "stone_fogglass", kind = "stone", draw = framed("stone", Q, trap) },
	{ key = "stone_frost_prism", kind = "stone", draw = framed("stone", I, prism) },
	{ key = "stone_aurora_shard", kind = "stone", draw = framed("stone", M, aurora) },
	{ key = "stone_comet_core", kind = "stone", draw = framed("stone", R, comet) },
	{ key = "launcher_hand", kind = "launcher", draw = framed("launcher", C, mitten) },
	{ key = "launcher_willow", kind = "launcher", draw = framed("launcher", T, fork) },
	{ key = "launcher_reed", kind = "launcher", draw = framed("launcher", B, rod) },
	{ key = "launcher_catapult", kind = "launcher", draw = framed("launcher", T, catapult) },
	{ key = "launcher_cannon", kind = "launcher", draw = framed("launcher", K, cannon) },
	{ key = "launcher_trebuchet", kind = "launcher", draw = framed("launcher", Z, trebuchet) },
}

local byKey: { [string]: Recipe } = {}
for _, recipe in RECIPES do
	byKey[recipe.key] = recipe
end

local cache: { [string]: Grid } = {}

local IconDraw = {
	size = SIZE,
	palette = PALETTE,
}

function IconDraw.entries(): { Entry }
	local list: { Entry } = {}
	for _, recipe in RECIPES do
		table.insert(list, { key = recipe.key, kind = recipe.kind })
	end
	return list
end

function IconDraw.grid(key: string): Grid?
	local found = cache[key]
	if found ~= nil then
		return found
	end
	local recipe = byKey[key]
	if recipe == nil then
		return nil
	end
	local grid = blank()
	recipe.draw(grid)
	cache[key] = grid
	return grid
end

function IconDraw.hex(index: number): string
	local swatch = PALETTE[index]
	if swatch == nil then
		return "00000000"
	end
	return swatch.hex
end

local STONE_KEY = {
	[1] = "stone_pebble",
	[2] = "stone_flat_slate",
	[3] = "stone_river_disc",
	[4] = "stone_moonskipper",
	[5] = "stone_mist_agate",
	[6] = "stone_fogglass",
	[7] = "stone_frost_prism",
	[8] = "stone_aurora_shard",
	[9] = "stone_comet_core",
}

local LAUNCHER_KEY = {
	[1] = "launcher_hand",
	[2] = "launcher_willow",
	[3] = "launcher_reed",
	[4] = "launcher_catapult",
	[5] = "launcher_cannon",
	[6] = "launcher_trebuchet",
}

local PASS_KEY = {
	AutoSkip = "item_pass_auto",
	TurboSkip = "item_pass_turbo",
	ExtraSlots = "item_pass_slots",
	DoubleOffline = "item_pass_offline",
	DoubleCoins = "item_pass_coins",
	BigBucket = "item_pass_bucket",
}

local PRODUCT_KEY = {
	StarterPack = "item_luck_potion",
	RestrictedStarter = "item_trail_ripple",
	LuckPotion = "item_luck_potion",
	SuperLuck = "item_super_luck",
	ServerLuck = "item_server_luck",
	CoinSplashS = "currency_coins",
	CoinSplashM = "currency_coins",
	CoinSplashL = "currency_coins",
	TrailRipple = "item_trail_ripple",
	TrailComet = "item_trail_comet",
	TrailBubble = "item_trail_bubble",
	TrailEmber = "item_trail_ember",
	SplashStarburst = "item_splash_starburst",
	SplashPetal = "item_splash_petal",
	SplashInk = "item_splash_ink",
	ThemeSunsetLagoon = "item_theme_sunset",
	ThemeMidnightNeon = "item_theme_midnight",
	ThemeCozyCabin = "item_theme_cabin",
}

function IconDraw.forStone(id: number): string
	return STONE_KEY[id] or ""
end

function IconDraw.forLauncher(id: number): string
	return LAUNCHER_KEY[id] or ""
end

function IconDraw.forPass(key: string): string
	return PASS_KEY[key] or ""
end

function IconDraw.forProduct(key: string): string
	return PRODUCT_KEY[key] or ""
end

return IconDraw
