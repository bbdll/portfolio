--!strict
-- Harita kütüphanesi: ServerStorage.HaritaKit içindeki üretilmiş modeller (Roblox yapay zekâ üretimi,
-- bize özel; hazır mağaza modeli değil). CatTreeMap objeleri buradan kopyalar; kütüphane yoksa eski
-- basit parçalarla kurar (kod her zaman çalışır).

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local MapKit = {}

MapKit.FOLDER = "HaritaKit"

-- Üretilen modellerin hesaptaki asset numaraları: kütüphane yerde yoksa sunucu açılışta buradan yükler.
MapKit.IDS = {
	-- Petler (Evcil_<id>) ve müşteriler (Musteri_<tür>) artık Blender'da (assemble.py canlilar), place'te kayıtlı
	Agac_Pembe = 86544243609314,
	Agac_Nane = 122652031426241,
	Agac_Lavanta = 78967304768705,
	Bulut_1 = 71948813871849,
	Bulut_2 = 106857299584628,
	Masa_Kafe = 113701951712481,
	Kafe_Kulube_1 = 87472707389134,
	Cali_Cicekli = 95269793753782,
	Mantar_Pembe = 113310405552599,
	Fener = 80134454402127,
	Bank = 110573429638531,
	Cicek_Kume = 79938640621141,
	Kaya = 76904042632011,
	Balon = 81385401432253,
	Fincan = 73135362731204,
	Condo = 86814634682564,
	Yatak_Simit = 104139717433671,
	Yumak = 79480959446224,
	Kosk = 79392237785298,
	Dolap = 112011131767161,
	Piknik = 114174411586276,
	Kemer = 131252051057273,
	Masa_2 = 123730266637885,
	Tirmalama = 139347016343068,
	Kedi_Yatak = 75526947483545,
	Minder = 130207978205964,
	MamaKabi = 117530234325732,
	Kutu_Karton = 121862396234858,
	Yumak_Sepet = 85042478751792,
	Kafe_Kulube_2 = 105649810945918,
	Kafe_Kulube_3 = 71047914553567,
	Kafe_Kulube_4 = 107135864702707,
	Sinir_Sutun = 120471568299248,
	Kafe_Kulube_5 = 94756796265765,
	Kafe_Kulube_6 = 108927928470150,
	Kafe_Kulube_7 = 93966880514000,
	Kafe_Kulube_8 = 109595259423638,
	Kafe_Kulube_9 = 112839358398950,
	Kafe_Kulube_10 = 106231164694299,
	Salincak = 139332018293324,
	Hali_Yuvarlak = 75049767795075,
	Lounge_Set = 72171864235425,
	Puf_Kedi = 115686844309830,
	Seker_Standi = 134474790747559,
	Fiskiye = 107811101112467,
	Oyuncak_Makinesi = 70646875935232,
	Foto_Kabin = 70609600465028,
	Teleskop = 88953179279057,
	Hamak = 123981024224095,
	Saksi_Kutu = 104586568492175,
	Kedi_Pencere = 73194971012255,
	Sarmasik = 108114070463728,
}

-- Eksik modelleri InsertService ile yükler (yalnızca sunucuda; yield eder). Yüklenemeyen atlanır.
MapKit.RETEXTURED = {
	Kafe_Kulube_1 = { mesh = "rbxassetid://72738111544466", texture = "rbxassetid://79395632426560" },
	Kafe_Kulube_2 = { mesh = "rbxassetid://117423499431466", texture = "rbxassetid://134574371430110" },
	Kafe_Kulube_3 = { mesh = "rbxassetid://123024757522552", texture = "rbxassetid://117426489598723" },
	Kafe_Kulube_4 = { mesh = "rbxassetid://105675688261995", texture = "rbxassetid://118145775996560" },
	Kafe_Kulube_5 = { mesh = "rbxassetid://121581197624802", texture = "rbxassetid://123577546067926" },
	Kafe_Kulube_6 = { mesh = "rbxassetid://95555049871535", texture = "rbxassetid://127107373195648" },
	Kafe_Kulube_7 = { mesh = "rbxassetid://92317577926300", texture = "rbxassetid://111214495904137" },
	Kafe_Kulube_8 = { mesh = "rbxassetid://138817125377222", texture = "rbxassetid://96834295964091" },
	Kafe_Kulube_9 = { mesh = "rbxassetid://90748911099725", texture = "rbxassetid://108318914296213" },
	Kafe_Kulube_10 = { mesh = "rbxassetid://137313792012348", texture = "rbxassetid://76891980906756" },
} :: { [string]: { mesh: string, texture: string } }

