--!strict
-- Kafe kedileri ve müşterileri (istemci): oyuncu hangi kafenin iç mekânındaysa o kafenin kedilerini ve
-- müşterilerini kurar, CatScene (Selam, saf) ile her karede canlandırır. Kediler yürür, oturur, yalanır,
-- uyur, ilgi noktalarını kullanır; müşteriler kapıdan zıplayarak girer, oturur, sipariş verir, yer,
-- bahşiş bırakır ve çıkar. Diğer kafeler çizilmez (performans). Veri sunucudan: CafeCats (kediler, düzen),
-- GameService ("Musteri" çizelgesi, "Servis" durumu).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visual = ReplicatedStorage:WaitForChild("Visual")
local CatScene = require(Shared:WaitForChild("CatScene"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Decor = require(Shared:WaitForChild("Decor"))
local CatRig = require(Visual:WaitForChild("CatRig"))
local CatPoses = require(Visual:WaitForChild("CatPoses"))
local CustomerView = require(Visual:WaitForChild("CustomerView"))
local CatView = require(Visual:WaitForChild("CatView"))
local CatPuppet = require(Visual:WaitForChild("CatPuppet"))
local UiKit = require(Visual:WaitForChild("UiKit"))
local DecorModels = require(Visual:WaitForChild("DecorModels"))
local AccessoryModels = require(Visual:WaitForChild("AccessoryModels"))
local UiIcons = require(Visual:WaitForChild("UiIcons"))
local Aura = require(Visual:WaitForChild("Aura"))
local Graphics = require(Visual:WaitForChild("Graphics"))
local CafeCustomers = require(Shared:WaitForChild("CafeCustomers"))
local Strings = require(Shared:WaitForChild("Strings"))

local actionRemote = ReplicatedStorage:WaitForChild("Uzak"):WaitForChild("Eylem") :: RemoteEvent
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local INTERIOR_W, INTERIOR_D = Decor.BOUNDS.maxX, Decor.BOUNDS.maxZ -- CafeShell.W / D
local DISPLAY_SCALE = 1.2 -- birim kedi → kafe ölçüsü (küçük oda; müşteri 4.2, oyuncu ~5 stud)

-- İlgi noktası türü → poz (CatBehavior "poi" durumunda)
local POI_POSE: { [string]: string } = {
	cushion = "loaf",
	bowl = "sit",
	box = "loaf",
	yarn = "groomFace",
	scratcher = "stretch",
	tree = "sit",
	window = "lookUp",
	heater = "sleep",
	lap = "loaf",
}

type CatState = { key: string, from: { [string]: any }?, rendered: { [string]: any }? }
type Active = {
	cafe: Model,
	frame: CFrame,
	scene: any,
	rigs: { [string]: any },
	state: { [string]: CatState },
	folder: Folder,
	catsFolder: Instance,
	conns: { RBXScriptConnection },
	customers: { [string]: CustomerView.View },
	seats: { [string]: { x: number, z: number, catX: number?, catZ: number? } },
	visits: { [string]: any },
	visitsAt: number,
	tipped: { [string]: boolean },
	own: boolean,
	gui: Folder,
	places: { [string]: { pos: Vector3, look: Vector3 } },
	layout: { any }, -- "Duzen" (dekor yerleşimi)
}

local SIT_Y = 1.9 -- sandalyenin oturma yüksekliği (stud)
local SIT_BACK = 1.6 -- dekor modeli bulunamazsa: koltuktan masanın dışına uzaklık
local CHAIR_IN = 1.1 -- masa modelinin sınır kutusu ucundan sandalye ortasına
local ENTRANCE = Vector3.new(Decor.ENTRANCE.x, 0, 3)

local function decodeJson(raw: any): any
	if type(raw) ~= "string" then
		return nil
	end
	local ok, value = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok then value else nil
end

-- "Servis" özniteliği → (servis zamanları, bahşişi alınanlar)
local function readService(cafe: Model): ({ [string]: number }, { [string]: boolean })
	local raw = decodeJson(cafe:GetAttribute("Servis"))
	local served: { [string]: number } = {}
	local tipped: { [string]: boolean } = {}
	if type(raw) == "table" then
		if type(raw.served) == "table" then
			for id, t in raw.served do
				if type(id) == "string" and type(t) == "number" then
					served[id] = t
				end
			end
		end
		if type(raw.tipped) == "table" then
			for _, id in raw.tipped do
				if type(id) == "string" then
					tipped[id] = true
				end
			end
		end
	end
	return served, tipped
end

local current: Active? = nil
local dirty = false
local updateCustomers: (Active, any, number) -> ()

local function cafeAt(pos: Vector3): (Model?, CFrame?)
	local root = Workspace:FindFirstChild("KediAgaci")
	local cafes = root and root:FindFirstChild("Kafeler")
	if not cafes then
		return nil, nil
	end
	for _, cafe in cafes:GetChildren() do
		local frame = cafe:GetAttribute("InteriorFrame")
		if cafe:IsA("Model") and typeof(frame) == "CFrame" then
			local p = frame:PointToObjectSpace(pos)
			if p.X > -6 and p.X < INTERIOR_W + 6 and p.Z > -6 and p.Z < INTERIOR_D + 6 and p.Y > -10 and p.Y < 60 then
				return cafe, frame
			end
		end
	end
	return nil, nil
end

local SIT_VARIANTS = { "sit", "sit", "tilt", "sit", "blep", "lookUp", "sit", "wave", "tilt" }

local function poseFor(state: string, poiKind: string?, t: number, seed: number): { [string]: any }
	if state == "walk" or state == "leave" then
		local g = CatPoses.gait(t)
		g.walking = true
		return g
	end
	-- idle pozlar canlı: kuyruk sallanır, yalanırken pati iner kalkar, uyurken nefes alır (CatPuppet)
	local kind = if state == "poi" then (POI_POSE[poiKind or ""] or "sit") else state
	if kind == "sit" then
		-- oturan kedi arada bir sevimli/salak bir şey yapar: baş eğme, dil çıkarma, el sallama, etrafa bakma.
		-- 9 sn'lik pencereler, kediye göre kaydırılmış; geçiş 0.7 sn yumuşak.
		local window = 9
		local slot = math.floor((t + seed * 3.1) / window)
		local u = (t + seed * 3.1) % window
		local function variant(k: number): string
			local h = (k * 7 + math.floor(seed * 13)) % #SIT_VARIANTS + 1
			return SIT_VARIANTS[h]
		end
		local now, before = variant(slot), variant(slot - 1)
		local P = CatPuppet.idlePose(now, t)
		if u < 0.7 and before ~= now then
			return CatPoses.blend(CatPuppet.idlePose(before, t), P, u / 0.7)
		end
		return P
	end
	return CatPuppet.idlePose(kind, t)
end

local function destroy()
	local a = current
	if not a then
		return
	end
	for _, c in a.conns do
		c:Disconnect()
	end
	for _, view in a.customers do
		CustomerView.destroy(view)
	end
	a.folder:Destroy()
	a.gui:Destroy()
	current = nil
end

local function build(cafe: Model, frame: CFrame)
	local catsFolder = cafe:FindFirstChild("Kediler")
	if not catsFolder then
		return
	end
	local layout = Decor.DEFAULT_LAYOUT
	local raw = cafe:GetAttribute("Duzen")
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			layout = decoded
		end
	end
	local out = Decor.toCafe(layout, 0)
	local uids = {}
	for _, c in catsFolder:GetChildren() do
		table.insert(uids, c.Name)
	end
	table.sort(uids)
	local seed = cafe:GetAttribute("Tohum")
	local catCafe = {
		seed = if type(seed) == "number" then seed else 1,
		catIds = uids,
		pois = out.pois,
		obstacles = out.obstacles,
		bounds = out.bounds,
		entrance = out.entrance,
	}
	-- müşteri çizelgesi (sunucu yayınlar); yoksa yalnızca kediler
	local plan = decodeJson(cafe:GetAttribute("Musteri"))
	local customers = nil
	local seats = {}
	if type(plan) == "table" and type(plan.seats) == "table" and type(plan.history) == "table" then
		customers = plan
		for _, seat in plan.seats do
			seats[seat.id] = seat
		end
	end
	local served, tipped = readService(cafe)
	local scene = CatScene.new(catCafe, customers, served)
	local folder = Instance.new("Folder")
	folder.Name = "KafeKedileri"
	local rigs = {}
	local watch: { RBXScriptConnection } = {}
	for _, uid in uids do
		local cfg = catsFolder:FindFirstChild(uid)
		local cat = cfg and CatCatalog.get(cfg:GetAttribute("catId"))
		if cat and cfg then
			local size = cfg:GetAttribute("size")
			local s = if type(size) == "number" then size else 1
			local mutation = cfg:GetAttribute("mutation")
			-- Blender parçalı eski iskelet (kullanıcı 2026-09-27: yapay zekâ modelleri fazla gerçekçi)
			local rig =
				CatPuppet.build(cat, s * DISPLAY_SCALE, if type(mutation) == "string" then mutation else nil, folder)
			if rig then
				AccessoryModels.attachList(rig, cfg:GetAttribute("acc")) -- S5.3 aksesuarlar
				Aura.attach(rig, cat.tier) -- nadirlik aurası (Sol's RNG tarzı)
				-- uyurken başın üstünden yükselen "z" harfleri (yalnız uyku pozunda görünür)
				if rig.eyes[1] then
					local zz = Instance.new("BillboardGui")
					zz.Name = "Uyku"
					zz.Size = UDim2.fromScale(2.4 * s, 2.4 * s)
					zz.StudsOffsetWorldSpace = Vector3.new(0.5 * s, 1.2 * s, 0)
					zz.LightInfluence = 0
					zz.MaxDistance = 60
					zz.Enabled = false
					zz.Adornee = rig.eyes[1].part
					for k = 1, 3 do
						local z = Instance.new("TextLabel")
						z.Name = "z" .. k
						z.BackgroundTransparency = 1
						z.Text = "z"
						z.Font = UiKit.FONT
						z.TextScaled = true
						z.TextColor3 = Color3.fromRGB(190, 180, 255)
						z.Size = UDim2.fromScale(0.3, 0.3)
						z.AnchorPoint = Vector2.new(0.5, 0.5)
						local stroke = Instance.new("UIStroke")
						stroke.Color = Color3.fromRGB(92, 58, 82)
						stroke.Thickness = 1.5
						stroke.Parent = z
						z.Parent = zz
					end
					zz.Parent = rig.model
				end
				if cfg:GetAttribute("vitrin") == true and rig.eyes[1] then
					-- S5.5 vitrin: başın üstünde dönen yıldız (ziyaretçiye öne çıkan kedi)
					local bb = Instance.new("BillboardGui")
					bb.Name = "Vitrin"
					bb.Size = UDim2.fromScale(1.4 * s, 1.4 * s)
					bb.StudsOffsetWorldSpace = Vector3.new(0, 1.5 * s, 0)
					bb.LightInfluence = 0
					bb.MaxDistance = 70
					bb.Adornee = rig.eyes[1].part
					local star = Instance.new("ImageLabel")
					star.BackgroundTransparency = 1
					star.Size = UDim2.fromScale(1, 1)
					star.Image = UiIcons.star or ""
					star.Parent = bb
					bb.Parent = rig.model
				end
				table.insert(
					watch,
					cfg:GetAttributeChangedSignal("vitrin"):Connect(function()
						dirty = true
					end)
				)
				rig.model:SetAttribute("Uid", uid)
				for _, d in rig.model:GetDescendants() do
					if d:IsA("BasePart") then
						d.CanQuery = true
					end
				end
				rigs[uid] = rig
			end
		end
	end
	folder.Parent = Workspace
	local conns = {
		catsFolder.ChildAdded:Connect(function()
			dirty = true
		end),
		catsFolder.ChildRemoved:Connect(function()
			dirty = true
		end),
		cafe:GetAttributeChangedSignal("Duzen"):Connect(function()
			dirty = true
		end),
		cafe:GetAttributeChangedSignal("Musteri"):Connect(function()
			dirty = true
		end),
		cafe:GetAttributeChangedSignal("Servis"):Connect(function()
			local a = current
			if a and a.cafe == cafe then
				local s2, t2 = readService(cafe)
				a.scene.served = s2
				a.tipped = t2
			end
		end),
	}
	for _, c in watch do
		table.insert(conns, c)
	end
	local gui = Instance.new("Folder")
	gui.Name = "MusteriBalonlari"
	gui.Parent = player:WaitForChild("PlayerGui")
	current = {
		cafe = cafe,
		frame = frame,
		scene = scene,
		rigs = rigs,
		state = {},
		folder = folder,
		catsFolder = catsFolder,
		conns = conns,
		customers = {},
		seats = seats,
		visits = {},
		visitsAt = -math.huge,
		tipped = tipped,
		own = cafe:GetAttribute("OwnerUserId") == player.UserId,
		gui = gui,
		places = {},
		layout = layout,
	}
end

-- Müşteriler -------------------------------------------------------------------------------------------

-- Oturma yeri: masa modelinin (Ic/Dekor, DecorIndex) sınır kutusundan sandalyenin ortası; masaya bakar.
-- 2 kişilik masa: uzun eksenin iki ucu; 4 kişilik: dört yan. Model yoksa Decor koltuğundan tahmin.
local function seatPlace(a: Active, seatId: string, sx: number, sz: number): { pos: Vector3, look: Vector3 }
	local cached = a.places[seatId]
	if cached then
		return cached
	end
	local index, _, k = string.match(seatId, "^(%d+):([%w_]+):(%d+)$")
	-- masa sandalyeleri bilinen noktalarda (DecorModels.SEATS): müşteri sandalyeye tam oturur
	local entry = index and a.layout[tonumber(index) :: number]
	if entry and DecorModels.SEATS[entry.item] then
		local pos, look = DecorModels.seat(entry.item, tonumber(k) or 1, entry.x, entry.z, entry.rot or 0)
		if pos and look then
			local placed = { pos = pos, look = look }
			a.places[seatId] = placed
			return placed
		end
	end
	local interior = a.cafe:FindFirstChild("Ic")
	local dekor = interior and interior:FindFirstChild("Dekor")
	local model: Model? = nil
	if dekor and index then
		for _, m in dekor:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("DecorIndex") == tonumber(index) then
				model = m
				break
			end
		end
	end
	local result
	if model then
		local cf, size = model:GetBoundingBox()
		local localCf = a.frame:ToObjectSpace(cf)
		local center = Vector3.new(localCf.Position.X, 0, localCf.Position.Z)
		local ax = localCf.RightVector
		local az = localCf.LookVector
		local n = 0
		for _, seat in a.seats do
			if string.match(seat.id, "^(%d+):") == index then
				n += 1
			end
		end
		local dirs
		if n >= 4 then
			dirs = {
				ax * (size.X / 2 - CHAIR_IN),
				-ax * (size.X / 2 - CHAIR_IN),
				az * (size.Z / 2 - CHAIR_IN),
				-az * (size.Z / 2 - CHAIR_IN),
			}
		elseif size.X >= size.Z then
			dirs = { -ax * (size.X / 2 - CHAIR_IN), ax * (size.X / 2 - CHAIR_IN) }
		else
			dirs = { -az * (size.Z / 2 - CHAIR_IN), az * (size.Z / 2 - CHAIR_IN) }
		end
		local off = dirs[((tonumber(k) or 1) - 1) % #dirs + 1]
		local flat = Vector3.new(off.X, 0, off.Z)
		local pos = center + flat
		result = {
			pos = Vector3.new(pos.X, SIT_Y, pos.Z),
			look = if flat.Magnitude > 1e-3 then -flat.Unit else Vector3.new(0, 0, 1),
		}
		a.places[seatId] = result
	else
		-- yedek: Decor koltuğu masanın ön kenarında; masanın dışına çekilir, masaya bakar
		local seat = a.seats[seatId]
		local dx, dz = 0, 1
		if seat and seat.catX and seat.catZ then
			local vx, vz = sx - seat.catX, sz - seat.catZ
			local len = math.sqrt(vx * vx + vz * vz)
			if len > 1e-3 then
				dx, dz = vx / len, vz / len
			end
		end
		result = { pos = Vector3.new(sx - dx * SIT_BACK, SIT_Y, sz - dz * SIT_BACK), look = Vector3.new(dx, 0, dz) }
	end
	return result
end

local function drinkName(visit: any): string?
	if visit and type(visit.drink) == "string" and Strings.TEXT["drink_" .. visit.drink] then
		return Strings.get("drink_" .. visit.drink)
	end
	return nil
end

updateCustomers = function(a: Active, f: any, t: number)
	-- ziyaret tablosu (giriş/çıkış zamanları, içecek) saniyede bir tazelenir
	if t - a.visitsAt > 1 then
		a.visitsAt = t
		table.clear(a.visits)
		for _, v in a.scene.visits do
			a.visits[v.id] = v
		end
	end
	local seen: { [string]: boolean } = {}
	for i = 1, f.customerCount do
		local c = f.customers[i]
		seen[c.id] = true
		local view = a.customers[c.id]
		if not view then
			local seatId = c.seatId
			view = CustomerView.new(c.species, a.folder, a.gui, seatId, function()
				actionRemote:FireServer({ kind = "serveCustomer", seatId = seatId })
			end, function()
				actionRemote:FireServer({ kind = "claimTip", seatId = seatId })
			end)
			a.customers[c.id] = view
		end
		local visit = a.visits[c.id]
		local place = seatPlace(a, c.seatId, c.x, c.z)
		local sit = place.pos
		local pos, look = sit, place.look
		local tilt = 0
		local sitK, hop, walking = 1, 0, false
		if visit and (c.phase == "enter" or c.phase == "exit") then
			-- ayakta, kesik kesik tavşan zıplamalarıyla yürür (her zıplamada öne eğilir); girişte sona doğru
			-- sandalyeye büyük bir zıplayış ve konunca küçük sekme, çıkışta önce sandalyeden aşağı zıplar
			local entering = c.phase == "enter"
			local dur = if entering then CafeCustomers.ENTER else CafeCustomers.EXIT
			local t0v = if entering then visit.arrive else visit.leaveAt
			local elapsed = math.clamp(t - t0v, 0, dur)
			local chair = math.min(0.9, dur * 0.18) -- sandalyeye çıkış/iniş süresi
			local walkT = dur - chair
			local ground = Vector3.new(sit.X, 0, sit.Z)
			local from = if entering then ENTRANCE else ground
			local to = if entering then ground else ENTRANCE
			local HOP = 0.42
			local function hopAt(e: number): (Vector3, number, number)
				local steps = math.max(1, math.floor(walkT / HOP))
				local k = math.clamp(e / walkT, 0, 1) * steps
				local n = math.floor(k)
				local u = k - n
				local q = (n + u * u * (3 - 2 * u)) / steps -- ilerleme havadayken olur
				local air = math.sin(math.min(u, 1) * math.pi)
				return from:Lerp(to, math.clamp(q, 0, 1)), air * 0.85, air
			end
			local flat, y, air
			local seatY = sit.Y
			if entering then
				if elapsed < walkT then
					flat, y, air = hopAt(elapsed)
					walking = true
				else
					local e = (elapsed - walkT) / chair
					flat, air = ground, 0
					sitK = math.min(1, e * 1.4)
					y = seatY * sitK + math.sin(sitK * math.pi) * 1.3
						- (if e > 0.72 then math.sin((e - 0.72) / 0.28 * math.pi) * 0.12 else 0)
					air = math.sin(sitK * math.pi) * 0.6
				end
			else
				if elapsed < chair then
					local e = elapsed / chair
					flat, air = ground, 0
					sitK = 1 - e
					y = seatY * (1 - e) + math.sin(e * math.pi) * 1.1
					air = math.sin(e * math.pi) * 0.6
				else
					flat, y, air = hopAt(elapsed - chair)
					walking = true
				end
			end
			pos = Vector3.new(flat.X, y, flat.Z)
			hop = air
			tilt = if view.rig then 0 else air * 0.18
			local move = to - from
			if move.Magnitude > 1e-3 then
				look = move.Unit
			end
		else
			-- oturuyor: hafif sallanma (yerken daha canlı); iskeletli model kendi nefesini alır
			local bob = if c.phase == "eating" then math.sin(t * 5 + i) * 0.08 else math.sin(t * 1.6 + i) * 0.04
			pos = sit + Vector3.new(0, if view.rig then 0 else bob, 0)
		end
		local where = a.frame * CFrame.lookAt(pos, pos + look)
		-- CFrame.lookAt ön yüzü −Z yapar; model önü +Z: Y ekseninde yarım tur
		where = where * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(tilt, 0, 0)
		local tipReady = visit ~= nil
			and t >= visit.payAt
			and not a.tipped[c.id]
			and (c.phase == "pay" or c.phase == "exit")
		-- iskeletli müşteri: yerken fincandan yudumlar, bahşiş hazırken el sallar
		local sip = if c.phase == "eating" then math.clamp(math.sin(t * 1.1 + i * 1.7) * 1.6 - 0.2, 0, 1) else 0
		local pose = {
			sit = sitK,
			air = hop,
			walking = walking,
			drink = sip,
			wave = if tipReady and c.phase == "pay" then 1 else 0,
			t = t,
		}
		CustomerView.update(view, where, c.phase, visit and visit.drink, drinkName(visit), tipReady, a.own, pose)
	end
	for id, view in a.customers do
		if not seen[id] then
			CustomerView.destroy(view)
			a.customers[id] = nil
		end
	end
end

-- Dokunarak sevme: ekrandaki kediye dokununca/tıklayınca (yalnızca kendi kafende) sunucuya petCat,
-- yerelde kalp efekti. Arayüz üstündeki dokunuşlar (processed) sayılmaz.
local lastPet: { [string]: number } = {}
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local a = current
	if not a or not a.own or UiKit.isBuilding() then
		return -- yerleştirme modunda dokunuş eşya seçer, kedi sevmez
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y) -- girdi konumu GuiInset hariç
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { a.folder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	if not hit then
		return
	end
	local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
	while model and model.Parent ~= a.folder do
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	local uid = model and model:GetAttribute("Uid")
	if type(uid) ~= "string" then
		return
	end
	local now = os.clock()
	if lastPet[uid] and now - lastPet[uid] < 1 then
		return
	end
	lastPet[uid] = now
	CatView.hearts(model :: Model)
	actionRemote:FireServer({ kind = "petCat", uid = uid })
end)

local lastStep = 0
RunService.Heartbeat:Connect(function()
	if Graphics.lite then -- telefon profili: kafe kedileri ve müşteriler 30 Hz
		local clock = os.clock()
		if clock - lastStep < 1 / Graphics.ANIM_HZ then
			return
		end
		lastStep = clock
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local cafe, frame = cafeAt(root.Position)
	local a = current
	if a and (a.cafe ~= cafe or dirty or a.catsFolder.Parent == nil) then
		destroy()
		dirty = false
	end
	if cafe and frame and not current then
		build(cafe, frame)
	end
	a = current
	if not a then
		return
	end
	local t = Workspace:GetServerTimeNow()
	local f = CatScene.frame(a.scene, t)
	for i = 1, f.catCount do
		local c = f.cats[i]
		local rig = a.rigs[c.uid]
		if rig then
			local target = poseFor(c.pose, c.poiKind, t + i * 0.37, i)
			local key = c.pose .. (c.poiKind or "")
			local st = a.state[c.uid]
			if not st then
				st = { key = key, from = nil, rendered = nil }
				a.state[c.uid] = st
			end
			if st.key ~= key then
				st.from = st.rendered
				st.key = key
			end
			local P = if c.blend < 1 and st.from then CatPoses.blend(st.from, target, c.blend) else target
			st.rendered = P
			local lp = Vector3.new(c.x, c.y, c.z)
			local dir = Vector3.new(math.sin(c.yaw), 0, math.cos(c.yaw))
			local s = rig.look.size
			local walking = c.pose == "walk" or c.pose == "leave"
			local sleeping = c.pose == "sleep" or P.eyesClosed == true
			-- canlılık katmanı (yalnız görsel): yürürken ara sıra neşeli zıplama, kulak seğirmesi, oyuncuya bakma
			local extra: { [string]: any }? = nil
			local function mod(): { [string]: any }
				if not extra then
					extra = table.clone(P)
				end
				return extra :: { [string]: any }
			end
			local hop = 0
			if walking then
				local w = (t + i * 5.3) / 11
				local window = math.floor(w)
				if (window * 13 + i * 7) % 5 == 0 then
					local u = (w - window) * 11
					if u < 1.2 then
						hop = math.abs(math.sin(u / 0.6 * math.pi)) * 0.42 * s
						mod().bodyPitch = -8 * math.sin(u / 0.6 * math.pi * 2)
					end
				end
			end
			local ph = (t * 0.37 + i * 1.7) % 7
			if ph < 0.2 and not sleeping then
				mod().earsBack = (P.earsBack or 0) + math.sin(ph / 0.2 * math.pi) * 26
			end
			-- oyuncu yakındaysa (16 stud) başını çevirip bakar; yumuşak ağırlık, en çok 50°
			local look = st.look or 0
			local want = 0
			local catCF = a.frame * CFrame.lookAt(lp, lp + dir)
			if root and not walking and not sleeping then
				local rel = catCF:PointToObjectSpace(root.Position + Vector3.new(0, 1.5, 0))
				if rel.Magnitude < 16 and rel.Z < 4 then
					want = 1
					st.lookYaw = math.clamp(math.deg(math.atan2(-rel.X, -rel.Z)), -50, 50)
					st.lookPitch = math.clamp(math.deg(math.atan2(rel.Y - 1.3 * s, math.sqrt(rel.X * rel.X + rel.Z * rel.Z))), -20, 35)
				end
			end
			look += (want - look) * math.min(1, 1 / 60 * 5)
			st.look = look
			if look > 0.01 then
				local m = mod()
				m.headYaw = (P.headYaw or 0) * (1 - look) + (st.lookYaw or 0) * look
				m.headPitch = (P.headPitch or 0) * (1 - look) + (st.lookPitch or 0) * look
			end
			CatRig.pose(rig, a.frame * CFrame.lookAt(lp + Vector3.new(0, hop, 0), lp + Vector3.new(0, hop, 0) + dir), (extra or P) :: any)
			-- Zzz
			local zz = rig.model:FindFirstChild("Uyku") :: BillboardGui?
			if zz then
				local on = c.pose == "sleep"
				zz.Enabled = on
				if on then
					for k = 1, 3 do
						local z = zz:FindFirstChild("z" .. k) :: TextLabel?
						if z then
							local u = ((t + k * 0.8 + i) % 2.4) / 2.4
							z.Position = UDim2.fromScale(0.3 + u * 0.4 + math.sin(u * 6) * 0.05, 0.9 - u * 0.8)
							z.Size = UDim2.fromScale(0.18 + u * 0.22, 0.18 + u * 0.22)
							z.TextTransparency = if u < 0.15 then 1 - u / 0.15 elseif u > 0.7 then (u - 0.7) / 0.3 else 0
							z.Rotation = -10 + u * 20
						end
					end
				end
			end
			if not rig.eyesClosed then
				CatPuppet.blink(rig, t, i * 1.3)
			end
		end
	end
	updateCustomers(a, f, t)
end)
