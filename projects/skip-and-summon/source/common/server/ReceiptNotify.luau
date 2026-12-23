--!strict

-- Post-grant hooks run after the receipt decision is saved. An error is warned
-- and does not stop the next hook or the PurchaseGranted return.

local ReceiptNotify = {}

function ReceiptNotify.run(steps: { () -> () })
	for _, step in steps do
		local ok, err = pcall(step)
		if not ok then
			warn(`ReceiptService post-grant: {err}`)
		end
	end
end

return ReceiptNotify
