--!strict
-- Kafe müşterileri (istemci görünümü): Blender chibi hayvanı (CustomerRig pozları) ve baloncuklar.
-- Model: ReplicatedStorage.MusteriKit/<tür> (tools/blender/customers.py, sunucu HaritaKit'ten kopyalar).
-- Baloncuklar: sipariş ("Serve") ve bahşiş (coin).
-- Kural ve zaman CatScene/CafeCustomers'ta; burası yalnızca çizer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CustomerRig = require(script.Parent:WaitForChild("CustomerRig"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local CustomerView = {}

CustomerView.HEIGHT = 4.2 -- stud: oturan müşterinin boyu (oyuncu ~5)

export type View = {
	model: Model,
	root: BasePart,
	bottom: CFrame, -- pivot → taban ortası
	bubble: BillboardGui,
	order: Frame,
	orderText: TextLabel,
	serve: TextButton,
	tip: TextButton,
	seatId: string,
	rig: CustomerRig.Rig?, -- Blender iskeletli model (ayakta durur, zıplar, oturur)
}

export type Pose = CustomerRig.Pose

local function prepare(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

local function bubbleGui(
	guiParent: Instance,
	adornee: BasePart,
	onServe: () -> (),
	onTip: () -> ()
): (BillboardGui, Frame, TextLabel, TextButton, TextButton)
	local C = UiKit.C
	local b = Instance.new("BillboardGui")
	b.Name = "MusteriBalonu"
	b.Adornee = adornee
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.MaxDistance = 90
	b.Size = UDim2.fromOffset(170, 96)
	b.StudsOffsetWorldSpace = Vector3.new(0, CustomerView.HEIGHT * 0.95, 0)
	b.ResetOnSpawn = false
	b.Active = true
	b.Parent = guiParent
	-- sipariş
	local order = Instance.new("Frame")
	order.Name = "Siparis"
	order.BackgroundColor3 = C.cream
	order.AnchorPoint = Vector2.new(0.5, 1)
	order.Position = UDim2.new(0.5, 0, 1, -8)
	order.Size = UDim2.fromOffset(150, 70)
	order.Rotation = -2
	order.Visible = false
	UiKit.corner(order, 22)
	UiKit.stroke(order, 3)
	order.Parent = b
	local tail = Instance.new("Frame")
	tail.BackgroundColor3 = C.cream
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, 0)
	tail.Size = UDim2.fromOffset(16, 16)
	tail.Rotation = 45
	tail.ZIndex = 0
	UiKit.stroke(tail, 3)
	tail.Parent = order
	local cup = UiKit.icon(order, "drink_latte", 50)
	cup.Name = "Fincan"
	cup.AnchorPoint = Vector2.new(0.5, 0.5)
	cup.Position = UDim2.new(0, 12, 0, 8)
	cup.Rotation = -10
	cup.ZIndex = 3
	local text = UiKit.text(order, "", 17)
	text.Size = UDim2.new(1, -40, 0, 26)
	text.Position = UDim2.fromOffset(34, 3)
	local serve, holder = UiKit.button(order, "Serve", C.mint, UDim2.new(1, -24, 0, 34), 18)
	holder.Position = UDim2.fromOffset(12, 30)
	serve.Activated:Connect(onServe)
	-- bahşiş
	local tip = Instance.new("TextButton")
	tip.Name = "Bahsis"
	tip.AutoButtonColor = false
	tip.Text = ""
	tip.BackgroundColor3 = C.butter
	tip.AnchorPoint = Vector2.new(0.5, 1)
	tip.Position = UDim2.new(0.5, 0, 1, -8)
	tip.Size = UDim2.fromOffset(96, 52)
	tip.Rotation = 4
	tip.Visible = false
	UiKit.corner(tip, 26)
	UiKit.stroke(tip, 3)
	tip.Parent = b
	local coin = UiKit.icon(tip, "coin", 50)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Position = UDim2.new(0, 20, 0.5, 0)
	local tipText = UiKit.text(tip, "Tip!", 18)
	tipText.Size = UDim2.new(1, -40, 1, 0)
	tipText.Position = UDim2.fromOffset(40, 0)
	tip.Activated:Connect(onTip)
	return b, order, text, serve, tip
end

function CustomerView.new(
	species: string,
	parent: Instance,
	guiParent: Instance,
	seatId: string,
	onServe: () -> (),
	onTip: () -> ()
): View
	-- Blender müşterisi (MusteriKit/<tür>, iskeletli); tür yoksa tavşan, o da yoksa boş model
	local kit = ReplicatedStorage:FindFirstChild("MusteriKit")
	local src = kit and (kit:FindFirstChild(species) or kit:FindFirstChild("bunny"))
	local model: Model
	if src and src:IsA("Model") then
		model = src:Clone()
	else
		model = Instance.new("Model")
		model.Name = species
		local anchor = Instance.new("Part")
		anchor.Transparency = 1
		anchor.Size = Vector3.one
		anchor.Parent = model
	end
	prepare(model)
	local rig: CustomerRig.Rig? = nil
	local bottom = CFrame.identity
	local root: BasePart?
	if CustomerRig.is(model) then
		-- gerçek ölçüde (ayakta ~4.6 stud), taban ortası pivotta
		model:PivotTo(CFrame.identity)
		rig = CustomerRig.new(model)
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Kemik") == "body" then
				root = p
				break
			end
		end
		local cupSrc = kit and kit:FindFirstChild("Fincan")
		if rig and cupSrc and cupSrc:IsA("Model") then
			CustomerRig.setCup(rig, cupSrc:Clone())
		end
	end
	root = root or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	-- anime dış çizgi (kediler gibi mürdüm): Highlight yalnız kontur, önündekiler örter (istemcide en çok 31)
	local outline = Instance.new("Highlight")
	outline.Name = "DisCizgi"
	outline.FillTransparency = 1
	outline.OutlineColor = Color3.fromRGB(92, 58, 82)
	outline.OutlineTransparency = 0
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Adornee = model
	outline.Parent = model
	model.Parent = parent
	local bubble, order, text, serve, tip = bubbleGui(guiParent, root :: BasePart, onServe, onTip)
	return {
		model = model,
		root = root :: BasePart,
		bottom = bottom,
		bubble = bubble,
		order = order,
		orderText = text,
		serve = serve,
		tip = tip,
		seatId = seatId,
		rig = rig,
	}
end

local Icons = require(script.Parent:WaitForChild("UiIcons"))

-- where: tabanın dünya konumu ve yönü (ön +Z bakış yönü). phase: CafeCustomers fazı. pose: iskeletli modelin
-- duruşu (oturma, zıplama, içme, el sallama); iskeletsiz modelde yok sayılır.
function CustomerView.update(
	view: View,
	where: CFrame,
	phase: string,
	drinkId: string?,
	drink: string?,
	tipReady: boolean,
	own: boolean,
	pose: Pose?
)
	local rig = view.rig
	if rig and pose then
		CustomerRig.pose(rig, where, pose)
	else
		view.model:PivotTo(where * view.bottom:Inverse())
	end
	local waiting = phase == "waiting"
	view.order.Visible = waiting
	if waiting then
		if view.orderText.Text ~= (drink or "Tea") then
			view.orderText.Text = drink or "Tea"
			local cup = view.order:FindFirstChild("Fincan") :: ImageLabel?
			if cup then
				cup.Image = Icons["drink_" .. tostring(drinkId)] or Icons.drink_latte
			end
		end
	end
	(view.serve.Parent :: Frame).Visible = own -- ziyaretçi sipariş görür ama servis edemez
	view.tip.Visible = tipReady and own
end

function CustomerView.destroy(view: View)
	view.model:Destroy()
	view.bubble:Destroy()
end

return CustomerView
