#!/usr/bin/env python3
"""Kedi parça kütüphanesini üretir: CatShapes.luau'yu Studio'da (MCP) çalıştırır, her mesh'i OBJ grubuna
yazar ve oyunun kullandığı veri modülünü (src/visual/CatMeshData.luau) üretir.

Kullanım:
  build_obj.py obj            # build/catmesh/KediKafe_Kedi.obj + CatMeshData.luau (id'siz)
  build_obj.py ids MODEL_ADI  # Import 3D ile içe aktarılan modeldeki MeshId'leri CatMeshData.luau'ya yazar

Notlar:
- OBJ'de her mesh ayrı "o/g" grubudur; içe aktarıcı her grubu ayrı MeshPart yapar ve adını korur.
- Gruplar ızgaraya yerleştirilir (GRID); içe aktarma sonrası konumlardan içe aktarıcının eksen dönüşümü
  doğrulanır (ids komutu).
- Köşe koordinatları parçanın eklem noktasına göredir; MeshPart kendi sınır kutusu merkezine oturur. Bu
  merkez (center) veri modülüne yazılır; iskelet ofseti = CFrame.new(center).
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools"))
sys.path.insert(0, HERE)
from studio import StudioClient  # noqa: E402
from decimate import decimate  # noqa: E402

SHAPES = os.path.join(HERE, "CatShapes.luau")
OUT_DIR = os.path.join(ROOT, "build", "catmesh")
OBJ_PATH = os.path.join(OUT_DIR, "KediKafe_Kedi.obj")
DATA_PATH = os.path.join(ROOT, "src", "visual", "CatMeshData.luau")
GRID = 4.0  # gruplar arası mesafe (stud)
MAX_TRIS = 20000
# Parça başına hedef üçgen (kedi başına toplam ~18k). Kontur kabuğu tabanın %55'i; desen kabukları
# tabanla aynı yoğunlukta (+%30, sınır çizgileri düzgün kalsın).
BASE_TARGETS = {
    "cat_head": 2400, "cat_torso": 2000, "cat_leg_front": 600, "cat_leg_hind": 800,
    "cat_tail_seg": 220, "cat_tail_tip": 260,
    "cat_ear_normal": 500, "cat_ear_big": 600, "cat_ear_small": 420, "cat_ear_tuft": 700,
}
HULL_RATIO = 0.55


def target_for(name, raw_counts):
    if name in BASE_TARGETS:
        return BASE_TARGETS[name]
    if name.endswith("_hull"):
        return int(BASE_TARGETS[name[:-5]] * HULL_RATIO)
    base = max((b for b in BASE_TARGETS if name.startswith(b + "_")), key=len)
    density = BASE_TARGETS[base] / raw_counts[base]
    return max(48, int(raw_counts[name] * density * 1.3))


def shapes_chunk() -> str:
    source = open(SHAPES, encoding="utf-8").read()
    source = source.replace("--!native", "")
    return "local S = (function()\n" + source + "\nend)()\n"


EXPORT = r'''
local positions, normals, tris = S.build(NAME)
local out = table.create(#positions + #tris + 1)
table.insert(out, #positions .. " " .. #tris)
for i, p in positions do
	local n = normals[i]
	table.insert(out, string.format("%.4f %.4f %.4f %.3f %.3f %.3f", p.X, p.Y, p.Z, n.X, n.Y, n.Z))
end
for _, t in tris do
	table.insert(out, t[1] .. " " .. t[2] .. " " .. t[3])
end
-- MCP yanıtı ~100k karakterle sınırlı: metni parçalara bölüp ServerStorage'da tut, parça sayısını döndür
local text = table.concat(out, "\n")
local ServerStorage = game:GetService("ServerStorage")
local old = ServerStorage:FindFirstChild("KK_Export")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "KK_Export"
local count = 0
for i = 1, #text, CHUNK do
	count += 1
	local value = Instance.new("StringValue")
	value.Name = tostring(count)
	value.Value = string.sub(text, i, i + CHUNK - 1)
	value.Parent = folder
end
folder.Parent = ServerStorage
return tostring(count)
'''

FETCH = r'''
local ServerStorage = game:GetService("ServerStorage")
local folder = ServerStorage:WaitForChild("KK_Export")
local value = folder:FindFirstChild(INDEX).Value
if INDEX == LAST then folder:Destroy() end
return value
'''

CHUNK = 80000

SNAP = r'''
local sdf, _, _, _, invert = S.spec(NAME)
local P = POSITIONS
local out = table.create(#P // 3)
for i = 1, #P, 3 do
	local p = Vector3.new(P[i], P[i + 1], P[i + 2])
	for _ = 1, 3 do
		p -= S.gradOf(sdf, p) * sdf(p)
	end
	local n = S.gradOf(sdf, p)
	if invert then n = -n end
	table.insert(out, string.format("%.4f %.4f %.4f %.3f %.3f %.3f", p.X, p.Y, p.Z, n.X, n.Y, n.Z))
end
return STORE(table.concat(out, "\n"))
'''

STORE = r'''
local function STORE(text)
	local ServerStorage = game:GetService("ServerStorage")
	local old = ServerStorage:FindFirstChild("KK_Export")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "KK_Export"
	local count = 0
	for i = 1, #text, CHUNK do
		count += 1
		local value = Instance.new("StringValue")
		value.Name = tostring(count)
		value.Value = string.sub(text, i, i + CHUNK - 1)
		value.Parent = folder
	end
	folder.Parent = ServerStorage
	return tostring(count)
end
'''


def fetch_chunks(client, count):
    parts = []
    for i in range(1, count + 1):
        parts.append(run(client, FETCH.replace("INDEX", json.dumps(str(i))).replace("LAST", json.dumps(str(count))), 60))
    return "".join(parts)


def snap(client, chunk, name, positions):
    flat = "{" + ",".join("%.5f" % c for p in positions for c in p) + "}"
    code = chunk + STORE.replace("CHUNK", str(CHUNK)) + SNAP.replace("NAME", json.dumps(name)).replace("POSITIONS", flat)
    count = int(run(client, code))
    rows = fetch_chunks(client, count).split("\n")
    return [list(map(float, r.split())) for r in rows if r.strip()]


def fetch_mesh(client, chunk, name):
    count = int(run(client, chunk + EXPORT.replace("NAME", json.dumps(name)).replace("CHUNK", str(CHUNK))))
    parts = []
    for i in range(1, count + 1):
        parts.append(run(client, FETCH.replace("INDEX", json.dumps(str(i))).replace("LAST", json.dumps(str(count))), 60))
    return "".join(parts)


FACE = r'''
local HS = S.HEAD_SCALE
local function anchor(x, y)
	local p = Vector3.new(x * HS, y * HS, -3)
	for _ = 1, 80 do
		local d = S.head(p)
		if d < 0.0005 then break end
		p += Vector3.new(0, 0, d)
	end
	local n = S.gradOf(S.head, p)
	return { p.X, p.Y, p.Z, n.X, n.Y, n.Z }
end
local A = {}
for _, s in { -1, 1 } do
	local side = if s > 0 then "R" else "L"
	A["eye" .. side] = anchor(s * 0.46, 0.04)
	A["lid" .. side .. "1"] = anchor(s * 0.46 - 0.17, 0.06)
	A["lid" .. side .. "2"] = anchor(s * 0.46, -0.03)
	A["lid" .. side .. "3"] = anchor(s * 0.46 + 0.17, 0.06)
	A["whisker" .. side .. "1"] = anchor(s * 0.42, -0.3)
	A["whisker" .. side .. "2"] = anchor(s * 0.42, -0.38)
	A["mouthLow" .. side] = anchor(s * 0.09, -0.435)
	A["mouthUp" .. side] = anchor(s * 0.19, -0.395)
end
A.mouthTop = anchor(0, -0.3)
A.mouthMid = anchor(0, -0.4)
A.nose = anchor(0, -0.22)
return game:GetService("HttpService"):JSONEncode({ anchors = A, earBase = { S.EAR_BASE.X, S.EAR_BASE.Y, S.EAR_BASE.Z },
	earTilt = S.EAR_TILT, headScale = HS, names = S.meshList(), ears = (function()
		local e = {}
		for name, v in S.EARS do e[name] = { L = v.L, r1 = v.r1 } end
		return e
	end)() })
'''


def run(client: StudioClient, code: str, timeout: float = 240) -> str:
    return client.text("execute_luau", {"code": code, "datamodel_type": "Edit"}, timeout)


def v3(values) -> str:
    return "Vector3.new(%s)" % ", ".join("%.4f" % float(v) for v in values)


def build_obj() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    client = StudioClient()
    try:
        chunk = shapes_chunk()
        meta = json.loads(run(client, chunk + FACE))
        names = meta["names"]
        lines = ["# Kedi Kafe kedi parça kütüphanesi (tools/catmesh/build_obj.py ile üretildi)"]
        meshes = {}
        offset = 0
        cols = 8
        raw = {}
        for name in names:
            text = fetch_mesh(client, chunk, name)
            rows = text.split("\n")
            nv, nt = map(int, rows[0].split())
            verts = [list(map(float, r.split())) for r in rows[1:1 + nv]]
            tris = [list(map(int, r.split())) for r in rows[1 + nv:1 + nv + nt]]
            raw[name] = (verts, [(t[0] - 1, t[1] - 1, t[2] - 1) for t in tris])
        raw_counts = {n: len(raw[n][1]) for n in raw}
        for index, name in enumerate(names):
            verts, tris = raw[name]
            target = target_for(name, raw_counts)
            positions, tris = decimate([v[:3] for v in verts], tris, target)
            verts = snap(client, chunk, name, positions)
            nv, nt = len(verts), len(tris)
            if nt > MAX_TRIS:
                raise SystemExit(f"{name}: {nt} üçgen > {MAX_TRIS}")
            xs = [v[0] for v in verts]
            ys = [v[1] for v in verts]
            zs = [v[2] for v in verts]
            lo = (min(xs), min(ys), min(zs))
            hi = (max(xs), max(ys), max(zs))
            center = tuple((a + b) / 2 for a, b in zip(lo, hi))
            size = tuple(b - a for a, b in zip(lo, hi))
            grid = ((index % cols) * GRID, 0.0, (index // cols) * GRID)
            meshes[name] = {"center": center, "size": size, "tris": nt, "grid": grid}
            lines.append(f"o {name}")
            lines.append(f"g {name}")
            for v in verts:
                lines.append("v %.4f %.4f %.4f" % (v[0] + grid[0], v[1] + grid[1], v[2] + grid[2]))
            for v in verts:
                lines.append("vn %.3f %.3f %.3f" % (v[3], v[4], v[5]))
            for t in tris:
                a, b, c = (i + 1 + offset for i in t)
                lines.append(f"f {a}//{a} {b}//{b} {c}//{c}")
            offset += nv
            print(f"{name:32s} {raw_counts[name]:6d} → {nt:5d} üçgen", flush=True)
        with open(OBJ_PATH, "w", encoding="utf-8") as handle:
            handle.write("\n".join(lines) + "\n")
        write_data(meshes, meta, {})
        total = sum(m["tris"] for m in meshes.values())
        print(f"OBJ: {OBJ_PATH} ({len(meshes)} mesh, {total} üçgen)")
    finally:
        client.close()


def write_data(meshes: dict, meta: dict, ids: dict, rotation_y: float = 0.0) -> None:
    out = [
        "--!strict",
        "-- OTOMATİK ÜRETİLDİ: tools/catmesh/build_obj.py. Elle düzenleme; CatShapes.luau'yu değiştirip yeniden üret.",
        "-- center: mesh sınır kutusu merkezi (parçanın eklem noktasına göre), size: sınır kutusu boyutu.",
        "-- importRotationY: içe aktarıcının mesh'e uyguladığı Y dönüşü (derece); iskelet bunu geri alır.",
        "",
        "export type MeshInfo = { id: string, center: Vector3, size: Vector3, tris: number }",
        "",
        "local CatMeshData = {}",
        "",
        f"CatMeshData.importRotationY = {rotation_y:g}",
        f"CatMeshData.headScale = {meta['headScale']:g}",
        f"CatMeshData.earBase = {v3(meta['earBase'])}",
        f"CatMeshData.earTilt = {meta['earTilt']:g}",
        "CatMeshData.ears = {",
    ]
    for name, e in sorted(meta["ears"].items()):
        out.append(f"\t{name} = {{ length = {e['L']:g}, radius = {e['r1']:g} }},")
    out.append("}")
    out.append("")
    out.append("CatMeshData.meshes = {")
    for name in sorted(meshes):
        m = meshes[name]
        mesh_id = ids.get(name, "")
        out.append(f'\t{name} = {{ id = "{mesh_id}", center = {v3(m["center"])}, size = {v3(m["size"])}, tris = {m["tris"]} }},')
    out.append("} :: { [string]: MeshInfo }")
    out.append("")
    out.append("-- Yüz bağlantı noktaları (kafa yerel koordinatı): { konum, yüzey normali }")
    out.append("CatMeshData.face = {")
    for key in sorted(meta["anchors"]):
        a = meta["anchors"][key]
        out.append(f"\t{key} = {{ {v3(a[0:3])}, {v3(a[3:6])} }},")
    out.append("} :: { [string]: { Vector3 } }")
    out.append("")
    out.append("return CatMeshData")
    with open(DATA_PATH, "w", encoding="utf-8") as handle:
        handle.write("\n".join(out) + "\n")
    # ids komutu için ham veriyi de sakla
    with open(os.path.join(OUT_DIR, "meta.json"), "w", encoding="utf-8") as handle:
        json.dump({"meshes": meshes, "meta": meta}, handle, ensure_ascii=False, indent=1)


IDS = r'''
local model = workspace:FindFirstChild(MODEL)
assert(model, "içe aktarılan model yok: " .. MODEL)
local pivot = model:GetPivot()
local out = {}
for _, d in model:GetDescendants() do
	if d:IsA("MeshPart") then
		local rel = pivot:PointToObjectSpace(d.Position)
		out[d.Name] = { id = d.MeshId, pos = { rel.X, rel.Y, rel.Z }, size = { d.Size.X, d.Size.Y, d.Size.Z } }
	end
end
return game:GetService("HttpService"):JSONEncode(out)
'''


def write_ids(model_name: str, fix_model: str = "") -> None:
    """fix_model: bozuk içe aktarılan parçalar için ikinci model; oradaki aynı adlı MeshId kullanılır ve o parçalar
    eksen dönüşümü hesabına katılmaz (ör. KediKafe_Blender'da cat_torso_stripes eşyalarla karıştı)."""
    saved = json.load(open(os.path.join(OUT_DIR, "meta.json"), encoding="utf-8"))
    meshes, meta = saved["meshes"], saved["meta"]
    client = StudioClient()
    fixed = {}
    try:
        imported = json.loads(run(client, IDS.replace("MODEL", json.dumps(model_name))))
        if fix_model:
            fixed = json.loads(run(client, IDS.replace("MODEL", json.dumps(fix_model))))
    finally:
        client.close()
    fixed = {n: v for n, v in fixed.items() if n in meshes}
    for n, v in fixed.items():
        imported[n] = dict(v, broken=True)
    missing = sorted(set(meshes) - set(imported))
    if missing:
        raise SystemExit("içe aktarılmayan mesh'ler: " + ", ".join(missing))
    # Eksen dönüşümünü konumlardan çıkar: beklenen = grid + center; içe aktarılan = R(beklenen) + öteleme
    names = sorted(n for n in meshes if not imported[n].get("broken"))
    ref = names[0]

    def expected(n):
        m = meshes[n]
        return [m["grid"][i] + m["center"][i] for i in range(3)]

    best = None
    for rotation in (0, 90, 180, 270):
        error = 0.0
        for n in names:
            e0, e1 = expected(ref), expected(n)
            d = [e1[i] - e0[i] for i in range(3)]
            if rotation == 90:
                d = [d[2], d[1], -d[0]]
            elif rotation == 180:
                d = [-d[0], d[1], -d[2]]
            elif rotation == 270:
                d = [-d[2], d[1], d[0]]
            got = [imported[n]["pos"][i] - imported[ref]["pos"][i] for i in range(3)]
            error += sum((got[i] - d[i]) ** 2 for i in range(3))
        if best is None or error < best[1]:
            best = (rotation, error)
    rotation, error = best
    print(f"içe aktarıcı dönüşü: Y {rotation}° (hata {error:.4f})")
    if error > 0.01 * len(names):
        raise SystemExit("eksen dönüşümü belirlenemedi; konumlar beklenenle uyuşmuyor")
    for n in names:
        a, b = sorted(meshes[n]["size"]), sorted(imported[n]["size"])
        if any(abs(x - y) > 0.02 for x, y in zip(a, b)):
            print(f"UYARI {n}: boyut {meshes[n]['size']} → {imported[n]['size']}")
    ids = {n: imported[n]["id"] for n in meshes}
    write_data(meshes, meta, ids, rotation)
    print(f"{len(ids)} MeshId yazıldı: {DATA_PATH}")


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "obj":
        build_obj()
    elif len(sys.argv) >= 3 and sys.argv[1] == "ids":
        write_ids(sys.argv[2], sys.argv[3] if len(sys.argv) >= 4 else "")
    else:
        print(__doc__)
        sys.exit(1)
