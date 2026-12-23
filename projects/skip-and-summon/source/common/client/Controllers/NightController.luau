--!strict

-- Night on the client (Config/Night, Util/NightSchedule). The schedule is a pure function of server
-- time, so every client draws the same night with no remote. This controller writes:
--   Lighting.ClockTime and its own "NightGrade" ColorCorrection (EventController owns the other one),
--   ZoneLook.night/nightFog (ZoneController blends the purple air),
--   Workspace.Map.Night (moon, eyes, silhouettes, lanterns, bells, rift, Howl), the NightGlow tag,
--   Map.Dressing.Watchers (cute flowers that turn to watch you), ash/goo particles, and the banner.
-- Photosensitivity: no full-screen flashes; lantern/eye pulses stay <= Night.maxFlickerHz on small parts.
-- Reduced Motion: no pulses, no watcher turning, no rift spin; fades still run.
-- Budgets: particle rates and eye counts by quality tier (Night.budget). Pools are created once.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Night = require(ReplicatedStorage.Shared.Config.Night)
local NightSchedule = require(ReplicatedStorage.Shared.Util.NightSchedule)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local mountWorldAssets = require(script.Parent.Parent.Util.WorldAssets)
local WaterPlan = require(script.Parent.Parent.Util.WaterPlan)
local ZoneLook = require(script.Parent.Parent.Util.ZoneLook)

local NightController = {}

local STEP = 0.1
local ready = false
local acc = STEP
local DAY_GLOW = 0.6

type PartRow = { part: BasePart, base: number }

local state = {
	blend = 0,
	tier = 2,
	slotId = 0,
	fx = 0,
}

local grade: ColorCorrectionEffect? = nil
local glowParts: { [BasePart]: number } = {}
local moonDisc: BasePart? = nil
local moonCracks: { BasePart } = {}
local silhouetteParts: { BasePart } = {}
-- Map.Night.Horror (v7.1): each part fades in to its NightTransparency attribute (default 0).
local horrorParts: { { part: BasePart, target: number } } = {}
local eyePairs: { { parts: { BasePart }, popped: number } } = {}
local riftModel: Model? = nil
local riftParts: { BasePart } = {}
local riftAngle = 0
local howlModel: Model? = nil
local howlBase: CFrame? = nil
local howlRise = 150
local lanterns: { { bulb: BasePart, light: PointLight?, order: number } } = {}
local bellParts: { BasePart } = {}
local bellHighlight: Highlight? = nil
local watchers: { { model: Model, pivot: CFrame, yaw: number } } = {}
type WaterSurfaceRow = {
	spark: CFrame?,
	part: BasePart,
	dayColor: Color3,
	nightColor: Color3,
	layer: string,
	baseT: number,
	seed: number,
}
type WaterPropPart = { part: BasePart, target: number, isNeon: boolean, seed: number }
type WaterPropRow = {
	model: Model,
	pivot: CFrame,
	sinkDepth: number,
	isNight: boolean,
	seed: number,
	lastY: number,
	parts: { WaterPropPart },
}
local waterSurface: { WaterSurfaceRow } = {}
local waterProps: { WaterPropRow } = {}
local ashPart: BasePart? = nil
local motes: ParticleEmitter? = nil
local birds: { { body: BasePart, left: BasePart, right: BasePart, beak: BasePart } } = {}
local fireflies: { BasePart } = {}
local ashEmitter: ParticleEmitter? = nil
local gooEmitter: ParticleEmitter? = nil
local riftGeyser: ParticleEmitter? = nil
local banner: TextLabel? = nil
-- Watcher Bloom widens and speeds up the watcher turn.
local watcherReach = 90
local watcherTurn = 1.5
local lastBanner = ""

local function now(): number
	local t = workspace:GetServerTimeNow()
	if t ~= t or t < 0 or t == math.huge then
		return os.time()
	end
	return t
end

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled or ClientStore.get().flashes == 1
end

local function qualityTier(): number
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or type(level) ~= "number" or level == 0 then
		return if game:GetService("UserInputService").TouchEnabled then 1 else 2
	end
	if level <= 3 then
		return 1
	elseif level <= 7 then
		return 2
	end
	return 3
