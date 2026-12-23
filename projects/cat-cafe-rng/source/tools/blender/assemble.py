"""İçe aktarılan Blender paketlerini Studio'da birleştirir (Import 3D sonrası): parçaları eşya/tür modellerine ayırır,
renk ve malzemeyi paletten verir, içe aktarıcının Y 180° dönüşünü geri alır (önü +Z), ServerStorage.HaritaKit'e koyar.

  python3 tools/blender/assemble.py dekor [KediKafe_Dekor2]   # içe aktarılan dekor paketi → HaritaKit.BL_<eşya>
  python3 tools/blender/assemble.py canlilar   # KediKafe_Canlilar → HaritaKit.Musteri_<tür> (iskeletli), Evcil_<pet>
  python3 tools/blender/assemble.py aksesuar   # KediKafe_Aksesuar → HaritaKit.AK_<stil>, BL_cup
  python3 tools/blender/assemble.py yaratik KediKafe_Yaratik1   # (ve 2) → HaritaKit.CR_<kedi> (Mythic+ yaratıklar)
  python3 tools/blender/assemble.py sus        # KediKafe_KediSus → HaritaKit.KS_<görünüm>_<nokta> (katalog görünümleri)
  python3 tools/blender/assemble.py cila       # KediKafe_Cila → harita eşyaları/masalar BL_<ad>, Paw CR_unique_pawsocks
"""
import ast
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from studio import StudioClient  # noqa: E402

SHARED = {"eye": (40, 30, 40), "white": (255, 255, 255), "blush": (255, 160, 180), "dark": (70, 50, 60)}
# malzeme: anahtar → (Material, saydamlık, yansıma)
MATERIAL = {
    "glass": ("Glass", 0.55, 0.1), "glassWarm": ("Glass", 0.35, 0), "water": ("Glass", 0.45, 0.05),
    "mirror": ("Glass", 0.1, 0.55), "wing": ("Glass", 0.35, 0),
    "neon": ("Neon", 0, 0), "neonAlt": ("Neon", 0, 0), "neonWarm": ("Neon", 0, 0), "glow": ("Neon", 0, 0),
    "fire": ("Neon", 0, 0), "flameCore": ("Neon", 0, 0), "skyglow": ("Neon", 0, 0), "wisp": ("Neon", 0.3, 0),
    "brass": ("Metal", 0, 0.1), "silver": ("Metal", 0, 0.15), "gold": ("Metal", 0, 0.1),
    "lampGlow": ("Neon", 0, 0), "bulb": ("Neon", 0, 0),
}


def decor_palette():
    src = open(os.path.join(ROOT, "tools", "blender", "decor.py"), encoding="utf-8").read()
    i = src.index("PALETTE = {")
    j = src.index("\n}\n", i) + 2
    pal = ast.literal_eval(src[i + len("PALETTE = "):j])
    # harita eşyaları (mapprops.py) kendi renklerini ekler
    src = open(os.path.join(ROOT, "tools", "blender", "mapprops.py"), encoding="utf-8").read()
    i = src.index("PALETTE_EXTRA = {")
    j = src.index("\n}\n", i) + 2
    pal.update(ast.literal_eval(src[i + len("PALETTE_EXTRA = "):j]))
    return pal


def lua_table(d):
    rows = []
    for k, v in d.items():
        if isinstance(v, dict):
            rows.append(f'["{k}"] = {lua_table(v)}')
        elif isinstance(v, (list, tuple)) and len(v) == 3 and all(isinstance(x, (int, float)) for x in v):
            rows.append(f'["{k}"] = Color3.fromRGB({int(v[0])}, {int(v[1])}, {int(v[2])})')
        elif isinstance(v, (list, tuple)):
            rows.append(f'["{k}"] = {{ "{v[0]}", {v[1]}, {v[2]} }}')
    return "{ " + ", ".join(rows) + " }"


