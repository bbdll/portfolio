--!strict

-- Phone portrait, phone landscape, and desktop frames. Coordinates are relative to the device safe area.

local Presentation = require(script.Parent.Presentation)

export type Frame = {
	kind: string,
	icon: number,
	gap: number,
	revealW: number,
	revealH: number,
	shopSheet: number,
}

local LayoutPlan = {}

function LayoutPlan.kind(width: number, height: number): string
	if width >= 1280 and height >= 720 then
		return "desktop"
	end
	if height > width then
		return "portrait"
	end
	return "landscape"
end

function LayoutPlan.frame(width: number, height: number): Frame
	local kind = LayoutPlan.kind(width, height)
	local icon = 44
	if kind == "desktop" then
		icon = 48
	end
	local revealW = Presentation.revealLandscapeWidth
	if kind == "portrait" then
		revealW = Presentation.revealPortraitWidth
	end
	return {
		kind = kind,
		icon = icon,
		gap = Presentation.gapPx,
		revealW = revealW,
		revealH = Presentation.revealHeight,
		shopSheet = if kind == "portrait" then 0.56 else 0,
	}
end

export type Box = { x: number, y: number, w: number, h: number }
export type Hud = {
	kind: string,
	scale: number,
	width: number,
	height: number,
	boxes: { [string]: Box },
	columns: number,
}

LayoutPlan.rails = { "Shop", "Aquarium", "Quests", "Lakes", "Jobs", "Index", "Pets", "Invite", "Visit" }

-- Input is the DeviceSafeInsets canvas. Reserve the Roblox top bar separately.
function LayoutPlan.hud(width: number, height: number): Hud
	local kind = LayoutPlan.kind(width, height)
	local desk, portrait = kind == "desktop", kind == "portrait"
	local scale = if desk
		then 1
		elseif portrait then math.clamp(math.min(width / 370, height / 844), 0.86, 1)
		else math.clamp(math.min(width / 780, height / 390), 0.86, 1)
	local w, h = math.floor(width / scale), math.floor(height / scale)
	local boxes: { [string]: Box } = {}
	local function put(name: string, x: number, y: number, bw: number, bh: number)
		boxes[name] = { x = math.floor(x), y = math.floor(y), w = math.floor(bw), h = math.floor(bh) }
	end
	-- Four square tiles and a double-width action. The smaller Index tile
	-- moves across on short screens to leave the movement pad clear.
	local short = portrait and h < 730
	local margin = if desk then 14 else 12
	local side = if desk then 94 elseif short then 52 elseif portrait then 60 else 56
	local gap = if desk then 16 else 12
	local span = 2 * side + gap
	local top = if desk then math.floor(h / 2 - 190) elseif short then 284 elseif portrait then 292 else 62
	for i = 1, 4 do
		local j = i - 1
		put(LayoutPlan.rails[i], margin + (j % 2) * (side + gap), top + math.floor(j / 2) * (side + gap), side, side)
	end
	local jobsY = top + (if desk then 214.5 else 2 * (side + gap))
	local jobsH = if desk then 81 else 52
	put("Jobs", margin, jobsY, span, jobsH)
	if desk or portrait then
		local book = if desk then 66 elseif short then 52 else 56
		put("Index", margin + (span - book) / 2, if desk then top + 309 else jobsY + jobsH + gap, book, book)
	end

	if portrait then
		local half = math.floor(w / 2)
		put("Coins", 12, 62, half - 18, 36)
		put("Income", half + 6, 62, half - 18, 36)
		put("Goal", 12, 106, w - 24, 30)
		put("Tide", 12, 146, w - 88, 52)
		put("Settings", w - 64, 146, 52, 52)
		put("Surging", 12, 206, w - 24, 24)
		put("Boosts", 12, 238, w - 24, if short then 32 else 40)
		put("Status", 156, top, w - 256, if short then 244 else 274)
		local bottom = math.max(844, h)
		local row = if short then 538 else bottom - 268
		local aim = if short then 602 else bottom - 202
		local heightPx = math.min(76, h - aim - 6)
		put("Auto", w - 88, row, 76, 52)
		put("Hint", 12, row, w - 112, 52)
		put("Dial", 12, aim, 96, heightPx)
		put("Power", 120, aim, 22, heightPx)
		put("Hand", w - 202, aim + (heightPx - 34) / 2, 40, 34)
		put("Skip", w - 150, aim, 138, heightPx)
	elseif desk then
		put("Coins", margin, math.min(h - 142, h * 0.917 - 51), 260, 39)
		put("Income", margin, h - 68, 260, 56)
		put("Goal", margin, 62, 294, 54)
		put("Tide", w / 2 - 190, 62, 380, 78)
		put("Surging", w / 2 - 184, 150, 368, 32)
		put("Boosts", w - 426, 62, 250, 78)
		put("Settings", w - 62, 62, 52, 52)
		put("Status", w / 2 - 316, 196, 632, 196)
		put("Auto", w - 608, h - 126, 100, 64)
		put("Hint", w - 620, h - 226, 384, 60)
		put("Dial", w - 496, h - 146, 146, 104)
		put("Power", w - 334, h - 146, 32, 104)
		put("Hand", w - 288, h - 110, 40, 34)
		put("Skip", w - 232, h - 146, 208, 104)
	else
		put("Coins", 150, 62, 136, 36)
		put("Income", 150, 106, 136, 36)
		put("Goal", 150, 152, 136, 40)
		put("Tide", 298, 62, w - 530, 56)
		put("Surging", 298, 126, w - 580, 24)
		put("Boosts", w - 220, 62, 208, 56)
		put("Settings", w - 238, 208, 52, 52)
		put("Index", w - 170, 208, 56, 52)
		put("Auto", w - 98, 208, 84, 52)
		put("Status", 298, 160, w - 568, math.min(116, h - 268))
		put("Hint", if w < 740 then 12 else 150, h - 98, if w < 740 then w - 478 else w - 616, 78)
		put("Dial", w - 454, h - 98, 108, 78)
		put("Power", w - 334, h - 98, 24, 78)
		put("Hand", w - 298, h - 76, 40, 34)
		put("Skip", w - 244, h - 98, 138, 78)
	end
	for i, name in { "Pets", "Invite", "Visit" } do
		if desk then
			local size = math.min(140, math.floor((h - 326) / 3))
			put(
				name,
				w - 85 - size / 2,
				math.max(126, h / 2 - 248) + (i - 1) * (size + 16 + (if size == 140 then 4 else 0)),
				size,
				size
			)
		elseif portrait then
			put(name, w - 88, top + (i - 1) * (if short then 84 else 96), 76, if short then 72 else 76)
		else
			put(name, w - 258 + (i - 1) * 86, 132, 72, 64)
		end
	end
	return { kind = kind, scale = scale, width = w, height = h, boxes = boxes, columns = if portrait then 1 else 2 }
