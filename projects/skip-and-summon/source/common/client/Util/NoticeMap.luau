--!strict

-- Notice wire codes match common/server/Config/Notices.luau. Toasts render on the HUD, never on the reveal card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Config.Strings)

export type Item = {
	id: number,
	code: number,
	text: string,
	untilAt: number,
	surface: string,
	hold: number?,
}

local CODE = {
	BucketFull = 1,
	Rejected = 2,
	Placed = 3,
	Removed = 4,
	Sold = 5,
	CodeRedeemed = 6,
	QuoteStale = 7,
	PurchaseAllowed = 8,
	SocialPrompt = 9,
	AlreadyOwned = 10,
	Unpublished = 11,
}

local TEXT = {
	[CODE.BucketFull] = Strings.toast.bucket,
	[CODE.Rejected] = Strings.toast.rejected,
	[CODE.Placed] = Strings.toast.placed,
	[CODE.Removed] = Strings.toast.removed,
	[CODE.Sold] = Strings.toast.sold,
	[CODE.CodeRedeemed] = Strings.toast.code,
	[CODE.SocialPrompt] = Strings.toast.invite,
	[CODE.AlreadyOwned] = Strings.toast.already,
	[CODE.Unpublished] = Strings.toast.soon,
}

-- GDD §7.3 banners stay up for 3 seconds. Toasts use the same hold.
local HOLD = 3

local NoticeMap = {
	code = CODE,
	holdSec = HOLD,
	surface = "hud",
}

function NoticeMap.text(code: number): string?
	return TEXT[code]
end

-- QuoteStale closes the odds panel. PurchaseAllowed is the prompt, not a toast.
function NoticeMap.closesQuote(code: number): boolean
	return code == CODE.QuoteStale
end

-- Shop confirm should drop. Rejected still restores a settings slider on its own.
function NoticeMap.clearsShop(code: number): boolean
	return code == CODE.Rejected or code == CODE.AlreadyOwned or code == CODE.Unpublished
end

export type PurchaseEffect = {
	toast: string?,
	clearConfirm: boolean,
	closeQuote: boolean,
	buyText: string?,
}

local function knownCode(code: number): boolean
	return TEXT[code] ~= nil or code == CODE.QuoteStale or code == CODE.PurchaseAllowed
end

-- Codes 10 and 11 toast, clear Confirming, and close the quote.
-- An unknown code while a purchase is confirming falls back to Buy instead of being ignored.
function NoticeMap.purchase(code: number, confirming: boolean): PurchaseEffect
	if code == CODE.AlreadyOwned then
		return {
			toast = TEXT[code],
			clearConfirm = true,
			closeQuote = true,
			buyText = Strings.shop.already,
		}
	end
	if code == CODE.Unpublished then
		return {
			toast = TEXT[code],
			clearConfirm = true,
			closeQuote = true,
			buyText = Strings.shop.soon,
		}
	end
	if not knownCode(code) then
		if confirming then
			return {
				toast = nil,
				clearConfirm = true,
				closeQuote = false,
				buyText = Strings.shop.buy,
			}
		end
		return {
			toast = nil,
			clearConfirm = false,
			closeQuote = false,
			buyText = nil,
		}
	end
	return {
		toast = TEXT[code],
		clearConfirm = confirming and NoticeMap.clearsShop(code),
		closeQuote = false,
		buyText = nil,
	}
end

function NoticeMap.push(queue: { Item }, code: number, now: number, nextId: number): ({ Item }, number, Item?)
	local text = TEXT[code]
	if text == nil then
		return queue, nextId, nil
	end
	local item: Item = {
		id = nextId,
		code = code,
		text = text,
		untilAt = now + HOLD,
		surface = "hud",
	}
	local copy = table.clone(queue)
	table.insert(copy, item)
	return copy, nextId + 1, item
end

-- Drops expired toasts. The first remaining item is the one on screen.
function NoticeMap.tick(queue: { Item }, now: number): { Item }
	local live: { Item } = {}
	for _, item in queue do
		if item.untilAt > now then
			table.insert(live, item)
		end
	end
	return live
end

function NoticeMap.holdOf(item: Item): number
	if item.hold ~= nil and item.hold > 0 then
		return item.hold
	end
	return HOLD
end

function NoticeMap.line(queue: { Item }, text: string, now: number, nextId: number, hold: number): ({ Item }, number)
	local item: Item = {
		id = nextId,
		code = 0,
		text = text,
		untilAt = now + hold,
		surface = "hud",
		hold = hold,
	}
	local copy = table.clone(queue)
	table.insert(copy, item)
	return copy, nextId + 1
end

function NoticeMap.head(queue: { Item }): string
	local item = queue[1]
	if item == nil then
		return ""
	end
	return item.text
end

return NoticeMap