COMMON = r'''
local ServerStorage = game:GetService("ServerStorage")
local kit = ServerStorage:FindFirstChild("HaritaKit")
local src = workspace:FindFirstChild(SOURCE)
assert(src, "içe aktarılan model yok: " .. SOURCE)
local function paint(p, key, pal)
	local c = pal[key] or SHARED[key] or Color3.fromRGB(200, 200, 200)
	p.Color = c
	local m = MATERIAL[key]
	p.Material = if m then Enum.Material[m[1]] else Enum.Material.SmoothPlastic
	p.Transparency = if m then m[2] else 0
	p.Reflectance = if m then m[3] else 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.DoubleSided = false
end
-- modelin taban ortası pivot; içe aktarıcının Y 180° dönüşü geri alınır (önü +Z)
local function settle(m)
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			for _, dx in { -0.5, 0.5 } do for _, dy in { -0.5, 0.5 } do for _, dz in { -0.5, 0.5 } do
				local w = cf:PointToWorldSpace(Vector3.new(dx * s.X, dy * s.Y, dz * s.Z))
				lo = lo:Min(w)
				hi = hi:Max(w)
			end end end
		end
	end
	local base = Vector3.new((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2)
	m.WorldPivot = CFrame.new(base)
	m:PivotTo(CFrame.new(base) * CFrame.Angles(0, math.rad(ROTATE), 0))
	m.WorldPivot = CFrame.new(base)
	m:PivotTo(CFrame.new())
end
-- parçanın dünya +Z'ye bakan yüzü (tablo tuvali için)
local function frontFace(p)
	local best, bestZ = Enum.NormalId.Front, -2
	for _, n in Enum.NormalId:GetEnumItems() do
		local z = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)).Z
		if z > bestZ then
			best, bestZ = n, z
		end
	end
	return best
end
'''

DECOR = r'''
local groups = {}
for _, p in src:GetDescendants() do
	if p:IsA("MeshPart") then
		local item, key = string.match(p.Name, "^(.-)__(.+)$")
		if item and string.sub(p.Name, 1, 3) ~= "cr_" then -- yaratık parçaları yaratik moduna kalır
			groups[item] = groups[item] or {}
			table.insert(groups[item], { part = p, key = key })
		end
	end
end
local made = {}
for item, list in groups do
	local m = Instance.new("Model")
	m.Name = "BL_" .. item
	for _, e in list do
		paint(e.part, e.key, PALETTE)
		e.part.Name = e.key
		e.part.Parent = m
	end
	settle(m)
	-- tablo tuvali: ön yüzüne kedi resmi
	local canvas = m:FindFirstChild("canvas")
	if canvas then
		local gui = Instance.new("SurfaceGui")
		gui.Face = frontFace(canvas)
		gui.LightInfluence = 0.6
		gui.Parent = canvas
		local img = Instance.new("ImageLabel")
		img.BackgroundColor3 = Color3.fromRGB(255, 244, 232)
		img.Size = UDim2.fromScale(1, 1)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = if item == "painting_cat" then "rbxassetid://ICON_CAT" else "rbxassetid://ICON_HEART"
		img.Parent = gui
	end
	local old = kit:FindFirstChild(m.Name)
	if old then old:Destroy() end
	m.Parent = kit
	table.insert(made, item)
end
table.sort(made)
return #made .. " model: " .. table.concat(made, ",")
'''


LIVING = r'''
-- içe aktarıcı modeli Y'de 180° döndürüp kaydırır: A = R·E + T. Her model için T parçalardan bulunur, parçalar
-- tasarım eksenine (taban orijinde, önü +Z) geri konur; müşteri parçaları kemik özniteliği taşır.
local function rot(v) return Vector3.new(-v.X, v.Y, -v.Z) end
local groups = {}
for _, p in src:GetDescendants() do
	if p:IsA("MeshPart") and EXPECT[p.Name] then
		local sp, bone, key = string.match(p.Name, "^cm_(.-)__(.-)__(.+)$")
		local name, pal
		if sp then
			name, pal = "Musteri_" .. sp, CPAL[sp]
		else
			local pid
			pid, key = string.match(p.Name, "^pet_(.-)__(.+)$")
			name, pal = "Evcil_" .. pid, PPAL[pid]
		end
		groups[name] = groups[name] or {}
		table.insert(groups[name], { part = p, key = key, bone = bone, pal = pal, e = EXPECT[p.Name] })
	end
end
local old = ServerStorage:FindFirstChild("HaritaKit_Eski") or Instance.new("Folder")
old.Name = "HaritaKit_Eski"
old.Parent = ServerStorage
local made, worst = {}, 0
for name, list in groups do
	local sum = Vector3.zero
	for _, g in list do sum += g.part.Position - rot(g.e) end
	local T = sum / #list
	for _, g in list do worst = math.max(worst, (g.part.Position - rot(g.e) - T).Magnitude) end
	local base = CFrame.new(T) * CFrame.Angles(0, math.pi, 0)
	local m = Instance.new("Model")
	m.Name = name
	for _, g in list do
		paint(g.part, g.key, g.pal or {})
		g.part.CFrame = base:ToObjectSpace(g.part.CFrame)
		g.part.Name = g.key
		if g.bone then g.part:SetAttribute("Kemik", g.bone) end
		g.part.Parent = m
	end
	m.WorldPivot = CFrame.new()
	m:SetAttribute("Blender", true)
	if string.sub(name, 1, 8) == "Musteri_" then m:SetAttribute("Rig", "chibi") end
	local prev = kit:FindFirstChild(name)
	if prev then
		if prev:GetAttribute("Blender") then prev:Destroy() else prev.Parent = old end
	end
	m.Parent = kit
	table.insert(made, name)
end
table.sort(made)
return #made .. " model, en büyük sapma " .. string.format("%.3f", worst) .. ": " .. table.concat(made, ",")
'''


