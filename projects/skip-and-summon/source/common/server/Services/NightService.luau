--!strict

-- Night happenings, server side (Config/Night, Util/NightSchedule). The schedule is a pure function of
-- server time, so clients draw the same night themselves; this service only owns rewards:
-- Eyes in the Treeline (tap eyes on the wall for a coin chest) and Drowned Bells (ring the bell for
-- Lucky Bait). Luck, Surging, and gore surges are read through WorldClock by the existing pipeline.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local NightRewards = require(script.Parent.Parent.NightRewards)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)

local NightService = {}

local lastTap: { [Player]: number } = {}
local TAP_GAP = 0.25
local EYE_REACH = 260
local BELL_REACH = 14
-- Lantern bulbs hang about 25 studs up the perimeter wall; reach covers a player at its foot.
local LANTERN_REACH = 30

local eyeDetectors: { ClickDetector } = {}
local eyeParts: { BasePart } = {}
local bellParts: { BasePart } = {}
local bellPrompt: ProximityPrompt? = nil
local lanternBulbs: { BasePart } = {}
local lanternPrompts: { ProximityPrompt } = {}

local function clock(): number
	local now = workspace:GetServerTimeNow()
	if now ~= now or now < 0 or now == math.huge then
		return os.time()
	end
	return now
end

local function tooFast(player: Player): boolean
	local now = os.clock()
	local last = lastTap[player]
	if last ~= nil and now - last < TAP_GAP then
		return true
	end
	lastTap[player] = now
	return false
end

local function running(kind: string): NightSchedule.Slot?
	local slot = NightSchedule.active(clock())
	if slot == nil then
		return nil
	end
	local def = Night.byId[slot.id]
	if def == nil or def.reward.kind ~= kind then
		return nil
	end
	return slot
end

local function claim(player: Player, kind: string, target: string): boolean
	if tooFast(player) or not DataService.isReady(player) then
		return false
	end
	return PlayerSync.tracked(player, "Night", kind, function()
		return DataService.mutate(player, function(data)
			local slot = running(kind)
			return slot ~= nil and NightRewards.award(data, tostring(slot.startsAt), slot.id, kind, target)
		end) == true
	end)
end

local function onEye(player: Player, eye: BasePart)
	if claim(player, "EyeChest", eye.Name) then
		eye:SetAttribute("PoppedAt", clock())
	end
end

local function onBell(player: Player)
	claim(player, "BellBait", "Bell")
end

local function onLantern(player: Player, bulb: BasePart, key: string)
	-- The lighter's client glows this lantern and hides its prompt locally.
	if claim(player, "Lantern", key) then
		bulb:SetAttribute("Lit" .. tostring(player.UserId), true)
	end
end

local function collect()
	local map = workspace:FindFirstChild("Map")
	local nightFolder = if map ~= nil then map:FindFirstChild("Night") else nil
	if nightFolder == nil then
		return
	end
	local eyes = nightFolder:FindFirstChild("Eyes")
	if eyes ~= nil then
		for _, item in eyes:GetDescendants() do
			if item:IsA("BasePart") and item.Name == "Hit" and item.Parent ~= nil then
				table.insert(eyeParts, item)
			end
		end
	end
	local bells = nightFolder:FindFirstChild("Bells")
	if bells ~= nil then
		for _, item in bells:GetChildren() do
			if item:IsA("BasePart") then
				table.insert(bellParts, item)
			end
		end
		table.sort(bellParts, function(a: BasePart, b: BasePart)
			return a.Name < b.Name
		end)
	end
	local lanternFolder = nightFolder:FindFirstChild("Lanterns")
	if lanternFolder ~= nil then
		for _, item in lanternFolder:GetChildren() do
			local bulb = item:FindFirstChild("Bulb")
			if bulb ~= nil and bulb:IsA("BasePart") then
				table.insert(lanternBulbs, bulb)
			end
		end
		table.sort(lanternBulbs, function(a: BasePart, b: BasePart)
			return a:GetFullName() < b:GetFullName()
		end)
	end
end

local function setEyes(on: boolean)
	if on and #eyeDetectors == 0 then
		for _, part in eyeParts do
			local detector = Instance.new("ClickDetector")
			detector.MaxActivationDistance = EYE_REACH
			detector.Parent = part
			detector.MouseClick:Connect(function(player: Player)
				onEye(player, part.Parent :: any)
			end)
			table.insert(eyeDetectors, detector)
		end
	elseif not on and #eyeDetectors > 0 then
		for _, detector in eyeDetectors do
			detector:Destroy()
		end
		table.clear(eyeDetectors)
	end
end

local function setBell(on: boolean, nightIndex: number)
	if on and bellPrompt == nil and #bellParts > 0 then
		local part = bellParts[NightRewards.bellSpot(nightIndex, #bellParts)]
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Ring the Bell"
		prompt.ObjectText = "Drowned Bell"
		prompt.MaxActivationDistance = BELL_REACH
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0.4
		prompt.Parent = part
		prompt.Triggered:Connect(onBell)
		part:SetAttribute("BellActive", true)
		bellPrompt = prompt
	elseif not on and bellPrompt ~= nil then
		local prompt = bellPrompt :: ProximityPrompt
		local part = prompt.Parent
		if part ~= nil then
			part:SetAttribute("BellActive", false)
		end
		prompt:Destroy()
		bellPrompt = nil
	end
end

local function setLanterns(on: boolean)
	if on and #lanternPrompts == 0 then
		for index, bulb in lanternBulbs do
			local key = string.format("L%02d", index)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "LanternPrompt"
			prompt.ActionText = "Light the Lantern"
			prompt.ObjectText = "Shore Lantern"
			prompt.MaxActivationDistance = LANTERN_REACH
			prompt.RequiresLineOfSight = false
			prompt.HoldDuration = 0.6
			prompt.Parent = bulb
			prompt.Triggered:Connect(function(player: Player)
				onLantern(player, bulb, key)
			end)
			table.insert(lanternPrompts, prompt)
		end
	elseif not on and #lanternPrompts > 0 then
		for _, prompt in lanternPrompts do
			prompt:Destroy()
		end
		table.clear(lanternPrompts)
		for _, bulb in lanternBulbs do
			for name in bulb:GetAttributes() do
				if string.sub(name, 1, 3) == "Lit" then
					bulb:SetAttribute(name, nil)
				end
			end
		end
	end
end

function NightService.init() end

function NightService.start()
	collect()
	Players.PlayerRemoving:Connect(function(player)
		lastTap[player] = nil
	end)
	task.spawn(function()
		while true do
			local now = clock()
			local slot = NightSchedule.active(now)
			local def = if slot ~= nil then Night.byId[slot.id] else nil
			local kind = if def ~= nil then def.reward.kind else "None"
			setEyes(kind == "EyeChest")
			setBell(kind == "BellBait", NightSchedule.indexOf(now))
			setLanterns(kind == "Lantern")
			workspace:SetAttribute("NightHappening", if slot ~= nil then slot.id else 0)
			workspace:SetAttribute("NightHappeningEndsAt", if slot ~= nil then slot.endsAt else 0)
			task.wait(1)
		end
	end)
end

return NightService
