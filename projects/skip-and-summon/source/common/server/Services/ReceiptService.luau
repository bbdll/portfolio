--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Products = require(script.Parent.Parent.Products)
local ProductConfig = require(ReplicatedStorage.Shared.Config.Products)
local ReceiptNotify = require(script.Parent.Parent.ReceiptNotify)

local ReceiptService = {}

local installed = false
local open = false

-- Installs the only ProcessReceipt callback. Until start, every receipt stays pending.
function ReceiptService.init()
	if installed then
		error("ProcessReceipt is already installed")
	end
	installed = true

	local handlers = Products.handlers()
	ProductConfig.warnMissing("server")

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		if not open then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local decision = DataService.processReceipt(receiptInfo, handlers)
		if decision == "PurchaseGranted" then
			local playerId = receiptInfo.PlayerId
			if type(playerId) == "number" then
				local buyer = Players:GetPlayerByUserId(playerId)
				if buyer ~= nil and buyer.Parent == Players then
					local BoostService = require(script.Parent.BoostService)
					local PlayerSync = require(script.Parent.PlayerSync)
					ReceiptNotify.run({
						function()
							BoostService.reconcile(buyer)
						end,
						function()
							PlayerSync.snapshot(buyer)
						end,
					})
				end
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function ReceiptService.start()
	open = true
end

return ReceiptService
