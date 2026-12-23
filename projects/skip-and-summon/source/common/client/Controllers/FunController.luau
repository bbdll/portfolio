--!strict

-- Fun & Replayable Activities Pack v1, client side: targets drifting on your lane, hit pops, streak chip,
-- toasts, the goals panel (challenges, titles, finds) and worn titles over every player's head.
-- The server sends FunState (full view) and FunPing (one moment each). Nothing here decides a reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Client)
local FunPack = require(ReplicatedStorage.Shared.Config.FunPack)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local FunTargets = require(ReplicatedStorage.Shared.Util.FunTargets)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local SoundController = require(script.Parent.SoundController)
local StoneRenderer = require(script.Parent.StoneRenderer)

type Drawn = {
	impact: number?,
	live: FunTargets.Live,
	def: FunPack.TargetDef,
	model: Model,
	zone: BasePart,
	mark: BasePart,
}

type State = {
	plot: number,
	lake: number,
	streak: number,
	bestStreak: number,
	burst: number,
	board: { { idx: number, p: number, done: boolean } },
	boardEndsAt: number,
	titles: { number },
	title: number,
	kinds: { number },
	waits: { [number]: number },
	targetHits: number,
	secretsFound: number,
	challengesDone: number,
	nightCatches: number,
	bestBounces: number,
}

local FunController = {}

local localPlayer = Players.LocalPlayer
local S = Strings.Fun
local state: State = {
	plot = 0,
	lake = 1,
	streak = 0,
	bestStreak = 0,
	burst = 0,
	board = {},
	boardEndsAt = 0,
	titles = {},
	title = 0,
	kinds = {},
	waits = {},
	targetHits = 0,
	secretsFound = 0,
	challengesDone = 0,
	nightCatches = 0,
	bestBounces = 0,
}
local drawn: { [number]: Drawn } = {}
local folder: Folder? = nil
local panel: Frame? = nil
local refreshPanel = function() end
local chip: TextLabel? = nil
local dockToasts: { TextLabel } = {}
local timerLabel: TextLabel? = nil

local function reducedFx(): boolean
	return ClientStore.get().flashes == 1 or GuiService.ReducedMotionEnabled
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function short(n: number): string
	local units = { "", "K", "M", "B", "T", "Qa" }
	local i = 1
	while n >= 1000 and i < #units do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format(if n < 10 then "%.1f%s" else "%.0f%s", n, units[i])
end