end

function LayoutPlan.slate(plan: Hud)
	local area = plan.boxes.Status
	local touch = math.max(52, math.ceil(Presentation.minTouchPx / plan.scale))
	local width = math.clamp(area.w, 120, 280)
	local stack = (width - 24) / 2 < touch
	return {
		width = width,
		stack = stack,
		buttonW = if stack then width - 16 else math.floor((width - 24) / 2),
		buttonH = touch,
		height = if stack then touch * 2 + 8 else touch,
	}
end

-- Menu panel in scale/offset pairs, then the minimum row height.
function LayoutPlan.menu(screen: string, width: number, height: number): (number, number, number, number, number)
	local kind = LayoutPlan.kind(width, height)
	local row = 44
	if screen == "Settings" then
		row = if kind == "portrait" then 84 else 52
	end
	if screen == "Shop" then
		if kind == "portrait" then
			return 1, 0, 1, 0, row
		end
		if kind == "desktop" then
			local w = math.min(1100, width)
			local h = math.min(math.floor(height * 0.8), height)
			return 0, w, 0, h, row
		end
		return 0.96, 0, 0.92, 0, row
	end
	if kind == "desktop" and (screen == "Index" or screen == "Leaderboards") then
		return 0, math.min(1160, math.floor(width * 0.92)), 0.88, 0, row
	end
	if kind == "desktop" and screen == "Settings" then
		return 0, math.min(720, math.floor(width * 0.92)), 0.88, 0, row
	end
	return 0.92, 0, 0.88, 0, row
end

