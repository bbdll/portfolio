--!strict

-- Console focus. The reveal default is Place. Sell is never the default.

local FocusPlan = {}

function FocusPlan.revealDefault(): string
	return "Place"
end

function FocusPlan.isSell(id: string): boolean
	if id == "Sell" then
		return true
	end
	return string.sub(id, 1, 5) == "sell:"
end

-- First id that is not a sell action. Nil only when the list is empty.
function FocusPlan.choose(ids: { string }): string?
	for _, id in ids do
		if not FocusPlan.isSell(id) then
			return id
		end
	end
	return nil
end

-- Settings starts on the first control. A shop Buy button is never the default; Details or Close is.
function FocusPlan.initial(mode: string, ids: { string }): string?
	if mode == "settings" then
		for _, id in ids do
			if string.sub(id, 1, 8) == "setting:" then
				return id
			end
		end
	end
	if mode == "shopBuy" then
		for _, id in ids do
			if id == "Close" then
				return id
			end
		end
	end
	if mode == "shopDetail" then
		for _, id in ids do
			if string.sub(id, 1, 7) == "detail:" and string.find(id, ":buy", 1, true) == nil then
				return id
			end
		end
		for _, id in ids do
			if id == "Close" then
				return id
			end
		end
	end
	return FocusPlan.choose(ids)
end

-- D-pad walks header, then the grid, then the footer. `columns` is the grid width.
function FocusPlan.step(ids: { string }, current: string, direction: string, columns: number?): string?
	local index = 0
	for i, id in ids do
		if id == current then
			index = i
			break
		end
	end
	if index == 0 then
		return FocusPlan.choose(ids)
	end
	local width = columns or 1
	if width ~= width or width < 1 then
		width = 1
	end
	width = math.floor(width)
	local function at(nextIndex: number): string
		if nextIndex < 1 or nextIndex > #ids then
			return ids[index]
		end
		return ids[nextIndex]
	end
	if direction == "left" then
		return at(index - 1)
	end
	if direction == "right" then
		return at(index + 1)
	end
	if direction == "down" then
		return at(index + width)
	end
	if direction == "up" then
		return at(index - width)
	end
	return ids[index]
end

return FocusPlan