end

local function setT(part: BasePart, value: number)
	-- Writes only on a visible change, so idle frames do not touch the instance.
	if math.abs(part.Transparency - value) > 0.02 then
		part.Transparency = value
	end
end

local function collect()
	local map = workspace:FindFirstChild("Map")
	if map == nil then
		return
	end
	-- Night horror setpieces: Map.NightHorror (own budget) and the older Map.Night.Horror.
	local night = map:FindFirstChild("Night")
	local horrorFolders: { Instance } = {}
	local topHorror = map:FindFirstChild("NightHorror")
	if topHorror ~= nil then
		table.insert(horrorFolders, topHorror)
	end
	local innerHorror = if night ~= nil then night:FindFirstChild("Horror") else nil
	if innerHorror ~= nil then
		table.insert(horrorFolders, innerHorror)
	end
	for _, folder in horrorFolders do
		for _, p in folder:GetDescendants() do
			if p:IsA("BasePart") then
				local nt = p:GetAttribute("NightTransparency")
				table.insert(horrorParts, { part = p, target = if type(nt) == "number" then nt else 0 })
			end
		end
	end
	if night ~= nil then
		local moon = night:FindFirstChild("Moon")
		if moon ~= nil then
			for _, p in moon:GetChildren() do
				if p:IsA("BasePart") then
					if p.Name == "Disc" then
						moonDisc = p
					elseif p.Name == "Crack" then
						table.insert(moonCracks, p)
					end
				end
			end
		end
		local sil = night:FindFirstChild("Silhouettes")
		if sil ~= nil then
			for _, p in sil:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(silhouetteParts, p)
				end
			end
		end
		local eyes = night:FindFirstChild("Eyes")
		if eyes ~= nil then
			local models = eyes:GetChildren()
			table.sort(models, function(a: Instance, b: Instance)
				return a.Name < b.Name
			end)
			for _, m in models do
				local parts: { BasePart } = {}
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "Hit" then
						table.insert(parts, p)
					end
				end
				table.insert(eyePairs, { parts = parts, popped = 0 })
				local hit = m:FindFirstChild("Hit")
				if hit ~= nil then
					local index = #eyePairs
					hit:GetAttributeChangedSignal("PoppedAt"):Connect(function()
						eyePairs[index].popped = os.clock()
					end)
				end
			end
		end
		local rift = night:FindFirstChild("Rift")
		if rift ~= nil and rift:IsA("Model") then
			riftModel = rift
			for _, p in rift:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "Pivot" then
					table.insert(riftParts, p)
				end
			end
			local core = rift:FindFirstChild("Core")
			if core ~= nil and core:IsA("BasePart") then
				local geyser = Instance.new("ParticleEmitter")
				geyser.Name = "Geyser"
				geyser.Color = ColorSequence.new(Color3.fromRGB(155, 75, 255), Color3.fromRGB(110, 242, 221))
				geyser.LightEmission = 0.4
				geyser.Size =
					NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 0.4) })
				geyser.Transparency = NumberSequence.new(0.2, 1)
				geyser.Lifetime = NumberRange.new(1.2, 2)
				geyser.Speed = NumberRange.new(18, 30)
				geyser.SpreadAngle = Vector2.new(18, 18)
				geyser.Acceleration = Vector3.new(0, -30, 0)
				geyser.EmissionDirection = Enum.NormalId.Top
				geyser.Rate = 0
				geyser.Enabled = false
				geyser.Parent = core
				riftGeyser = geyser
			end
		end
		local howl = night:FindFirstChild("Howl")
		if howl ~= nil and howl:IsA("Model") then
			howlModel = howl
			howlBase = howl:GetPivot()
			local rise = howl:GetAttribute("RiseBy")
			if type(rise) == "number" then
				howlRise = rise
			end
		end
		local lan = night:FindFirstChild("Lanterns")
		if lan ~= nil then
			local maxOrder = 1
			for _, m in lan:GetChildren() do
				local bulb = m:FindFirstChild("Bulb")
				local order = m:GetAttribute("Order")
				if bulb ~= nil and bulb:IsA("BasePart") and type(order) == "number" then
					-- Lights by tier: none on low, every other lantern on mid, all on high.
					local light: PointLight? = nil
					local serial = #lanterns + 1
					if state.tier == 3 or (state.tier == 2 and serial % 2 == 0) then
						local made = Instance.new("PointLight")
						made.Name = "Light"
						made.Color = Color3.fromRGB(197, 140, 255)
						made.Range = 18
						made.Brightness = 1.4
						made.Shadows = false
						made.Enabled = false
						made.Parent = bulb
						light = made
					end
					table.insert(lanterns, {
						bulb = bulb,
						light = light,
						order = order,
					})
					maxOrder = math.max(maxOrder, order)
				end
			end
			for _, row in lanterns do
				row.order /= maxOrder
			end
		end
		local bells = night:FindFirstChild("Bells")
		if bells ~= nil then
			for _, b in bells:GetChildren() do
				if b:IsA("BasePart") then
					table.insert(bellParts, b)
				end
			end
		end
	end
	local dressing = map:FindFirstChild("Dressing")
	local w = if dressing ~= nil then dressing:FindFirstChild("Watchers") else nil
	if w ~= nil then
		for _, m in w:GetChildren() do
			if m:IsA("Model") then
				table.insert(watchers, { model = m, pivot = m:GetPivot(), yaw = 0 })
			end
		end
	end
	-- Map v7.2 layered water surfaces (Map.WaterSurface + tinted Hub.PebblePond sheets).
	local function addSurfaceRoot(root: Instance?)
		if root == nil then
			return
		end
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") then
				local dc = p:GetAttribute("DayColor")
				local ncAttr = p:GetAttribute("NightColor")
				local layer = p:GetAttribute("Layer")
				if typeof(dc) == "Color3" and typeof(ncAttr) == "Color3" and type(layer) == "string" then
					table.insert(waterSurface, {
						part = p,
						dayColor = dc,
						spark = if p.Name == "Spark" then p.CFrame else nil,
						nightColor = ncAttr,
						layer = layer,
						baseT = p.Transparency,
						seed = (#waterSurface + 1) * 1.37 + p.Position.Z * 0.03,
					})
				end
			end
		end
	end
	addSurfaceRoot(map:FindFirstChild("WaterSurface"))
	local hub = map:FindFirstChild("Hub")
	if hub ~= nil then
		addSurfaceRoot(hub:FindFirstChild("PebblePond"))
	end

	-- Map v7.2 emergent day/night water props (Map.WaterProps.Day & Map.WaterProps.Night).
	local propRoot = map:FindFirstChild("WaterProps")
	if propRoot ~= nil then
		local function addPropFolder(folder: Instance?, isNight: boolean)
			if folder == nil then
				return
			end
			for _, m in folder:GetChildren() do
				if m:IsA("Model") then
					local sd = m:GetAttribute("SinkDepth")
					local sinkDepth = if type(sd) == "number" then sd else 8
					local pList: { WaterPropPart } = {}
					for _, d in m:GetDescendants() do
						if d:IsA("BasePart") then
							local target = d.Transparency
							if isNight then
								local nt = d:GetAttribute("NightTransparency")
								target = if type(nt) == "number" then nt else 0
							end
							table.insert(pList, {
								part = d,
								target = target,
								isNeon = d.Material == Enum.Material.Neon,
								seed = (#pList + 1) * 0.91 + d.Position.X * 0.05,
							})
						end
					end
					if #pList > 0 then
						local piv = m:GetPivot()
						table.insert(waterProps, {
							model = m,
							pivot = piv,
							sinkDepth = sinkDepth,
							isNight = isNight,
							seed = (#waterProps + 1) * 1.73 + piv.Position.Z * 0.02,
							lastY = math.huge,
							parts = pList,
						})
					end
				end
			end
		end
		addPropFolder(propRoot:FindFirstChild("Day"), false)
		addPropFolder(propRoot:FindFirstChild("Night"), true)
	end

	local function trackGlow(p: Instance)
		if p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			glowParts[p] = p.Transparency
		end
	end
	for _, p in CollectionService:GetTagged("NightGlow") do
		trackGlow(p)
	end
	CollectionService:GetInstanceAddedSignal("NightGlow"):Connect(trackGlow)
	CollectionService:GetInstanceRemovedSignal("NightGlow"):Connect(function(p)
		if p:IsA("BasePart") then
			glowParts[p] = nil
		end
	end)
end

local function ensureGrade()
	if grade == nil then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "NightGrade"
		cc.Parent = Lighting
		grade = cc
	end
end

local function ensureAsh()
	if ashPart ~= nil then
		return
	end
	local part = Instance.new("Part")
	part.Name = "NightAsh"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(90, 1, 90)
	part.Parent = workspace
	local ash = Instance.new("ParticleEmitter")
	ash.Name = "Ash"
	ash.Color = ColorSequence.new(Color3.fromRGB(150, 120, 200), Color3.fromRGB(90, 60, 140))
	ash.Size = NumberSequence.new(0.35, 0.15)
	ash.Transparency = NumberSequence.new(0.25, 0.9)
	ash.Lifetime = NumberRange.new(5, 8)
	ash.Speed = NumberRange.new(2, 5)
	ash.SpreadAngle = Vector2.new(40, 40)
	ash.Acceleration = Vector3.new(3, -3, 1)
	ash.Rotation = NumberRange.new(0, 360)
	ash.RotSpeed = NumberRange.new(-40, 40)
	ash.EmissionDirection = Enum.NormalId.Bottom
	ash.Rate = 0
	ash.Enabled = false
	ash.Parent = part
	local goo = Instance.new("ParticleEmitter")
	goo.Name = "GooRain"
	goo.Color = ColorSequence.new(Color3.fromRGB(155, 75, 255), Color3.fromRGB(110, 43, 217))
	goo.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.9) })
	goo.Transparency = NumberSequence.new(0.1, 0.6)
	goo.Lifetime = NumberRange.new(1.5, 2.2)
	goo.Speed = NumberRange.new(20, 28)
	goo.EmissionDirection = Enum.NormalId.Bottom
	goo.Rate = 0
	goo.Enabled = false
	goo.Parent = part
	local pollen = Instance.new("ParticleEmitter")
	pollen.Name = "Pollen"
	pollen.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pollen.Size = NumberSequence.new(0.32, 0.1)
	pollen.Color = ColorSequence.new(Color3.fromRGB(255, 211, 110), Color3.fromRGB(47, 214, 195))
	pollen.LightEmission = 0.8
	pollen.Speed = NumberRange.new(3, 5)
	pollen.Acceleration = Vector3.new(1.1, -0.65, 0.4)
	pollen.EmissionDirection = Enum.NormalId.Bottom
	pollen.Lifetime = NumberRange.new(6, 8)
	pollen.Transparency = NumberSequence.new(0.22, 1)
	pollen.Rate = Night.budget.moteRate[state.tier]
	pollen.Enabled = not reduced()
	pollen.Parent = part
	motes = pollen
	-- A fixed flock shares the existing frame callback and quality tier.
	local function feather(size: Vector3, color: Color3)
		local piece = Instance.new("Part")
		piece.Name = "Gull"
		piece.Size = size
		piece.Color = color
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanTouch = false
		piece.CanQuery = false
		piece.CastShadow = false
		piece.Transparency = 1
		piece.Parent = part
		return piece
	end
	for i = 1, state.tier * 2 do
		local wing = Vector3.new(2.25, 0.19, 0.94)
		local ice = Color3.fromRGB(213, 246, 255)
		table.insert(birds, {
			left = feather(wing, ice),
			right = feather(wing, ice),
			body = feather(
				Vector3.new(0.94, 0.72, 2.18),
				if i % 2 == 0 then Color3.fromRGB(47, 214, 195) else Color3.fromRGB(180, 76, 255)
			),
			beak = feather(Vector3.new(0.48, 0.32, 0.55), Color3.fromRGB(255, 206, 69)),
		})
	end
	for i = 1, Night.budget.fireflies[state.tier] do
		local bug = Instance.new("Part")
		bug.Name = "Firefly"
		bug.Shape = Enum.PartType.Ball
		bug.Size = Vector3.one * 0.17
		bug.Material = Enum.Material.Neon
		bug.Color = if i % 2 == 0 then Color3.fromRGB(47, 214, 195) else Color3.fromRGB(255, 212, 92)
		bug.Anchored = true
		bug.CanCollide = false
		bug.CanQuery = false
		bug.CanTouch = false
		bug.CastShadow = false
		bug.Transparency = 1
		bug.Parent = part
		table.insert(fireflies, bug)
	end
	ashPart = part
	ashEmitter = ash
	gooEmitter = goo
