--!strict
-- Takip eden pet: oyuncunun "EvcilKedi" özniteliği varsa her istemci o oyuncunun arkasında peti çizer.
-- Starter Paws (Scarf Kitten): kafe kedileriyle aynı iskelet (CatPuppet, 4 vuruşlu yürüyüş), boynunda atkı.
-- S5.4 petleri: yapay zekâ modeli (PetModels, EvcilKit) zıplayarak ya da uçanlar süzülerek izler; model
-- yoksa pet renginde yavru kedi. Yalnızca görsel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Visual = ReplicatedStorage:WaitForChild("Visual")
local CatPoses = require(Visual:WaitForChild("CatPoses"))
local CatPuppet = require(Visual:WaitForChild("CatPuppet"))
local CatRig = require(Visual:WaitForChild("CatRig"))
local PetModels = require(Visual:WaitForChild("PetModels"))
local Aura = require(Visual:WaitForChild("Aura"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pets"))

-- evcil kimliği → görünüm (katalog dışı; CatAppearance'a sahte kedi olarak verilir)
local PETS: { [string]: { breed: string, fur: { number }, accent: { number }, chest: { number }, scarf: Color3 } } = {
	scarf_kitten = {
		breed = "Tabby",
		fur = { 255, 196, 140 },
		accent = { 236, 140, 80 },
		chest = { 255, 244, 228 },
		scarf = Color3.fromHex("E63946"), -- S5.6 Pets.PASS_PETS rengi
	},
}
local SIZE = 0.85
-- uçan ya da süzülen petler (Pets style): yerden yüksekte, yavaş salınarak
local FLOATS: { [string]: boolean } = {
	lucky_cat_spirit = true,
	koi = true,
	owl = true,
	dragon = true,
	whale_star = true,
	phoenix_pawsocks = true,
	bat_pumpkin = true,
}

type Pet = {
	id: string,
	rig: CatRig.Rig?,
	model: Model?,
	float: boolean,
	pos: Vector3,
	yaw: number,
	walkT: number,
	owner: Player,
}
local pets: { [Player]: Pet } = {}
local folder = Instance.new("Folder")
folder.Name = "EvcilKediler"
folder.Parent = Workspace

local function build(player: Player, petId: string): Pet?
	local def = Pets.get(petId)
	if def and not PETS[petId] then
		local model = PetModels.mesh(petId, folder)
		local rig = if model then nil else PetModels.puppet(petId, SIZE, folder)
		if not model and not rig then
			return nil
		end
		-- pet aurası nadirliğine göre (Epic ışıltı … Unique gökkuşağı)
		if model then
			Aura.attachModel(model, def.rarity, PetModels.HEIGHT)
		elseif rig then
			Aura.attach(rig, def.rarity)
		end
		return {
			id = petId,
			rig = rig,
			model = model,
			float = model ~= nil and FLOATS[def.style] == true,
			pos = Vector3.zero,
			yaw = 0,
			walkT = 0,
			owner = player,
		}
	end
	local spec = PETS[petId] or PETS.scarf_kitten
	local fake = {
		id = "pet_" .. petId,
		visual = { breed = spec.breed, fur = spec.fur, accent = spec.accent, chest = spec.chest },
	}
	local rig = CatPuppet.build(fake, SIZE, nil, folder)
	if not rig then
		return nil
	end
	local passPet = Pets.get(petId)
	Aura.attach(rig, if passPet then passPet.rarity else nil)
	-- atkı: boyna halka + sarkan uç
	local neck = CatRig.neck(rig)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.34, 1.32, 1.32) * SIZE
	ring.Color = spec.scarf
	ring.Material = Enum.Material.Fabric
	CatRig.attach(
		rig,
		ring,
		"body",
		CFrame.new(neck + Vector3.new(0, 0.05, 0.12)) * CFrame.Angles(math.rad(-20), math.rad(90), 0)
	)
	local tail = Instance.new("Part")
	tail.Size = Vector3.new(0.34, 0.62, 0.12) * SIZE
	tail.Color = spec.scarf:Lerp(Color3.new(1, 1, 1), 0.15)
	tail.Material = Enum.Material.Fabric
	CatRig.attach(
		rig,
		tail,
		"body",
		CFrame.new(neck + Vector3.new(0.34, -0.38, -0.34)) * CFrame.Angles(math.rad(12), 0, math.rad(-14))
	)
	return { id = petId, rig = rig, model = nil, float = false, pos = Vector3.zero, yaw = 0, walkT = 0, owner = player }
end

local function destroyPet(pet: Pet)
	if pet.rig then
		pet.rig.model:Destroy()
	end
	if pet.model then
		pet.model:Destroy()
	end
end

local function sync(player: Player)
	local petId = player:GetAttribute("EvcilKedi")
	local current = pets[player]
	if type(petId) ~= "string" then
		if current then
			destroyPet(current)
			pets[player] = nil
		end
		return
	end
	if current and current.id ~= petId then
		destroyPet(current)
		pets[player] = nil
		current = nil
	end
	if not current then
		local pet = build(player, petId)
		if pet then
			pets[player] = pet
		end
	end
end

local function watch(player: Player)
	player:GetAttributeChangedSignal("EvcilKedi"):Connect(function()
		sync(player)
	end)
	task.spawn(sync, player)
end

Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(function(player)
	local pet = pets[player]
	if pet then
		destroyPet(pet)
		pets[player] = nil
	end
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for player, pet in pets do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and character then
			-- sahibinin arka yanında, yere basarak
			local target = (root.CFrame * CFrame.new(2.6, 0, 3)).Position
			rayParams.FilterDescendantsInstances = { folder, character }
			local ray = Workspace:Raycast(target + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rayParams)
			local ground = if ray then ray.Position else target - Vector3.new(0, 3, 0)
			if (pet.pos - ground).Magnitude > 60 then
				pet.pos = ground -- ışınlanınca yetişsin
			end
			local delta = ground - pet.pos
			local moving = delta.Magnitude > 0.35
			local before = pet.pos
			pet.pos = pet.pos:Lerp(ground, math.min(1, dt * 6))
			local speed = (pet.pos - before).Magnitude / math.max(dt, 1e-3)
			local look = if moving then Vector3.new(delta.X, 0, delta.Z) else root.CFrame.LookVector
			if look.Magnitude > 1e-3 then
				pet.yaw = math.atan2(look.X, look.Z)
			end
			local dir = Vector3.new(math.sin(pet.yaw), 0, math.cos(pet.yaw))
			local model = pet.model
			if model then
				-- yapay zekâ modeli: yürürken zıplar, uçan petler süzülür; dururken hafif nefes
				local y = 0
				if pet.float then
					y = 1.6 + math.sin(t * 2.2) * 0.35
				elseif moving then
					pet.walkT += dt * math.clamp(speed / 6, 1.2, 3.2)
					y = math.abs(math.sin(pet.walkT * math.pi)) * 0.7
				else
					y = math.abs(math.sin(t * 1.6)) * 0.08
				end
				local p = pet.pos + Vector3.new(0, y, 0)
				local tilt = if pet.float then math.sin(t * 1.3) * 0.12 else 0
				model:PivotTo(CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, tilt))
				continue
			end
			local rig = pet.rig :: CatRig.Rig
			local pose
			if moving then
				-- adım hızı ilerlemeye bağlı (patiler kaymasın)
				pet.walkT += dt * math.clamp(speed / (CatPoses.walkSpeed() * SIZE * 1.6), 0.6, 3)
				pose = CatPoses.gait(pet.walkT)
			else
				pose = CatPuppet.idlePose("sit", t)
			end
			CatRig.pose(rig, CFrame.lookAt(pet.pos, pet.pos + dir), pose :: any)
			if not rig.eyesClosed then
				CatPuppet.blink(rig, t, 0.3)
			end
		end
	end
end)
