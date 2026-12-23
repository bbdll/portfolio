--!strict

-- Pets: followers for every player, the hatch reveal, and a compact pets panel (eggs with odds, equip, release).
-- Followers read the "Pets" player attribute (equipped pet ids). Meshes come from ReplicatedStorage.PetModels
-- when present (named by pet key); otherwise a small stud-brick stand-in in the tier colour is built.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Spacing = require(ReplicatedStorage.Shared.Config.ModelSpacing)
local CreatureLook = require(script.Parent.Parent.Util.CreatureLook)
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net.Client)
local DivineVfx = require(ReplicatedStorage.Shared.Config.DivineVfx)
local Lakes = require(ReplicatedStorage.Shared.Config.Lakes)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local SoundController = require(script.Parent.SoundController)
local DivineFx = require(script.Parent.Parent.Util.DivineFx)

type Follower = {
	model: Model,
	equippedAt: number,
	def: Pets.PetDef,
	slot: number,
	phase: number,
	fx: DivineFx.Handle?,
}

type State = {
	owned: { { uid: number, petId: number } },
	equipped: { number },
	seen: { number },
	luck: number,
	coins: number,
	power: number,
	night: number,
}

local PetController = {}

local localPlayer = Players.LocalPlayer
local followers: { [Player]: { Follower } } = {}
local signature: { [Player]: string } = {}
local state: State = { owned = {}, equipped = {}, seen = {}, luck = 0, coins = 0, power = 0, night = 0 }
local gui: ScreenGui? = nil
local panel: Frame? = nil
local refreshPanel = function() end

-- Reduced flashes setting or OS reduced motion.
local function reducedFx(): boolean
	return ClientStore.get().flashes == 1 or GuiService.ReducedMotionEnabled
end

local function lowQuality(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return ok and type(level) == "number" and Vfx.qualityTier(level) == "low"
end

local function tierColor(def: Pets.PetDef): Color3
	return Color3.fromHex(Pets.tiers[def.tierIndex].color)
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

local function bonusText(b: Pets.Bonus): string
	local label = if b.kind == "luck"
		then "base luck"
		elseif b.kind == "coins" then "Coins"
		elseif b.kind == "power" then "Throw power"
		else "Night luck"
	return string.format("+%d%% %s", b.pct, label)
end

local function describe(def: Pets.PetDef): string
	local text = bonusText(def.bonus)
	if def.bonus2 ~= nil then
		text ..= "  " .. bonusText(def.bonus2)
	end
	return text
end

-- Stand-in pet: chunky body, two glossy eyes, cheek pads; a glow ring and light from Legendary up.
local function standIn(def: Pets.PetDef): Model
	local model = Instance.new("Model")
	model.Name = def.key
	local size = 1.1 + def.tierIndex * 0.12
	local body = Instance.new("Part")
	body.Name = "Root"
	body.Size = Vector3.new(size, size * 0.85, size)
	body.Color = tierColor(def)
	body.Material = Enum.Material.SmoothPlastic
	body.TopSurface = Enum.SurfaceType.Studs
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Anchored = true
	body.Parent = model
	for side = -1, 1, 2 do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * size * 0.28
		eye.Color = Color3.fromHex("211932")
		eye.Material = Enum.Material.Glass
		eye.CanCollide = false
		eye.CanQuery = false
		eye.CanTouch = false
		eye.Anchored = true
		eye.CFrame = body.CFrame * CFrame.new(side * size * 0.22, size * 0.12, -size * 0.5)
		eye.Parent = model
	end
	if def.tierIndex >= 5 then
		local ring = Instance.new("Part")
		ring.Name = "Halo"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.12, size * 0.9, size * 0.9)
		ring.Color = Color3.fromHex(if def.tierIndex >= 7 then "4FE3D0" else "FFC64F")
		ring.Material = Enum.Material.Neon
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Anchored = true
		ring.CFrame = body.CFrame * CFrame.new(0, size * 0.75, 0) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = model
		local light = Instance.new("PointLight")
		light.Color = ring.Color
		light.Range = 8
		light.Brightness = 0.8
		light.Parent = body
	end
	model.PrimaryPart = body
	return model
