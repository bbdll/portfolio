--!strict

-- Reveal card. Place, Keep, and Sell go out as inventory intents.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Aquarium = require(ReplicatedStorage.Shared.Config.Aquarium)
local Net = require(ReplicatedStorage.Shared.Net.Client)
local Trove = require(ReplicatedStorage.Packages.trove)

local Presentation = require(script.Parent.Parent.Util.Presentation)
local GorePlan = require(script.Parent.Parent.Util.GorePlan)
local GoreVfx = require(script.Parent.GoreVfx)
local RevealView = require(script.Parent.Parent.Util.RevealView)
local RevealScreen = require(script.Parent.Parent.UI.RevealScreen)
local VfxController = require(script.Parent.VfxController)

local RevealController = {}

local trove = Trove.new()
local screen: RevealScreen.Handle? = nil
local card: RevealView.Card? = nil
local shown = false
local cardShown = false
local cardAt = 0
local page = "actions"
local introUntil = 0
local replayUntil = 0
local uid = 0
local closedListeners: { () -> () } = {}
local onReplay: () -> () = function() end
local onOdds: () -> () = function() end
local turnPlan: GorePlan.Turn? = nil
local turnAt = 0

function RevealController.onClosed(fn: () -> ())
	table.insert(closedListeners, fn)
end

local function fireClosed()
	for _, fn in closedListeners do
		fn()
	end
end

function RevealController.onReplay(fn: () -> ())
	onReplay = fn
end

function RevealController.onOdds(fn: () -> ())
	onOdds = fn
end

function RevealController.isOpen(): boolean
	return shown
end

function RevealController.setGuide(target: string, scale: number)
	local ui = screen
	if ui == nil then
		return
	end
	ui:setGuide(target, scale)
end

function RevealController.confirming(): boolean
	return shown and page == "place"
end

function RevealController.introPlaying(): boolean
	return shown and os.clock() < introUntil
end

local function view(): RevealScreen.Handle?
	return screen
end

local function setPage(nextPage: string)
	page = nextPage
	local ui = view()
	if ui ~= nil then
		ui:setPage(nextPage)
	end
end

local function close()
	if not shown then
		return
	end
	shown = false
	cardShown = false
	introUntil = 0
	cardAt = 0
	turnPlan = nil
	turnAt = 0
	local ui = view()
	if ui ~= nil then
		ui:setTrueForm(false)
	end
	if ui ~= nil then
		ui.root.Enabled = false
	end
	fireClosed()
end

local function confirmPlace()
	local current = card
	if current == nil or current.slot == nil then
		close()
		return
	end
	Net.PlaceCreature.Fire({
		uid = uid,
		slot = current.slot,
	})
	close()
end

local function confirmSell()
	local current = card
	if current == nil or not current.canSell then
		close()
		return
	end
	Net.SellCreatures.Fire({
		uids = { uid },
		includeMythic = current.includeMythic,
	})
	close()
end

local function swap()
	local current = card
	if current == nil or not current.canSwap or current.weakestSlot == nil then
		close()
		return
	end
	-- Place handles the swap in one server transaction.
	Net.PlaceCreature.Fire({
		uid = uid,
		slot = current.weakestSlot,
	})
	close()
end

local function selectDefault()
	local ui = view()
	local current = card
	if ui == nil or current == nil then
		return
	end
	local last = UserInputService:GetLastInputType()
	if string.find(last.Name, "Gamepad") == nil then
		return
	end
	GuiService.SelectedObject = if current.canPlace then ui.placeButton else ui.keepButton
end

local function presentCard()
	local ui = view()
	local current = card
	if ui == nil or current == nil then
		return
	end
	cardShown = true
	ui.root.Enabled = true
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		ui:layout(camera.ViewportSize.X, camera.ViewportSize.Y)
	end
	selectDefault()
end

local function settleIntro()
	introUntil = 0
	cardAt = 0
	if not cardShown then
		presentCard()
	end
	VfxController.settle()
end

function RevealController.refocus()
	selectDefault()
end

function RevealController.handle(intent: string): boolean
	local current = card
	if not shown or current == nil then
		return false
	end
	if intent == "SkipIntro" or RevealController.introPlaying() then
		settleIntro()
		return true
	end
	if intent == "Keep" or intent == "Close" then
		close()
		return true
	end
	if intent == "Place" then
		if page == "place" then
			confirmPlace()
		elseif current.canPlace then
			setPage("place")
		elseif current.tankFull then
			setPage("tank")
		end
		return true
	end
	if intent == "Sell" then
		if not current.canSell then
			return true
		end
		if page == "sell" then
			confirmSell()
		else
			setPage("sell")
		end
		return true
	end
	return false
