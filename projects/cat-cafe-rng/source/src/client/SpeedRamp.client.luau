--!strict
-- Rampa hız artışı: HizRampa etiketli rampa parçalarının üstündeyken yürüme hızı 26 → 70'e çıkar,
-- kamera açısı genişler ve pastel bir iz bırakılır. Zıplarken hız kısa bir süre korunur.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local TAG = "HizRampa" -- CatTreeMap.SPEED_TAG
local NORMAL, FAST = 26, 70 -- normal hız 16 → 26 (kullanıcı 2026-09-27)
local FOV_NORMAL, FOV_FAST = 70, 88
local GRACE = 0.4 -- rampadan ayrıldıktan (zıplama) sonra hızın korunduğu süre

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local trail: Trail? = nil
local speed = NORMAL
local lastOnRamp = -math.huge

local function setupTrail(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.9, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1.6, 0)
	a1.Parent = root
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Color = ColorSequence.new(Color3.fromRGB(255, 170, 200), Color3.fromRGB(186, 222, 250))
	t.Transparency = NumberSequence.new(0.25, 1)
	t.Lifetime = 0.45
	t.LightEmission = 0.6
	t.Enabled = false
	t.Parent = root
	trail = t
	speed = NORMAL
end

player.CharacterAdded:Connect(setupTrail)
if player.Character then
	task.spawn(setupTrail, player.Character)
end

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root then
		return
	end
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -6, 0), params)
	if hit and hit.Instance:HasTag(TAG) then
		lastOnRamp = os.clock()
	end
	local fast = os.clock() - lastOnRamp < GRACE
	local target = if fast then FAST else NORMAL
	speed += (target - speed) * math.min(1, dt * (if fast then 3 else 6))
	humanoid.WalkSpeed = speed
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = FOV_NORMAL + (FOV_FAST - FOV_NORMAL) * ((speed - NORMAL) / (FAST - NORMAL))
	end
	if trail then
		trail.Enabled = speed > 30
	end
end)
