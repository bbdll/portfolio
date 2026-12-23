--!strict
-- Haftalık sıralama (S4.6 Café Points): oyuncuların haftalık puanı sıralı DataStore'a yazılır, ilk 10
-- meydandaki kedi kulaklı tabelada gösterilir (hafta sonuna kalan süre ile). Puan kuralları Selam'ın
-- Leaderboard modülünde; burası yalnızca kaydeder ve gösterir. Çağrı bütçesi: dakikada oyuncu başına
-- bir yazma, bir sıralı okuma.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Leaderboard = require(Shared:WaitForChild("Leaderboard"))
local Economy = require(Shared:WaitForChild("Economy"))

local Server = script.Parent
local CafeData = require(Server:WaitForChild("CafeData"))
local CafeWorld = require(Server:WaitForChild("CafeWorld"))

local LeaderboardService = {}

LeaderboardService.INTERVAL = 60
LeaderboardService.TOP = 10

local IS_STUDIO = RunService:IsStudio()
local names: { [number]: string } = {}
local rows: { TextLabel } = {}
local timerLabel: TextLabel? = nil

local function storeFor(week: number): OrderedDataStore?
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(
			("KediKafesi_Haftalik_%d%s"):format(week, if IS_STUDIO then "_Studio" else "")
		)
	end)
	return if ok then store else nil
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		names[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, n = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = if ok and type(n) == "string" then n else "Cat Lover"
	return names[userId]
end

-- Tabela: pembe pano, kedi kulakları, ahşap direkler; SurfaceGui'de başlık, 10 satır, sayaç.
-- Tabela: Blender'daki kedi kulaklı pano (HaritaKit.BL_leaderboard: "screen" 13 × 13.5, "titlePlate" 12.2 × 2.6);
-- yoksa eski parça pano. SurfaceGui'de başlık, 10 satır, sayaç.
local function frontFace(p: BasePart, toward: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -2
	for _, n in Enum.NormalId:GetEnumItems() do
		local d = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(toward)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end

local function styledText(parent: Instance, t: string, y: number, h: number, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.Text = t
	l.TextSize = size
	l.TextColor3 = color
	l.Size = UDim2.new(1, -40, 0, h)
	l.Position = UDim2.fromOffset(20, y)
	l.Parent = parent
	return l
end

local function buildBlenderBoard(at: CFrame): boolean
	local ServerStorage = game:GetService("ServerStorage")
	local kit = ServerStorage:FindFirstChild("HaritaKit")
	local src = kit and kit:FindFirstChild("BL_leaderboard")
	if not src then
		return false
	end
	local m = src:Clone()
	m.Name = "SiralamaTabelasi"
	-- modelin önü +Z; oyuncuya bakan yön at'ın önü (−Z) → Y'de 180°
	local cf = at * CFrame.new(0, -4.5, 0) * CFrame.Angles(0, math.pi, 0)
	m:PivotTo(cf)
	local screen, plate
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanCollide = d.Name == "lbBorder" or d.Name == "trunk"
			if d.Name == "screen" then
				screen = d
			elseif d.Name == "titlePlate" then
				plate = d
			end
		end
	end
	local toward = cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
	if screen then
		local gui = Instance.new("SurfaceGui")
		gui.Face = frontFace(screen, toward)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.15
		gui.Parent = screen
		for i = 1, LeaderboardService.TOP do
			local row = styledText(gui, "", 18 + (i - 1) * 46, 42, 30, Color3.fromRGB(92, 58, 82))
			row.TextXAlignment = Enum.TextXAlignment.Left
			rows[i] = row
		end
		timerLabel = styledText(gui, "", 482, 36, 24, Color3.fromRGB(150, 110, 140))
	end
	if plate then
		local gui = Instance.new("SurfaceGui")
		gui.Face = frontFace(plate, toward)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.15
		gui.Parent = plate
		local title = styledText(gui, "Top Cafés This Week", 6, 92, 58, Color3.fromRGB(255, 255, 255))
		title.TextScaled = true
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(92, 58, 82)
		stroke.Thickness = 4
		stroke.Parent = title
	end
	m.Parent = Workspace:FindFirstChild("KediAgaci") or Workspace
	return true
end

local function buildBoard()
	local base = CafeWorld.plazaSpawn()
	-- doğma noktasının sol yanı (kule tarafı süslerle dolu); yüzü oyuncuya dönük
	local at = base * CFrame.new(-26, 4.5, -6) * CFrame.Angles(0, math.rad(-70), 0)
	if buildBlenderBoard(at) then
		return
	end
	local m = Instance.new("Model")
	m.Name = "SiralamaTabelasi"
	local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local board = part(Vector3.new(14, 17, 0.8), at * CFrame.new(0, 6, 0), Color3.fromRGB(255, 226, 234))
	part(Vector3.new(15, 18, 0.6), at * CFrame.new(0, 6, 0.35), Color3.fromRGB(92, 58, 82))
	for _, x in { -5.5, 5.5 } do
		part(
			Vector3.new(0.9, 16, 0.9),
			at * CFrame.new(x, -4, 0.5),
			Color3.fromRGB(214, 170, 124),
			Enum.Material.WoodPlanks
		)
		local ear = Instance.new("WedgePart")
		ear.Anchored = true
		ear.Size = Vector3.new(0.8, 3.4, 4)
		ear.CFrame = at * CFrame.new(x * 0.8, 16.2, 0) * CFrame.Angles(0, math.rad(if x < 0 then -90 else 90), 0)
		ear.Color = Color3.fromRGB(255, 176, 190)
		ear.Parent = m
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = board
	local function text(t: string, y: number, h: number, size: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.Text = t
		l.TextSize = size
		l.TextColor3 = color
		l.Size = UDim2.new(1, -40, 0, h)
		l.Position = UDim2.fromOffset(20, y)
		l.Parent = gui
		return l
	end
	local title = text("Top Cafés This Week", 16, 64, 50, Color3.fromRGB(255, 255, 255))
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(92, 58, 82)
	stroke.Thickness = 4
	stroke.Parent = title
	for i = 1, LeaderboardService.TOP do
		local row = text("", 90 + (i - 1) * 50, 46, 32, Color3.fromRGB(92, 58, 82))
		row.TextXAlignment = Enum.TextXAlignment.Left
		rows[i] = row
	end
	timerLabel = text("", 600, 40, 26, Color3.fromRGB(150, 110, 140))
	m.Parent = Workspace:FindFirstChild("KediAgaci") or Workspace
end

local function refresh()
	local now = os.time()
	local week = Leaderboard.weekKey(now)
	local store = storeFor(week)
	if not store then
		return
	end
	-- yazma: yüklenmiş oyuncuların bu haftaki puanı
	for _, player in Players:GetPlayers() do
		local data = CafeData.get(player)
		if data then
			local st = Leaderboard.current(data.weekly :: any, now)
			if st.points > 0 then
				pcall(store.SetAsync, store, tostring(player.UserId), math.floor(st.points))
			end
		end
	end
	-- okuma: ilk 10
	local ok, pages = pcall(store.GetSortedAsync, store, false, LeaderboardService.TOP)
	if ok and pages then
		local list = pages:GetCurrentPage()
		for i = 1, LeaderboardService.TOP do
			local entry = list[i]
			local row = rows[i]
			if row then
				if entry then
					local uid = tonumber(entry.key) or 0
					row.Text = ("%d.  %s   %s pts"):format(i, nameOf(uid), Economy.format(entry.value))
				else
					row.Text = if i == 1 then "1.  Be the first!" else ""
				end
			end
		end
	end
	local left = Leaderboard.secondsToReset(now)
	if timerLabel then
		timerLabel.Text = ("Resets in %dd %dh"):format(left // 86400, (left % 86400) // 3600)
	end
end

function LeaderboardService.start()
	buildBoard()
	task.spawn(function()
		task.wait(8)
		while true do
			pcall(refresh)
			task.wait(LeaderboardService.INTERVAL)
		end
	end)
end

return LeaderboardService