end

function RevealController.show(
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	sold: boolean,
	lakeId: number,
	bestChain: number,
	slots: number,
	held: { RevealView.Held },
	indexIds: { number },
	bucketCap: number?,
	turned: boolean?
): RevealView.Card
	local cap = bucketCap
	if cap == nil or cap ~= cap or cap < 1 then
		cap = Aquarium.bucket
	end
	local built = RevealView.card(
		creatureId,
		muts,
		shiny,
		huge,
		oneInXLog,
		autoPlaced,
		lakeId,
		bestChain,
		slots,
		held,
		indexIds,
		cap
	)
	if sold then
		built.canPlace = false
		built.canSell = false
		built.canSwap = false
		built.tankFull = false
	end
	VfxController.bindCatch(creatureId, shiny, huge, muts)
	card = built
	uid = 0
	shown = true
	cardShown = false
	page = "actions"
	local now = os.clock()
	cardAt = now + built.cardMs / 1000
	introUntil = now + built.actionsMs / 1000
	replayUntil = if built.showReplay then now + Presentation.replayOfferSec else 0
	local seeded = GoreVfx.peekSeed(creatureId)
	local turnSeed = if seeded > 0 then seeded else 1
	turnPlan = if turned == true or seeded > 0 then GorePlan.turn(turnSeed, false, false) else nil
	turnAt = cardAt
	local ui = view()
	if ui ~= nil then
		ui:setTrueForm(false)
	end
	if ui ~= nil then
		ui:setCard(
			built.name,
			built.rarityLabel,
			built.borderHex,
			built.fillHex,
			built.mutLine,
			built.odds,
			built.incomeText,
			built.sellText,
			built.sellAsk,
			built.tankText or "",
			built.newIndex or "",
			built.autoText or "",
			built.canPlace,
			built.canSell,
			built.canSwap
		)
		ui:setPage("actions")
		ui:setReplay(false)
		ui.root.Enabled = false
		ui:setCreature(creatureId, huge, shiny, muts)
	end
	return built
end

function RevealController.noteTurn(seed: number)
	if not shown or (os.clock() >= turnAt and turnPlan ~= nil) then
		return
	end
	turnPlan = GorePlan.turn(seed, false, false)
	if turnAt == 0 then
		turnAt = cardAt
	end
end

function RevealController.setUid(catchUid: number)
	uid = catchUid
end

function RevealController.init() end

function RevealController.start()
	local player = Players.LocalPlayer
	if player == nil then
		return
	end
	trove:Add(Net.InventoryAck.On(function(ack)
		player:SetAttribute("InventoryAck", ack.code)
	end))
	local parent = player:WaitForChild("PlayerGui")
	screen = RevealScreen.mount(parent, {
		outside = function()
			if RevealController.introPlaying() or not cardShown then
				settleIntro()
			else
				close()
			end
		end,
		close = function()
			RevealController.handle("Keep")
		end,
		place = function()
			RevealController.handle("Place")
		end,
		keep = function()
			RevealController.handle("Keep")
		end,
		sell = function()
			RevealController.handle("Sell")
		end,
		confirmPlace = confirmPlace,
		cancel = function()
			setPage("actions")
			selectDefault()
		end,
		confirmSell = confirmSell,
		swap = swap,
		keepBucket = function()
			close()
		end,
		replay = function()
			onReplay()
		end,
		odds = function()
			onOdds()
		end,
	})
	trove:BindToRenderStep("SkipReveal", Enum.RenderPriority.Last.Value, function()
		local ui = view()
		if ui == nil or not shown then
			return
		end
		if not cardShown and os.clock() >= cardAt then
			presentCard()
		end
		ui:setReplay(cardShown and card ~= nil and card.showReplay and os.clock() < replayUntil)
		local plan = turnPlan
		if plan ~= nil then
			local age = (os.clock() - turnAt) * 1000
			ui:setTrueForm(GorePlan.tagOn(plan, age))
		end
		local camera = Workspace.CurrentCamera
		if camera ~= nil then
			ui:layout(camera.ViewportSize.X, camera.ViewportSize.Y)
		end
	end)
end

return RevealController
