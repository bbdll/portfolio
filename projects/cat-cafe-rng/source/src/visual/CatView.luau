--!strict
-- Kafe kedisi görünümü (istemci): yapay zekâ ile üretilmiş ırk modeli (ReplicatedStorage.KediKit/<ırk>,
-- müşteriler gibi, kullanıcı 2026-09-27). Tek parça oturan model, pozlar prosedürel: yürürken zıplar ve
-- öne eğilir, otururken hafifçe nefes alır, uyurken yana devrilir ve "z Z z" çıkar, yalanırken başını
-- sallar, gerinirken öne uzanır. Mutasyonlar parıltıyla (altın, gökkuşağı, galaksi).
-- Irkın modeli yoksa nil döner (CatAnimator eski CatRig ile çizer).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CatView = {}

CatView.HEIGHT = 2.6 -- stud: boy 1.0 kedinin oturan yüksekliği (müşteri 4.2, oyuncu ~5)

export type View = {
	model: Model,
	bottom: CFrame, -- pivot → taban ortası
	height: number,
	zzz: BillboardGui?,
	mutation: string,
}

local MUTATION_COLOR: { [string]: Color3 } = {
	golden = Color3.fromRGB(255, 214, 90),
	rainbow = Color3.fromRGB(255, 150, 220),
	galaxy = Color3.fromRGB(150, 120, 255),
}

local function prepare(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = true -- dokunarak sevme için ışın testine açık
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
end

local function sparkle(model: Model, color: Color3)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	p.Color = ColorSequence.new(color)
	p.LightEmission = 0.8
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	p.Lifetime = NumberRange.new(0.8, 1.4)
	p.Rate = 6
	p.Speed = NumberRange.new(0.5, 1.2)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Parent = root
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.FillTransparency = 0.8
	h.OutlineColor = color
	h.OutlineTransparency = 0.4
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
end

-- Irk modeli varsa görünüm kurar (yoksa nil). size: kedinin boy çarpanı (1 ≈ normal).
function CatView.new(breed: string?, size: number, mutation: string?, parent: Instance): View?
	local kit = ReplicatedStorage:FindFirstChild("KediKit")
	local src = kit and breed and kit:FindFirstChild(breed)
	if not src or not src:IsA("Model") then
		return nil
	end
	local model = src:Clone()
	prepare(model)
	local target = CatView.HEIGHT * math.clamp(size, 0.5, 3)
	local _, box = model:GetBoundingBox()
	if box.Y > 0 then
		model:ScaleTo(model:GetScale() * target / box.Y)
	end
	local cf, sz = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local bottomWorld = CFrame.new((cf * CFrame.new(0, -sz.Y / 2, 0)).Position) * pivot.Rotation
	local bottom = pivot:ToObjectSpace(bottomWorld)
	local yaw = src:GetAttribute("YonDuzelt")
	if type(yaw) == "number" then
		bottom = bottom * CFrame.Angles(0, math.rad(-yaw), 0)
	end
	local m = mutation or "none"
	if MUTATION_COLOR[m] then
		sparkle(model, MUTATION_COLOR[m])
	end
	model.Parent = parent
	return { model = model, bottom = bottom, height = target, zzz = nil, mutation = m }
end

local function zzz(view: View, on: boolean)
	if on and not view.zzz then
		local root = view.model.PrimaryPart or view.model:FindFirstChildWhichIsA("BasePart", true)
		if not root then
			return
		end
		local b = Instance.new("BillboardGui")
		b.Name = "Uyku"
		b.Adornee = root
		b.Size = UDim2.fromOffset(60, 40)
		b.StudsOffsetWorldSpace = Vector3.new(0.6, view.height * 0.8, 0)
		b.LightInfluence = 0
		b.MaxDistance = 60
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.FredokaOne
		t.Text = "z Z z"
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 255, 255)
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(150, 110, 200)
		s.Thickness = 2
		s.Parent = t
		t.Parent = b
		b.Parent = view.model
		view.zzz = b
	elseif not on and view.zzz then
		view.zzz:Destroy()
		view.zzz = nil
	end
end

-- ground: tabanın dünya konumu ve bakış yönü (CFrame.lookAt ile; ön −Z). pose: CatScene pozu.
function CatView.update(view: View, ground: CFrame, pose: string, t: number, phase: number)
	local h = view.height
	local offset = CFrame.new()
	local sleeping = false
	if pose == "walk" or pose == "leave" then
		local hop = math.abs(math.sin(t * 9 + phase))
		offset = CFrame.new(0, hop * h * 0.16, 0)
			* CFrame.Angles(math.rad(-6 + hop * 4), 0, math.sin(t * 9 + phase) * math.rad(4))
	elseif pose == "sleep" then
		sleeping = true
		offset = CFrame.new(0, h * 0.14, 0)
			* CFrame.Angles(0, 0, math.rad(78))
			* CFrame.new(0, math.sin(t * 1.4 + phase) * 0.03, 0)
	elseif pose == "loaf" then
		offset = CFrame.new(0, -h * 0.04 + math.sin(t * 1.6 + phase) * h * 0.012, 0)
	elseif pose == "groomFace" or pose == "groomFlank" then
		offset = CFrame.Angles(math.sin(t * 6 + phase) * math.rad(5), math.sin(t * 3 + phase) * math.rad(10), 0)
	elseif pose == "stretch" then
		offset = CFrame.Angles(math.rad(-14 + math.sin(t * 2 + phase) * 4), 0, 0)
	else -- sit, poi, lookUp…
		offset = CFrame.new(0, math.sin(t * 1.8 + phase) * h * 0.015, 0)
		if pose == "lookUp" then
			offset = offset * CFrame.Angles(math.rad(10), 0, 0)
		end
	end
	-- lookAt önü −Z, model önü +Z: yarım tur
	local base = ground * CFrame.Angles(0, math.pi, 0) * offset
	view.model:PivotTo(base * view.bottom:Inverse())
	zzz(view, sleeping)
end

function CatView.destroy(view: View)
	view.model:Destroy()
end

-- Önizleme (panel/açılış ekranı): ViewportFrame'e oturan model, kamerayı ayarlar.
function CatView.preview(
	breed: string?,
	size: number,
	mutation: string?,
	viewport: ViewportFrame,
	camera: Camera
): Model?
	local v = CatView.new(breed, size, mutation, viewport)
	if not v then
		return nil
	end
	v.model:PivotTo(CFrame.Angles(0, math.pi, 0) * v.bottom:Inverse())
	local cf, sz = v.model:GetBoundingBox()
	local radius = sz.Magnitude / 2
	local dist = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.0
	camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, radius * 0.2, -dist), cf.Position)
	return v.model
end

-- Sevme efekti: kedinin üstünden kalpler fışkırır (yerel, kısa).
function CatView.hearts(model: Model)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return
	end
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxassetid://136076701521312" -- kalp ikonu (UiIcons.heart)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.9) })
	p.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	p.Lifetime = NumberRange.new(0.9, 1.3)
	p.Speed = NumberRange.new(3, 5)
	p.SpreadAngle = Vector2.new(35, 35)
	p.EmissionDirection = Enum.NormalId.Top
	p.Acceleration = Vector3.new(0, -2, 0)
	p.Rate = 0
	p.Parent = root
	p:Emit(7)
	task.delay(2, function()
		p:Destroy()
	end)
end

return CatView
