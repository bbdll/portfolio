--!strict

-- Pooled tank creatures. One clock PivotTos creatures, reeds, lily pads, and event glints.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Income = require(ReplicatedStorage.Shared.Util.Income)
local Spacing = require(ReplicatedStorage.Shared.Config.ModelSpacing)
local Motion = require(ReplicatedStorage.Shared.Config.Motion)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Vfx = require(ReplicatedStorage.Shared.Config.Vfx)
local UIKit = require(script.Parent.Parent.UI.UIKit)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local AquariumLod = require(script.Parent.Parent.Util.AquariumLod)
local FloatPlan = require(script.Parent.Parent.Util.FloatPlan)
local MotionPlan = require(script.Parent.Parent.Util.MotionPlan)
local PlotIncome = require(script.Parent.Parent.Util.PlotIncome)
local TagGate = require(script.Parent.Parent.Util.TagGate)
local CreatureStage = require(script.Parent.Parent.UI.CreatureStage)
local EventController = require(script.Parent.EventController)

type Placed = {
	key: string,
	creatureId: number,
	huge: boolean,
	shiny: boolean,
	muts: { number },
	plot: number,
	slot: number,
}

type Visual = {
	model: Model,
	creatureId: number,
	huge: boolean,
	lookKey: string,
	placedAt: number,
	lastMove: number,
	scaled: boolean,
	baseScale: number,
	rooftop: boolean,
	nextFloat: number,
	tagPlot: number,
	tagSlot: number,
	tagCreature: number,
}

type Sway = {
	part: PVInstance,
	foot: number,
	rest: CFrame,
	kind: string,
	index: number,
	last: number,
}

type Job = {
	target: PVInstance,
	cf: CFrame,
	due: boolean,
	scale: number,
	visual: Visual?,
	sway: Sway?,
}

local AquariumController = {}

local folder: Folder? = nil
local live: { [string]: Visual } = {}
local free: { Visual } = {}
local origins: { [number]: CFrame } = {}
local absent: { [number]: boolean } = {}
local watched: Instance? = nil
local sways: { [Instance]: Sway } = {}
local swayIndex = 0
local jobs: { Job } = {}
local dueFlags: { boolean } = {}
local moveLast: { [BasePart]: number } = {}
local jobCount = 0
local cursor = 1
local hugeSlot: number? = nil

type Floater = {
	gui: BillboardGui,
	label: TextLabel,
	stroke: UIStroke,
	untilAt: number,
	live: boolean,
}

local floaters: { Floater } = {}
local floatLive = 0

export type HugeCard = {
	slot: number,
	id: string,
	text: string,
	detail: string,
	selected: boolean,
}

type HugePick = {
	slot: number,
	creatureId: number,
}

-- Remember which placed slot rises. Nil clears it. This client session only; a rejoin needs a server field.
function AquariumController.setHugeSlot(slot: number?)
	if slot == nil or slot ~= slot or slot < 1 or slot >= math.huge then
		hugeSlot = nil
		return
	end
	hugeSlot = math.floor(slot)
end

-- The session pick, or nil so the lowest placed Huge rises.
function AquariumController.getHugeSlot(): number?
	return hugeSlot
end

-- Ambient true form on a placed creature. Culled tanks (no parent) stay quiet.
function AquariumController.playAmbient(plotId: number, creatureId: number, seed: number, yawn: boolean): boolean
	local GoreVfx = require(script.Parent.GoreVfx)
	local mild = ClientStore.get().spooky == 1
	local reduced = GuiService.ReducedMotionEnabled or ClientStore.get().flashes == 1
	for _, visual in live do
		if visual.tagPlot == plotId and visual.creatureId == creatureId then
			if visual.model.Parent == nil then
				return false
			end
			local own = plotId == ClientStore.get().plotId and plotId > 0
			GoreVfx.beginForm(visual.model, creatureId, seed, mild, yawn, reduced, false, own)
			return true
		end
	end
	return false
