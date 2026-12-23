--!strict

-- Fun & Replayable Activities Pack v1 (Config/FunPack, rules in FunRules).
-- Lake targets: up to maxPerLane per player drift on that player's lane; the server spawns, expires and
-- hit-tests them against the committed throw's bounce distances (FunTargets), then FunRules pays.
-- Shore secrets: small props with ProximityPrompts at Config spots; claims are checked for reach,
-- spacing, night gate and the per-player respawn timer saved in data.Fun.Found.
-- Challenges and titles ride on the same throw and pickup facts. The worn title is the "FunTitle" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Server)
local FunPack = require(ReplicatedStorage.Shared.Config.FunPack)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local FunTargets = require(ReplicatedStorage.Shared.Util.FunTargets)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local Notices = require(script.Parent.Parent.Config.Notices)
local FunRules = require(script.Parent.Parent.FunRules)
local TankRate = require(script.Parent.Parent.TankRate)
local DataService = require(script.Parent.DataService)
local PlayerSync = require(script.Parent.PlayerSync)
local SkipService = require(script.Parent.SkipService)

local FunService = {}

type Session = {
	targets: { FunTargets.Live },
	nextId: number,
	nextSpawn: number,
	lake: number,
	plot: number,
	lastClaim: number,
}

local sessions: { [Player]: Session } = {}
local rng = Random.new()
local spotParts: { [number]: { BasePart } } = {}
local prompts: { [number]: ProximityPrompt } = {}
local nightShown: boolean? = nil

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function isNight(): boolean
	return NightSchedule.phase(os.time()).night
end

local function roll(): number
	return rng:NextNumber()
end

local function rate(player: Player, data: any): number
	local pass = data.Offline.CoinsPass == true
	if SkipService.hasEntitlements(player) then
		pass = SkipService.passes(player).doubleCoins
	end
	return TankRate.perSec(data, pass)
end

local function ctxFor(player: Player, data: any): FunRules.Ctx
	return { now = os.time(), rate = rate(player, data), night = isNight(), roll = roll }
end

local function sessionFor(player: Player): Session
	local s = sessions[player]
	if s == nil then
		s = { targets = {}, nextId = 1, nextSpawn = 0, lake = 0, plot = 0, lastClaim = 0 }
		sessions[player] = s
	end
	return s
end

local function laneLength(lakeId: number): number
	local lake = Lakes.byId[lakeId]
	return if lake ~= nil then lake.length else 150
end

local function capItem(value: number): number
	if value ~= value or value < 0 then
		return 0
	end
	return math.min(99, math.floor(value))
end

local function pushItems(player: Player, data: any)
	Net.StateDelta.Fire(
		player,
		{
			items = {
				luckyBait = capItem(data.Items.LuckyBait),
				luckPotionEarned = capItem(data.Items.LuckPotionEarned),
				luckPotionPaid = capItem(data.Items.LuckPotionPaid),
				superLuckEarned = capItem(data.Items.SuperLuckEarned),
				superLuckPaid = capItem(data.Items.SuperLuckPaid),
			},
		} :: any
	)
end

local function u32(n: number): number
	return math.clamp(math.floor(n), 0, 4294967295)
end

function FunService.push(player: Player)
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local box = (data :: any).Fun
	if type(box) ~= "table" then
		return
	end
	local s = sessionFor(player)
	local targets = {}
	for _, live in s.targets do
		table.insert(targets, {
			id = live.id % 65536,
			kind = FunPack.targetIndex[live.kind] or 0,
			frac = live.frac,
			dir = if live.dir < 0 then 0 else 1,
			spawnAt = live.spawnAt,
			endsAt = live.endsAt,
		})
	end
	local board = {}
	for _, row in box.Board.Rows do
		local idx = FunPack.challengeIndex[row.id]
		if idx ~= nil then
			table.insert(board, { idx = idx, p = math.clamp(row.p, 0, 65535), done = row.c })
		end
	end
	local titles: { number } = {}
	for i, def in FunPack.titles do
		if box.Titles[def.key] == true then
			table.insert(titles, i)
		end
	end
	local kinds: { number } = {}
	for i, def in FunPack.secrets do
		kinds[i] = math.clamp(box.Kinds[def.key] or 0, 0, 65535)
	end
	local waits = {}
	local now = os.time()
	for _, spot in FunPack.spots do
		local wait = FunRules.waitFor(box, spot.key, now)
		if wait > 0 then
			table.insert(waits, { spot = spot.index, readyAt = now + wait })
		end
	end
	Net.FunState.Fire(player, {
		plot = s.plot,
		lake = math.clamp(s.lake, 0, 255),
		streak = math.clamp(box.Streak, 0, 65535),
		bestStreak = math.clamp(box.BestStreak, 0, 65535),
		burst = math.clamp(box.Burst, 0, 255),
		targets = targets,
		board = board,
		boardEndsAt = FunRules.boardEndsAt(box),
		titles = titles,
		title = FunPack.titleIndex[box.Title] or 0,
		kinds = kinds,
		waits = waits,
		targetHits = u32(box.TargetHits),
		secretsFound = u32(box.SecretsFound),
		challengesDone = u32(box.ChallengesDone),
		nightCatches = u32(box.NightCatches),
		bestBounces = math.clamp(box.BestBounces, 0, 65535),
	})
