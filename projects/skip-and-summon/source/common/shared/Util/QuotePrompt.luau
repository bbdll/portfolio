--!strict

-- The purchase prompt fires only when it is the quote on the open Details panel.

local QuotePrompt = {}

function QuotePrompt.matches(
	openIndex: number,
	openQuote: number,
	openProduct: number,
	promptIndex: number,
	promptQuote: number,
	promptProduct: number
): boolean
	if openProduct <= 0 or promptProduct <= 0 then
		return false
	end
	if openIndex < 1 or openQuote < 1 or promptIndex < 1 or promptQuote < 1 then
		return false
	end
	return openIndex == promptIndex and openQuote == promptQuote and openProduct == promptProduct
end

-- Fail closed. A bad policy lookup or a restricted player may prompt only a restricted-only product.
-- Catalog ids below 1 never prompt.
function QuotePrompt.allow(
	policyOk: boolean,
	restricted: boolean,
	paidRandom: boolean,
	restrictedOnly: boolean,
	productId: number
): boolean
	if productId < 1 then
		return false
	end
	if not policyOk or restricted then
		if paidRandom and not restrictedOnly then
			return false
		end
		return restrictedOnly
	end
	return true
end

return QuotePrompt
