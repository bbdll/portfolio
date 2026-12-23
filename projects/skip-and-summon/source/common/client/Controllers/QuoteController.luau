--!strict

-- Paid Details. Odds are on screen before Buy. A stale quote keeps the panel and disables Buy.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local QuoteLatch = require(script.Parent.Parent.Util.QuoteLatch)
local QuotePrompt = require(ReplicatedStorage.Shared.Util.QuotePrompt)
local Trove = require(ReplicatedStorage.Packages.trove)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local NoticeMap = require(script.Parent.Parent.Util.NoticeMap)
local OddsModel = require(script.Parent.Parent.Util.OddsModel)
local Presentation = require(script.Parent.Parent.Util.Presentation)
local Motion = require(script.Parent.Parent.UI.Motion)
local Theme = require(script.Parent.Parent.UI.Theme)
local UIKit = require(script.Parent.Parent.UI.UIKit)

type Row = {
	creatureId: number,
	mut0: number,
	mut1: number,
	variant: number,
	probability: number,
}

local QuoteController = {}
local window: ScreenGui? = nil

function QuoteController.isOpen(): boolean
	return window ~= nil and window.Enabled
end

local trove = Trove.new()
local fireQuote = function(_productIndex: number, _cosmetic: boolean) end
local notifyConfirm = function(_productIndex: number) end
local notifyDismiss = function() end
local notifyBlocked = function() end

function QuoteController.request(productIndex: number, cosmetic: boolean?)
	fireQuote(productIndex, cosmetic == true)
end

function QuoteController.onConfirm(callback: (number) -> ())
	notifyConfirm = callback
end

function QuoteController.onDismiss(callback: () -> ())
	notifyDismiss = callback
end

function QuoteController.onBlocked(callback: () -> ())
	notifyBlocked = callback
end

local function throwPhase(): string
	local SkipController = require(script.Parent.SkipController)
	if SkipController.phase == nil then
		return "Boot"
	end
	return SkipController.phase()
end

local function detailExtra(index: number, body: string): string
	local def = Products.products[index]
	if def == nil then
		return body
	end
	local extra = ""
	if def.key == "CoinSplashS" then
		extra = Strings.shop.perRobuxS
	elseif def.key == "CoinSplashM" then
		extra = Strings.shop.perRobuxM
	elseif def.key == "CoinSplashL" then
		extra = Strings.shop.perRobuxL
	elseif def.key == "RestrictedStarter" and string.find(body, "odds", 1, true) == nil then
		extra = Strings.shop.trailOdds
	end
	if extra == "" then
		return body
	end
	return `{body}\n{extra}`
end

local function percent(probability: number): string
	if probability ~= probability or probability <= 0 then
		return "0%"
	end
	if probability < 0.0001 then
		return string.format("%.4f%%", probability * 100)
	end
	return string.format("%.2f%%", probability * 100)
end

local function rowLine(row: Row): string
	local creature = Creatures.byId[row.creatureId]
	local name = if creature ~= nil then creature.name else tostring(row.creatureId)
	local muts = Strings.odds.none
	local first = Mutations.byId[row.mut0]
	local second = Mutations.byId[row.mut1]
	if first ~= nil and second ~= nil then
		muts = `{first.name} + {second.name}`
	elseif first ~= nil then
		muts = first.name
	elseif second ~= nil then
		muts = second.name
	end
	local variant = Strings.odds.variantNone
	if row.variant == 3 then
		variant = Strings.odds.both
	elseif row.variant == 1 then
		variant = Strings.reveal.shiny
	elseif row.variant == 2 then
		variant = Strings.reveal.huge
	end
	return `{name} · {muts} · {variant} · {percent(row.probability)}`
end

function QuoteController.init()
	Products.warnMissing("client")
end