end

local function ensureBanner()
	if banner ~= nil then
		return
	end
	local label = UIKit.status("NightBanner", 7, true)
	banner = label
end

local function setBanner(text: string)
	ensureBanner()
	local label = banner
	if label == nil or text == lastBanner then
		return
	end
	lastBanner = text
	label.Text = text
	label.Visible = text ~= ""
end

local function pulse(seed: number, t: number): number
	if reduced() then
		return 1
	end
	-- Slow, small-area pulse; frequency stays under the flicker cap.
	local hz = math.min(Night.maxFlickerHz, 0.6 + (seed % 7) * 0.12)
	return 0.75 + 0.25 * math.sin(t * hz * math.pi * 2 + seed)
end

local function bannerText(t: number, phase: NightSchedule.Phase)
	local soon = NightSchedule.announcing(t)
	if soon ~= nil then
		local def = Night.byId[soon.id]
		setBanner(string.format(Strings.night.soon, def.name, math.max(0, math.ceil(soon.startsAt - t))))
		return
	end
	local slot = NightSchedule.active(t)
	if slot ~= nil then
		local def = Night.byId[slot.id]
		local left = math.max(0, math.ceil(slot.endsAt - t))
		if t - slot.startsAt < 6 then
			setBanner(def.banner)
		else
			if def.hudLine ~= nil then
				setBanner(string.format(Strings.night.leftHud, def.name, def.hudLine, left))
			else
				setBanner(string.format(Strings.night.left, def.name, left))
			end
		end
		return
	end
	if phase.night and t - phase.nightStart < 6 then
		setBanner(Strings.night.nightFalls)
	elseif not phase.night and t - (phase.nightStart - Night.daySec) < 6 and t >= Night.cycleSec then
		-- First seconds of the day (the previous night just ended).
		setBanner(Strings.night.dawn)
	else
		setBanner("")
	end