end

local function build(def: Pets.PetDef): (Model, BasePart)
	local folder = ReplicatedStorage:FindFirstChild("PetModels")
	local source = if folder ~= nil then folder:FindFirstChild(def.key) else nil
	if source ~= nil and source:IsA("Model") and source.Archivable then
		local model = source:Clone()
		local root = model.PrimaryPart
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				root = root or part
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		if root ~= nil then
			model.PrimaryPart = root
			return model, root
		end
		model:Destroy()
	end
	local model = standIn(def)
	return model, assert(model.PrimaryPart, "stand-in has no root")
end

local function clear(player: Player)
	for _, f in followers[player] or {} do
		if f.fx ~= nil then
			f.fx.destroy()
			f.fx = nil
		end
		f.model:Destroy()
	end
	followers[player] = nil
	signature[player] = nil
end

local function sync(player: Player)
	local raw = player:GetAttribute("Pets")
	local text = if type(raw) == "string" then raw else ""
	if signature[player] == text then
		return
	end
	local previous: { [number]: number } = {}
	for _, pet in followers[player] or {} do
		previous[pet.def.id] = (previous[pet.def.id] or 0) + 1
	end
	clear(player)
	signature[player] = text
	local list: { Follower } = {}
	for piece in string.gmatch(text, "%d+") do
		local def = Pets.byId[tonumber(piece) or 0]
		if def ~= nil and #list < Pets.equipCap then
			local model, root = build(def)
			CreatureLook.fit(model, Spacing.pet)
			local retained = (previous[def.id] or 0) > 0
			if retained then
				previous[def.id] -= 1
			end
			local fx = if DivineVfx.isDivine(def.tierIndex)
				then DivineFx.attach(root, def.key, reducedFx(), lowQuality())
				else nil
			table.insert(list, {
				model = model,
				equippedAt = if retained then -math.huge else os.clock(),
				def = def,
				slot = #list + 1,
				phase = math.random() * 6,
				fx = fx,
			})
		end
	end
	followers[player] = list
end

