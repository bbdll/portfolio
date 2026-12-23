--!strict

local Presentation = require(script.Parent.Presentation)

export type Row = {
	id: string,
	text: string,
	detail: string,
	enabled: boolean,
	danger: boolean,
	accent: string,
	kind: string,
	art: string,
	highlight: boolean,
	goal: boolean,
	status: string,
	value: number,
	saved: boolean,
	focus: boolean,
}

export type Ring = {
	px: number,
	color: string,
}

local MenuRow = {}

function MenuRow.make(id: string, text: string, detail: string, enabled: boolean, danger: boolean, accent: string): Row
	return {
		id = id,
		text = text,
		detail = detail,
		enabled = enabled,
		danger = danger,
		accent = accent,
		kind = "row",
		art = "",
		highlight = false,
		goal = false,
		status = "",
		value = -1,
		saved = false,
		focus = false,
	}
end

-- Second ring for a selected stone, launcher, or index card. 2 px in the highlight colour.
function MenuRow.selectionRing(id: string, selected: boolean): Ring?
	if not selected then
		return nil
	end
	local gear = string.sub(id, 1, 6) == "stone:"
		or string.sub(id, 1, 9) == "launcher:"
		or string.sub(id, 1, 6) == "index:"
	if not gear then
		return nil
	end
	return {
		px = Presentation.strokePx,
		color = Presentation.paper,
	}
end

return MenuRow