end

local function wholeSlot(slot: number): boolean
	return slot == slot and slot >= 1 and slot < math.huge and slot % 1 == 0
end

local function placedHuges(rows: { ClientStore.CreatureRow }): { HugePick }
	local seen: { [number]: boolean } = {}
	local picks: { HugePick } = {}
	for _, row in rows do
		if row.huge and wholeSlot(row.slot) and seen[row.slot] ~= true then
			seen[row.slot] = true
			table.insert(picks, { slot = row.slot, creatureId = row.creatureId })
		end
	end
	table.sort(picks, function(a, b)
		return a.slot < b.slot
	end)
	return picks
end

local function resolveHuge(picks: { HugePick }, prefer: number?): number?
	local first = picks[1]
	if first == nil or picks[2] == nil then
		return nil
	end
	if prefer ~= nil and prefer == prefer and prefer >= 1 and prefer < math.huge then
		local slot = math.floor(prefer)
		for _, pick in picks do
			if pick.slot == slot then
				return slot
			end
		end
	end
	return first.slot
end

-- Own-aquarium cards for placed Huges. Empty until two or more sit in slots.
function AquariumController.hugeCards(
	rows: { ClientStore.CreatureRow },
	prefer: number?,
	nameOf: (creatureId: number) -> string
): { HugeCard }
	local picks = placedHuges(rows)
	local chosen = resolveHuge(picks, prefer)
	if chosen == nil then
		return {}
	end
	local cards: { HugeCard } = {}
	for _, pick in picks do
		local name = nameOf(pick.creatureId)
		if name == "" then
			name = Strings.reveal.huge
		end
		local selected = pick.slot == chosen
		local detailFmt = if selected then Strings.aquarium.displayHugeOn else Strings.aquarium.displayHugeOff
		table.insert(cards, {
			slot = pick.slot,
			id = `huge:{pick.slot}`,
			text = string.format(Strings.aquarium.displayHuge, name),
			detail = string.format(detailFmt, pick.slot),
			selected = selected,
		})
	end
	return cards
end

local function plotIndex(name: string): number?
	local digits = string.match(name, "^Plot(%d+)$")
	if digits == nil then
		return nil
	end
	return tonumber(digits)
end

local function readOrigin(model: Instance): CFrame?
	local origin = model:FindFirstChild("TankOrigin")
	if origin ~= nil and origin:IsA("BasePart") then
		return origin.CFrame
	end
	return nil
end

local function remember(model: Instance)
	local plot = plotIndex(model.Name)
	if plot == nil then
		return
	end
	local cf = readOrigin(model)
	if cf == nil then
		origins[plot] = nil
		absent[plot] = true
		return
	end
	absent[plot] = nil
	origins[plot] = cf
end

-- House boards and TankOrigin live on Map.Hub.Plots. Workspace.Plots is the dock lookup.
local function housePlots(): Instance?
	local map = Workspace:FindFirstChild("Map")
	local hub = if map ~= nil then map:FindFirstChild("Hub") else nil
	local houses = if hub ~= nil then hub:FindFirstChild("Plots") else nil
	if houses ~= nil then
		return houses
	end
	return Workspace:FindFirstChild("Plots")
end

local function bindPlots(plots: Instance)
	if watched == plots then
		return
	end
	watched = plots
	table.clear(origins)
	table.clear(absent)
	for _, child in plots:GetChildren() do
		remember(child)
	end
	plots.ChildAdded:Connect(function(child)
		remember(child)
	end)
	plots.ChildRemoved:Connect(function(child)
		local plot = plotIndex(child.Name)
		if plot == nil then
			return
		end
		origins[plot] = nil
		absent[plot] = true
	end)
end

local function copyMuts(muts: { number }): { number }
	return table.clone(muts)
end