-- Shrinks on short viewports, but never so far that a 44 px control renders under 44.
function LayoutPlan.uiScale(width: number, height: number): number
	local short = math.min(width, height)
	if short ~= short or short <= 0 then
		return 1
	end
	local fit = math.clamp(short / 390, 0.5, 1)
	return math.max(fit, 44 / 64)
end

-- Authored pixels so the on-screen size stays at least 44 after `uiScale`.
function LayoutPlan.touchPx(scale: number): number
	local s = scale
	if s ~= s or s <= 0 then
		s = 1
	end
	return math.max(44, math.ceil(44 / s))
end

function LayoutPlan.stacked(width: number, height: number): boolean
	return LayoutPlan.kind(width, height) == "portrait"
end

-- Index columns, card height, and art pixels.
function LayoutPlan.indexGrid(width: number, height: number): (number, number, number)
	local kind = LayoutPlan.kind(width, height)
	if kind == "portrait" then
		return 2, 136, 64
	end
	if kind == "desktop" then
		return 5, 156, 64
	end
	return 5, 85, 32
end

-- Shop columns. The detail pane is the right 36% except in portrait, where it is a bottom sheet.
function LayoutPlan.shopColumns(width: number, height: number): number
	local kind = LayoutPlan.kind(width, height)
	if kind == "portrait" then
		return 2
	end
	if kind == "desktop" then
		return 4
	end
	return 3
end

function LayoutPlan.detailSide(width: number, height: number): boolean
	return LayoutPlan.kind(width, height) ~= "portrait"
end

-- Portrait detail height. The frame ends 56 px above the panel so the 44 px action stays inside.
function LayoutPlan.portraitDetailSize(top: number): (number, number)
	return 0.58, -(top + 56)
end

function LayoutPlan.portraitDetail(
	panelHeight: number,
	tabs: boolean
): { y: number, height: number, bottom: number, action: number }
	local top = if tabs then 104 else 56
	local scale, offset = LayoutPlan.portraitDetailSize(top)
	local y = 0.42 * panelHeight + top
	local height = scale * panelHeight + offset
	return {
		y = y,
		height = height,
		bottom = y + height,
		action = Presentation.minTouchPx,
	}
end

export type InspectFrame = {
	sx: number,
	ox: number,
	sy: number,
	oy: number,
	ax: number,
	ay: number,
	px: number,
	pox: number,
	py: number,
	poy: number,
}

-- Phone: bottom panel ≤ 120 px. Desktop: side panel about 240 px wide.
function LayoutPlan.inspect(width: number, height: number): InspectFrame
	if LayoutPlan.kind(width, height) == "desktop" then
		return {
			sx = 0,
			ox = 240,
			sy = 0,
			oy = 200,
			ax = 1,
			ay = 0.5,
			px = 1,
			pox = -16,
			py = 0.5,
			poy = 0,
		}
	end
	return {
		sx = 1,
		ox = -16,
		sy = 0,
		oy = 120,
		ax = 0.5,
		ay = 1,
		px = 0.5,
		pox = 0,
		py = 1,
		poy = -8,
	}
end

-- Authored pixels after the accessibility text factor. 150% is the ceiling.
function LayoutPlan.grown(px: number, factor: number): number
	local scale = factor
	if scale ~= scale or scale < 1 then
		scale = 1
	end
	if scale > 1.5 then
		scale = 1.5
	end
	local base = px
	if base ~= base or base < 0 then
		base = 0
	end
	return math.ceil(base * scale - 1e-9)
end

-- True when scaled text is taller than the sheet slot, so the body has to scroll.
function LayoutPlan.bodyScrolls(slotPx: number, contentPx: number, factor: number): boolean
	local slot = slotPx
	if slot ~= slot or slot <= 0 then
		return false
	end
	return LayoutPlan.grown(contentPx, factor) > slot
end

-- Cell width from the content width, the column count, and an 8 px gap.
function LayoutPlan.cellWidth(inner: number, columns: number, gap: number): number
	local cols = columns
	if cols ~= cols or cols < 1 then
		cols = 1
	end
	cols = math.floor(cols)
	local space = inner
	if space ~= space or space < 0 then
		space = 0
	end
	local pad = gap
	if pad ~= pad or pad < 0 then
		pad = 0
	end
	return math.floor((space - pad * (cols - 1)) / cols)
end

return LayoutPlan