-- Slots trail behind and to the sides. Hop pets bounce, hover pets bob, paddle pets sway.
function PetController.step()
	local calm = reducedFx()
	local now = os.clock()
	local view = workspace.CurrentCamera
	local eye = if view ~= nil then view.CFrame.Position else Vector3.zero
	-- Local player's Divine pets claim the full-effect slots first.
	local divineIndex = 0
	local order: { Player } = {}
	if followers[localPlayer] ~= nil then
		table.insert(order, localPlayer)
	end
	for player in followers do
		if player ~= localPlayer then
			table.insert(order, player)
		end
	end
	for _, player in order do
		local list = followers[player]
		local character = player.Character
		local hrp = if character ~= nil then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp == nil or (player ~= localPlayer and (hrp.Position - eye).Magnitude > 200) then
			for _, f in list do
				f.model.Parent = nil
			end
			continue
		end
		-- Rotate the whole ring around the current root. A position lerp cuts across the player on turns.
		local _, yaw = hrp.CFrame:ToOrientation()
		local ring = CFrame.new(hrp.Position) * CFrame.Angles(0, yaw, 0)
		for _, f in list do
			local x, z = Spacing.petOffset(f.slot, #list)
			local lift, turn = 0, 0
			if not calm then
				local phase = now * 2 + f.phase
				local u = math.clamp((now - f.equippedAt) / Spacing.equipSec, 0, 1)
				lift = Spacing.equipHop * math.sin(math.pi * u)
				lift += if f.def.follow == "hop"
					then math.abs(math.sin(phase * 1.5)) * 0.48
					elseif f.def.follow == "hover" then 0.45 + math.sin(phase) * 0.22
					else math.sin(phase) * 0.12
				turn = math.pi * 2 * u * u * (3 - 2 * u)
				if f.def.follow == "paddle" then
					turn += 0.18 * math.sin(phase)
				end
			end
			local target = ring * CFrame.new(x, Spacing.hoverY + lift, z) * CFrame.Angles(0, turn, 0)
			f.model:PivotTo(target)
			if not f.model.Parent then
				f.model.Parent = workspace
			end
			local fx = f.fx
			if fx ~= nil then
				divineIndex += 1
				local distance = (target.Position - eye).Magnitude
				fx.step(
					if calm then 0 else now,
					distance,
					not calm and DivineVfx.budget(divineIndex, distance) == "full"
				)
			end
		end
	end
end

local function reveal(def: Pets.PetDef, unlock: boolean)
	local screen = gui
	if screen == nil then
		return
	end
	local divine = DivineVfx.isDivine(def.tierIndex)
	SoundController.play(if def.tierIndex >= 5 then "choir" else "jingle", Vfx.semitoneRate(def.tierIndex - 1))
	local reduced = reducedFx()
	local card = Instance.new("Frame")
	card.Name = "PetReveal"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.45)
	card.Size = UDim2.fromOffset(0, 0)
	card.BackgroundColor3 = Color3.fromHex("0B0A10")
	card.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = tierColor(def)
	stroke.Thickness = 3 + def.tierIndex * 0.5
	stroke.Parent = card
	local lines = {
		{
			text = if divine
				then (if unlock then DivineVfx.reveal.unlockTitle else DivineVfx.reveal.hatchTitle)
				elseif unlock then "COLLECTION COMPLETE"
				else string.upper(def.tier),
			size = 18,
			color = if divine then Color3.fromHex(DivineVfx.palette.gold) else tierColor(def),
		},
		{ text = def.name, size = 34, color = Color3.new(1, 1, 1) },
		{ text = describe(def), size = 18, color = Color3.fromHex("8CFFF6") },
		{ text = def.flavor, size = 15, color = Color3.fromHex("C9C3D6") },
	}
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = card
	for i, row in lines do
		local label = Instance.new("TextLabel")
		label.LayoutOrder = i
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -24, 0, row.size + 8)
		label.FontFace = UIKit.font(if i <= 2 then "label" else "body")
		label.TextSize = row.size
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = row.color
		label.Text = row.text
		label.Parent = card
	end
	-- Higher tiers pop bigger and hold longer. Divine gets the wide shimmer card.
	local grow = TweenInfo.new(0.35 + def.tierIndex * 0.04, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local goal = if divine
		then UDim2.fromOffset(DivineVfx.reveal.cardWidth, DivineVfx.reveal.cardHeight)
		else UDim2.fromOffset(340 + def.tierIndex * 10, 190)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(goal.X.Offset, goal.Y.Offset)
	limit.Parent = card
	goal = UDim2.new(1, -24, 1, -24)
	if reduced then
		card.Size = goal
	else
		TweenService:Create(card, grow, { Size = goal }):Play()
	end
	if divine then
		DivineFx.dressCard(card, stroke, reduced)
	elseif def.tierIndex >= 5 and not reduced then
		task.spawn(function()
			for _ = 1, 6 do
				TweenService:Create(stroke, TweenInfo.new(0.25), { Transparency = 0.6 }):Play()
				task.wait(0.25)
				TweenService:Create(stroke, TweenInfo.new(0.25), { Transparency = 0 }):Play()
				task.wait(0.25)
			end
		end)
	end
	local hold = if divine then DivineVfx.revealPlan(reduced, false).cardHoldSec else 2.2 + def.tierIndex * 0.3
	task.delay(hold, function()
		card:Destroy()
	end)
end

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

local function oddsText(egg: Pets.EggDef): string
	local total = 0
	for _, row in egg.weights do
		total += row.w
	end
	local parts: { string } = {}
	for _, row in egg.weights do
		local def = Pets.byId[row.id]
		if def ~= nil then
			table.insert(parts, string.format("%s %.2f%%", def.name, row.w / total * 100))
		end
	end
	return table.concat(parts, "  ")
end

local function makePanel(screen: ScreenGui)
	local releasing: number? = nil
	local releaseMode = false
	local frame = Instance.new("Frame")
	frame.Name = "PetsPanel"
	frame.Visible = false
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(1, -24, 1, -24)
	local maxSize = Instance.new("UISizeConstraint")
	maxSize.MaxSize = Vector2.new(520, 420)
	maxSize.Parent = frame
	frame.BackgroundColor3 = Color3.fromHex("050508")
	frame.Parent = screen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	local close = button(frame, "X", Color3.new(1, 1, 1), 0)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(44, 44)
	UIKit.panelFocus(frame, close)
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			return
		end
		releasing = nil
		releaseMode = false
	end)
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
	panel = frame
	refreshPanel = function()
		for _, child in scroll:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local live = ClientStore.get()
		local night = NightSchedule.phase(workspace:GetServerTimeNow()).night
		local head = string.format(
			"Pets %d/%d   Equipped %d/%d   Luck +%d%%  Coins +%d%%  Power +%d%%  Night +%d%%",
			#state.owned,
			Pets.storeCap,
			#state.equipped,
			Pets.equipCap,
			math.round(state.luck * 100),
			math.round(state.coins * 100),
			math.round(state.power * 100),
			math.round(state.night * 100)
		)
		local info = button(scroll, head, Color3.new(1, 1, 1), 0)
		info.Interactable = false
		info.AutoButtonColor = false
		for index, egg in Pets.eggs do
			local label = string.format(
				"%s  %s coins%s\n%s",
				egg.name,
				short(egg.price),
				if egg.nightOnly then "  (night only)" else "",
				oddsText(egg)
			)
			local reason = if not live.unlocked[egg.lake] and egg.lake > 1
				then "Open " .. Lakes.byId[egg.lake].name
				elseif egg.nightOnly and not night then "Wait for night"
				elseif #state.owned >= Pets.storeCap then "Release a pet to make room"
				elseif live.earnedCoins < egg.price then Strings.hud.earnEgg
				else ""
			if reason ~= "" then
				label ..= "\n" .. reason
			end
			local b = button(scroll, label, Color3.fromHex(if reason == "" then "FFC64F" else "C9C3D6"), index)
			b.Interactable = reason == "" and not releaseMode
			b.Size = UDim2.new(1, -8, 0, 64)
			b.Activated:Connect(function()
				Net.HatchEgg.Fire({ egg = index })
			end)
		end
		if #state.owned == 0 then
			return
		end
		local mode =
			button(scroll, if releaseMode then "Cancel release" else "Release a pet", Color3.fromHex("D5B4FF"), 11)
		mode.Activated:Connect(function()
			releaseMode = not releaseMode
			releasing = nil
			refreshPanel()
		end)
		local best = button(scroll, "Equip best (luck)", Color3.fromHex("8CFFF6"), 10)
		best.Interactable = not releaseMode
		best.Activated:Connect(function()
			Net.PetAction.Fire({ action = "EquipBest", uid = 1 })
		end)
		local rows = table.clone(state.owned)
		table.sort(rows, function(a, b)
			local da, db = Pets.byId[a.petId], Pets.byId[b.petId]
			local ta = if da ~= nil then da.tierIndex else 0
			local tb = if db ~= nil then db.tierIndex else 0
			if ta ~= tb then
				return ta > tb
			end
			return a.uid < b.uid
		end)
		for i, row in rows do
			local def = Pets.byId[row.petId]
			if def == nil then
				continue
			end
			local on = table.find(state.equipped, row.uid) ~= nil
			local b = button(
				scroll,
				string.format("%s%s  [%s]  %s", if on then "* " else "", def.name, def.tier, describe(def)),
				tierColor(def),
				20 + i
			)
			if releaseMode then
				if on or def.id == Pets.unlocks[1].id then
					b.Text = def.name .. (if on then " · Unequip first" else " · Collection reward")
					b.Interactable = false
				elseif releasing == row.uid then
					b.Text = "Release " .. def.name .. " forever? Tap again to confirm."
				else
					b.Text = "Release " .. def.name .. "?"
				end
			elseif not on and #state.equipped >= Pets.equipCap then
				b.Text ..= " · Unequip one first"
				b.Interactable = false
			end
			b.Activated:Connect(function()
				if releaseMode then
					if releasing == row.uid then
						Net.PetAction.Fire({ action = "Release", uid = row.uid })
						releasing = nil
						releaseMode = false
					else
						releasing = row.uid
					end
					refreshPanel()
					return
				end
				Net.PetAction.Fire({ action = if on then "Unequip" else "Equip", uid = row.uid })
			end)
		end
	end