def living_expect():
    """Her parçanın tasarım eksenindeki (Roblox, taban orijin) sınır kutusu merkezi: OBJ merkezi − tür ofseti."""
    sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
    from meshpack import read_obj
    skel = json.load(open(os.path.join(ROOT, "build", "customers", "skeleton.json"), encoding="utf-8"))
    pets = json.load(open(os.path.join(ROOT, "build", "pets", "palettes.json"), encoding="utf-8"))
    origin = {}
    for col, sp in enumerate(skel["palettes"]):
        origin["cm_" + sp] = (col * 8.0, 0.0, 0.0)  # customers.py: gx = col · 8
    for col, pid in enumerate(pets):
        origin["pet_" + pid] = (col * 6.0, 0.0, 20.0)  # pets.py: (col · 6, −20, 0) Blender → OBJ z +20
    expect = {}
    for name, (vs, _) in read_obj(os.path.join(ROOT, "build", "import", "KediKafe_Canlilar.obj")).items():
        prefix = name.split("__")[0]
        o = origin.get(prefix)
        if not o or not vs:
            continue
        lo = [min(v[i] for v in vs) for i in range(3)]
        hi = [max(v[i] for v in vs) for i in range(3)]
        expect[name] = tuple((lo[i] + hi[i]) / 2 - o[i] for i in range(3))
    return expect, skel["palettes"], pets


def assemble_living(rotate=180):
    expect, cpal, ppal = living_expect()
    rows = ",".join(f'["{k}"] = Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})' for k, v in expect.items())
    code = ("local SOURCE = \"KediKafe_Canlilar\"\nlocal ROTATE = %d\nlocal SHARED = %s\nlocal MATERIAL = %s\n"
            "local CPAL = %s\nlocal PPAL = %s\nlocal EXPECT = { %s }\n"
            % (rotate, lua_table(SHARED), lua_table(MATERIAL), lua_table(cpal), lua_table(ppal), rows))
    code += COMMON + LIVING
    print(run(code))


ACCESSORY = r'''
-- aksesuarlar: "ak_<stil>__<renk>" → HaritaKit.AK_<stil>, "prop_cup__<renk>" → HaritaKit.BL_cup; parçalar takma
-- noktasına göre (orijin), kedi ekseninde (ön −Z). "main*" renkleri oyunda eşyanın rengiyle boyanır.
local function rot(v) return Vector3.new(-v.X, v.Y, -v.Z) end
local groups = {}
for _, p in src:GetDescendants() do
	if p:IsA("MeshPart") and EXPECT[p.Name] then
		local st, key = string.match(p.Name, "^ak_(.-)__(.+)$")
		local name = if st then "AK_" .. st else "BL_cup" -- haritadaki "Fincan" (fincan bahçesi) ile karışmasın
		if not st then key = string.match(p.Name, "__(.+)$") end
		groups[name] = groups[name] or {}
		table.insert(groups[name], { part = p, key = key, e = EXPECT[p.Name] })
	end
end
local made, worst = {}, 0
for name, list in groups do
	local sum = Vector3.zero
	for _, g in list do sum += g.part.Position - rot(g.e) end
	local T = sum / #list
	for _, g in list do worst = math.max(worst, (g.part.Position - rot(g.e) - T).Magnitude) end
	local base = CFrame.new(T) * CFrame.Angles(0, math.pi, 0)
	local m = Instance.new("Model")
	m.Name = name
	for _, g in list do
		paint(g.part, g.key, PALETTE)
		g.part.CFrame = base:ToObjectSpace(g.part.CFrame)
		g.part.Name = g.key
		g.part.Parent = m
	end
	m.WorldPivot = CFrame.new()
	m:SetAttribute("Blender", true)
	local prev = kit:FindFirstChild(name)
	if prev then prev:Destroy() end
	m.Parent = kit
	table.insert(made, name)
end
table.sort(made)
return #made .. " model, en büyük sapma " .. string.format("%.3f", worst) .. ": " .. table.concat(made, ",")
'''