end

local function update(t: number)
	local phase = NightSchedule.phase(t)
	local blend = phase.blend
	state.blend = blend
	local slot = NightSchedule.active(t)
	local def = if slot ~= nil then Night.byId[slot.id] else nil
	local fx = 0
	if slot ~= nil then
		fx = math.clamp(math.min(t - slot.startsAt, slot.endsAt - t) / 3, 0, 1)
	end
	state.fx = fx
	local effects = if def ~= nil then def.effects else nil
	local calm = reduced()

	Lighting.ClockTime = phase.clockTime
	ZoneLook.night = blend
	ZoneLook.nightFog = if effects ~= nil then (effects.fogDensity - Night.look.density) * fx else 0

	ensureGrade()
	local cc = grade
	if cc ~= nil then
		local tint = Color3.fromRGB(Night.look.tintR, Night.look.tintG, Night.look.tintB)
		if effects ~= nil then
			local g = effects.grade
			tint = tint:Lerp(Color3.fromRGB(g[1], g[2], g[3]), fx)
		end
		cc.TintColor = Color3.new(1, 1, 1):Lerp(tint, blend)
		-- Optional grade overrides in Night.look (v7.1); the defaults are the v7.0 grade.
		local look = Night.look :: any
		cc.Brightness = (if type(look.gradeBrightness) == "number" then look.gradeBrightness else -0.06) * blend
		cc.Saturation = (if type(look.gradeSaturation) == "number" then look.gradeSaturation else -0.1) * blend
		cc.Contrast = (if type(look.gradeContrast) == "number" then look.gradeContrast else 0.08) * blend
	end

	local clock = os.clock()
	for part, base in glowParts do
		if part.Parent ~= nil then
			setT(part, base + DAY_GLOW * (1 - blend))
		end
	end

	-- Moon: pale at night, violet and cracked in a Purple Eclipse.
	local disc = moonDisc
	if disc ~= nil then
		setT(disc, 1 - 0.92 * blend)
		local crack = effects ~= nil and effects.moonCrack
		local violet = Color3.fromRGB(196, 150, 255)
		disc.Color = Color3.fromRGB(230, 216, 255):Lerp(violet, if crack then fx else 0)
		for _, p in moonCracks do
			setT(p, if crack then 1 - fx else 1)
		end
	end

	for _, h in horrorParts do
		local p = h.part
		local shown = if p.Name == "Eye"
			then h.target + (1 - h.target) * (1 - pulse(p.Size.Y * 13, clock))
			else h.target
		setT(p, 1 - blend * (1 - shown))
	end

	-- Giants in the Mist: far-shore silhouettes stand out of the fog.
	local giants = if effects ~= nil and effects.silhouettes then 0.28 else 0
	for _, p in silhouetteParts do
		local target = if p.Name == "Eye"
			then 1 - blend * pulse(p.Size.Y * 13, clock)
			else 1 - (0.7 + giants * fx) * blend
		setT(p, target)
	end

	-- Eyes: all pairs (tier budget) during Eyes in the Treeline; two pairs watch on any night.
	local eyesOn = effects ~= nil and effects.eyes
	local budget = Night.budget.eyePairs[state.tier]
	for i, pair in eyePairs do
		local show = 0
		if eyesOn and i <= budget then
			show = fx
		elseif blend > 0.5 and (i + phase.index) % 6 == 0 then
			show = 0.6 * blend
		end
		if pair.popped > 0 and clock - pair.popped < 4 then
			show = 0
		end
		for _, p in pair.parts do
			setT(p, 1 - show * (if p.Name == "Pupil" then pulse(i, clock) else 1))
		end
	end

	-- Lanterns: on at night (lights only on tier 2+); Drowned Bells lights them one by one.
	local bellsOn = effects ~= nil and effects.lanterns
	-- Lantern Trail: lanterns stay dark until this player lights them; a lit one hides its prompt locally.
	local trail = def ~= nil and def.reward.kind == "Lantern"
	local me = Players.LocalPlayer
	local litKey = "Lit" .. tostring(if me ~= nil then me.UserId else 0)
	local progress = if bellsOn and slot ~= nil then math.clamp((t - slot.startsAt) / 20, 0, 1) else 1
	for _, row in lanterns do
		local lit = blend > 0.3 and (not bellsOn or row.order <= progress)
		if trail then
			local mine = row.bulb:GetAttribute(litKey) == true
			lit = blend > 0.3 and mine
			local prompt = row.bulb:FindFirstChild("LanternPrompt")
			if prompt ~= nil and prompt:IsA("ProximityPrompt") and prompt.Enabled == mine then
				prompt.Enabled = not mine
			end
		end
		local glow = if lit then pulse(row.order * 50, clock) else 0
		setT(row.bulb, 1 - glow)
		if row.light ~= nil then
			local light = row.light :: PointLight
			local wantOn = lit
			if light.Enabled ~= wantOn then
				light.Enabled = wantOn
			end
			if bellsOn or trail then
				light.Color = Color3.fromRGB(111, 242, 221)
			else
				light.Color = Color3.fromRGB(197, 140, 255)
			end
		end
	end
	local activeBell: BasePart? = nil
	for _, b in bellParts do
		if b:GetAttribute("BellActive") == true then
			activeBell = b
		end
	end
	if activeBell ~= nil then
		if bellHighlight == nil then
			local h = Instance.new("Highlight")
			h.Name = "BellGlow"
			h.FillColor = Color3.fromRGB(111, 242, 221)
			h.OutlineColor = Color3.fromRGB(230, 255, 250)
			h.FillTransparency = 0.5
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			bellHighlight = h
		end
		local h = bellHighlight :: Highlight
		if h.Adornee ~= activeBell then
			h.Adornee = activeBell
			h.Parent = activeBell
		end
	elseif bellHighlight ~= nil then
		bellHighlight:Destroy()
		bellHighlight = nil
	end

	-- Rift.
	local riftOn = effects ~= nil and effects.rift
	for _, p in riftParts do
		setT(p, if riftOn then 1 - 0.85 * fx else 1)
	end
	if riftGeyser ~= nil then
		local g = riftGeyser :: ParticleEmitter
		g.Enabled = not calm and riftOn == true and fx > 0.2
		g.Rate = ({ 6, 14, 24 })[state.tier]
	end

	-- Ash storm and goo rain around the camera.
	ensureAsh()
	local ash = ashEmitter
	if ash ~= nil then
		local on = effects ~= nil and effects.ash and fx > 0
		ash.Enabled = not calm and on == true
		ash.Rate = Night.budget.ashRate[state.tier] * fx
	end
	local goo = gooEmitter
	if goo ~= nil then
		local on = effects ~= nil and effects.gooRain and fx > 0
		goo.Enabled = not calm and on == true and Night.budget.gooRate[state.tier] > 0
		goo.Rate = Night.budget.gooRate[state.tier] * fx
	end

	local bloom = effects ~= nil and effects.watchers and fx > 0
	watcherReach = if bloom then 170 else 90
	watcherTurn = if bloom then 2.4 else 1.5

	-- Map v7.2 water surface tint & shimmer, plus day/night emergent water props.
	local pollen = motes
	if pollen and pollen.Enabled == calm then
		pollen.Enabled = not calm
		if calm then
			pollen:Clear()
		end
	end
	for _, row in waterSurface do
		if row.part.Parent ~= nil then
			row.part.Color = WaterPlan.surfaceColor(row.dayColor, row.nightColor, blend)
			if row.spark then
				local drift, transparency = WaterPlan.spark(clock, row.seed, row.baseT, calm)
				row.part.CFrame = row.spark * CFrame.new(drift, 0, 0)
				setT(row.part, transparency)
			elseif row.layer == "Sheen" or row.layer == "Foam" then
				setT(row.part, WaterPlan.sheenTransparency(row.baseT, row.layer, blend, clock, row.seed, calm))
			end
		end
	end
	for _, prop in waterProps do
		if prop.model.Parent ~= nil then
			local st = WaterPlan.propState(prop.isNight, blend, prop.sinkDepth, clock, prop.seed, calm)
			if math.abs(st.yOffset - prop.lastY) > 0.01 then
				prop.lastY = st.yOffset
				prop.model:PivotTo(prop.pivot * CFrame.new(0, st.yOffset, 0))
			end
			for _, pRow in prop.parts do
				if pRow.part.Parent ~= nil then
					setT(
						pRow.part,
						WaterPlan.partTransparency(pRow.target, st.alphaFactor, pRow.isNeon, clock, pRow.seed, calm)
					)
				end
			end
		end
	end

	bannerText(t, phase)