local function clock(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%d:%02d", s // 60, s % 60)
end

---------------------------------------------------------------- toasts

local function toast(text: string, color: Color3?)
	if text == "" then
		return
	end
	if #dockToasts == 3 then
		local oldest = table.remove(dockToasts, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	local label = UIKit.status("DockToast", 9)
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Text = text
	label.Visible = true
	table.insert(dockToasts, label)
	task.delay(2.95, function()
		local index = table.find(dockToasts, label)
		if index then
			table.remove(dockToasts, index)
			label:Destroy()
		end
	end)
end

---------------------------------------------------------------- targets

local function part(name: string, shape: Enum.PartType, size: Vector3, color: Color3, neon: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Two parts per target: a flat zone disc the size of the hit radius, and a marker in the kind's shape.
local function buildTarget(def: FunPack.TargetDef): (Model, BasePart, BasePart)
	local model = Instance.new("Model")
	model.Name = "FunTarget_" .. def.key
	local color = Color3.fromHex(def.color)
	local glow = Color3.fromHex(def.glow)
	local d = def.radiusStuds * 2
	local zone = part("Zone", Enum.PartType.Cylinder, Vector3.new(0.2, d, d), glow, true)
	zone.Transparency = 0.55
	zone.Parent = model
	local mark: Part
	if def.shape == "buoy" then
		mark = part("Mark", Enum.PartType.Ball, Vector3.one * 2.6, color, false)
	elseif def.shape == "lily" then
		mark = part("Mark", Enum.PartType.Cylinder, Vector3.new(0.4, d * 0.45, d * 0.45), color, false)
	elseif def.shape == "float" then
		mark = part("Mark", Enum.PartType.Block, Vector3.new(2.4, 1.2, 2.4), color, false)
	else
		mark = part("Mark", Enum.PartType.Cylinder, Vector3.new(0.3, d * 0.7, d * 0.7), color, false)
		mark.Transparency = 0.2
	end
	mark.TopSurface = Enum.SurfaceType.Studs
	mark.Parent = model
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 12
	light.Brightness = 1.2
	light.Parent = mark
	model.PrimaryPart = mark
	return model, zone, mark
end

local function clearTargets()
	for id, row in drawn do
		row.model:Destroy()
		drawn[id] = nil
	end
end

local function syncTargets(
	list: { { id: number, kind: number, frac: number, dir: number, spawnAt: number, endsAt: number } }
)
	local keep: { [number]: boolean } = {}
	for _, wire in list do
		local def = FunPack.targets[wire.kind]
		if def == nil then
			continue
		end
		keep[wire.id] = true
		if drawn[wire.id] == nil then
			local model, zone, mark = buildTarget(def)
			model.Parent = folder
			drawn[wire.id] = {
				live = {
					id = wire.id,
					kind = def.key,
					frac = wire.frac,
					dir = if wire.dir == 0 then -1 else 1,
					spawnAt = wire.spawnAt,
					endsAt = wire.endsAt,
				},
				def = def,
				model = model,
				zone = zone,
				mark = mark,
			}
		end
	end
	for id, row in drawn do
		if not keep[id] and row.impact == nil then
			row.model:Destroy()
			drawn[id] = nil
		end
	end
end

function FunController.step()
	if state.plot <= 0 then
		return
	end
	local origin, look = StoneRenderer.lane(state.plot)
	local lake = Lakes.byId[state.lake]
	local length = if lake ~= nil then lake.length else 150
	local t = now()
	local reduced = reducedFx()
	for _, row in drawn do
		local dist = row.impact or FunTargets.distance(row.live, row.def, length, t)
		local base = origin + look * dist
		local bob = if reduced then 0 else math.sin(t * 2.2 + row.live.id) * 0.25
		local left = if row.impact then 3 else row.live.endsAt - t
		row.zone.CFrame = CFrame.new(base + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local spin = if reduced then 0 else t * 0.8
		if row.def.shape == "ring" or row.def.shape == "lily" then
			row.mark.CFrame = CFrame.new(base + Vector3.new(0, 0.35 + bob, 0))
				* CFrame.Angles(0, spin, 0)
				* CFrame.Angles(0, 0, math.rad(90))
		else
			row.mark.CFrame = CFrame.new(base + Vector3.new(0, 1.3 + bob, 0)) * CFrame.Angles(0, spin, 0)
		end
		-- Last three seconds: a steady fade (no blinking, so Reduced Flashes needs no special case).
		local fade = if left < 3 then math.clamp(1 - left / 3, 0, 1) else 0
		row.zone.Transparency = 0.55 + 0.45 * fade
		row.mark.Transparency = (if row.def.shape == "ring" then 0.2 else 0) + 0.8 * fade
	end
end

local function pop(def: FunPack.TargetDef, at: Vector3)
	local reduced = reducedFx()
	local glow = Color3.fromHex(def.glow)
	local ring = part("FunPop", Enum.PartType.Cylinder, Vector3.new(0.2, 4, 4), glow, true)
	ring.Transparency = if reduced then 0.6 else 0.25
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = folder
	local grow = if reduced then 4 else def.radiusStuds * 3.4
	local tween = TweenService:Create(
		ring,
		TweenInfo.new(if reduced then 0.6 else 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.2, grow, grow), Transparency = 1 }
	)
	tween:Play()
	game:GetService("Debris"):AddItem(ring, 0.65)
	if not reduced then
		local attach = Instance.new("Attachment")
		attach.WorldPosition = at + Vector3.new(0, 0.5, 0)
		attach.Parent = Workspace.Terrain
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(glow, Color3.fromHex(def.color))
		emitter.LightEmission = 0.6
		emitter.Size = NumberSequence.new(0.5, 0)
		emitter.Lifetime = NumberRange.new(0.5, 0.9)
		emitter.Speed = NumberRange.new(8, 16)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Acceleration = Vector3.new(0, -20, 0)
		emitter.Rate = 0
		emitter.Parent = attach
		emitter:Emit(18)
		task.delay(1.2, function()
			attach:Destroy()
		end)
	end
end

---------------------------------------------------------------- panel

local function button(parent: Instance, text: string, color: Color3, order: number): TextButton
	local b = Instance.new("TextButton")
	b.LayoutOrder = order
	b.AutoButtonColor = true
	b.BackgroundColor3 = Color3.fromHex("15131C")
	b.TextColor3 = color
	b.FontFace = UIKit.font("body")
	b.TextSize = 14
	b.TextWrapped = true
	if parent:IsA("ScrollingFrame") then
		b.AutomaticSize = Enum.AutomaticSize.Y
	end
	b.Text = text
	b.Size = UDim2.new(1, -8, 0, 44)
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	return b
end

local function heading(parent: Instance, text: string, order: number)
	local h = Instance.new("TextLabel")
	h.LayoutOrder = order
	h.BackgroundTransparency = 1
	h.TextColor3 = Color3.new(1, 1, 1)
	h.FontFace = UIKit.font("label")
	h.TextSize = 16
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Text = text
	h.Size = UDim2.new(1, -8, 0, 28)
	h.Parent = parent
end

local function rewardText(r: { minutes: number, bait: number, potion: number }): string
	local parts = { string.format(S.minutes, r.minutes) }
	if r.bait > 0 then
		table.insert(parts, string.format(S.bait, r.bait))
	end
	if r.potion > 0 then
		table.insert(parts, string.format(S.potion, r.potion))
	end
	return table.concat(parts, "  ")
end

local function titleProgress(def: FunPack.TitleDef): number
	local k = def.earn.kind
	if k == "challengesDone" then
		return state.challengesDone
	elseif k == "targetHits" then
		return state.targetHits
	elseif k == "bestStreak" then
		return state.bestStreak
	elseif k == "secretsFound" then
		return state.secretsFound
	elseif k == "nightCatches" then
		return state.nightCatches
	elseif k == "bestBounces" then
		return state.bestBounces
	end
	local kinds = 0
	for _, n in state.kinds do
		if n > 0 then
			kinds += 1
		end
	end
	return kinds
end

local function makePanel(screen: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "FunPanel"
	frame.Visible = false
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.92, 0.8)
	frame.BackgroundColor3 = Color3.fromHex("050508")
	frame.Parent = screen
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 520)
	limit.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.8
	stroke.Parent = frame
	local close = button(frame, "X", Color3.new(1, 1, 1), 0)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(44, 44)
	UIKit.panelFocus(frame, close)
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.Size = UDim2.new(1, -16, 1, -64)
	scroll.Position = UDim2.fromOffset(8, 56)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 6
	scroll.Parent = frame
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll
	local timer = Instance.new("TextLabel")
	timer.BackgroundTransparency = 1
	timer.Position = UDim2.fromOffset(16, 12)
	timer.Size = UDim2.new(1, -80, 0, 32)
	timer.FontFace = UIKit.font("number")
	timer.TextSize = 15
	timer.TextColor3 = Color3.fromHex("BFC7D5")
	timer.TextXAlignment = Enum.TextXAlignment.Left
	timer.Parent = frame
	timerLabel = timer
	panel = frame
	refreshPanel = function()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local order = 1
		heading(scroll, FunPack.copy.hudChallenges, order)
		for _, row in state.board do
			local def = FunPack.challenges[row.idx]
			if def == nil then
				continue
			end
			order += 1
			local desc = FunPack.fill(def.desc, "n", tostring(def.target))
			local text = string.format(
				"%s%s   %d/%d\n%s   %s",
				if row.done then "* " else "",
				def.title,
				row.p,
				def.target,
				desc,
				if row.done then S.done else rewardText(def.reward)
			)
			local b = button(scroll, text, if row.done then Color3.fromHex("8CFFF6") else Color3.new(1, 1, 1), order)
			b.Size = UDim2.new(1, -8, 0, 58)
			b.AutoButtonColor = false
			b.Interactable = false
		end
		order += 1
		heading(scroll, S.titles, order)
		local owned: { [number]: boolean } = {}
		for _, i in state.titles do
			owned[i] = true
		end
		if state.title > 0 then
			order += 1
			local clear = button(scroll, S.clearTitle, Color3.fromHex("BFC7D5"), order)
			clear.Activated:Connect(function()
				Net.FunAction.Fire({ action = "Clear", title = 0 })
			end)
		end
		for i, def in FunPack.titles do
			order += 1
			local color = Color3.fromHex(def.color)
			local label
			if owned[i] then
				label =
					string.format("%s%s\n%s", if state.title == i then S.wearing .. "  " else "", def.name, def.blurb)
			else
				label = string.format(
					"%s   %d/%d\n%s",
					def.name,
					math.min(titleProgress(def), def.earn.count),
					def.earn.count,
					def.blurb
				)
				color = color:Lerp(Color3.fromHex("5A5F6B"), 0.55)
			end
			local b = button(scroll, label, color, order)
			b.Size = UDim2.new(1, -8, 0, 54)
			if owned[i] and state.title ~= i then
				b.Activated:Connect(function()
					Net.FunAction.Fire({ action = "Wear", title = i })
				end)
			else
				b.AutoButtonColor = false
				b.Interactable = false
			end
		end
		order += 1
		heading(scroll, FunPack.copy.hudFinds, order)
		for i, def in FunPack.secrets do
			order += 1
			local count = state.kinds[i] or 0
			local label = if count > 0
				then string.format(
					"%s  x%d%s\n%s",
					def.name,
					count,
					if def.nightOnly then "  " .. S.night else "",
					def.lore
				)
				else string.format("%s%s\n%s", def.name, if def.nightOnly then "  " .. S.night else "", S.notFound)
			local b =
				button(scroll, label, if count > 0 then Color3.fromHex(def.color) else Color3.fromHex("6B7080"), order)
			b.Size = UDim2.new(1, -8, 0, 54)
			b.AutoButtonColor = false
			b.Interactable = false
		end
	end
end

local function burstText(n: number): string
	if n == 0 then
		return FunPack.copy.burstFull
	end
	return if n == 1 then FunPack.copy.luckyThrow else string.format(FunPack.copy.luckyThrows, n)
end

local function updateChip()
	local label = chip
	if label == nil then
		return
	end
	local parts = {}
	if state.streak >= 2 then
		table.insert(parts, string.format("%s %d", S.streak, state.streak))
	end
	if state.burst > 0 then
		table.insert(parts, string.format(FunPack.copy.burstChip, FunPack.luckBurstMult, state.burst))
	end
	label.Text = table.concat(parts, " · ")
	label.Visible = #parts > 0
end

---------------------------------------------------------------- secrets and titles in the world

local function syncSecrets()
	local holder = Workspace:FindFirstChild("FunSecrets")
	if holder == nil then
		return
	end
	local t = os.time()
	for _, model in holder:GetChildren() do
		local index = model:GetAttribute("FunSpot")
		if type(index) ~= "number" then
			continue
		end
		local ready = state.waits[index]
		local waiting = ready ~= nil and ready > t
		local body = model:FindFirstChild("Body")
		local prompt = if body ~= nil then body:FindFirstChild("FunPrompt") else nil
		if prompt ~= nil and prompt:IsA("ProximityPrompt") then
			local spot = FunPack.spots[index]
			local def = if spot ~= nil then FunPack.secretByKey[spot.secret] else nil
			local nightLocked = def ~= nil and def.nightOnly and body ~= nil and (body :: BasePart).Transparency >= 1
			-- Local only: hides your prompt while your timer runs. The server still checks the timer.
			prompt.Enabled = not waiting and not nightLocked
		end
		local glow = model:FindFirstChild("Glow")
		if glow ~= nil and glow:IsA("BasePart") then
			glow.Transparency = if waiting then 0.85 else 0
		end
	end
end

local function titleTag(player: Player)
	local character = player.Character
	local head = if character ~= nil then character:FindFirstChild("Head") else nil
	if head == nil then
		return
	end
	local old = head:FindFirstChild("FunTitleTag")
	local key = player:GetAttribute("FunTitle")
	local def = if type(key) == "string" then FunPack.titleByKey[key] else nil
	if def == nil then
		if old ~= nil then
			old:Destroy()
		end
		return
	end
	local gui = if old ~= nil and old:IsA("BillboardGui") then old else Instance.new("BillboardGui")
	gui.Name = "FunTitleTag"
	gui.Size = UDim2.fromOffset(180, 26)
	gui.StudsOffset = Vector3.new(0, 2.7, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = false
	gui.Adornee = head :: BasePart
	local label = gui:FindFirstChild("Text") :: TextLabel?
	if label == nil then
		local made = Instance.new("TextLabel")
		made.Name = "Text"
		made.BackgroundTransparency = 1
		made.Size = UDim2.fromScale(1, 1)
		made.FontFace = UIKit.font("label")
		made.TextScaled = true
		UIKit.textStroke(made, 3)
		made.Parent = gui
		label = made
	end
	if label ~= nil then
		label.Text = def.name
		label.TextColor3 = Color3.fromHex(def.color)
	end
	gui.Parent = head
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("FunTitle"):Connect(function()
		titleTag(player)
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		titleTag(player)
	end)
	titleTag(player)
end

---------------------------------------------------------------- pings

local function onPing(
	payload: { code: string, key: number, n: number, delay: number, targetId: number?, impact: number? }
)
	local code = payload.code
	if code == "Hit" then
		local def = FunPack.targets[payload.key]
		if def == nil then
			return
		end
		local id, impact = payload.targetId, payload.impact
		if not id or not impact then
			return
		end
		local target = drawn[id]
		if target then
			target.impact = impact
		end
		local plot, lake = state.plot, state.lake
		task.spawn(function()
			local start = os.clock()
			repeat
				game:GetService("RunService").Heartbeat:Wait()
				if state.plot ~= plot or state.lake ~= lake then
					return
				end
				local pose = StoneRenderer.getPose()
				if pose and FunTargets.bounced(payload.delay, pose.sample.simMs) then
					break
				end
			until os.clock() - start > payload.delay + 8
			if target and drawn[id] == target then
				target.model:Destroy()
				drawn[id] = nil
			end
			local origin, look = StoneRenderer.lane(math.max(1, plot))
			pop(def, origin + look * impact)
			local suffix = if def.reward.kind == "coins"
				then "  +" .. short(payload.n)
				elseif def.reward.kind == "luckBurst" then "  " .. burstText(payload.n)
				else ""
			toast(def.toast .. suffix, Color3.fromHex(def.glow))
			SoundController.play(if def.reward.kind == "coins" then "chaching" else "bubble")
		end)
	elseif code == "Streak" then
		toast(S.streak .. "  " .. burstText(payload.n), Color3.fromHex("FFE08A"))
	elseif code == "Break" then
		toast(FunPack.breakToast, Color3.fromHex("BFC7D5"))
	elseif code == "BestBounce" then
		toast(FunPack.fill(FunPack.personalBest.bounceToast, "n", tostring(payload.n)), Color3.fromHex("FFE08A"))
		SoundController.play("fanfare")
	elseif code == "BestDist" then
		toast(FunPack.fill(FunPack.personalBest.distanceToast, "n", tostring(payload.n)), Color3.fromHex("FFE08A"))
	elseif code == "Secret" or code == "SecretRare" then
		local def = FunPack.secrets[payload.key]
		if def ~= nil then
			local extra = if def.reward.kind == "coins"
				then "  +" .. short(payload.n)
				elseif def.reward.kind == "luckBurst" then "  " .. burstText(payload.n)
				else "  x" .. tostring(payload.n)
			toast(def.toast .. extra, Color3.fromHex(def.color))
			SoundController.play(if code == "SecretRare" then "fanfare" else "plink")
		end
	elseif code == "Wait" then
		toast(FunPack.copy.secretRespawn .. "  " .. clock(payload.n), Color3.fromHex("BFC7D5"))
	elseif code == "Challenge" then
		local def = FunPack.challenges[payload.key]
		if def ~= nil then
			toast(FunPack.fill(FunPack.copy.challengeDone, "title", def.title), Color3.fromHex("8CFFF6"))
			SoundController.play("chaching")
		end
	elseif code == "Title" then
		local def = FunPack.titles[payload.key]
		if def ~= nil then
			toast(FunPack.fill(FunPack.copy.titleUnlocked, "name", def.name), Color3.fromHex(def.color))
			SoundController.play("fanfare")
		end
	end
end

---------------------------------------------------------------- lifecycle

function FunController.state(): State
	return state
end

function FunController.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function FunController.toggle()
	if panel ~= nil then
		panel.Visible = not panel.Visible
		if panel.Visible then
			refreshPanel()
		end
	end
end

function FunController.init() end

function FunController.start()
	local f = Instance.new("Folder")
	f.Name = "FunTargets"
	f.Parent = Workspace
	folder = f

	local screen = Instance.new("ScreenGui")
	screen.Name = "FunPack"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 19
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	makePanel(screen)

	local streak = UIKit.status("StreakChip", 8)
	streak.TextColor3 = Color3.fromHex("FFE08A")
	chip = streak

	Net.FunState.On(function(payload)
		if payload.streak >= 2 and payload.streak > state.streak and not reducedFx() then
			local scale = streak:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = streak
			scale.Scale = 0.78
			TweenService:Create(scale, TweenInfo.new(0.26, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
		end
		local lakeChanged = payload.lake ~= state.lake or payload.plot ~= state.plot
		local waits: { [number]: number } = {}
		for _, w in payload.waits do
			waits[w.spot] = w.readyAt
		end
		state = {
			plot = payload.plot,
			lake = payload.lake,
			streak = payload.streak,
			bestStreak = payload.bestStreak,
			burst = payload.burst,
			board = payload.board,
			boardEndsAt = payload.boardEndsAt,
			titles = payload.titles,
			title = payload.title,
			kinds = payload.kinds,
			waits = waits,
			targetHits = payload.targetHits,
			secretsFound = payload.secretsFound,
			challengesDone = payload.challengesDone,
			nightCatches = payload.nightCatches,
			bestBounces = payload.bestBounces,
		}
		if lakeChanged then
			clearTargets()
		end
		syncTargets(payload.targets)
		updateChip()
		syncSecrets()
		if panel ~= nil and panel.Visible then
			refreshPanel()
		end
	end)
	Net.FunPing.On(onPing)

	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	task.spawn(function()
		while true do
			task.wait(1)
			syncSecrets()
			local label = timerLabel
			if label ~= nil and panel ~= nil and panel.Visible then
				label.Text = string.format(S.newSet, clock(state.boardEndsAt - os.time()))
			end
		end
	end)
end

return FunController
