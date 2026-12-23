--!strict

-- One hub plot per player on join. The dock and tank poses come from the map contract.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Server)

local DataService = require(script.Parent.DataService)
local OnboardingService = require(script.Parent.OnboardingService)
local PlayerSync = require(script.Parent.PlayerSync)
local RemoteIngress = require(script.Parent.RemoteIngress)
local SkipService = require(script.Parent.SkipService)
local VisitService = require(script.Parent.VisitService)
local PlotLayout = require(script.Parent.Parent.PlotLayout)
local PlotSeat = require(script.Parent.Parent.PlotSeat)

local book = PlotSeat.empty()
local watching: { [Player]: RBXScriptConnection } = {}

local PlotService = {}

local function pivot(player: Player, plot: number)
	local character = player.Character
	if character == nil then
		return
	end
	local x, y, z = PlotLayout.spawn(plot)
	character:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x, y, z + 8)))
	VisitService.note(player, Vector3.new(x, y, z))
	book.placed[player] = true
	if DataService.isReady(player) then
		OnboardingService.step(player, 1)
	end
end

local function watch(player: Player, plot: number)
	local previous = watching[player]
	if previous ~= nil then
		previous:Disconnect()
	end
	watching[player] = player.CharacterAdded:Connect(function()
		pivot(player, plot)
	end)
end

local function label(plot: number, name: string?)
	local folder = Workspace:FindFirstChild("Plots")
	if folder == nil then
		return
	end
	local model = folder:FindFirstChild(`Plot{plot}`)
	if model == nil then
		return
	end
	model:SetAttribute("OwnerName", name)
end

local function release(player: Player)
	local connection = watching[player]
	if connection ~= nil then
		connection:Disconnect()
		watching[player] = nil
	end
	-- Free the seat before the broadcast. FireAll is cosmetic; a throw must not keep the plot.
	PlotSeat.release(book, player, function(plot: number)
		label(plot, nil)
		pcall(function()
			Net.PlotReleased.FireAll({ plot = plot })
		end)
	end)
end

-- Assigns a free plot, registers the tank, and stands the player on that dock.
function PlotService.assign(player: Player)
	if player.Parent ~= Players then
		return
	end
	local plot = book.owned[player]
	if plot == nil then
		local flags: { [number]: boolean } = {}
		for index, owner in book.occupied do
			if owner ~= nil then
				flags[index] = true
			end
		end
		plot = PlotLayout.claim(flags)
		if plot == nil then
			return
		end
		book.occupied[plot] = player
		book.owned[player] = plot
	end
	SkipService.setPlot(player, plot)
	label(plot, player.DisplayName)
	local x, y, z, lookX, lookY, lookZ = PlotLayout.tank(plot)
	VisitService.setTank(plot, CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(lookX, lookY, lookZ)))
	watch(player, plot)
	pivot(player, plot)
	if DataService.isReady(player) then
		PlayerSync.snapshot(player)
	end
end

function PlotService.plotOf(player: Player): number?
	return book.owned[player]
end

function PlotService.init()
	RemoteIngress.bind("RequestSnapshot", function(player: Player)
		PlayerSync.snapshot(player)
	end)
end

function PlotService.start()
	for plot = 1, PlotLayout.plots do
		local x, y, z, lookX, lookY, lookZ = PlotLayout.tank(plot)
		VisitService.setTank(plot, CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(lookX, lookY, lookZ)))
	end
	DataService.onReady(function(player)
		PlotService.assign(player)
		if book.placed[player] == true then
			OnboardingService.step(player, 1)
		end
	end)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		if DataService.isReady(player) then
			PlotService.assign(player)
		end
	end
end

return PlotService