def assemble_accessories(rotate=180):
    sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
    from meshpack import read_obj
    layout = json.load(open(os.path.join(ROOT, "build", "accessories", "layout.json"), encoding="utf-8"))
    src = open(os.path.join(ROOT, "tools", "blender", "accessories.py"), encoding="utf-8").read()
    i = src.index("PALETTE = {")
    pal = ast.literal_eval(src[i + len("PALETTE = "):src.index("\n}\n", i) + 2])
    expect = {}
    for name, (vs, _) in read_obj(os.path.join(ROOT, "build", "import", "KediKafe_Aksesuar.obj")).items():
        prefix = name.split("__")[0]
        st = prefix[3:] if prefix.startswith("ak_") else prefix
        info = layout.get(st)
        if not info or not vs:
            continue
        o = info["obj"]
        lo = [min(v[k] for v in vs) for k in range(3)]
        hi = [max(v[k] for v in vs) for k in range(3)]
        expect[name] = tuple((lo[k] + hi[k]) / 2 - o[k] for k in range(3))
    rows = ",".join(f'["{k}"] = Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})' for k, v in expect.items())
    mat = dict(MATERIAL)
    mat.update({"glass": ("Glass", 0.45, 0.1), "mainGlass": ("Glass", 0.35, 0.05), "gem": ("Neon", 0, 0),
                "gem2": ("Neon", 0, 0), "flame": ("Neon", 0, 0), "flameCore": ("Neon", 0, 0), "star": ("Neon", 0, 0)})
    code = ("local SOURCE = \"KediKafe_Aksesuar\"\nlocal ROTATE = %d\nlocal SHARED = %s\nlocal MATERIAL = %s\n"
            "local PALETTE = %s\nlocal EXPECT = { %s }\n"
            % (rotate, lua_table(SHARED), lua_table(mat), lua_table(pal), rows))
    code += COMMON + ACCESSORY
    print(run(code))


CREATURE = r'''
-- yaratıklar: "cr_<kedi>__<kemik>__<renk>" → HaritaKit.CR_<kedi>; parçalar tasarım ekseninde (taban orijinde, ön −Z),
-- "Kemik" özniteliği; model öznitelikleri J_<kemik> = eklem (CatRig.buildCreature).
local function rot(v) return Vector3.new(-v.X, v.Y, -v.Z) end
local groups = {}
for _, p in src:GetDescendants() do
	if p:IsA("MeshPart") and EXPECT[p.Name] then
		local cid, bone, key = string.match(p.Name, "^cr_(.-)__(.-)__(.+)$")
		if cid then
			groups[cid] = groups[cid] or {}
			table.insert(groups[cid], { part = p, bone = bone, key = key, e = EXPECT[p.Name] })
		end
	end
end
local made, worst = {}, 0
for cid, list in groups do
	local sum = Vector3.zero
	for _, g in list do sum += g.part.Position - rot(g.e) end
	local T = sum / #list
	for _, g in list do worst = math.max(worst, (g.part.Position - rot(g.e) - T).Magnitude) end
	local base = CFrame.new(T) * CFrame.Angles(0, math.pi, 0)
	local m = Instance.new("Model")
	m.Name = "CR_" .. cid
	local pal = PALETTES[cid] or {}
	for _, g in list do
		paint(g.part, g.key, pal)
		if g.key == "outline" then
			g.part.Material = Enum.Material.SmoothPlastic
		elseif g.key == "eye" then
			g.part.Reflectance = 0.12
		end
		g.part.CFrame = base:ToObjectSpace(g.part.CFrame)
		g.part.Name = g.key
		g.part:SetAttribute("Kemik", g.bone)
		g.part.Parent = m
	end
	for bone, v in JOINTS[cid] or {} do
		m:SetAttribute("J_" .. bone, v)
	end
	m.WorldPivot = CFrame.new()
	m:SetAttribute("Blender", true)
	local prev = kit:FindFirstChild(m.Name)
	if prev then prev:Destroy() end
	m.Parent = kit
	table.insert(made, cid)
end
table.sort(made)
return #made .. " yaratık, en büyük sapma " .. string.format("%.3f", worst) .. ": " .. table.concat(made, ",")
'''