end

local function indexFor(event: FunRules.Event): number
	local key = event.key
	if key == nil then
		return 0
	end
	if event.code == "Hit" then
		return FunPack.targetIndex[key] or 0
	elseif event.code == "Secret" or event.code == "SecretRare" or event.code == "Wait" then
		return FunPack.secretIndex[key] or 0
	elseif event.code == "Challenge" then
		return FunPack.challengeIndex[key] or 0
	elseif event.code == "Title" then
		return FunPack.titleIndex[key] or 0
	end
	return 0
end

local function ping(player: Player, events: { FunRules.Event })
	for _, event in events do
		local n = event.n
		if event.code == "BestBounce" or event.code == "BestDist" then
			n = event.n
		end
		Net.FunPing.Fire(player, {
			code = event.code :: any,
			key = math.clamp(indexFor(event), 0, 255),
			n = if n == n then n else 0,
			delay = event.delay or 0,
			targetId = if event.contact then event.contact.targetId else nil,
			impact = if event.contact then event.contact.impact else nil,
		})
	end
end

local function wearAttribute(player: Player)
	local data = DataService.view(player)
	local box = if data ~= nil then (data :: any).Fun else nil
	local key = if type(box) == "table" then box.Title else ""
	player:SetAttribute("FunTitle", if key ~= "" then key else nil)
end

---------------------------------------------------------------- targets

local function eligibleKinds(night: boolean): { FunPack.TargetDef }
	local list: { FunPack.TargetDef } = {}
	for _, def in FunPack.targets do
		if night or not def.nightOnly then
			table.insert(list, def)
		end
	end
	return list
end

local function spawnTarget(s: Session, now: number, night: boolean): boolean
	local def = FunTargets.pick(eligibleKinds(night), function(row: FunPack.TargetDef)
		return row.weight
	end, rng:NextNumber())
	if def == nil then
		return false
	end
	local live: FunTargets.Live = {
		id = s.nextId,
		kind = def.key,
		frac = rng:NextNumber(def.minReachFrac, def.maxReachFrac),
		dir = if rng:NextNumber() < 0.5 then -1 else 1,
		spawnAt = now,
		endsAt = now + def.lifeSec,
	}
	s.nextId += 1
	table.insert(s.targets, live)
	s.nextSpawn = now + rng:NextNumber(FunPack.respawnSec[1], FunPack.respawnSec[2])
	return true
end

local function tickPlayer(player: Player, now: number, night: boolean)
	if not DataService.isReady(player) then
		return
	end
	local data = DataService.view(player)
	if data == nil then
		return
	end
	local s = sessionFor(player)
	local dirty = false
	local plot = SkipService.plotOf(player) or 0
	local lake = data.Lakes.Current
	if plot ~= s.plot or lake ~= s.lake then
		s.plot, s.lake = plot, lake
		table.clear(s.targets)
		s.nextSpawn = now + FunPack.respawnSec[1]
		dirty = true
	end
	for i = #s.targets, 1, -1 do
		local live = s.targets[i]
		local def = FunPack.targetByKey[live.kind]
		if now >= live.endsAt or def == nil or (def.nightOnly and not night) then
			table.remove(s.targets, i)
			dirty = true
		end
	end
	if plot > 0 and #s.targets < FunPack.maxPerLane and now >= s.nextSpawn then
		dirty = spawnTarget(s, now, night) or dirty
	end
	if dirty then
		FunService.push(player)
	end
end