end

local function divineMoment(player: Player)
	local petId, _, unlock = DivineVfx.parseMoment(player:GetAttribute(DivineVfx.attribute))
	local def = if petId ~= nil then Pets.byId[petId] else nil
	if def == nil or not DivineVfx.isDivine(def.tierIndex) then
		return
	end
	task.delay(if unlock then DivineVfx.reveal.unlockDelaySec else 0, function()
		local character = player.Character
		local hrp = if character ~= nil then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp == nil or player.Parent == nil then
			return
		end
		DivineFx.skyBeam(hrp.Position - Vector3.new(0, 3, 0), def.key, reducedFx(), lowQuality())
	end)
end

function PetController.state(): State
	return state
end

function PetController.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function PetController.toggle()
	if panel ~= nil then
		panel.Visible = not panel.Visible
		if panel.Visible then
			refreshPanel()
		end
	end
end

function PetController.init() end

function PetController.start()
	local screen = Instance.new("ScreenGui")
	screen.Name = "Pets"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 20
	screen.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = screen
	makePanel(screen)
	local previous = ClientStore.get()
	local night = NightSchedule.phase(workspace:GetServerTimeNow()).night
	task.spawn(function()
		while screen.Parent do
			task.wait(1)
			local current = NightSchedule.phase(workspace:GetServerTimeNow()).night
			if current ~= night and PetController.isOpen() then
				refreshPanel()
			end
			night = current
		end
	end)
	ClientStore.subscribe(function(nextState)
		if PetController.isOpen() then
			for _, egg in Pets.eggs do
				if
					(previous.earnedCoins >= egg.price) ~= (nextState.earnedCoins >= egg.price)
					or previous.unlocked[egg.lake] ~= nextState.unlocked[egg.lake]
					or previous.ready ~= nextState.ready
				then
					refreshPanel()
					break
				end
			end
		end
		previous = nextState
	end)
	Net.PetState.On(function(payload)
		state = {
			owned = payload.owned,
			equipped = payload.equipped,
			seen = payload.seen,
			luck = payload.luck,
			coins = payload.coins,
			power = payload.power,
			night = payload.night,
		}
		if payload.hatchedPetId > 0 then
			local def = Pets.byId[payload.hatchedPetId]
			if def ~= nil then
				reveal(def, false)
			end
		end
		if payload.unlockedPetId > 0 then
			local def = Pets.byId[payload.unlockedPetId]
			if def ~= nil then
				task.delay(2.5, reveal, def, true)
			end
		end
		if panel ~= nil and panel.Visible then
			refreshPanel()
		end
	end)

	-- A follower can spawn before its template replicates.
	ReplicatedStorage.DescendantAdded:Connect(function(node)
		if not node:IsA("BasePart") then
			return
		end
		local template: Instance? = node.Parent
		while template and template.Parent and template.Parent ~= ReplicatedStorage do
			if template.Parent.Name == "PetModels" and template.Parent.Parent == ReplicatedStorage then
				for player, list in followers do
					for _, follower in list do
						if follower.def.key == template.Name and signature[player] ~= nil then
							signature[player] = nil
							task.defer(function()
								if player.Parent ~= nil then
									sync(player)
								end
							end)
							break
						end
					end
				end
				return
			end
			template = template.Parent
		end
	end)

	local function watch(player: Player)
		sync(player)
		player:GetAttributeChangedSignal("Pets"):Connect(function()
			sync(player)
		end)
		-- Divine hatch or collection reward anywhere in the server: starlight pillar over that player.
		player:GetAttributeChangedSignal(DivineVfx.attribute):Connect(function()
			divineMoment(player)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clear)
end

return PetController