local function lookKey(shiny: boolean, muts: { number }): string
	local ids = table.clone(muts)
	table.sort(ids)
	return `{if shiny then "s" else "n"}:{table.concat(ids, ",")}`
end

local function wanted(state: ClientStore.State): { Placed }
	local list: { Placed } = {}
	local sawOwn = false
	for _, plot in state.plots do
		if plot.plot == state.plotId then
			sawOwn = true
		end
		for slot, creature in plot.slots do
			if creature.creatureId > 0 then
				table.insert(list, {
					key = `{plot.plot}:{slot}`,
					creatureId = creature.creatureId,
					huge = creature.huge,
					shiny = creature.shiny,
					muts = copyMuts(creature.muts),
					plot = plot.plot,
					slot = slot,
				})
			end
		end
	end
	if not sawOwn and state.plotId > 0 then
		for _, row in state.inventory do
			if row.slot > 0 then
				table.insert(list, {
					key = `{state.plotId}:{row.slot}`,
					creatureId = row.creatureId,
					huge = row.huge,
					shiny = row.shiny,
					muts = copyMuts(row.muts),
					plot = state.plotId,
					slot = row.slot,
				})
			end
		end
	end
	return list
end

function AquariumController.wanted(state: ClientStore.State): { Placed }
	return wanted(state)
end

local function take(creatureId: number, huge: boolean): Visual?
	for index, visual in free do
		if visual.creatureId == creatureId and visual.huge == huge then
			table.remove(free, index)
			return visual
		end
	end
	local model = CreatureStage.build(creatureId, huge, false, nil)
	if model == nil then
		return nil
	end
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanQuery = true
		end
	end
	return {
		model = model,
		creatureId = creatureId,
		huge = huge,
		lookKey = "",
		placedAt = 0,
		lastMove = 0,
		scaled = false,
		baseScale = model:GetScale(),
		rooftop = false,
		nextFloat = 0,
		tagPlot = 0,
		tagSlot = 0,
		tagCreature = 0,
	}
end

local function release(visual: Visual)
	visual.model.Parent = nil
	visual.model:PivotTo(CFrame.new())
	if visual.scaled then
		visual.model:ScaleTo(visual.baseScale)
		visual.scaled = false
	end
	table.insert(free, visual)
end

local function track(inst: Instance)
	-- ViewportFrame copies keep tags; only world plants sway.
	if not inst:IsA("PVInstance") or sways[inst] or not inst:IsDescendantOf(Workspace) then
		return
	end
	local kind: string? = nil
	if inst:HasTag("SwayLily") then
		kind = "lily"
	elseif inst:HasTag("SwayFlora") then
		kind = "flora"
	elseif inst:HasTag("SwayLantern") then
		kind = "lantern"
	elseif inst:HasTag("SwayReed") then
		kind = "reed"
	end
	if kind == nil then
		return
	end
	local parent = inst.Parent
	local target = if kind == "lily" and parent and parent:IsA("Model") then parent else inst
	swayIndex += 1
	sways[inst] = {
		part = target,
		foot = if inst:IsA("Model") and kind == "flora"
			then inst:GetExtentsSize().Y / 2
			elseif inst:IsA("BasePart") and kind == "reed" then inst.Size.Y / 2
			else 0,
		rest = target:GetPivot(),
		kind = kind,
		index = swayIndex,
		last = 0,
	}
end

local function lowEnd(): boolean
	local settings = UserSettings():GetService("UserGameSettings")
	return Vfx.qualityTier(settings.SavedQualityLevel.Value) == "low"
end

local function pushJob(target: PVInstance, cf: CFrame, due: boolean, scale: number, visual: Visual?, sway: Sway?)
	jobCount += 1
	local index = jobCount
	local job = jobs[index]
	if job == nil then
		job = {
			target = target,
			cf = cf,
			due = due,
			scale = scale,
			visual = visual,
			sway = sway,
		}
		jobs[index] = job
	else
		job.target = target
		job.cf = cf
		job.due = due
		job.scale = scale
		job.visual = visual
		job.sway = sway
	end