end

local function frame(dt: number)
	local t = now()
	local camera = workspace.CurrentCamera
	local part = ashPart
	if part ~= nil and camera ~= nil then
		part.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 26, 0))
	end
	local calm = reduced()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local clock = os.clock()
	for i, bird in birds do
		local phase = clock * (0.19 + 0.012 * i) + i * 2.4
		local centre = Vector3.new(0, 32 + i * 1.7, -65)
		local position = centre + Vector3.new(94 * math.sin(phase), 4 * math.sin(phase * 2), 47 * math.cos(phase))
		local hidden = calm or camera == nil or (camera.CFrame.Position - position).Magnitude > 240
		local alpha = if hidden then 1 else state.blend * 0.8
		for _, piece in bird do
			setT(piece, alpha)
		end
		if not hidden then
			local flight = CFrame.lookAlong(
				position,
				Vector3.new(94 * math.cos(phase), 8 * math.cos(2 * phase), -47 * math.sin(phase))
			) * CFrame.Angles(0, 0, 0.22 * math.sin(phase))
			local flap = 0.13 + 0.62 * math.sin(clock * 6 + i) * math.max(0, math.cos(phase * 3))
			bird.body.CFrame = flight
			bird.beak.CFrame = flight * CFrame.new(0, 0, -1.34)
			bird.left.CFrame = flight
				* CFrame.new(-0.46, 0.18, 0)
				* CFrame.Angles(0, 0, -flap)
				* CFrame.new(-1.12, 0, 0)
			bird.right.CFrame = flight * CFrame.new(0.46, 0.18, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(1.12, 0, 0)
		end
	end
	for i, bug in fireflies do
		if calm or not root or not root:IsA("BasePart") then
			bug.Transparency = 1
		else
			local angle = i * 2.4 + clock * (0.15 + 0.04 * (i % 4)) + 0.28 * math.sin(clock * 0.71 + i)
			local radius = 9 + i * 2 + 2.4 * math.sin(clock + i)
			bug.Position = root.Position
				+ Vector3.new(
					math.sin(angle) * radius,
					1.3 + 1.55 * math.sin(clock * 1.6 + i) + 0.68 * math.sin(angle * 3),
					math.cos(angle) * radius
				)
			setT(bug, 0.48 - 0.28 * state.blend + 0.14 * math.sin(clock * 1.9 + i))
		end
	end
	-- Rift spin.
	local rift = riftModel
	if rift ~= nil and state.fx > 0 then
		local speed = if calm then 0 else 0.6
		riftAngle = (riftAngle + dt * speed) % (math.pi * 2)
		local pivot = rift:GetPivot()
		rift:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, riftAngle, 0))
	end
	-- Howl rises during the finale, holds, and sinks at dawn.
	local howl = howlModel
	local base = howlBase
	if howl ~= nil and base ~= nil then
		local slot = NightSchedule.active(t)
		local def = if slot ~= nil then Night.byId[slot.id] else nil
		local up = 0
		if slot ~= nil and def ~= nil and def.effects.howl then
			local p = (t - slot.startsAt) / (slot.endsAt - slot.startsAt)
			if p < 0.3 then
				up = p / 0.3
			elseif p > 0.75 then
				up = math.max(0, 1 - (p - 0.75) / 0.25)
			else
				up = 1
			end
			up = up * up * (3 - 2 * up)
		end
		local target = base * CFrame.new(0, howlRise * up, 0)
		if (howl:GetPivot().Position - target.Position).Magnitude > 0.05 then
			howl:PivotTo(target)
		end
	end
	-- Watchers turn (yaw only, slowly) toward the local player when near.
	if not calm then
		if root ~= nil and root:IsA("BasePart") then
			for _, w in watchers do
				local offset = root.Position - w.pivot.Position
				local flat = Vector3.new(offset.X, 0, offset.Z)
				if flat.Magnitude < watcherReach and flat.Magnitude > 1 then
					local want = math.atan2(-flat.X, -flat.Z)
					local diff = (want - w.yaw + math.pi) % (math.pi * 2) - math.pi
					w.yaw += diff * math.min(1, dt * watcherTurn)
					w.model:PivotTo(w.pivot * CFrame.Angles(0, w.yaw, 0))
				end
			end
		end
	end
end

function NightController.init() end

function NightController.start()
	mountWorldAssets()
	state.tier = qualityTier()
	task.defer(function()
		local map = workspace:WaitForChild("Map", 30)
		if map ~= nil then
			map:WaitForChild("Night", 30)
		end
		collect()
		ready = true
	end)
end

function NightController.step(dt: number)
	if not ready then
		return
	end
	frame(dt)
	acc += dt
	if acc >= STEP then
		acc %= STEP
		update(now())
	end
end

return NightController