def assemble_creatures(source="KediKafe_Yaratik", rotate=180):
    sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
    from meshpack import read_obj
    info = json.load(open(os.path.join(ROOT, "build", "creatures", "skeleton.json"), encoding="utf-8"))
    expect = {}
    for name, (vs, _) in read_obj(os.path.join(ROOT, "build", "import", source + ".obj")).items():
        cid = name[3:].split("__")[0] if name.startswith("cr_") else None
        c = info.get(cid) if cid else None
        if not c or not vs:
            continue
        o = c["obj"]
        lo = [min(v[k] for v in vs) for k in range(3)]
        hi = [max(v[k] for v in vs) for k in range(3)]
        expect[name] = tuple((lo[k] + hi[k]) / 2 - o[k] for k in range(3))
    rows = ",".join(f'["{k}"] = Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})' for k, v in expect.items())
    pals = {cid: {k: tuple(v) for k, v in c["palette"].items()} for cid, c in info.items()}
    joints = ",".join('["%s"] = { %s }' % (cid, ", ".join(f'["{b}"] = Vector3.new({p[0]:.4f}, {p[1]:.4f}, {p[2]:.4f})'
                                                             for b, p in c["joints"].items())) for cid, c in info.items())
    mat = dict(MATERIAL)
    for key in ("foxfire", "flame", "flameHot", "flameCore", "halo", "star", "glow", "sun", "ray", "neon", "orb", "bolt", "shine"):
        mat[key] = ("Neon", 0, 0)
    mat["glass"] = ("Glass", 0.5, 0.1)
    code = ("local SOURCE = \"%s\"\nlocal ROTATE = %d\nlocal SHARED = %s\nlocal MATERIAL = %s\n"
            "local PALETTES = %s\nlocal JOINTS = { %s }\nlocal EXPECT = { %s }\n"
            % (source, rotate, lua_table(SHARED), lua_table(mat), lua_table(pals), joints, rows))
    code += COMMON + CREATURE
    print(run(code))


LOOKS = r'''
-- katalog görünümleri: "ks_<görünüm>_<nokta>__<renk>" → HaritaKit.KS_<görünüm>_<nokta>; parçalar takma noktasına göre
-- (orijin), kedi ekseninde (ön −Z). "main*" ve "fur*" oyunda kediye göre boyanır. Öznitelik: HideEars, Main.
local function rot(v) return Vector3.new(-v.X, v.Y, -v.Z) end
local groups = {}
for _, p in src:GetDescendants() do
	if p:IsA("MeshPart") and EXPECT[p.Name] then
		local base, key = string.match(p.Name, "^ks_(.-)__(.+)$")
		if base then
			groups[base] = groups[base] or {}
			table.insert(groups[base], { part = p, key = key, e = EXPECT[p.Name] })
		end
	end
end
local made, worst = 0, 0
for base, list in groups do
	local sum = Vector3.zero
	for _, g in list do sum += g.part.Position - rot(g.e) end
	local T = sum / #list
	for _, g in list do worst = math.max(worst, (g.part.Position - rot(g.e) - T).Magnitude) end
	local cf = CFrame.new(T) * CFrame.Angles(0, math.pi, 0)
	local m = Instance.new("Model")
	m.Name = "KS_" .. base
	for _, g in list do
		paint(g.part, g.key, PALETTE)
		g.part.CFrame = cf:ToObjectSpace(g.part.CFrame)
		g.part.Name = g.key
		g.part.Parent = m
	end
	local look = string.match(base, "^(.+)_[^_]+$")
	local info = INFO[look]
	if info then
		m:SetAttribute("HideEars", info.hide)
		m:SetAttribute("Main", info.main)
	end
	m.WorldPivot = CFrame.new()
	local prev = kit:FindFirstChild(m.Name)
	if prev then prev:Destroy() end
	m.Parent = kit
	made += 1
end
return made .. " parça modeli, en büyük sapma " .. string.format("%.3f", worst)
'''