end

local function tierOf(creatureId: number): string
	local def = Creatures.byId[creatureId]
	if def == nil then
		return "Common"
	end
	return def.tier
end

local function tag(model: Model, item: Placed)
	model:SetAttribute("Plot", item.plot)
	model:SetAttribute("Slot", item.slot)
	model:SetAttribute("Creature", item.creatureId)
end

local function retag(visual: Visual, item: Placed)
	if
		not TagGate.changed({
			plot = visual.tagPlot,
			slot = visual.tagSlot,
			creatureId = visual.tagCreature,
		}, {
			plot = item.plot,
			slot = item.slot,
			creatureId = item.creatureId,
		})
	then
		return
	end
	tag(visual.model, item)
	visual.tagPlot = item.plot
	visual.tagSlot = item.slot
	visual.tagCreature = item.creatureId
end

local function pay(item: Placed): number
	local def = Creatures.byId[item.creatureId]
	if def == nil or def.lake <= 0 then
		return 0
	end
	return Income.creatureIncome({
		id = item.creatureId,
		m = item.muts,
		s = item.shiny,
		h = item.huge,
		lake = def.lake,
	})
end

local function checkoutFloat(now: number, text: string, adornee: BasePart, low: boolean): boolean
	if not FloatPlan.admit(floatLive, low) then
		return false
	end
	local found: Floater? = nil
	for _, item in floaters do
		if not item.live then
			found = item
			break
		end
	end
	if found == nil then
		local gui = Instance.new("BillboardGui")
		gui.Name = "IncomeFloat"
		gui.Size = UDim2.fromOffset(64, 24)
		gui.StudsOffset = Vector3.new(0, 1.6, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 80
		gui.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = UIKit.font("number")
		local stroke = UIKit.textStroke(label, 2.5)
		label.TextSize = 14
		label.TextColor3 = Color3.fromHex("FFCE53")

		label.Parent = gui
		found = { gui = gui, label = label, stroke = stroke, untilAt = 0, live = false }
		table.insert(floaters, found)
	end
	local floater = found
	if floater == nil then
		return false
	end
	floater.live = true
	floater.untilAt = now + FloatPlan.life
	floater.label.Text = text
	floater.label.TextTransparency = 0
	floater.stroke.Transparency = 0
	floater.gui.StudsOffset = Vector3.new(0, 1.6, 0)
	floater.gui.Adornee = adornee
	floater.gui.Enabled = true
	floater.gui.Parent = adornee
	floatLive += 1
	return true
end

local function retireFloats(now: number, calm: boolean)
	for _, item in floaters do
		if item.live then
			local u = math.clamp(1 - (item.untilAt - now) / FloatPlan.life, 0, 1)
			item.gui.StudsOffset = Vector3.new(0, 1.6 + (if calm then 0 else u * 1.25), 0)
			item.label.TextTransparency = math.max(0, u * 4 - 3)
			item.stroke.Transparency = item.label.TextTransparency
		end
		if item.live and now >= item.untilAt then
			item.live = false
			item.gui.Enabled = false
			item.gui.Adornee = nil
			item.gui.Parent = nil
			floatLive -= 1
		end
	end
	if floatLive < 0 then
		floatLive = 0
	end
end

local function setLine(root: Instance, boardName: string, labelName: string, text: string)
	local boardModel = root:FindFirstChild(boardName)
	if boardModel == nil then
		return
	end
	local board = boardModel:FindFirstChild("Board", true)
	if board == nil then
		return
	end
	local sign = board:FindFirstChild("Sign")
	if sign == nil then
		return
	end
	local lines = sign:FindFirstChild("Lines")
	if lines == nil then
		return
	end
	local label = lines:FindFirstChild(labelName)
	if label ~= nil and label:IsA("TextLabel") and label.Text ~= text then
		label.Text = text
	end
end

local function ownerName(plotId: number, house: Instance): string?
	local lookup = Workspace:FindFirstChild("Plots")
	local proxy = if lookup ~= nil then lookup:FindFirstChild(`Plot{plotId}`) else nil
	local fromProxy = if proxy ~= nil then proxy:GetAttribute("OwnerName") else nil
	if typeof(fromProxy) == "string" and fromProxy ~= "" then
		return fromProxy
	end
	local fromHouse = house:GetAttribute("OwnerName")
	if typeof(fromHouse) == "string" and fromHouse ~= "" then
		return fromHouse
	end
	return nil
end

-- Small dock-facing ornaments occupy the clear strip in front of the swimmers.
local function dressTank(house: Instance, ids: { number }, moon: boolean)
	local cf = readOrigin(house)
	if not cf then
		return
	end
	local key = table.concat(ids, ",") .. tostring(moon)
	local old = house:FindFirstChild("TankDecor")
	if old and old:GetAttribute("Layout") == key then
		return
	end
	if old then
		old:Destroy()
	end
	local group = Instance.new("Folder")
	group.Name = "TankDecor"
	group:SetAttribute("Layout", key)
	local function piece(at: CFrame, width: number, height: number, depth: number, color: string, glow: boolean?)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = Color3.fromHex(color)
		p.Size = Vector3.new(width, height, depth)
		p.CFrame = at
		p.Parent = group
		return p
	end
	if moon then
		for side = -1, 1, 2 do
			piece(cf * CFrame.new(7.35 * side, 0.25, 0), 0.12, 0.2, 14.5, "B44CFF", true)
		end
	end
	for spot, id in ids do
		if id == 0 then
			continue
		end
		local base = cf * CFrame.new((spot - 3.5) * 2.15, 0, 6.65)
		piece(base, 1.75, 0.23, 1.05, "374863")
		if id == 1 or id == 3 then
			for n = -1, 1 do
				piece(
					base * CFrame.new(n * 0.49, 0.22, n % 2 * 0.3 - 0.15),
					0.55,
					0.23,
					0.55,
					if id == 1 then "96AFCA" else "72DD93"
				).Shape =
					Enum.PartType.Ball
			end
		elseif id == 2 or id == 9 then
			for n = -1, 1 do
				piece(
					base * CFrame.new(n * 0.38, 0.56, 0) * CFrame.Angles(0, 0, -n * 0.38),
					0.19,
					1.2 - 0.32 * math.abs(n),
					0.2,
					if id == 2 then "6CCA88" else "FBA7BE"
				)
			end
		elseif id == 4 then
			for n = 1, 3 do
				piece(base * CFrame.new(0.18 * (-1) ^ n, n * 0.36, 0), 0.35, 0.35, 0.35, "87EFFF", true).Shape =
					Enum.PartType.Ball
			end
		elseif id == 5 then
			piece(base * CFrame.new(0, 0.23, 0), 1.3, 0.25, 0.62, "B37858")
			for side = -1, 1, 2 do
				piece(
					base * CFrame.new(side * 0.65, 0.42, 0) * CFrame.Angles(0, 0, -side * 0.55),
					0.16,
					0.5,
					0.65,
					"FBC693"
				)
			end
		elseif id == 6 then
			for side = -1, 1, 2 do
				piece(base * CFrame.new(side * 0.56, 0.54, 0), 0.28, 0.9, 0.44, "8EAF9B")
			end
			piece(base * CFrame.new(0, 1, 0), 1.5, 0.31, 0.52, "61BB85")
		elseif id == 7 or id == 8 then
			piece(base * CFrame.new(0, 0.52, 0), 0.16, 0.95, 0.16, "705067")
			piece(base * CFrame.new(0, 1, 0), 0.48, 0.52, 0.48, if id == 7 then "FFCE45" else "97F5FA", true)
			piece(base * CFrame.new(0, 1.32, 0), 0.65, 0.15, 0.65, "654879")
		elseif id == 10 or id == 11 then
			piece(
				base * CFrame.new(0, 0.70, 0) * CFrame.Angles(0, 0, if id == 11 then 0.37 else 0),
				0.5,
				1.3,
				0.52,
				if id == 10 then "C9F4FF" else "BC89FF",
				true
			)
		elseif id == 12 then
			piece(base * CFrame.new(0, 0.7, 0), 0.24, 1.18, 0.2, "FFCE45")
			piece(base * CFrame.new(0, 1, 0), 0.79, 0.16, 0.2, "FFCE45")
			for side = -1, 1, 2 do
				piece(
					base * CFrame.new(side * 0.38, 0.38, 0) * CFrame.Angles(0, 0, side * 0.5),
					0.86,
					0.22,
					0.23,
					"FFCE45"
				)
			end
		end
	end
	group.Parent = house
end

local function paintSigns(state: ClientStore.State)
	local plots = housePlots()
	if plots == nil then
		return
	end
	local occupied: { [number]: boolean } = {}
	for _, plot in state.plots do
		occupied[plot.plot] = true
	end
	for _, child in plots:GetChildren() do
		local id = plotIndex(child.Name)
		if id ~= nil and occupied[id] ~= true then
			local decor = child:FindFirstChild("TankDecor")
			if decor then
				decor:Destroy()
			end
			setLine(child, `IncomeBadge{id}`, "Rate", "")
			setLine(child, `PlotSign{id}`, "Title", "")
		end
	end
	for _, plot in state.plots do
		local model = plots:FindFirstChild(`Plot{plot.plot}`)
		if model ~= nil then
			dressTank(model, plot.decor, plot.plot == state.plotId and table.find(state.moon.owned, 2) ~= nil)
			local owner = ownerName(plot.plot, model)
			if owner ~= nil then
				setLine(model, `PlotSign{plot.plot}`, "Title", string.format(Strings.aquarium.houseName, owner))
			end
			local income = PlotIncome.shown(plot.plot, state.plotId, state.incomePerSec, plot.incomePerSec)
			setLine(model, `IncomeBadge{plot.plot}`, "Rate", string.format(Strings.hud.income, Format.short(income)))
		end
	end
end

function AquariumController.init() end

function AquariumController.start()
	local root = Instance.new("Folder")
	root.Name = "ClientAquarium"
	root.Parent = Workspace
	folder = root
	local UserInputService = game:GetService("UserInputService")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		local camera = Workspace.CurrentCamera
		local host = folder
		if camera == nil or host == nil then
			return
		end
		local ray = camera:ViewportPointToRay(input.Position.X, input.Position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { host }
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
		if hit == nil then
			return
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model == nil then
			return
		end
		local plot = model:GetAttribute("Plot")
		local slot = model:GetAttribute("Slot")
		local creature = model:GetAttribute("Creature")
		if typeof(plot) ~= "number" or typeof(slot) ~= "number" or typeof(creature) ~= "number" then
			return
		end
		local MenuController = require(script.Parent.MenuController)
		MenuController.inspect(plot, slot, creature)
	end)
	for _, name in { "SwayLily", "SwayReed", "SwayLantern", "SwayFlora" } do
		for _, inst in CollectionService:GetTagged(name) do
			track(inst)
		end
		CollectionService:GetInstanceAddedSignal(name):Connect(track)
		CollectionService:GetInstanceRemovedSignal(name):Connect(function(inst)
			sways[inst] = nil
		end)
	end
end

function AquariumController.step()
	local rootFolder = folder
	if rootFolder == nil then
		return
	end
	local state = ClientStore.get()
	local calm = MotionPlan.reduced(state.flashes, state.shake) or GuiService.ReducedMotionEnabled
	local camera = Workspace.CurrentCamera
	local camPos = if camera ~= nil then camera.CFrame.Position else Vector3.zero
	local list = wanted(state)
	local keep: { [string]: boolean } = {}
	for _, item in list do
		keep[item.key] = true
		local visual = live[item.key]
		if visual ~= nil and (visual.creatureId ~= item.creatureId or visual.huge ~= item.huge) then
			release(visual)
			live[item.key] = nil
			visual = nil
		end
		if visual == nil then
			local built = take(item.creatureId, item.huge)
			if built ~= nil then
				local key = lookKey(item.shiny, item.muts)
				CreatureStage.paint(built.model, item.creatureId, item.huge, item.shiny, item.muts)
				built.lookKey = key
				built.placedAt = os.clock()
				built.lastMove = 0
				built.nextFloat = 0
				retag(built, item)
				live[item.key] = built
			end
		else
			local key = lookKey(item.shiny, item.muts)
			if visual.lookKey ~= key then
				CreatureStage.paint(visual.model, item.creatureId, item.huge, item.shiny, item.muts)
				visual.lookKey = key
			end
			retag(visual, item)
		end
	end
	local drop: { string } = {}
	for key in live do
		if keep[key] ~= true then
			table.insert(drop, key)
		end
	end
	for _, key in drop do
		local visual = live[key]
		if visual ~= nil then
			release(visual)
		end
		live[key] = nil
	end

	if watched == nil or watched.Parent == nil then
		local plots = housePlots()
		if plots ~= nil then
			bindPlots(plots)
		end
	end

	local now = os.clock()
	local low = lowEnd()
	retireFloats(now, calm)
	paintSigns(state)
	local hero = false
	jobCount = 0
	local draws: { { item: Placed, visual: Visual, dist: number, origin: CFrame } } = {}
	local byPlot: { [number]: { AquariumLod.HugeSlot } } = {}
	for _, item in list do
		local bucket = byPlot[item.plot]
		if bucket == nil then
			bucket = {}
			byPlot[item.plot] = bucket
		end
		table.insert(bucket, { slot = item.slot, huge = item.huge })
	end
	local rising: { [number]: number } = {}
	for plot, entries in byPlot do
		local prefer = if plot == state.plotId then hugeSlot else nil
		local slot = AquariumLod.rising(entries, prefer)
		if slot ~= nil then
			rising[plot] = slot
		end
	end
	for _, item in list do
		if absent[item.plot] then
			continue
		end
		local origin = origins[item.plot]
		if origin == nil then
			absent[item.plot] = true
			continue
		end
		local visual = live[item.key]
		if visual == nil then
			continue
		end
		local x, y, z = AquariumLod.display(item.slot)
		local tier = tierOf(item.creatureId)
		if item.huge and rising[item.plot] == item.slot then
			local length = Motion.length(tier, true)
			y = AquariumLod.roofLocal(origin.Position.Y, length)
			x = 0
			z = 0
		end
		local anchorPos = (origin * CFrame.new(x, y, z)).Position
		table.insert(draws, {
			item = item,
			visual = visual,
			dist = (anchorPos - camPos).Magnitude,
			origin = origin,
		})
	end
	table.sort(draws, function(a, b)
		return a.dist < b.dist
	end)
	for index, draw in draws do
		local band = AquariumLod.band(draw.dist)
		if band == "hidden" or index > AquariumLod.liveCap then
			draw.visual.model.Parent = nil
			continue
		end
		local item = draw.item
		if band == "full" and state.numbers ~= 0 then
			local visual = draw.visual
			if visual.nextFloat <= 0 then
				visual.nextFloat = now + FloatPlan.stagger(item.slot)
			elseif FloatPlan.ready(now, visual.nextFloat) then
				visual.nextFloat = now + FloatPlan.interval
				local amount = pay(item)
				local part = visual.model.PrimaryPart
				if amount > 0 and part ~= nil then
					checkoutFloat(now, `+{Format.short(amount)}`, part, low)
				end
			end
		end
		local origin = draw.origin
		local x, y, z, yaw = AquariumLod.display(item.slot)
		local tier = tierOf(item.creatureId)
		local rooftop = item.huge and rising[item.plot] == item.slot
		if rooftop then
			x, y, z, yaw = 0, AquariumLod.roofY, 0, 180
		end
		-- Hide stale poses until the capped scheduler applies the new slot.
		if draw.visual.rooftop ~= rooftop then
			draw.visual.model.Parent = nil
			draw.visual.rooftop = rooftop
		end
		local pose = origin * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
		local scale = 1
		if not calm then
			local ox, oy, oz, turn, pitch, roll, squash =
				Motion.pose(item.creatureId, item.slot, now, tier, item.huge, false, now - draw.visual.placedAt)
			local factor = Spacing.swim / math.max(Spacing.swim, math.sqrt(ox * ox + oz * oz))
			local tilt = Spacing.tilt / math.max(Spacing.tilt, math.abs(pitch) + math.abs(roll))
			pose *= CFrame.new(ox * factor, math.clamp(oy, -Spacing.bob, Spacing.bob), oz * factor) * CFrame.Angles(
				0,
				turn,
				0
			) * CFrame.Angles(pitch * tilt, 0, roll * tilt)
			scale = math.min(1, squash)
		end
		local hz = Motion.hz(draw.dist, low, hero)
		local due = draw.visual.model.Parent == nil or Motion.due(draw.visual.lastMove, now, hz)
		pushJob(draw.visual.model, pose, due, scale, draw.visual, nil)
	end
	for _, sway in sways do
		if sway.part.Parent == nil then
			continue
		end
		local dist = (sway.rest.Position - camPos).Magnitude
		local hz = Motion.hz(dist, low, false)
		local yaw, lift = Motion.sway(sway.kind, sway.index, now, calm)
		if sway.kind == "lantern" or sway.kind == "flora" then
			yaw *= if sway.kind == "flora" then 0.46 else 1.32
			if not calm then
				yaw *= 1 + 0.26 * math.sin(now * 0.71 + sway.index)
			end
		end
		local cf = if sway.kind == "lily"
			then sway.rest * CFrame.new(0, lift, 0) * CFrame.Angles(0, yaw, 0)
			else sway.rest * CFrame.new(0, -sway.foot, 0) * CFrame.Angles(0, 0, yaw) * CFrame.new(0, sway.foot, 0)
		pushJob(sway.part, cf, Motion.due(sway.last, now, hz), 1, nil, sway)
	end
	local frozen = state.flashes == 1 or GuiService.ReducedMotionEnabled
	for _, move in EventController.moves(now, frozen, low) do
		local hz = Motion.hz(move.dist, low, false)
		local seen = moveLast[move.part] or 0
		pushJob(move.part, move.cf, Motion.due(seen, now, hz), 1, nil, nil)
	end
	for index = jobCount + 1, #dueFlags do
		dueFlags[index] = nil
	end
	for index = 1, jobCount do
		dueFlags[index] = jobs[index].due
	end
	local chosen: { number }
	chosen, cursor = Motion.pick(dueFlags, cursor, Motion.pivotCap)
	for _, index in chosen do
		local job = jobs[index]
		local model = job.visual
		if model ~= nil and (job.scale ~= 1 or model.scaled) then
			model.model:ScaleTo(model.baseScale * job.scale)
			model.scaled = job.scale ~= 1
		end
		job.target:PivotTo(job.cf)
		if model ~= nil then
			model.lastMove = now
			model.model.Parent = rootFolder
		end
		if job.sway ~= nil then
			job.sway.last = now
		elseif model == nil and job.target:IsA("BasePart") then
			moveLast[job.target] = now
		end
	end
end

return AquariumController