function MapKit.ensure()
	local kit = ServerStorage:FindFirstChild(MapKit.FOLDER)
	if not kit then
		kit = Instance.new("Folder")
		kit.Name = MapKit.FOLDER
		kit.Parent = ServerStorage
	end
	for name, id in MapKit.IDS do
		if not kit:FindFirstChild(name) then
			local ok, container = pcall(function()
				return InsertService:LoadAsset(id)
			end)
			local model = ok and container and container:FindFirstChildWhichIsA("Model")
			if model then
				model.Name = name
				model.Parent = kit
			else
				warn(("[KK:Harita] %s (%d) yüklenemedi: %s"):format(name, id, tostring(container)))
			end
			if ok and container then
				container:Destroy()
			end
		end
	end
	-- Yeniden dokulanan kulübeler (2026-09-27, generate_texture: arka ve yan yüzler de detaylı). Kütüphanedeki
	-- model eskiyse (place kaydedilmemiş) mesh + doku bu kimliklerden kurulur.
	for name, pair in MapKit.RETEXTURED do
		local model = kit:FindFirstChild(name)
		local part = model and model:FindFirstChildWhichIsA("MeshPart", true)
		if part and part.MeshId ~= pair.mesh then
			local ok, fresh = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri(pair.mesh), {
					CollisionFidelity = part.CollisionFidelity,
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
			end)
			if ok and fresh then
				fresh.Name = part.Name
				fresh.Size = part.Size
				fresh.CFrame = part.CFrame
				fresh.TextureID = pair.texture
				fresh.Anchored = true
				fresh.Parent = part.Parent
				part:Destroy()
			else
				warn(("[KK:Harita] %s yeni dokusu kurulamadı: %s"):format(name, tostring(fresh)))
			end
		end
	end
end

local function source(name: string): Model?
	local kit = ServerStorage:FindFirstChild(MapKit.FOLDER)
	local m = kit and kit:FindFirstChild(name)
	return if m and m:IsA("Model") then m else nil
end

function MapKit.has(name: string): boolean
	return source(name) ~= nil
end

-- Kütüphane modeli (klonlanmadan; DecorModels.create bulucu olarak kullanır)
function MapKit.find(name: string): Model?
	return source(name)
end

-- Verilen adlardan kütüphanede olanları döndürür (çeşitlilik için).
function MapKit.available(names: { string }): { string }
	local list = {}
	for _, n in names do
		if source(n) then
			table.insert(list, n)
		end
	end
	return list
end

export type PlaceOptions = {
	height: number?, -- hedef yükseklik (stud); yoksa scale
	scale: number?,
	yaw: number?, -- derece
	collide: boolean?, -- varsayılan: false (süs)
	shadow: boolean?, -- varsayılan: true
	widthScale: number?, -- genişliği (X/Z) ayrıca büyüt; duvar gibi birleşik sıralar için
}

-- Modeli kopyalar, ölçekler ve alt-orta noktasını `pos`a oturtur.
function MapKit.place(parent: Instance, name: string, pos: Vector3, options: PlaceOptions?): Model?
	local src = source(name)
	if not src then
		return nil
	end
	local o = options or {}
	local m = src:Clone()
	local _, size = m:GetBoundingBox()
	local s = o.scale or (if o.height then o.height / math.max(size.Y, 0.01) else 1)
	if math.abs(s - 1) > 1e-3 then
		m:ScaleTo(m:GetScale() * s)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = o.collide == true
			d.CanTouch = false
			d.CastShadow = o.shadow ~= false
			if not o.collide then
				d.CanQuery = false
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy() -- üretilmiş modellerde betik olmamalı; yine de güvenlik
		end
	end
	if o.widthScale and o.widthScale ~= 1 then
		local ws = o.widthScale
		local center = m:GetBoundingBox()
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				local rel = center:ToObjectSpace(d.CFrame)
				d.Size = d.Size * Vector3.new(ws, 1, ws)
				d.CFrame = center * CFrame.new(rel.Position * Vector3.new(ws, 1, ws)) * rel.Rotation
			end
		end
	end
	local box, bsize = m:GetBoundingBox()
	local target = CFrame.new(pos + Vector3.new(0, bsize.Y / 2, 0)) * CFrame.Angles(0, math.rad(o.yaw or 0), 0)
	m:PivotTo(target * (box:Inverse() * m:GetPivot()))
	m.Parent = parent
	return m
end

return MapKit
