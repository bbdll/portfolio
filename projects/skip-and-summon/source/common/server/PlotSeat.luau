--!strict

-- Hub plot seats. The seat is cleared before the release broadcast so a
-- failed remote cannot keep the plot occupied.

-- any: Player on the server. Tests pass a table token.
type Seat = any

export type Book = {
	occupied: { [number]: Seat },
	owned: { [Seat]: number },
	placed: { [Seat]: boolean },
}

local PlotSeat = {}

function PlotSeat.empty(): Book
	return {
		occupied = {},
		owned = {},
		placed = {},
	}
end

local function take(book: Book, player: Seat): number?
	local plot = book.owned[player]
	if plot ~= nil and book.occupied[plot] == player then
		book.occupied[plot] = nil
	end
	book.owned[player] = nil
	book.placed[player] = nil
	return plot
end

-- Frees the seat, then announces. A failing announce still leaves the seat free.
function PlotSeat.release(book: Book, player: Seat, announce: (plot: number) -> ()): number?
	local plot = take(book, player)
	if plot ~= nil and plot >= 1 and plot <= 8 then
		pcall(announce, plot)
	end
	return plot
end

return PlotSeat
