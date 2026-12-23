--!strict

-- Six passes from Config/Products. Ownership is checked on the server, then handed to SkipService.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local ProductConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Products)
local DataService = require(script.Parent.DataService)
local SkipService = require(script.Parent.SkipService)

type Passes = SkipService.Passes

local cache: { [Player]: Passes } = {}
local generation: { [Player]: number } = {}

local GamepassService = {}

local function blank(): Passes
	return {
		autoSkip = false,
		turbo = false,
		bigBucket = false,
		extraSlots = false,
		doubleOffline = false,
		doubleCoins = false,
	}
end

local function flag(passes: Passes, key: string, owned: boolean)
	if key == "AutoSkip" then
		passes.autoSkip = owned
	elseif key == "TurboSkip" then
		passes.turbo = owned
	elseif key == "ExtraSlots" then
		passes.extraSlots = owned
	elseif key == "DoubleOffline" then
		passes.doubleOffline = owned
	elseif key == "DoubleCoins" then
		passes.doubleCoins = owned
	elseif key == "BigBucket" then
		passes.bigBucket = owned
	end
end

local function readOne(player: Player, gamepassId: number): boolean
	if gamepassId <= 0 then
		return false
	end
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamepassId)
	end)
	return ok and owned == true
end

-- Cached ownership. Unknown and unpublished passes are not owned.
function GamepassService.owns(player: Player, key: string): boolean
	local passes = cache[player]
	if passes == nil then
		return false
	end
	if key == "AutoSkip" or key == "autoSkip" then
		return passes.autoSkip
	end
	if key == "TurboSkip" or key == "turbo" then
		return passes.turbo
	end
	if key == "ExtraSlots" or key == "extraSlots" then
		return passes.extraSlots
	end
	if key == "DoubleOffline" or key == "doubleOffline" then
		return passes.doubleOffline
	end
	if key == "DoubleCoins" or key == "doubleCoins" then
		return passes.doubleCoins
	end
	if key == "BigBucket" or key == "bigBucket" then
		return passes.bigBucket
	end
	return false
end

-- pcall ownership for every configured pass, then push the live 2× Coins and +6 slot flags.
function GamepassService.refresh(player: Player)
	local ticket = (generation[player] or 0) + 1
	generation[player] = ticket
	local passes = blank()
	for _, def in ProductConfig.passes do
		flag(passes, def.key, readOne(player, def.gamepassId))
	end
	if generation[player] ~= ticket or player.Parent ~= Players then
		return
	end
	cache[player] = passes
	SkipService.setEntitlements(player, passes)
	if DataService.isReady(player) and player.Parent == Players then
		local PlayerSync = require(script.Parent.PlayerSync)
		PlayerSync.snapshot(player)
	end
end

function GamepassService.init() end

function GamepassService.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, _gamepassId: number, purchased: boolean)
			if purchased ~= true or player.Parent ~= Players then
				return
			end
			task.spawn(GamepassService.refresh, player)
		end
	)

	local function warm(player: Player)
		task.spawn(GamepassService.refresh, player)
	end
	DataService.onReady(warm)
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
		generation[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isReady(player) then
			warm(player)
		end
	end
end

return GamepassService