function QuoteController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	local parent = player:WaitForChild("PlayerGui")
	local productIndex = 0
	local quoteId = 0
	local productId = 0
	local expectedRef = 0
	local expectedLast = 0
	local seenRef: { [number]: { Row } } = {}
	local seenLast: { [number]: { Row } } = {}
	local submitted = false
	local stale = false

	local gui = Instance.new("ScreenGui")
	window = gui
	gui.Name = "Quote"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 40
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(360, 480)
	panel.BackgroundColor3 = UIKit.hex(Presentation.panel)
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UIKit.hex(Presentation.border)
	stroke.Thickness = Presentation.strokePx
	stroke.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = panel

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(44, 44)
	close.BackgroundTransparency = 1
	close.FontFace = UIKit.font("label")
	close.TextSize = 18
	close.TextColor3 = UIKit.hex(Presentation.paper)
	close.Text = Strings.shop.close
	close.Parent = panel

	local heading = Instance.new("TextLabel")
	heading.Name = "Heading"
	heading.BackgroundTransparency = 1
	heading.Position = UDim2.fromOffset(12, 12)
	heading.Size = UDim2.new(1, -64, 0, 44)
	heading.FontFace = UIKit.font("label")
	heading.TextSize = 18
	heading.TextColor3 = UIKit.hex(Presentation.paper)
	heading.TextWrapped = true
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextYAlignment = Enum.TextYAlignment.Top
	heading.Parent = panel

	local detail = Instance.new("TextLabel")
	detail.Name = "Detail"
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.fromOffset(12, 58)
	detail.Size = UDim2.new(1, -24, 0, 36)
	detail.FontFace = UIKit.font("body")
	detail.TextSize = 14
	detail.TextColor3 = UIKit.hex(Presentation.paper)
	detail.TextWrapped = true
	detail.TextXAlignment = Enum.TextXAlignment.Left
	detail.Parent = panel

	local compare = Instance.new("TextLabel")
	compare.Name = "Compare"
	compare.BackgroundTransparency = 1
	compare.Position = UDim2.fromOffset(12, 96)
	compare.Size = UDim2.new(1, -24, 0, 48)
	compare.FontFace = UIKit.font("body")
	compare.TextSize = 14
	compare.TextColor3 = UIKit.hex(Theme.muted)
	compare.TextWrapped = true
	compare.TextXAlignment = Enum.TextXAlignment.Left
	compare.TextYAlignment = Enum.TextYAlignment.Top
	compare.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Odds"
	scroll.Position = UDim2.fromOffset(12, 148)
	scroll.Size = UDim2.new(1, -24, 1, -212)
	scroll.BackgroundTransparency = 1
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.Parent = panel

	local odds = Instance.new("TextLabel")
	odds.Name = "Rows"
	odds.BackgroundTransparency = 1
	odds.Size = UDim2.new(1, -8, 0, 0)
	odds.AutomaticSize = Enum.AutomaticSize.Y
	odds.FontFace = UIKit.font("body")
	odds.TextSize = 14
	odds.TextColor3 = UIKit.hex(Presentation.paper)
	odds.TextWrapped = true
	odds.TextXAlignment = Enum.TextXAlignment.Left
	odds.TextYAlignment = Enum.TextYAlignment.Top
	odds.Text = ""
	odds.Parent = scroll

	local buy = Instance.new("TextButton")
	buy.Name = "Buy"
	buy.Position = UDim2.new(0, 12, 1, -56)
	buy.Size = UDim2.new(1, -24, 0, 44)
	buy.Active = false
	buy.AutoButtonColor = true
	buy.BackgroundColor3 = UIKit.hex(Theme.primary)
	buy.FontFace = UIKit.font("label")
	buy.TextSize = 16
	buy.TextColor3 = UIKit.hex(Presentation.paper)
	buy.Text = Strings.shop.buy
	buy.Parent = panel
	local buyLimit = Instance.new("UISizeConstraint")
	buyLimit.MinSize = Vector2.new(80, 44)
	buyLimit.Parent = buy
	local quoteScale = Instance.new("UIScale")
	quoteScale.Parent = panel
	local buyStroke = Instance.new("UIStroke")
	buyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	buyStroke.Color = UIKit.hex(Theme.primaryEdge)
	buyStroke.Thickness = Presentation.strokePx
	buyStroke.Parent = buy

	local review = Instance.new("TextButton")
	review.Name = "Review"
	review.Visible = false
	review.Position = UDim2.new(0, 12, 1, -56)
	review.Size = UDim2.new(1, -24, 0, 44)
	review.BackgroundColor3 = UIKit.hex(Theme.primary)
	review.FontFace = UIKit.font("label")
	review.TextSize = 16
	review.TextColor3 = UIKit.hex(Presentation.paper)
	review.Text = Strings.shop.review
	review.Parent = panel
	local reviewLimit = Instance.new("UISizeConstraint")
	reviewLimit.MinSize = Vector2.new(80, 44)
	reviewLimit.Parent = review

	local function countPages(pages: { [number]: { Row } }): number
		local total = 0
		for _ in pages do
			total += 1
		end
		return total
	end

	local function redraw()
		local lines = {}
		if expectedRef > 0 then
			table.insert(lines, Strings.shop.reference)
			for page = 1, expectedRef do
				local rows = seenRef[page]
				if rows ~= nil then
					for _, row in rows do
						table.insert(lines, rowLine(row))
					end
				end
			end
		end
		if expectedLast > 0 then
			table.insert(lines, Strings.shop.lastThrow)
			for page = 1, expectedLast do
				local rows = seenLast[page]
				if rows ~= nil then
					for _, row in rows do
						table.insert(lines, rowLine(row))
					end
				end
			end
		end
		local text = table.concat(lines, "\n")
		local shownOdds, shownCompare = QuoteLatch.present(stale, text, compare.Text)
		odds.Text = shownOdds
		compare.Text = shownCompare
		local refReady = countPages(seenRef) >= expectedRef and expectedRef > 0
		local lastReady = countPages(seenLast) >= expectedLast
		local published = productId >= 1
		buy.Active = published and QuoteLatch.buyActive(stale, refReady, lastReady, submitted)
		buy.Visible = not stale
		review.Visible = stale
		if not published then
			buy.Text = Strings.shop.soon
		elseif submitted then
			buy.Text = Strings.shop.pending
		else
			buy.Text = Strings.shop.buy
		end
	end

	local cosmeticPrompt = false

	local function afterPolicy(index: number, id: number, done: (boolean) -> ())
		task.spawn(function()
			local ok, policy = pcall(function()
				return PolicyService:GetPolicyInfoForPlayerAsync(player)
			end)
			local restricted = true
			if ok and typeof(policy) == "table" and policy.ArePaidRandomItemsRestricted == false then
				restricted = false
			end
			ClientStore.commit(ClientStore.setRestricted(ClientStore.get(), restricted))
			local def = Products.products[index]
			local paidRandom = def ~= nil and def.paidRandom == true
			local restrictedOnly = def ~= nil and def.restrictedOnly == true
			done(QuotePrompt.allow(ok, restricted, paidRandom, restrictedOnly, id))
		end)
	end

	local function closePanel()
		gui.Enabled = false
		local wasSubmitted = submitted
		stale = false
		review.Visible = false
		buy.Visible = true
		if wasSubmitted and productId >= 1 then
			return
		end
		productIndex = 0
		quoteId = 0
		productId = 0
		expectedRef = 0
		expectedLast = 0
		seenRef = {}
		seenLast = {}
		buy.Active = false
		odds.Text = ""
		compare.Text = ""
		notifyDismiss()
	end

	fireQuote = function(index: number, cosmetic: boolean)
		if index < 1 or index > 32 or not QuoteLatch.request(throwPhase()) then
			return
		end
		submitted = false
		cosmeticPrompt = cosmetic
		Net.RequestQuote.Fire({ productIndex = index })
	end

	trove:Add(gui)
	trove:Add(close.MouseButton1Click:Connect(closePanel))
	trove:Add(Net.Quote.On(function(quote)
		if cosmeticPrompt then
			cosmeticPrompt = false
			if quote.productId < 1 or not QuoteLatch.request(throwPhase()) then
				return
			end
			afterPolicy(quote.productIndex, quote.productId, function(allow)
				if allow and QuoteLatch.request(throwPhase()) then
					MarketplaceService:PromptProductPurchase(player, quote.productId)
				end
			end)
			return
		end
		productIndex = quote.productIndex
		quoteId = quote.quoteId
		productId = quote.productId
		expectedRef = quote.referencePages
		expectedLast = quote.lastPages
		seenRef = {}
		seenLast = {}
		submitted = false
		stale = false
		review.Visible = false
		buy.Visible = true
		heading.Text = quote.heading
		detail.Text = detailExtra(quote.productIndex, quote.detail)
		compare.Text = OddsModel.compare(
			quote.legendaryBefore,
			quote.legendaryAfter,
			quote.mythicBefore,
			quote.mythicAfter,
			quote.secretBefore,
			quote.secretAfter
		)
		odds.Text = ""
		buy.Active = false
		buy.Text = if quote.productId < 1 then Strings.shop.soon else Strings.shop.buy
		local calm = MotionPlan.reduced(ClientStore.get().flashes, ClientStore.get().shake)
		quoteScale.Scale = if calm then 1 else MotionPlan.openFrom
		gui.Enabled = true
		Motion.play(quoteScale, { Scale = 1 }, MotionPlan.openSec, calm)
	end))
	trove:Add(Net.QuoteRows.On(function(payload)
		if payload.quoteId ~= quoteId then
			return
		end
		local bucket = if payload.quality == 0 then seenRef else seenLast
		bucket[payload.page] = payload.rows
		redraw()
	end))
	trove:Add(Net.Notice.On(function(notice)
		local effect = NoticeMap.purchase(notice.code, submitted)
		if effect.closeQuote then
			submitted = false
			buy.Active = false
			if effect.buyText ~= nil then
				buy.Text = effect.buyText
			end
			closePanel()
			return
		end
		if effect.buyText ~= nil and submitted then
			submitted = false
			notifyDismiss()
			redraw()
			return
		end
		if NoticeMap.closesQuote(notice.code) then
			submitted = false
			stale = true
			buy.Active = false
			buy.Visible = false
			review.Visible = true
			buy.Text = Strings.shop.buy
			heading.Text = Strings.shop.stale
			odds.Text = ""
			compare.Text = ""
		end
	end))
	trove:Add(buy.MouseButton1Click:Connect(function()
		if productId < 1 or not buy.Active or productIndex < 1 or quoteId < 1 or submitted or stale then
			return
		end
		if not QuoteLatch.request(throwPhase()) then
			return
		end
		submitted = true
		buy.Active = false
		buy.Text = Strings.shop.pending
		notifyConfirm(productIndex)
		Net.ConfirmQuote.Fire({
			productIndex = productIndex,
			quoteId = quoteId,
		})
	end))
	trove:Add(review.MouseButton1Click:Connect(function()
		if not stale or productIndex < 1 or not QuoteLatch.request(throwPhase()) then
			return
		end
		fireQuote(productIndex, false)
	end))
	trove:Add(Net.PurchasePrompt.On(function(prompt)
		if prompt.productId < 1 then
			submitted = false
			buy.Active = false
			buy.Text = Strings.shop.soon
			notifyDismiss()
			return
		end
		if
			not QuotePrompt.matches(
				productIndex,
				quoteId,
				productId,
				prompt.productIndex,
				prompt.quoteId,
				prompt.productId
			)
		then
			return
		end
		if prompt.productId < 1 then
			closePanel()
			return
		end
		if not QuoteLatch.request(throwPhase()) then
			notifyBlocked()
			return
		end
		afterPolicy(prompt.productIndex, prompt.productId, function(allow)
			if not QuoteLatch.request(throwPhase()) then
				notifyBlocked()
				return
			end
			if
				not allow
				or not QuotePrompt.matches(
					productIndex,
					quoteId,
					productId,
					prompt.productIndex,
					prompt.quoteId,
					prompt.productId
				)
			then
				notifyBlocked()
				closePanel()
				return
			end
			MarketplaceService:PromptProductPurchase(player, prompt.productId)
		end)
	end))
end

return QuoteController