local function onThrow(player: Player, note: SkipService.ThrowNote)
	local s = sessionFor(player)
	local now = serverNow()
	local length = laneLength(note.lakeId)
	local bounces = note.bounceDist or {}
	local times = note.bounceMs or {}
	local hits: { string } = {}
	local delays: { number } = {}
	local contacts: { FunRules.Contact } = {}
	local hadTargets = #s.targets > 0 and note.lakeId == s.lake
	if not note.auto and hadTargets then
		for i = #s.targets, 1, -1 do
			local live = s.targets[i]
			local def = FunPack.targetByKey[live.kind]
			if def ~= nil and #hits < FunPack.maxPerLane then
				local at = FunTargets.hitBy(live, def, length, bounces, now)
				if at ~= nil then
					table.insert(hits, def.key)
					table.insert(contacts, { targetId = live.id % 65536, impact = math.round(bounces[at]) })
					table.insert(delays, (times[at] or 0) / 1000)
					table.remove(s.targets, i)
				end
			end
		end
		if #hits > 0 then
			s.nextSpawn = math.max(s.nextSpawn, now + FunPack.respawnSec[1])
		end
	end
	local events: { FunRules.Event }? = nil
	local tookItems = false
	PlayerSync.tracked(player, "Fun", "throw", function()
		local done = DataService.mutate(player, function(data)
			local bait, potion = data.Items.LuckyBait, data.Items.LuckPotionEarned
			events = FunRules.applyThrow(data, {
				auto = note.auto,
				steps = note.steps,
				chain = note.chain,
				zone = note.zone,
				perfect = note.perfect,
				landingStuds = note.landingStuds,
				laneLength = length,
				lakeId = note.lakeId,
				tierIndex = note.tierIndex,
				mutated = note.mutated,
				shiny = note.shiny,
				huge = note.huge,
				happening = NightSchedule.active(os.time()) ~= nil,
				pet = #data.Pets.Equipped > 0,
				hits = hits,
				hitDelays = delays,
				contacts = contacts,
				hadTargets = hadTargets,
			}, ctxFor(player, data))
			tookItems = data.Items.LuckyBait ~= bait or data.Items.LuckPotionEarned ~= potion
			return true
		end)
		return done == true
	end)
	local data = DataService.view(player)
	if tookItems and data ~= nil then
		pushItems(player, data)
	end
	if events ~= nil then
		ping(player, events)
	end
	FunService.push(player)
end

---------------------------------------------------------------- secrets

local PROP_SIZE: { [string]: Vector3 } = {
	bottle = Vector3.new(0.9, 1.8, 0.9),
	chest = Vector3.new(2.6, 1.8, 1.8),
	bell = Vector3.new(1.6, 1.8, 1.6),
	shell = Vector3.new(1.8, 0.9, 1.6),
	lantern = Vector3.new(1.2, 2.2, 1.2),
	stone = Vector3.new(2, 1.2, 1.6),
	nest = Vector3.new(2.4, 0.9, 2.4),
	crate = Vector3.new(2, 2, 2),
}

