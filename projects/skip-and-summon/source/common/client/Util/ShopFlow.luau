--!strict

-- Shop card transitions. Bought state is never decided here; the snapshot is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local NoticeMap = require(script.Parent.NoticeMap)

local ShopFlow = {}

-- Repeatable thanks line. The next paint after this puts the price back.
ShopFlow.thanksSec = 3

-- One-time "Confirming purchase…" gives up after this and shows the price again.
ShopFlow.confirmSec = 20

-- Detail action for an enabled row. Passes and priced cosmetics buy from the pane.
function ShopFlow.detail(id: string, enabled: boolean, detailText: string?): (string, string, boolean)
	if not enabled then
		return "", "", false
	end
	if string.sub(id, 1, 4) == "use:" then
		return `detail:{id}`, Strings.shop.use, true
	end
	if string.sub(id, 1, 5) == "moon:" then
		return `detail:{id}`, Strings.shop.buy, true
	end
	local text = detailText or ""
	if string.find(id, "product:", 1, true) ~= nil or string.find(text, Strings.shop.details, 1, true) ~= nil then
		return `detail:{id}`, Strings.shop.details, true
	end
	if string.find(id, ":equip", 1, true) ~= nil and string.find(id, ":equipped", 1, true) == nil then
		return `detail:{id}`, Strings.shop.equip, true
	end
	if string.find(id, ":buy", 1, true) ~= nil or string.find(id, "upgrade:", 1, true) ~= nil then
		return `detail:{id}`, Strings.shop.buy, true
	end
	if string.sub(id, 1, 5) == "pass:" or string.sub(id, 1, 9) == "cosmetic:" then
		return `detail:{id}`, Strings.shop.buy, true
	end
	return "", "", false
end

-- The first shop click only selects. A detail click continues into the prompt.
function ShopFlow.pickFirst(id: string, fromDetail: boolean, screen: string): boolean
	if fromDetail or screen ~= "Shop" then
		return false
	end
	local head = string.match(id, "^(%a+)") or ""
	return head == "use"
		or head == "moon"
		or head == "stone"
		or head == "launcher"
		or head == "upgrade"
		or head == "product"
		or head == "cosmetic"
		or head == "pass"
end

function ShopFlow.route(id: string): string
	return string.match(id, "^(%a+)") or ""
end

-- Details does not lock the row. ConfirmQuote does. Closing unsubmitted clears it.
function ShopFlow.pendingAfter(kind: string, pending: string, index: number): string
	if kind == "details" then
		return pending
	end
	if kind == "confirm" then
		if index < 1 then
			return pending
		end
		return `product:{index}`
	end
	if kind == "dismiss" then
		return ""
	end
	return pending
end

-- Marketplace `purchased` does not mean the grant is saved. One-time rows stay confirming.
function ShopFlow.purchaseFinished(pending: string, purchased: boolean, once: boolean): (string, string)
	if pending == "" then
		return "", ""
	end
	if not purchased then
		return "", ""
	end
	if once then
		return pending, ""
	end
	return "", pending
end

-- Drop confirming once the snapshot shows the one-time key.
function ShopFlow.settle(pending: string, thanks: string, oneTime: { [string]: boolean }?): (string, string)
	local digits = string.match(pending, "^product:(%d+)$")
	local index = if digits ~= nil then tonumber(digits) else nil
	if index == nil or oneTime == nil then
		return pending, thanks
	end
	local def = Products.products[index]
	if def ~= nil and def.once == true and oneTime[def.key] == true then
		return "", ""
	end
	return pending, thanks
end

-- Clears a product confirm after `confirmSec`. Other pending rows are left alone.
-- Returns the next pending id and "timeout" when the row should show its price again.
function ShopFlow.confirmAge(pending: string, at: number, now: number): (string, string)
	if string.match(pending, "^product:%d+$") == nil then
		return pending, ""
	end
	if at ~= at or now ~= now or at <= 0 or now - at < ShopFlow.confirmSec then
		return pending, ""
	end
	return "", "timeout"
end

-- Snapshot ownership beats a confirm timer and a timeout notice.
function ShopFlow.ownershipWins(waitKey: string, oneTime: { [string]: boolean }?): boolean
	if waitKey == "" or oneTime == nil then
		return false
	end
	return oneTime[waitKey] == true
end

-- Drops Confirming when the notice says so. Unknown codes count while a row is confirming.
function ShopFlow.notice(pending: string, code: number): string
	if NoticeMap.purchase(code, pending ~= "").clearConfirm then
		return ""
	end
	return pending
end

function ShopFlow.thanksLeft(thanks: string, at: number, now: number): string
	if thanks == "" then
		return ""
	end
	if now ~= now or at ~= at or now - at >= ShopFlow.thanksSec then
		return ""
	end
	return thanks
end

-- Selecting that row again puts its price back.
function ShopFlow.retarget(thanks: string, id: string): string
	if thanks == "" then
		return ""
	end
	if id == thanks or string.sub(id, 1, #thanks) == thanks then
		return ""
	end
	return thanks
end

return ShopFlow
