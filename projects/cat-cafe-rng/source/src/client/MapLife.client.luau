--!strict
-- Harita canlılığı (yalnız bu istemcide görsel): atlıkarınca döner ("KK_Don", "Don" = derece/sn), sıcak hava
-- balonları süzülür ("KK_Suzul", "Suzul" = genlik, "Faz"). Sunucudaki konum değişmez; model akışla gelip giderse
-- etiket sinyalleri ekler/çıkarır. Telefonda (Graphics.lite) iki karede bir güncellenir.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Graphics = require(ReplicatedStorage:WaitForChild("Visual"):WaitForChild("Graphics"))

type Entry = { model: Model, base: CFrame, speed: number, amp: number, phase: number }
local spinning: { [Model]: Entry } = {}
local floating: { [Model]: Entry } = {}

local function watch(tag: string, list: { [Model]: Entry })
	local function add(inst: Instance)
		if inst:IsA("Model") then
			list[inst] = {
				model = inst,
				base = inst:GetPivot(),
				speed = math.rad(tonumber(inst:GetAttribute("Don")) or 10),
				amp = tonumber(inst:GetAttribute("Suzul")) or 2,
				phase = tonumber(inst:GetAttribute("Faz")) or 0,
			}
		end
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		list[inst :: Model] = nil
	end)
end

watch("KK_Don", spinning)
watch("KK_Suzul", floating)

local frame = 0
RunService.Heartbeat:Connect(function()
	frame += 1
	if Graphics.lite and frame % 2 == 1 then
		return
	end
	local t = os.clock()
	for m, e in spinning do
		if m.Parent then
			m:PivotTo(e.base * CFrame.Angles(0, (t * e.speed) % (math.pi * 2), 0))
		end
	end
	for m, e in floating do
		if m.Parent then
			local y = math.sin(t * 0.45 + e.phase) * e.amp
			local yaw = math.sin(t * 0.12 + e.phase) * 0.25
			m:PivotTo(e.base * CFrame.new(0, y, 0) * CFrame.Angles(0, yaw, 0))
		end
	end
end)