local function groundY(folder: Instance, x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local hit = Workspace:Raycast(Vector3.new(x, 14, z), Vector3.new(0, -40, 0), params)
	if hit ~= nil then
		return hit.Position.Y
	end
	return 1
end

local function claim(player: Player, spot: FunPack.Spot)
	local s = sessionFor(player)
	local clock = os.clock()
	if clock - s.lastClaim < FunPack.claimGapSec then
		return
	end
	s.lastClaim = clock
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local parts = spotParts[spot.index]
	if root == nil or parts == nil or parts[1] == nil then
		return
	end
	if (root.Position - parts[1].Position).Magnitude > FunPack.claimReach then
		Net.Notice.Fire(player, { code = Notices.Rejected })
		return
	end
	local events: { FunRules.Event } = {}
	local tookItems = false
	PlayerSync.tracked(player, "Fun", spot.secret, function()
		local ok = DataService.mutate(player, function(data)
			local bait, potion = data.Items.LuckyBait, data.Items.LuckPotionEarned
			local success, _why, ev = FunRules.claimSecret(data, spot.key, ctxFor(player, data))
			events = ev
			tookItems = data.Items.LuckyBait ~= bait or data.Items.LuckPotionEarned ~= potion
			return success
		end)
		return ok == true
	end)
	local data = DataService.view(player)
	if tookItems and data ~= nil then
		pushItems(player, data)
	end
	ping(player, events)
	FunService.push(player)
end

local function buildSpots()
	local folder = Instance.new("Folder")
	folder.Name = "FunSecrets"
	folder.Parent = Workspace
	for _, spot in FunPack.spots do
		local def = FunPack.secretByKey[spot.secret]
		local size = PROP_SIZE[def.prop] or Vector3.new(1.6, 1.6, 1.6)
		local y = groundY(folder, spot.x, spot.z)
		local model = Instance.new("Model")
		model.Name = spot.key
		model:SetAttribute("FunSpot", spot.index)
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Anchored = true
		body.CanCollide = false
		body.CanTouch = false
		body.Size = size
		body.Color = Color3.fromHex(def.color)
		body.Material = Enum.Material.SmoothPlastic
		body.TopSurface = Enum.SurfaceType.Studs
		body.CFrame = CFrame.new(spot.x, y + size.Y / 2, spot.z)
			* CFrame.Angles(0, math.rad((spot.index * 47) % 360), 0)
		if def.prop == "bell" or def.prop == "bottle" or def.prop == "lantern" then
			body.Shape = Enum.PartType.Cylinder
			body.Size = Vector3.new(size.Y, size.X, size.Z)
			body.CFrame = CFrame.new(spot.x, y + size.Y / 2, spot.z) * CFrame.Angles(0, 0, math.rad(90))
		end
		body.Parent = model
		local cap = Instance.new("Part")
		cap.Name = "Glow"
		cap.Anchored = true
		cap.CanCollide = false
		cap.CanTouch = false
		cap.CanQuery = false
		cap.Material = Enum.Material.Neon
		cap.Color = Color3.fromHex(def.color):Lerp(Color3.new(1, 1, 1), 0.45)
		cap.Size = Vector3.new(size.X * 0.55, 0.3, size.Z * 0.55)
		cap.CFrame = CFrame.new(spot.x, y + size.Y + 0.15, spot.z)
		cap.Parent = model
		local light = Instance.new("PointLight")
		light.Color = cap.Color
		light.Range = 7
		light.Brightness = 0.8
		light.Parent = cap
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "FunPrompt"
		prompt.ActionText = def.actionText
		prompt.ObjectText = def.name
		prompt.HoldDuration = def.holdSec
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		prompt.Triggered:Connect(function(player: Player)
			claim(player, spot)
		end)
		model.PrimaryPart = body
		model.Parent = folder
		spotParts[spot.index] = { body, cap }
		prompts[spot.index] = prompt
	end
end

-- Night-only finds show and accept prompts only at night.
local function syncNight(night: boolean)
	if nightShown == night then
		return
	end
	nightShown = night
	for _, spot in FunPack.spots do
		local def = FunPack.secretByKey[spot.secret]
		if def.nightOnly then
			local parts = spotParts[spot.index]
			for _, part in parts or {} do
				part.Transparency = if night then 0 else 1
			end
			local prompt = prompts[spot.index]
			if prompt ~= nil then
				prompt.Enabled = night
			end
		end
	end
end

---------------------------------------------------------------- lifecycle

function FunService.wear(player: Player, action: string, titleIndex: number): boolean
	local key = ""
	if action == "Wear" then
		local def = FunPack.titles[titleIndex]
		if def == nil then
			Net.Notice.Fire(player, { code = Notices.Rejected })
			return false
		end
		key = def.key
	end
	local ok = DataService.mutate(player, function(data)
		return FunRules.wear(data, key)
	end)
	if ok ~= true then
		Net.Notice.Fire(player, { code = Notices.Rejected })
	end
	wearAttribute(player)
	FunService.push(player)
	return ok == true
end

function FunService.init()
	local RemoteIngress = require(script.Parent.RemoteIngress)
	RemoteIngress.bind("FunAction", function(player: Player, value: any)
		FunService.wear(player, value.action, value.title)
	end)
end

function FunService.start()
	buildSpots()
	SkipService.onThrow(onThrow)
	DataService.onReady(function(player: Player)
		DataService.mutate(player, function(data)
			local box = FunRules.sanitize(data)
			FunRules.syncBoard(box, ctxFor(player, data))
			return true
		end)
		wearAttribute(player)
		FunService.push(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		sessions[player] = nil
	end)
	task.spawn(function()
		local lastBoard = 0
		while true do
			task.wait(FunPack.tickSec)
			local now = serverNow()
			local night = isNight()
			syncNight(night)
			local boardCheck = os.clock() - lastBoard >= 5
			if boardCheck then
				lastBoard = os.clock()
			end
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(tickPlayer, player, now, night)
				if not ok then
					warn("FunService tick: " .. tostring(err))
				end
				if boardCheck and DataService.isReady(player) then
					local changed = DataService.mutate(player, function(data)
						return FunRules.syncBoard(FunRules.sanitize(data), ctxFor(player, data))
					end)
					if changed == true then
						FunService.push(player)
					end
				end
			end
		end
	end)
end

return FunService
