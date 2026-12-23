--!strict
-- İstemci efekt oynatıcısı: CatModels'in "Efekt" nitelikli parçalarını her karede gövdeye göre konumlar ve
-- kedilere hafif nefes alma hareketi verir. Sadece yerel görünüm; sunucuya ağ trafiği yok.
-- LOD: kameraya en yakın MAX_ANIMATED kedi tam animasyonlu; uzaktakilerin parçacık ve ışınları kapatılır.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CatEffects = {}

local MAX_ANIMATED = 10
local LOD_DISTANCE = 90

type Tracked = {
	model: Model,
	root: BasePart,
	baseCFrame: CFrame,
	parts: { BasePart },
	eyes: { { part: BasePart, size: Vector3 } }, -- göz kırpma
	tail: { { part: BasePart, weight: number, offset: CFrame } }, -- kuyruk sallama
	tailPivot: CFrame, -- kuyruk kökü (gövdeye göre)
	nextBlink: number,
	effects: { Instance }, -- ParticleEmitter, Beam, Highlight (LOD ile aç/kapa)
	phase: number,
	active: boolean,
}

local tracked: { [Model]: Tracked } = {}
local connection: RBXScriptConnection? = nil

local function setEffectsEnabled(entry: Tracked, enabled: boolean)
	if entry.active == enabled then
		return
	end
	entry.active = enabled
	for _, effect in entry.effects do
		if effect:IsA("ParticleEmitter") or effect:IsA("Beam") or effect:IsA("Highlight") then
			(effect :: any).Enabled = enabled
		end
	end
end

local function step(now: number)
	local camera = Workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else Vector3.zero

	-- En yakın kedileri seç
	local byDistance = {}
	for model, entry in tracked do
		if model.Parent == nil then
			tracked[model] = nil
		else
			table.insert(
				byDistance,
				{ entry = entry, distance = (entry.baseCFrame.Position - cameraPosition).Magnitude }
			)
		end
	end
	table.sort(byDistance, function(a, b)
		return a.distance < b.distance
	end)

	for rank, item in byDistance do
		local entry: Tracked = item.entry
		local full = rank <= MAX_ANIMATED and item.distance < LOD_DISTANCE
		setEffectsEnabled(entry, full)
		if not full then
			continue
		end
		local t = now + entry.phase
		-- Nefes alma: gövde çok hafif yukarı aşağı
		local breath = CFrame.new(0, math.sin(t * 2.2) * 0.06, 0)
		entry.root.CFrame = entry.baseCFrame * breath
		local rootCFrame = entry.root.CFrame
		-- Kuyruk: kökten uca artan ağırlıkla yavaş sallanma
		local sway = math.sin(t * 1.6) * 0.35 + math.sin(t * 3.1) * 0.08
		for _, item in entry.tail do
			local angle = sway * item.weight
			item.part.CFrame = rootCFrame
				* entry.tailPivot
				* CFrame.Angles(0, angle, angle * 0.3)
				* entry.tailPivot:Inverse()
				* item.offset
		end
		-- Göz kırpma: 3–6 sn'de bir, 0.12 sn
		if now >= entry.nextBlink then
			local closing = now - entry.nextBlink < 0.12
			for _, eye in entry.eyes do
				eye.part.Size = if closing then Vector3.new(eye.size.X, eye.size.Y * 0.12, eye.size.Z) else eye.size
			end
			if not closing then
				entry.nextBlink = now + 3 + math.random() * 3
			end
		end
		for _, part in entry.parts do
			local offset = part:GetAttribute("Ofset") :: CFrame
			local kind = part:GetAttribute("Efekt")
			local speed = (part:GetAttribute("Hiz") :: number?) or 1
			if kind == "spin" then
				local angle = math.rad(t * speed)
				local wave = (part:GetAttribute("Dalga") :: number?) or 0
				local bob = math.sin(t * 2 + ((part:GetAttribute("Faz") :: number?) or 0)) * wave
				if part:GetAttribute("Eksen") == "Z" then
					part.CFrame = rootCFrame * offset * CFrame.Angles(0, 0, angle)
				else
					part.CFrame = rootCFrame * CFrame.Angles(0, angle, 0) * offset * CFrame.new(0, bob, 0)
				end
			elseif kind == "pulse" then
				local base = (part:GetAttribute("Taban") :: number?) or 0.5
				part.Transparency = math.clamp(base + math.sin(t * speed) * 0.2, 0, 1)
				part.CFrame = rootCFrame * CFrame.Angles(0, math.rad(t * 20 * speed), 0) * offset
			elseif kind == "bob" then
				local amplitude = (part:GetAttribute("Genlik") :: number?) or 0.1
				part.CFrame = rootCFrame * offset * CFrame.new(0, math.sin(t * speed) * amplitude, 0)
			elseif kind == "ripple" then
				local progress = (t * 0.5 + ((part:GetAttribute("Faz") :: number?) or 0)) % 1
				local baseSize = (part:GetAttribute("TabanBoyut") :: number?) or 3
				local diameter = baseSize * (1 + progress * 1.2)
				part.Size = Vector3.new(part.Size.X, diameter, diameter)
				part.Transparency = 0.3 + progress * 0.7
				part.CFrame = rootCFrame * offset
			end
		end
	end
end

-- Modeli animasyona al. Model yerleştirildikten (PivotTo) sonra çağrılmalı.
function CatEffects.track(model: Model)
	local root = model.PrimaryPart
	if root == nil then
		return
	end
	local parts: { BasePart } = {}
	local effects: { Instance } = {}
	local eyes = {}
	local tail = {}
	local tailRoot: BasePart? = nil
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and (
				descendant.Name == "Iris"
				or descendant.Name == "Gozbebegi"
				or descendant.Name == "Parilti"
				or descendant.Name == "ParlakNokta"
			)
		then
			table.insert(eyes, { part = descendant, size = descendant.Size })
		end
		if descendant:IsA("BasePart") and descendant:GetAttribute("SallanmaAgirligi") ~= nil then
			-- kuyruk topları kaynaktan çıkarılır, her karede konumlanır
			for _, child in descendant:GetChildren() do
				if child:IsA("WeldConstraint") then
					child:Destroy()
				end
			end
			descendant.Anchored = true
			local weight = descendant:GetAttribute("SallanmaAgirligi") :: number
			table.insert(
				tail,
				{ part = descendant, weight = weight, offset = root.CFrame:ToObjectSpace(descendant.CFrame) }
			)
			if weight == 0 then
				tailRoot = descendant
			end
		end
		if descendant:IsA("BasePart") and descendant:GetAttribute("Efekt") ~= nil then
			table.insert(parts, descendant)
		elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Beam") or descendant:IsA("Highlight") then
			table.insert(effects, descendant)
		end
	end
	tracked[model] = {
		model = model,
		root = root,
		baseCFrame = root.CFrame,
		parts = parts,
		eyes = eyes,
		tail = tail,
		tailPivot = if tailRoot then root.CFrame:ToObjectSpace(tailRoot.CFrame) else CFrame.new(),
		nextBlink = os.clock() + math.random() * 4,
		effects = effects,
		phase = math.random() * 10,
		active = true,
	}
	if connection == nil then
		connection = RunService.RenderStepped:Connect(function()
			step(os.clock())
		end)
	end
end

function CatEffects.untrack(model: Model)
	tracked[model] = nil
end

-- Önizleme/test için: tek bir kareyi belirli bir zamanda uygular.
CatEffects._step = step

return CatEffects
