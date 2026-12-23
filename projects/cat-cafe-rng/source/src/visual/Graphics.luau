--!strict
-- Cihaz profili (oyun başı seçimi, DeviceChoice.client): "phone" hafif grafik, "pc" tam grafik. Yalnızca bu
-- istemcide uygulanır; sunucu yalnızca seçimi kaydeder (settings.device, "Cihaz" özniteliği).
-- Telefonda: alan derinliği / güneş ışınları kapalı, parlama küçük, parçacıklar seyrek, lambalar gölgesiz; kafe
-- kedileri 30 Hz (CatAnimator). "pc" seçilince hepsi geri alınır. Genel gölgeler açık kalır (kapalıyken
-- kafe iç mekânına güneş vurup her şey soluk parlıyor; gölge kalitesini Roblox telefonda zaten düşürüyor).

local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Graphics = {}

Graphics.profile = "pc"
Graphics.lite = false
Graphics.PARTICLE_SCALE = 0.4 -- telefonda parçacık yoğunluğu
Graphics.ANIM_HZ = 30 -- telefonda kafe kedisi güncelleme sıklığı

local changedEvent = Instance.new("BindableEvent")
Graphics.changed = changedEvent.Event

-- Önerilen profil: dokunmatik ve klavyesiz/faresiz cihaz telefon sayılır.
function Graphics.suggest(): string
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled then
		return "phone"
	end
	return "pc"
end

-- Değiştirilen özelliklerin asılları (geri almak için); nesne silinince kendiliğinden düşer.
local saved: { [Instance]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any
local watch: RBXScriptConnection? = nil

local function remember(obj: Instance, prop: string, value: any)
	local t = saved[obj]
	if not t then
		t = {}
		saved[obj] = t
	end
	if t[prop] == nil then
		t[prop] = (obj :: any)[prop]
	end
	(obj :: any)[prop] = value
end

local function restoreAll()
	for obj, props in saved do
		for prop, value in props do
			pcall(function()
				(obj :: any)[prop] = value
			end)
		end
	end
	table.clear(saved)
end

local function lighten(d: Instance)
	if not Graphics.lite or d.Parent == nil then
		return
	end
	if d:IsA("ParticleEmitter") then
		if not (saved[d] and saved[d].Rate ~= nil) then
			remember(d, "Rate", d.Rate * Graphics.PARTICLE_SCALE)
		end
	elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
		if d.Shadows then
			remember(d, "Shadows", false)
		end
	elseif d:IsA("DepthOfFieldEffect") or d:IsA("SunRaysEffect") or d:IsA("BlurEffect") then
		remember(d, "Enabled", false)
	elseif d:IsA("BloomEffect") then
		remember(d, "Size", math.min(d.Size, 12))
	end
end

function Graphics.set(profile: string)
	if profile ~= "phone" and profile ~= "pc" then
		return
	end
	Graphics.profile = profile
	Graphics.lite = profile == "phone"
	if watch then
		watch:Disconnect()
		watch = nil
	end
	restoreAll()
	if Graphics.lite then
		for _, d in Lighting:GetDescendants() do
			lighten(d)
		end
		for _, d in Workspace:GetDescendants() do
			lighten(d)
		end
		-- sonradan gelenler (auralar, cutscene efektleri, kutu açılışı): özellikleri kurulduktan sonra
		watch = game.DescendantAdded:Connect(function(d)
			if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("PostEffect") then
				task.defer(lighten, d)
			end
		end)
	end
	changedEvent:Fire(profile)
end

return Graphics