def assemble_looks(source="KediKafe_KediSus", rotate=180):
    sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))
    from meshpack import read_obj
    layout = json.load(open(os.path.join(ROOT, "build", "catlooks", "layout.json"), encoding="utf-8"))
    src = open(os.path.join(ROOT, "tools", "blender", "catlooks.py"), encoding="utf-8").read()
    i = src.index("PALETTE = dict(**{")
    pal = ast.literal_eval(src[i + len("PALETTE = dict(**"):src.index("\n})\n", i) + 2])
    expect = {}
    for name, (vs, _) in read_obj(os.path.join(ROOT, "build", "import", source + ".obj")).items():
        if not name.startswith("ks_") or not vs:
            continue
        base = name.split("__")[0][3:]
        lk = base.rsplit("_", 1)[0]
        info = layout.get(lk)
        if not info:
            continue
        o = info["obj"]  # Blender (gx, 0, gz) → OBJ (gx, gz, 0)
        lo = [min(v[k] for v in vs) for k in range(3)]
        hi = [max(v[k] for v in vs) for k in range(3)]
        expect[name] = tuple((lo[k] + hi[k]) / 2 - (o[0], o[1], 0)[k] for k in range(3))
    rows = ",".join(f'["{k}"] = Vector3.new({v[0]:.4f}, {v[1]:.4f}, {v[2]:.4f})' for k, v in expect.items())
    infos = ",".join('["%s"] = { hide = %s, main = Color3.fromRGB(%d, %d, %d) }' % (k, "true" if v["hideEars"] else "false", *v["main"])
                     for k, v in layout.items())
    mat = dict(MATERIAL)
    mat.update({"glass": ("Glass", 0.5, 0.1), "lens": ("Glass", 0.4, 0.1), "neon": ("Neon", 0, 0), "shine": ("Neon", 0, 0),
                "wing": ("Glass", 0.3, 0), "gem": ("Neon", 0, 0)})
    code = ("local SOURCE = \"%s\"\nlocal ROTATE = %d\nlocal SHARED = %s\nlocal MATERIAL = %s\nlocal PALETTE = %s\n"
            "local INFO = { %s }\nlocal EXPECT = { %s }\n"
            % (source, rotate, lua_table(SHARED), lua_table(mat), lua_table(pal), infos, rows))
    code += COMMON + LOOKS
    print(run(code))


def run(code):
    client = StudioClient()
    try:
        return client.text("execute_luau", {"code": code, "datamodel_type": "Edit"}, timeout=300)
    finally:
        client.close()


def icon_ids():
    src = open(os.path.join(ROOT, "src", "visual", "UiIcons.luau"), encoding="utf-8").read()
    import re
    cat = re.search(r'catface = "rbxassetid://(\d+)"', src).group(1)
    heart = re.search(r'heart = "rbxassetid://(\d+)"', src).group(1)
    return cat, heart


def assemble_decor(source="KediKafe_Dekor", rotate=180):
    pal = decor_palette()
    cat, heart = icon_ids()
    code = ("local SOURCE = \"%s\"\nlocal ROTATE = %d\nlocal SHARED = %s\nlocal MATERIAL = %s\nlocal PALETTE = %s\n"
            % (source, rotate, lua_table(SHARED), lua_table(MATERIAL), lua_table(pal)))
    code += COMMON + DECOR.replace("ICON_CAT", cat).replace("ICON_HEART", heart)
    print(run(code))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "sus":
        assemble_looks(sys.argv[2] if len(sys.argv) > 2 else "KediKafe_KediSus")
    elif what == "yaratik":
        assemble_creatures(sys.argv[2] if len(sys.argv) > 2 else "KediKafe_Yaratik")
    elif what == "aksesuar":
        assemble_accessories()
    elif what == "canlilar":
        assemble_living()
    elif what == "dekor":
        assemble_decor(sys.argv[2] if len(sys.argv) > 2 else "KediKafe_Dekor")
    elif what == "cila":  # KediKafe_Cila: harita eşyaları + düzeltilmiş masalar (BL_) ve yeni Paw (CR_)
        src = sys.argv[2] if len(sys.argv) > 2 else "KediKafe_Cila"
        assemble_decor(src)
        assemble_creatures(src)
    else:
        print(__doc__)
